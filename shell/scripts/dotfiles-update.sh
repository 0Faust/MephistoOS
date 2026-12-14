#!/usr/bin/env bash
# MephistoOS: update the dotfiles this system was installed from (Settings → Updates).
#
#   dotfiles-update.sh --find                 print the repository path, if any
#   dotfiles-update.sh --check REPO           fetch; print BRANCH/UPSTREAM/BEHIND/AHEAD/DIRTY/REMOTE and IN <commit> lines
#                                             ("ERR fetch <git's reason>" when the repository can't be reached)
#   dotfiles-update.sh --clone DEST [URL]     first-time download of the official repository
#   dotfiles-update.sh REPO                   fetch, update the system (pacman -Syu), snapshot, fast-forward,
#                                             run the installer non-interactively, wire niri, `niri validate`
#   dotfiles-update.sh --restore DIR [--dry-run]   undo the update that took snapshot DIR (scripts/update-txn.py)
#   dotfiles-update.sh --last                 the last attempt: LAST <status> <stage> <dir> <old> <new>
#
# An update prints "BACKUP <dir>" once its snapshot is taken and ends with exactly
# one of: "UPDATED <old> <new> <commits>" (exit 0, every step passed; the shell
# then offers a restart) or "FAILED <stage> <text>" (exit code ≠ 0): the text says
# why and what to do next. Stopped before the snapshot, nothing changed: repo (2),
# local-changes (3, the clone has uncommitted edits), untrusted (4, origin is not
# where the system came from), local-commits (7, commits of its own: a fast-forward
# is impossible or there is nothing to take), pull (6, no network, no upstream),
# system (8, pacman -Syu did not finish or the password was not given), quickshell
# (9, the new version needs a newer Quickshell than the repositories gave), snapshot (5). After it (BACKUP given, --restore undoes it): pull (6), install
# (10, with the installer's own error line; its whole output is in <dir>/install.log),
# niri-integration (11), niri-validate / niri-missing (12, niri is not installed, so
# the config cannot be checked), anything unexpected (13).
# "CHANGED <files> <shell 0|1>" (from update-txn.py finish) says what the attempt changed.
# "SYSTEM <packages> <qt 0|1>": the system update went through, <packages> upgraded,
# qt 1 = Quickshell or Qt among them (the running shell is the old one: restart it).
#
# The system goes first, before anything of MephistoOS changes: a new shell on an old
# Quickshell/Qt, or a Qt that moved without its rebuilt Quickshell (#50, #51), would
# leave the user without a desktop. It asks for the admin password (pkexec: the
# shell's own polkit dialog; sudo in a terminal). SYSTEM_UPGRADE=0 skips it.
#
# Nothing is updated without a click. Before the installer runs, every file it
# may write is copied into ~/.local/state/mephistoos/backups/<stamp>-update and
# read back; without that copy nothing changes. A failed update can be undone
# from there (--restore): only what this update changed goes back, and files
# changed again since then stay as they are (reported as conflicts). The
# installer itself keeps the user's changed configs (kept-updates/) and the
# current keyboard layouts are passed through so they survive.
set -Eeuo pipefail
say() { printf '» %s\n' "$*"; }
# the messages in the shell's language (MEPHISTO_LANG, Settings → Account), else the session's
case "${MEPHISTO_LANG:-${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}}" in ru*) UI=ru ;; *) UI=en ;; esac
_() { if [[ "$UI" == ru ]]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
OFFICIAL="https://github.com/MixaDoDs/AngelOS-Dotfiles"
FORK="https://github.com/0Faust/MephistoOS"
FORK_MODE=0
CLONE_FORK=0
# the name before 2026-09-30: installs cloned from it keep it as their origin (GitHub redirects)
LEGACY="https://github.com/MixaDoDs/PixelStreetArt_Dotfiles_Niri"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/angelos"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}"
TXN="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)/update-txn.py"
NIRI_BIN="${NIRI_BIN:-niri}"   # tests point it elsewhere
SYSTEM_UPGRADE="${SYSTEM_UPGRADE:-1}"
PACMAN_DB="${PACMAN_DB:-/var/lib/pacman}"
# UPDATE_UID: the tests run as a user even in CI's root container (the pkexec path)

# before the snapshot: nothing was changed
fail_early() { say "$2"; echo "FAILED $1 $2"; exit "${3:-1}"; }
# what git said, for a message: its first "fatal:"/"error:" line (the specific one), else its last line
git_reason() {
  local r
  r="$(sed -n 's/^\(fatal\|error\): //p' "$1" | head -n 1)"
  [[ -n "$r" ]] || r="$(grep -v '^[[:space:]]*$' "$1" | tail -n 1)"
  printf '%s' "$r"
}
# after it: write the failure into the snapshot and point at the way back
fail() {
  trap - ERR
  python3 "$TXN" finish "$B" --status failed --stage "$1" --message "$2" 2>&1 || say "$(_ "could not record the outcome in $B" "не удалось записать итог в $B")"
  say "$2"
  say "$(_ "the state before the update is kept: $B (Settings → Updates → \"Restore\")" "состояние до обновления сохранено: $B (Настройки → Обновления → «Вернуть как было»)")"
  echo "BACKUP $B"
  echo "FAILED $1 $2"
  exit "${3:-1}"
}

is_repo() { [[ -d "$1/.git" && -f "$1/install.sh" ]]; }
# commits of HEAD that upstream never had: the publish force-pushes, so commits that only
# left upstream (were in it once — its reflog) are not the clone's own and don't block (#90)
own_commits() {
  local seen=() c log
  log="$(git rev-parse --git-path "logs/$(git rev-parse --symbolic-full-name '@{u}' 2>/dev/null)")"
  # both columns: a forced update's entry holds the value it replaced
  local c1 c2
  if [[ -r "$log" ]]; then
    while IFS=' ' read -r c1 c2 _; do
      for c in "$c1" "$c2"; do
        [[ -n "$c" ]] && git cat-file -e "$c^{commit}" 2>/dev/null && seen+=("^$c")
      done
    done <"$log"
  fi
  git rev-list --count HEAD "^@{u}" "${seen[@]}" 2>/dev/null || echo 0
}

# updates run the repository's installer, so only pull from where this system
# came from: the official repository or the remote recorded at install time
norm_url() {
  local u="${1%/}"
  u="${u%.git}"
  case "$u" in
    git@github.com:*) u="https://github.com/${u#git@github.com:}" ;;
    ssh://git@github.com/*) u="https://github.com/${u#ssh://git@github.com/}" ;;
  esac
  printf '%s' "$u"
}
trusted_remote() {
  local url rec=""
  url="$(git remote get-url origin 2>/dev/null || true)"
  [[ -f "$CONF/angelos/dotfiles-source" ]] && rec="$(sed -n 's/^remote=//p' "$CONF/angelos/dotfiles-source" | head -1)"
  [[ -n "$url" ]] || return 1
  [[ "$(norm_url "$url")" == "$(norm_url "$FORK")" || "$(norm_url "$url")" == "$(norm_url "$OFFICIAL")" || "$(norm_url "$url")" == "$(norm_url "$LEGACY")" ]] && return 0
  [[ -n "$rec" && "$(norm_url "$url")" == "$(norm_url "$rec")" ]]
}

