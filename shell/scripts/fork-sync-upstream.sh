#!/usr/bin/env bash
# MephistoOS: подтянуть правки MixaDoDs (upstream) в форк — одной командой.
#
#   fork-sync-upstream.sh                 подтянуть и запушить в форк
#   fork-sync-upstream.sh --dry-run       только показать, что нового (ничего не меняется)
#   fork-sync-upstream.sh --no-push       подтянуть, но оставить только локально
#   fork-sync-upstream.sh --marker        показать, от какого коммита апстрима считаем
#   fork-sync-upstream.sh --set-marker    забыть про всё, что было до текущего tip апстрима
#
# The "upstream" remote in the fork is a record only: its fetch refspec names a branch that does
# not exist, so a stray "git fetch upstream" stops at once instead of pulling upstream's ~1 GB of
# history. Fetching is this script's job, and it never touches the fork's own repository: upstream
# lives in a separate blobless copy (~/.local/share/mephistoos/upstream-dotfiles), where its commits
# are turned into patches — only the files those commits touch are downloaded.
#
# Why not "git merge upstream/main": after the history cleanup the fork and upstream share no
# commits at all (every hash differs), so a merge would be one huge conflict over the whole tree.
# Instead the commits upstream made since the last sync are applied one by one ("git am") on top of
# the fork's main, and the last upstream commit taken is remembered in .git/angelos-upstream-synced.
#
# The panel (Settings → Updates) is untouched: it compares main with origin/main (the fork), and
# the script pushes by default, so after it the panel says "you are up to date" instead of
# "the branch has commits of its own".
set -Eeuo pipefail
export GIT_TERMINAL_PROMPT=0        # never wait for a login prompt in a shell-driven run

UPSTREAM_NAME="${MEPHISTO_UPSTREAM_REMOTE:-upstream}"
UPSTREAM_URL="${MEPHISTO_UPSTREAM_URL:-https://github.com/MixaDoDs/AngelOS-Dotfiles.git}"
FORK_URL="${MEPHISTO_FORK_URL:-https://github.com/0Faust/MephistoOS.git}"
HELPER="${MEPHISTO_UPSTREAM_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/angelos/upstream-dotfiles}"
MARKER_NAME="angelos-upstream-synced"
# the paths the fork's history no longer has (the cleanup): a commit of upstream that touches only
# these has nothing for us and is skipped instead of stopping the sync
DROPPED="Pictures/Lain Pictures/pixel-art-green-wallpapers graphify-out docs/demo"
DRY=0
PUSH=1

say() { printf '» %s\n' "$*"; }
die() { printf '✕ %s\n' "$*" >&2; exit "${2:-1}"; }
norm() {
  local u="${1%/}"
  u="${u%.git}"
  case "$u" in
    git@github.com:*) u="https://github.com/${u#git@github.com:}" ;;
    ssh://git@github.com/*) u="https://github.com/${u#ssh://git@github.com/}" ;;
  esac
  printf '%s' "$u"
}