find_repo() {
  local marker="$CONF/angelos/dotfiles-source" r
  if [[ -f "$marker" ]]; then
    r="$(sed -n 's/^repo=//p' "$marker" | head -1)"
    is_repo "$r" && { printf '%s\n' "$r"; return 0; }
  fi
  for r in "$HOME/MephistoOS-Dotfiles" "$HOME/PixelStreetArt_Dotfiles_Niri" "${XDG_DATA_HOME:-$HOME/.local/share}/angelos/dotfiles" \
           "$HOME/Projects/MephistoOS-Dotfiles" "$HOME/Projects/PixelStreetArt_Dotfiles_Niri" "$HOME/.dotfiles/PixelStreetArt_Dotfiles_Niri"; do
    is_repo "$r" && { printf '%s\n' "$r"; return 0; }
  done
  return 1
}

# the packages a shell runs on; changed ones mean the running shell is the old build
qt_packages() { pacman -Q quickshell quickshell-git qt6-base qt6-declarative qt6-wayland 2>/dev/null || true; }

# pacman -Syu as root, before the snapshot: packages can't be put back by --restore,
# so a failure here stops the update with MephistoOS untouched
system_upgrade() {
  [[ "$SYSTEM_UPGRADE" == 1 ]] || { say "$(_ "SYSTEM_UPGRADE=0: the system is not updated" "SYSTEM_UPGRADE=0: система не обновляется")"; return 0; }
  command -v pacman >/dev/null || { say "$(_ "pacman not found: only MephistoOS is updated" "pacman не найден: обновляется только MephistoOS")"; return 0; }
  local root=() log code why n before after qt=0 stale_lock=0
  if [[ -e "$PACMAN_DB/db.lck" ]]; then
    if pgrep -x 'pacman|paru|yay|pamac|pacman-conf' >/dev/null 2>&1; then
      fail_early system "$(_ "another package manager is running ($PACMAN_DB/db.lck) — wait for it to finish and press Update again. Nothing changed" \
                             "сейчас работает другой менеджер пакетов ($PACMAN_DB/db.lck) — дождись, пока он закончит, и нажми «Обновить» ещё раз. Ничего не менялось")" 8
    fi
    stale_lock=1
  fi
  if ((${UPDATE_UID:-$EUID} == 0)); then
    root=()
  elif command -v pkexec >/dev/null; then
    # pkexec refuses to run when $SHELL is not in /etc/shells (a wrapper in ~/.local/bin)
    root=(env SHELL=/bin/sh pkexec)
  elif [[ -t 0 ]] && command -v sudo >/dev/null; then
    root=(sudo)
  else
    fail_early system "$(_ "neither pkexec (polkit) nor sudo in a terminal: the system can't be updated, so MephistoOS was not either. Run sudo pacman -Syu, then update again" \
                           "нет ни pkexec (polkit), ни sudo в терминале: систему не обновить, поэтому и MephistoOS не обновлялся. Выполни sudo pacman -Syu и обнови снова")" 8
  fi
  if ((stale_lock)); then
    say "$(_ "stale pacman lock ($PACMAN_DB/db.lck) found with no package manager running — removing it and updating the system" "найден зависший lock-файл ($PACMAN_DB/db.lck), но менеджер пакетов не запущен — удаляю его и обновляю систему")"
  else
    say "$(_ "updating the system first (pacman -Syu) — it asks for the admin password" "сначала обновляю систему (pacman -Syu) — попросит пароль администратора")"
  fi
  before="$(qt_packages)"
  log="$(mktemp)"
  code=0
  if ((stale_lock)); then
    # shellcheck disable=SC2016
    "${root[@]}" sh -c 'rm -f "$1" && exec pacman -Syu --noconfirm --color never' sh "$PACMAN_DB/db.lck" </dev/null 2>&1 | tee "$log" || code="${PIPESTATUS[0]}"
  else
    "${root[@]}" pacman -Syu --noconfirm --color never </dev/null 2>&1 | tee "$log" || code="${PIPESTATUS[0]}"
  fi
  if ((code != 0)); then
    why="$(sed -n 's/^error: //p' "$log" | tail -n 1)"
    rm -f "$log"
    # pkexec: 126 = the password dialog was closed, 127 = not authorized / no polkit agent
    if [[ "${root[*]}" == *pkexec* ]] && ((code == 126 || code == 127)); then
      fail_early system "$(_ "the admin password was not given, so the system and MephistoOS stay as they are. Press Update again and enter the password" \
                             "пароль администратора не введён — система и MephistoOS остались как были. Нажми «Обновить» ещё раз и введи пароль")" 8
    fi
    fail_early system "$(_ "the system update (pacman -Syu) stopped${why:+: $why}. MephistoOS was not updated: its new version may need the new packages. Update the system in a terminal (sudo pacman -Syu), then press Update again" \
                           "обновление системы (pacman -Syu) остановилось${why:+: $why}. MephistoOS не обновлялся: новой версии могут быть нужны новые пакеты. Обнови систему в терминале (sudo pacman -Syu) и нажми «Обновить» ещё раз")" 8
  fi
  n="$(sed -n 's/^Packages (\([0-9]*\)).*/\1/p' "$log" | tail -n 1)"
  rm -f "$log"
  after="$(qt_packages)"
  [[ "$before" == "$after" ]] || qt=1
  say "$(_ "the system is up to date (packages upgraded: ${n:-0})" "система обновлена (обновлено пакетов: ${n:-0})")"
  ((qt == 0)) || say "$(_ "Quickshell/Qt changed: the shell needs a restart" "Quickshell/Qt обновились: оболочку нужно перезапустить")"
  echo "SYSTEM ${n:-0} $qt"
}

# the new version's own word on the Quickshell it needs (its scripts/qs-version.sh)
quickshell_fits() {
  local script state found want
  script="$(git show "$1:.config/quickshell/angelos/scripts/qs-version.sh" 2>/dev/null)" || return 0
  read -r state found want < <(printf '%s\n' "$script" | sh -s 2>/dev/null || true) || true
  case "$state" in
    too-old)
      fail_early quickshell "$(_ "the new MephistoOS needs Quickshell $want, the system has $found even after its update — MephistoOS was not updated, so the desktop keeps working. Update the quickshell package when the repositories have it, then update again" \
                                 "новому MephistoOS нужен Quickshell $want, а в системе даже после обновления $found — MephistoOS не обновлялся, рабочий стол продолжает работать. Обнови пакет quickshell, когда он появится в репозиториях, и обнови снова")" 9 ;;
    old) say "$(_ "Quickshell $found is older than $want: MephistoOS runs, without its crash fixes" "Quickshell $found старее $want: MephistoOS работает, но без исправлений падений")" ;;
    missing) say "$(_ "the quickshell package was not found on PATH: its version is not checked" "пакет quickshell не найден в PATH: его версия не проверяется")" ;;
  esac
  return 0
}

# The fork uses a separate clone and must always follow the exact trusted remote.
if [[ "${1:-}" == --fork-check || "${1:-}" == --fork-update ]]; then
  mode="$1"; target="${2:?fork repository}"
  if [[ "$mode" == --fork-check && ! -e "$target" ]]; then echo "MISSING 1"; exit 0; fi
  is_repo "$target" || { echo "ERR not a dotfiles repository"; exit 2; }
  url="$(git -C "$target" remote get-url origin 2>/dev/null || true)"
  upstream="$(git -C "$target" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null || true)"
  if [[ "$(norm_url "$url")" != "$(norm_url "$FORK")" || "$upstream" != origin/main ]]; then
    echo "ERR untrusted fork remote or branch (expected 0Faust/MephistoOS origin/main)"; exit 4
  fi
  if [[ "$mode" == --fork-check ]]; then set -- --check "$target"; else FORK_MODE=1; set -- "$target"; fi