REPO="$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null || echo "${MEPHISTO_REPO:-$HOME/MephistoOS-Dotfiles}")"
[[ -d "$REPO/.git" ]] || die "$REPO — не репозиторий dotfiles" 2
MARKER="$(git -C "$REPO" rev-parse --git-path "$MARKER_NAME")"
[[ "$MARKER" == /* ]] || MARKER="$REPO/$MARKER"

# the helper copy of upstream: bare and blobless (commits and trees), files fetched on demand
ensure_helper() {
  if [[ -e "$HELPER" && ! -d "$HELPER/objects" ]]; then
    die "$HELPER есть, но это не копия git — удалите её и запустите снова" 6
  fi
  if [[ ! -d "$HELPER" ]]; then
    mkdir -p "$(dirname "$HELPER")"
    git clone -q --bare --filter=blob:none --no-tags "$UPSTREAM_URL" "$HELPER" \
      || die "не удалось скачать $UPSTREAM_URL (сеть?)" 6
    return 0
  fi
  git -C "$HELPER" remote set-url origin "$UPSTREAM_URL" 2>/dev/null \
    || git -C "$HELPER" remote add origin "$UPSTREAM_URL"
  git -C "$HELPER" fetch -q --prune --no-tags --filter=blob:none origin \
      '+refs/heads/main:refs/heads/main' \
    || die "не удалось обновить копию апстрима в $HELPER (сеть?)" 6
}
upstream_tip() { git -C "$HELPER" rev-parse refs/heads/main; }
upstream_log() { git -C "$HELPER" log -1 --format='%h %s' "$1" 2>/dev/null | cut -c1-110; }
# does a patch touch nothing but the paths the fork dropped?
touches_dropped_only() {
  local path d seen=0 inside
  while IFS= read -r path; do
    seen=1
    inside=0
    for d in $DROPPED; do
      [[ "$path" == "$d"/* ]] && { inside=1; break; }
    done
    ((inside)) || return 1
  done < <(sed -n 's|^diff --git a/\(.*\) b/.*|\1|p' "$1")
  ((seen))
}

while (($#)); do
  case "$1" in
    -h|--help) awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "${BASH_SOURCE[0]}"; exit 0 ;;
    --dry-run) DRY=1 ;;
    --no-push) PUSH=0 ;;
    --marker)
      [[ -f "$MARKER" ]] || die "точки отсчёта ещё нет — запустите без параметров" 2
      cat "$MARKER"
      exit 0 ;;
    --set-marker)
      ensure_helper
      TIP="$(upstream_tip)"
      printf '%s\n' "$TIP" >"$MARKER"
      TIP_DESC="$(upstream_log "$TIP")"
      say "точка отсчёта передвинута на текущий tip апстрима: $TIP_DESC"
      exit 0 ;;
    *) die "неизвестный параметр: $1 (--help)" 2 ;;
  esac
  shift
done

# the fork's own record of upstream: a URL to look at, with a refspec that matches no branch, so a
# plain "git fetch upstream" fails instead of downloading a gigabyte of history
if [[ "$(git -C "$REPO" remote get-url "$UPSTREAM_NAME" 2>/dev/null || true)" != "$UPSTREAM_URL" ]]; then
  if git -C "$REPO" remote get-url "$UPSTREAM_NAME" >/dev/null 2>&1; then
    git -C "$REPO" remote set-url "$UPSTREAM_NAME" "$UPSTREAM_URL"
  else
    git -C "$REPO" remote add "$UPSTREAM_NAME" "$UPSTREAM_URL"
  fi
fi
git -C "$REPO" config "remote.$UPSTREAM_NAME.fetch" \
  "+refs/heads/angelos-upstream-is-reference-only:refs/remotes/$UPSTREAM_NAME/none"
git -C "$REPO" config "remote.$UPSTREAM_NAME.tagOpt" --no-tags

if ((PUSH)); then
  ORIGIN="$(git -C "$REPO" remote get-url origin 2>/dev/null || true)"
  [[ -n "$ORIGIN" ]] || die "в $REPO нет remote origin — некуда пушить" 2
  ORIGIN_N="$(norm "$ORIGIN")"
  FORK_N="$(norm "$FORK_URL")"
  [[ "$ORIGIN_N" == "$FORK_N" ]] \
    || die "origin = $ORIGIN, а не форк ($FORK_URL): не пушу. С --no-push переносить можно" 8
fi

say "смотрю апстрим…"
ensure_helper
NEW="$(upstream_tip)"

if [[ ! -f "$MARKER" ]]; then
  printf '%s\n' "$NEW" >"$MARKER"
  NEW_DESC="$(upstream_log "$NEW")"
  say "точка отсчёта задана: $NEW_DESC"
  say "всё, что апстрим сделает после неё, подтянется следующим запуском"
  exit 0
fi
MARK="$(cat "$MARKER")"

if ! git -C "$HELPER" cat-file -e "$MARK^{commit}" 2>/dev/null \
   || ! git -C "$HELPER" merge-base --is-ancestor "$MARK" "$NEW" 2>/dev/null; then
  printf '%s\n' "$NEW" >"$MARKER"
  say "апстрим переписал историю (прежний ориентир исчез) — точка отсчёта сдвинута на текущий tip"
  say "ничего не переносил: сравнить не с чем"
  exit 0
fi

LIST="$(git -C "$HELPER" rev-list --reverse --no-merges "$MARK..$NEW")" \
  || die "не удалось перечислить коммиты апстрима" 6
if [[ -z "$LIST" ]]; then
  printf '%s\n' "$NEW" >"$MARKER"
  MARK_DESC="$(upstream_log "$MARK")"
  say "у апстрима ничего нового с $MARK_DESC"
  exit 0
fi
mapfile -t PICKS <<<"$LIST"

AM_EXCLUDES=()
for d in $DROPPED; do
  AM_EXCLUDES+=(--exclude="$d/*" --exclude="$d")
done

say "новых правок: ${#PICKS[@]}"

if ((DRY)); then
  TMP="$(mktemp -d /tmp/mephistoos-sync-dry.XXXXXX)"
  trap 'rm -rf "$TMP"' EXIT
  dry_ok=0
  dry_conflict=0
  dry_skip=0
  for c in "${PICKS[@]}"; do
    C_DESC="$(upstream_log "$c")"
    if ! git -C "$HELPER" format-patch -q -1 --no-signature --binary --stdout "$c" >"$TMP/one.patch" 2>/dev/null; then
      printf '   ? патч       %s\n' "$C_DESC"
      dry_conflict=$((dry_conflict + 1))
      continue
    fi
    if touches_dropped_only "$TMP/one.patch"; then
      printf '   ↷ пропуск    %s\n' "$C_DESC"
      dry_skip=$((dry_skip + 1))
    elif git -C "$REPO" apply --check "${AM_EXCLUDES[@]}" "$TMP/one.patch" >"$TMP/check.log" 2>&1; then
      printf '   ✓ чисто      %s\n' "$C_DESC"
      dry_ok=$((dry_ok + 1))
    else
      printf '   ✗ конфликт   %s\n' "$C_DESC"
      sed -n 's/^error: //p' "$TMP/check.log" | head -2 | sed 's/^/                /'
      dry_conflict=$((dry_conflict + 1))
    fi
  done
  say "прогноз: чисто $dry_ok, конфликтов $dry_conflict, пропущено $dry_skip"
  say "это --dry-run: ничего не менял"
  exit 0
fi

for c in "${PICKS[@]}"; do
  C_DESC="$(upstream_log "$c")"
  printf '   %s\n' "$C_DESC"
done

BRANCH="$(git -C "$REPO" rev-parse --abbrev-ref HEAD)"
[[ "$BRANCH" == main ]] || die "вы на ветке $BRANCH: переключитесь на main" 3
DIRTY="$(git -C "$REPO" status --porcelain || true)"
[[ -z "$DIRTY" ]] \
  || die "в рабочей папке есть незакоммиченные изменения: сначала закоммитьте или уберите их" 3

TMP="$(mktemp -d /tmp/mephistoos-sync.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

BEFORE="$(git -C "$REPO" rev-parse HEAD)"
applied=0
skipped=0
for c in "${PICKS[@]}"; do
  C_DESC="$(upstream_log "$c")"
  git -C "$HELPER" format-patch -q -1 --no-signature --binary --stdout "$c" >"$TMP/one.patch" \
    || die "не удалось собрать патч для $C_DESC" 6
  if touches_dropped_only "$TMP/one.patch"; then
    say "пропускаю (только удалённые пути): $C_DESC"
    skipped=$((skipped + 1))
    continue
  fi
  if ! git -C "$REPO" am -3 --empty=drop -q "${AM_EXCLUDES[@]}" "$TMP/one.patch" >"$TMP/am.log" 2>&1; then
    git -C "$REPO" am --abort 2>/dev/null || true
    git -C "$REPO" reset -q --hard "$BEFORE"
    sed -n 's/^error: //p' "$TMP/am.log" | head -5 | sed 's/^/      /'
    BACK="$(git -C "$REPO" log --oneline -1 "$BEFORE")"
    die "не удалось применить «$C_DESC»: правка меняет файлы, которые в форке переписаны. Репозиторий возвращён как был ($BACK)" 4
  fi
  applied=$((applied + 1))
done
if ((skipped)); then
  say "перенесено: $applied, пропущено: $skipped"
else
  say "перенесено: $applied"
fi
if ((applied == 0)); then
  printf '%s\n' "$NEW" >"$MARKER"
  say "всё, что пришло, касалось только удалённых путей — переносить нечего"
  exit 0
fi

# the repo's own checks: a fork that installs itself must still parse
CHECK="$REPO/.config/quickshell/mephistoos/scripts/qml-check.sh"
if [[ -f "$CHECK" ]]; then
  if bash "$CHECK" >"$TMP/check.log" 2>&1; then
    QRES="$(tail -n 1 "$TMP/check.log" | sed 's/^qml-check: //' || true)"
    say "qml-check: $QRES"
  else
    tail -5 "$TMP/check.log" | sed 's/^/      /'
    die "qml-check не прошёл — не пушу. Откатить: git -C $REPO reset --hard $BEFORE" 5
  fi
fi

if command -v python3 >/dev/null 2>&1; then
  mapfile -t PY_FILES < <(find "$REPO/.config/quickshell/mephistoos/scripts" -maxdepth 1 -type f -name '*.py' 2>/dev/null)
  if ((${#PY_FILES[@]})); then
    if python3 -m py_compile "${PY_FILES[@]}" >"$TMP/py.log" 2>&1; then
      say "py_compile: ok (${#PY_FILES[@]} scripts)"
    else
      tail -5 "$TMP/py.log" | sed 's/^/      /'
      die "py_compile не прошёл — не пушу. Откатить: git -C $REPO reset --hard $BEFORE" 5
    fi
  fi
fi

if command -v niri >/dev/null 2>&1 && [[ -d "$REPO/.config/niri" ]]; then
  mkdir -p "$TMP/niri-home/.config"
  cp -R "$REPO/.config/niri" "$TMP/niri-home/.config/"
  while IFS= read -r -d '' f; do
    sed -i "s#@HOME@#$TMP/niri-home#g" "$f"
  done < <(grep -rlZF '@HOME@' "$TMP/niri-home/.config/niri" 2>/dev/null || true)
  if HOME="$TMP/niri-home" XDG_CONFIG_HOME="$TMP/niri-home/.config" niri validate -c "$TMP/niri-home/.config/niri/config.kdl" >"$TMP/niri.log" 2>&1; then
    say "niri validate: ok"
  else
    tail -5 "$TMP/niri.log" | sed 's/^/      /'
    die "niri validate не прошёл — не пушу. Откатить: git -C $REPO reset --hard $BEFORE" 5
  fi
fi

if ((PUSH)); then
  git -C "$REPO" push -q origin main \
    || die "не удалось запушить: коммиты остались локально (откат: git -C $REPO reset --hard $BEFORE)" 7
  say "запушено в форк — в Настройках → Обновления снова «последняя версия»"
else
  say "не пушу (--no-push): коммиты только локально, панель будет считать их «своими»"
fi

printf '%s\n' "$NEW" >"$MARKER"
NEW_DESC="$(upstream_log "$NEW")"
say "ок; следующая точка отсчёта: $NEW_DESC"