elif [[ "${1:-}" == --clone-fork ]]; then
  CLONE_FORK=1; set -- --clone "${2:?destination}" "$FORK"
fi

case "${1:-}" in
  --find)
    find_repo || exit 1
    exit 0 ;;
  --check)
    cd "${2:?repo}"
    is_repo . || { echo "ERR not a dotfiles repository"; exit 2; }
    err="$(mktemp)"
    if ! git fetch --quiet 2>"$err"; then
      echo "ERR fetch $(git_reason "$err")"
      rm -f "$err"
      exit 1
    fi
    rm -f "$err"
    echo "BRANCH $(git rev-parse --abbrev-ref HEAD)"
    echo "UPSTREAM $(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null || echo none)"
    echo "BEHIND $(git rev-list --count 'HEAD..@{u}' 2>/dev/null || echo 0)"
    echo "AHEAD $(own_commits)"
    echo "DIRTY $(git status --porcelain | wc -l)"
    echo "REMOTE $(git remote get-url origin 2>/dev/null || echo none)"
    trusted_remote && echo "TRUSTED 1" || echo "TRUSTED 0"
    git log --format='IN %h %s' 'HEAD..@{u}' 2>/dev/null | head -40 || true
    exit 0 ;;
  --clone)
    DEST="${2:?destination}"
    URL="${3:-$OFFICIAL}"
    [[ "$URL" =~ ^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+(\.git)?$ ]] || { say "$(_ "the address must be https://github.com/…" "адрес должен быть https://github.com/…")"; exit 2; }
    [[ -e "$DEST" ]] && { say "$(_ "the folder already exists: $DEST" "папка уже существует: $DEST")"; exit 2; }
    mkdir -p -- "$(dirname -- "$DEST")"
    say "git clone $URL"
    err="$(mktemp)"
    # --filter=blob:none, not --depth 50: a 50-commit window hides the rest of the history, so
    # own_commits() and the rewritten count would guess; a blobless clone keeps the whole commit
    # graph and fetches file contents on demand. A server without filters falls back to a full clone.
    if ! git clone --filter=blob:none -- "$URL" "$DEST" 2>"$err"; then
      rm -rf -- "$DEST"
      if ! git clone -- "$URL" "$DEST" 2>"$err"; then
        sed 's/^/  /' "$err"
        why="$(git_reason "$err")"
        rm -f "$err"
        fail_early clone "$(_ "git clone failed (${why:-no answer}): no network, or GitHub can't be reached — try again later" \
                              "git clone не прошёл (${why:-нет ответа}): нет сети или GitHub недоступен — попробуй позже")" 6
      fi
    fi
    rm -f "$err"
    mkdir -p -- "$CONF/angelos"
    if (( ! CLONE_FORK )); then
      printf 'repo=%s\nremote=%s\n' "$DEST" "$URL" >"$CONF/angelos/dotfiles-source"
    fi
    say "$(_ "done ♡" "готово ♡")"
    exit 0 ;;
  --restore)
    D="${2:?snapshot}"
    [[ -f "$D/meta.json" ]] || { echo "RESTORE-FAILED backup нет снимка: $D"; exit 2; }
    case "$(realpath -- "$D")" in
      "$(realpath -m -- "$STATE/backups")"/*) ;;
      *) echo "RESTORE-FAILED backup снимок не из $STATE/backups"; exit 2 ;;
    esac
    command -v python3 >/dev/null || { echo "RESTORE-FAILED python3 python3 не найден"; exit 5; }
    # the helper that took the snapshot also undoes it
    T="$D/update-txn.py"
    [[ -f "$T" ]] || T="$TXN"
    exec python3 "$T" restore "$D" "${@:3}" ;;
  --last)
    command -v python3 >/dev/null || exit 0
    exec python3 "$TXN" last --state "$STATE" ;;
esac

REPO="${1:?repo}"
cd "$REPO" 2>/dev/null || fail_early repo "$(_ "the repository folder is gone: $REPO — download the dotfiles again (Settings → Updates)" \
                                               "папки репозитория нет: $REPO — скачай dotfiles заново (Настройки → Обновления)")" 2
is_repo . || fail_early repo "$(_ "not a dotfiles repository: $REPO (no .git or install.sh)" "это не репозиторий dotfiles: $REPO (нет .git или install.sh)")" 2
if ! trusted_remote; then
  url="$(git remote get-url origin 2>/dev/null || echo '?')"
  fail_early untrusted "$(_ "origin is $url — neither the official repository nor the one this system was installed from, and an update runs its installer. Nothing changed. Point origin back (git -C \"$REPO\" remote set-url origin $OFFICIAL) or update by hand" \
                            "origin = $url — это не официальный репозиторий и не тот, из которого ставилась система, а обновление запускает его установщик. Ничего не менялось. Верни origin (git -C \"$REPO\" remote set-url origin $OFFICIAL) или обнови вручную")" 4
fi
if [[ -n "$(git status --porcelain)" ]]; then
  n="$(git status --porcelain | wc -l)"
  git status --short | head -20 | sed 's/^/  /'
  fail_early local-changes "$(_ "the repository folder has edits of its own ($n files, listed above): the update would lose them, so it did not start. Commit or put them aside (git -C \"$REPO\" stash -u), or drop them, then update again" \
                                "в папке репозитория свои правки ($n файлов, список выше): обновление их бы потеряло, поэтому не начиналось. Закоммить или отложи их (git -C \"$REPO\" stash -u) либо откати, потом обнови снова")" 3
fi
command -v python3 >/dev/null || fail_early snapshot "$(_ "python3 is missing: the snapshot can't be taken, the update did not start (sudo pacman -S python)" \
                                                          "python3 не найден: снимок конфигов сделать нельзя, обновление не начато (sudo pacman -S python)")" 5

branch="$(git rev-parse --abbrev-ref HEAD)"
say "git fetch ($branch)"
err="$(mktemp)"
if ! git fetch --quiet 2>"$err"; then
  why="$(git_reason "$err")"
  sed 's/^/  /' "$err"
  rm -f "$err"
  fail_early pull "$(_ "git fetch failed (${why:-no answer}): no network, or the repository can't be reached. Nothing changed — check the connection and try again" \
                       "git fetch не прошёл (${why:-нет ответа}): нет сети или репозиторий недоступен. Ничего не менялось — проверь подключение и попробуй ещё раз")" 6
fi
rm -f "$err"
old="$(git rev-parse HEAD)"
new="$(git rev-parse '@{u}' 2>/dev/null)" ||
  fail_early pull "$(_ "branch $branch follows no remote branch (upstream) — switch to main (git -C \"$REPO\" switch main) and update again" \
                       "у ветки $branch нет upstream — переключись на main (git -C \"$REPO\" switch main) и обнови снова")" 6
up="$(git rev-parse --abbrev-ref '@{u}')"
# commits of the clone's own: a fast-forward would lose them (a developer's working clone)
ahead="$(own_commits)" behind="$(git rev-list --count "$old..$new")"
rewritten="$(git rev-list --count "$new..$old")"  # upstream was force-pushed past these: drop them
if ((FORK_MODE && rewritten > 0)); then
  fail_early local-commits "$(_ "fork history diverged: refusing to reset it" "история форка разошлась — автоматический сброс отключён")" 7
fi
if ((ahead > 0 && behind == 0)); then
  fail_early local-commits "$(_ "the repository has $ahead commit(s) of its own that $up doesn't have, and nothing new came: there is nothing to update. Nothing changed. Install your own version with its installer (./install.sh)" \
                                "в репозитории $ahead своих коммит(а/ов), которых нет в $up, а нового там нет — обновлять нечего. Ничего не менялось. Свою версию ставь её установщиком (./install.sh)")" 7
elif ((ahead > 0)); then
  fail_early local-commits "$(_ "the branch went its own way: $ahead commit(s) of its own and $behind new in $up, so it can't be fast-forwarded. Nothing changed. Put your commits on top of the new ones (git -C \"$REPO\" pull --rebase), then update again" \
                                "ветка разошлась с $up: $ahead своих коммит(а/ов) и $behind новых — перемотать нельзя. Ничего не менялось. Перенеси свои коммиты поверх новых (git -C \"$REPO\" pull --rebase), потом обнови снова")" 7
fi

# the system before MephistoOS (see the top): nothing of MephistoOS has changed yet
system_upgrade
quickshell_fits "$new"

# the snapshot, before anything is changed: every file the installer may write,
# copied and read back (scripts/update-txn.py); no snapshot, no update
STAMP="$(date +%Y%m%d-%H%M%S)"
B="$STATE/backups/$STAMP-update"
n=1
while [[ -e "$B" ]]; do n=$((n + 1)); STAMP="$(date +%Y%m%d-%H%M%S)-$n"; B="$STATE/backups/$STAMP-update"; done
python3 "$TXN" snapshot "$B" --home "$HOME" --state "$STATE" --repo "$PWD" --rev "$old" --rev "$new" --stamp "$STAMP" 2>&1 ||
  fail_early snapshot "$(_ "the snapshot was not taken ($B, see the line above) — MephistoOS files were left unchanged; system packages may already have updated. Check free space and that ${STATE/#$HOME/\~} is writable" \
                           "резервная копия не создана ($B, причина строкой выше) — файлы MephistoOS не менялись, системные пакеты могли уже обновиться. Проверь свободное место и права на ${STATE/#$HOME/\~}")" 5
TXN="$B/update-txn.py"                # the same helper finishes and restores this attempt
echo "BACKUP $B"
exec 9>"$B/.lock"
{ command -v flock >/dev/null && flock -n 9; } || true    # a restore waits for the update to end

STAGE=pull
trap 'fail "$STAGE" "$(_ "unexpected error (dotfiles-update.sh, line $LINENO)" "неожиданная ошибка (dotfiles-update.sh, строка $LINENO)")" 13' ERR

err="$B/merge.log"
if ((rewritten > 0)); then
  say "git reset --keep ($branch → $up)"
  move=(git reset --keep --quiet "$new")
else
  say "git merge --ff-only ($branch)"
  move=(git merge --ff-only --quiet "$new")
fi
if ! "${move[@]}" >"$err" 2>&1; then
  sed 's/^/  /' "$err"
  fail pull "$(_ "git merge failed ($(git_reason "$err")) — the repository stayed on the old version" "git merge не прошёл ($(git_reason "$err")) — репозиторий остался на прежней версии")" 6
fi

# keep the keyboard as it is now
input="$CONF/niri/cfg/input.kdl"
kb_env=()
if [[ -f "$input" ]]; then
  layouts="$(sed -n 's/^[[:space:]]*layout[[:space:]]*"\([^"]*\)".*/\1/p' "$input" | head -1)"
  options="$(sed -n 's/^[[:space:]]*options[[:space:]]*"\([^"]*\)".*/\1/p' "$input" | head -1)"
  [[ "$layouts" =~ ^[a-z,]+$ ]] && kb_env+=("KB_LAYOUTS=$layouts")
  [[ -n "$options" && "$options" =~ ^[a-z0-9_:,]+$ ]] && kb_env+=("KB_TOGGLE=$options")
fi

# Older installations carried pc-kit: its watcher re-applied its patches over every update, and
# its game-detect patch broke game detection (Dota 2 in the Steam runtime, #176). Turn the
# watcher off and revert the patches before the installer runs; the folder itself goes after.
STAGE=pc-kit
kit="${PC_KIT_DIR:-$HOME/pc-kit}"
kit_found=0
if [[ -e "$CONF/systemd/user/kit-update.path" || -L "$HOME/.local/bin/kit" || -d "$kit/files/patches" ]]; then
  kit_found=1
  say "$(_ "old pc-kit found: turning its watcher off and reverting its patches" "найден старый pc-kit: отключаю сторож и откатываю его патчи")"
  systemctl --user disable --now kit-update.path kit-update.service >/dev/null 2>&1 || true
  rm -f "$CONF/systemd/user/kit-update.path" "$CONF/systemd/user/kit-update.service"
  systemctl --user daemon-reload >/dev/null 2>&1 || true
  if [[ -L "$HOME/.local/bin/kit" ]]; then rm -f "$HOME/.local/bin/kit"; fi
  for p in "$kit"/files/patches/*/apply.py; do
    [[ -f "$p" ]] || continue
    echo "  $(basename "$(dirname "$p")")"
    python3 "$p" revert >/dev/null 2>&1 || true
  done
  # the reverted, original niri-game-mode: start it again so game detection is fixed now
  systemctl --user restart niri-game-mode.service >/dev/null 2>&1 || true
  # what the patches kept beside it: the original and the installer's copies
  rm -f "$HOME/.local/bin/niri-game-mode.angelos-orig" "$HOME"/.local/bin/niri-game-mode.bak.*
fi

# Older fork revisions may not understand MEPHISTO_KEEP_DOTFILES_SOURCE. Preserve
# the original channel marker even if their installer changes it or fails.
if ((FORK_MODE)); then
  fork_marker="$CONF/angelos/dotfiles-source"
  fork_marker_saved=0
  if [[ -f "$fork_marker" ]]; then
    cp -p -- "$fork_marker" "$B/fork-source-marker"
    fork_marker_saved=1
  fi
  restore_fork_marker() {
    if ((fork_marker_saved)); then
      mkdir -p -- "$(dirname -- "$fork_marker")"
      cp -p -- "$B/fork-source-marker" "$fork_marker"
    else
      rm -f -- "$fork_marker"
    fi
  }
  trap restore_fork_marker EXIT
fi
STAGE=install
say "$(_ "running the installer (no packages, SDDM or services)" "запускаю установщик (без пакетов, SDDM и служб)")"
# MEPHISTO_RESTART=shell: the running shell asks about the restart itself (UpdatePrompt);
# DOTFILES_STAMP: its *.bak.<stamp> backups belong to this attempt; VALIDATE_NIRI=0:
# niri is validated once, below, after the wiring
# its output goes to the log as it comes, and into the snapshot for later (install.log)
ilog="$B/install.log"
if ! { env MEPHISTO_KEEP_DOTFILES_SOURCE="$FORK_MODE" MEPHISTO_RESTART=shell DOTFILES_MODE=full DESKTOP_SHELL=angelos SKIP_PACKAGES=1 INSTALL_SDDM=0 INSTALL_VOXTYPE=0 \
         DOWNLOAD_VOXTYPE_MODEL=0 INSTALL_WALLPAPERS=0 INSTALL_FLATPAK=0 ENABLE_SERVICES=0 DOTFILES_STAMP="$STAMP" VALIDATE_NIRI=0 \
         "${kb_env[@]}" bash ./install.sh </dev/null 2>&1; } | tee "$ilog"; then
  code="${PIPESTATUS[0]}"
  # the installer's own reason (its "ERROR:" line), else its last words
  why="$(sed -e $'s/\x1b\\[[0-9;]*m//g' "$ilog" | sed -n 's/^.*\[dotfiles\] ERROR:[[:space:]]*//p' | tail -n 1)"
  [[ -n "$why" ]] || why="$(sed -e $'s/\x1b\\[[0-9;]*m//g' -e 's/^\[dotfiles\][[:space:]]*//' "$ilog" | grep -v '^[[:space:]]*$' | tail -n 1)"
  say "$(_ "the installer's whole output: $ilog" "весь вывод установщика: $ilog")"
  fail install "$(_ "the installer stopped (code $code): ${why:-no message}" "установщик остановился (код $code): ${why:-без сообщения}")" 10
fi

# The theme lives in the fork's own files now, so pc-kit is not needed at all. Remove it
# whole, but only after the install succeeded: a failed update leaves it in place.
if ((kit_found)); then
  STAGE=pc-kit-cleanup
  say "$(_ "removing the old pc-kit" "удаляю старый pc-kit")"
  rm -rf -- "$kit"
  for f in services/SerpKit.qml modules/serp/panels/SerpKitPanel.qml \
           modules/serp/panels/SerpKitTree.qml modules/serp/settings/PageKit.qml; do
    rm -f -- "$CONF/quickshell/angelos/$f"
  done
fi

STAGE=niri-integration
if [[ -f "$CONF/angelos/active" ]]; then
  say "$(_ "MephistoOS is active — wiring it into niri again" "MephistoOS активен — перепроверяю интеграцию с niri")"
  # --no-validate: validated below; a failure is undone with the snapshot
  python3 "$CONF/quickshell/angelos/scripts/switch.py" angelos --no-restart --no-validate 2>&1 ||
    fail niri-integration "$(_ "switch.py could not wire MephistoOS into niri (see the log above)" "switch.py не смог подключить MephistoOS к niri (подробности в журнале выше)")" 11
fi

STAGE=niri-validate
command -v "$NIRI_BIN" >/dev/null || fail niri-missing "$(_ "niri is not installed: the config can't be checked, so the update is not confirmed" "niri не найден: конфиг проверить нельзя, обновление не подтверждено")" 12
if ! vout="$("$NIRI_BIN" validate 2>&1)"; then
  printf '%s\n' "$vout" | tail -n 20 | sed 's/^/  /'
  why="$(printf '%s\n' "$vout" | grep -v '^[[:space:]]*$' | tail -n 1)"
  fail niri-validate "$(_ "the niri config fails niri validate: $why" "конфиг niri не проходит niri validate: $why")" 12
fi
say "$(_ "niri: the config is valid" "niri: конфиг валиден")"

STAGE=qml-check
if [[ -f "$CONF/quickshell/angelos/scripts/qml-check.sh" && -S "${XDG_RUNTIME_DIR:-/run/user/$UID}/${WAYLAND_DISPLAY:-wayland-1}" ]]; then
  if ! qout="$(bash "$CONF/quickshell/angelos/scripts/qml-check.sh" "$CONF/quickshell/angelos" 2>&1)"; then
    printf '%s\n' "$qout" | tail -n 20 | sed 's/^/  /'
    why="$(printf '%s\n' "$qout" | grep -v '^[[:space:]]*$' | tail -n 1)"
    fail qml-check "$(_ "MephistoOS QML check failed: $why" "проверка QML не прошла: $why")" 13
  fi
  say "$(_ "MephistoOS: QML check passed" "MephistoOS: проверка QML пройдена")"
fi

trap - ERR
# Keep at most the 2 newest *.bak.<stamp> backup sets in ~/.config/quickshell/mephistoos
mapfile -t _bak_stamps < <(find "$CONF/quickshell/angelos" -type f -name '*.bak.[0-9]*' 2>/dev/null | sed -n 's/.*\.bak\.\([0-9][0-9]*-[0-9][0-9]*\).*/\1/p' | sort -u -r)
if ((${#_bak_stamps[@]} > 2)); then
  for _old_stamp in "${_bak_stamps[@]:2}"; do
    find "$CONF/quickshell/angelos" -type f -name "*.bak.${_old_stamp}" -delete 2>/dev/null || true
  done
fi
python3 "$TXN" finish "$B" --status ok --stage "done" 2>&1 || say "$(_ "could not record the outcome in $B" "не удалось записать итог в $B")"
say "$(_ "done ♡" "готово ♡")"
printf 'UPDATED %s %s %s\n' "$old" "$new" "$(git rev-list --count "$old..$new" 2>/dev/null || echo 0)"
