#!/usr/bin/env bash
# MephistoOS installer (safe, idempotent, never touches ~/.config/angelos or ~/.config/niri).
#
# Usage:
#   ./install.sh                  Install user CLI (~/.local/bin/mephisto), validate config,
#                                 seed ~/.config/mephistoos if missing and register the SDDM session.
#   ./install.sh --dry-run        Check dependencies and validate config without writing anything.
#   ./install.sh --import-angelos Re-import sanitized settings from ~/.config/angelos with backup.
#   ./install.sh --no-session     Install user files only; do not write system session files.
#   ./install.sh --enable-sddm    Also enable SDDM for the next boot (does not stop this session).
#   ./install.sh --keep-display-manager  Keep the current display manager (the default).
#   ./install.sh --no-input-group Do not offer the 'input' group (the shell then cannot see keys let go).
#   ./install.sh --uninstall      Remove ~/.local/bin/mephisto (system session removal is shown separately).
set -euo pipefail

SCRIPT_PATH="$(realpath "${BASH_SOURCE[0]}")"
REPO="$(realpath "$(dirname "$SCRIPT_PATH")")"
SESSION_SCRIPT="$(realpath "$REPO/session/mephistoos-session.sh")"
if [[ ! -x "$SESSION_SCRIPT" ]]; then
    echo "ERROR: MephistoOS session launcher is missing or not executable: $SESSION_SCRIPT" >&2
    exit 1
fi
if [[ -n "${MEPHISTO_UMBRIEL:-}" ]]; then
    UMBRIEL="$MEPHISTO_UMBRIEL"
elif command -v umbriel >/dev/null 2>&1; then
    UMBRIEL="$(command -v umbriel)"
elif [[ -x "$HOME/umbriel-current/build/umbriel" ]]; then
    UMBRIEL="$HOME/umbriel-current/build/umbriel"
else
    UMBRIEL="$HOME/umbriel-ae24886b/build/umbriel"
fi
UMBRIEL_LIB="${MEPHISTO_UMBRIEL_LIB:-}"
if [[ -z "$UMBRIEL_LIB" && "$UMBRIEL" == "$HOME"/umbriel-*/build/umbriel && -d "$HOME/mephisto-build-deps/wlroots020/usr/lib" ]]; then
    UMBRIEL_LIB="$HOME/mephisto-build-deps/wlroots020/usr/lib"
fi
CONFIG_DIR="${MEPHISTO_CONFIG_DIR:-$HOME/.config/mephistoos}"

DRY_RUN=0
IMPORT_ANGELOS=0
UNINSTALL=0
NO_SESSION=0
ENABLE_SDDM=0
INPUT_GROUP=1

for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=1 ;;
        --import-angelos) IMPORT_ANGELOS=1 ;;
        --uninstall) UNINSTALL=1 ;;
        --no-session) NO_SESSION=1 ;;
        --enable-sddm) ENABLE_SDDM=1 ;;
        --keep-display-manager) ENABLE_SDDM=0 ;;
        --no-input-group) INPUT_GROUP=0 ;;
        -h|--help)
            sed -n '2,13p' "$SCRIPT_PATH" | sed 's/^# \?//'
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 2
            ;;
    esac
done

if [[ "$UNINSTALL" -eq 1 ]]; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
        echo "[dry-run] rm -f $HOME/.local/bin/mephisto"
        echo "[dry-run] rm -rf $HOME/.local/share/fonts/mephistoos $HOME/.local/share/icons/Mephisto-{Pixel,Classic,Relic,Inferno,Serpantinum,Mosaic}{,-Dark}"
        echo "[dry-run] rm -f $HOME/.config/xdg-desktop-portal/mephistoos-portals.conf $HOME/.config/xdg-desktop-portal/umbriel-portals.conf"
        echo "[dry-run] fc-cache -f $HOME/.local/share/fonts"
    else
        rm -f "$HOME/.local/bin/mephisto"
        rm -rf "$HOME/.local/share/fonts/mephistoos" "$HOME/.local/share/icons/Mephisto-"{Pixel,Classic,Relic,Inferno,Serpantinum,Mosaic}{,-Dark}
        rm -f "$HOME/.config/xdg-desktop-portal/mephistoos-portals.conf" \
              "$HOME/.config/xdg-desktop-portal/umbriel-portals.conf"
        command -v fc-cache >/dev/null 2>&1 && fc-cache -f "$HOME/.local/share/fonts" >/dev/null 2>&1 || true
        echo "Removed CLI, MephistoOS fonts, cursors, and portal config."
        echo "(~/.config/mephistoos, ~/Pictures/MephistoOS, and ~/.config/angelos were left untouched.)"
    fi
    echo "To also remove the SDDM Wayland session entry (optional):"
    echo "  sudo rm -f /usr/share/wayland-sessions/mephistoos.desktop /usr/local/bin/mephistoos-session"
    exit 0
fi

ME="$(id -un)"
in_input_group() { [[ " $(id -Gn "$ME" 2>/dev/null || true) " == *" input "* ]]; }

# 1. Dependency checks
missing_required=()
missing_optional=()
for cmd in qs python3; do
    command -v "$cmd" >/dev/null 2>&1 || missing_required+=("$cmd")
done
if [[ ! -x "$UMBRIEL" ]]; then
    echo "ERROR: Umbriel binary not found: $UMBRIEL" >&2
    echo "Install the system package first: sudo pacman -Syu umbriel xdg-desktop-portal-umbriel" >&2
    exit 1
fi
for cmd in grim slurp wl-copy wl-paste wtype setpriv tesseract wf-recorder gh qrencode zbarimg nmcli fastfetch; do
    command -v "$cmd" >/dev/null 2>&1 || missing_optional+=("$cmd")
done
if [[ ! -f /usr/share/xdg-desktop-portal/portals/umbriel.portal ]]; then
    missing_optional+=("xdg-desktop-portal-umbriel")
fi
if [[ "${#missing_required[@]}" -gt 0 ]]; then
    echo "ERROR: required tools missing: ${missing_required[*]}" >&2
    exit 1
fi
if [[ "${#missing_optional[@]}" -gt 0 ]]; then
    echo "WARNING: optional tools missing (some features will not work): ${missing_optional[*]}" >&2
fi

# 2. Validate Umbriel desktop TOML before touching anything.
# Existing user config wins; an unseeded install validates the repo template it will copy.
# Shaders are referenced relative to the config file, so keep them next to the active copy.
if [[ "$DRY_RUN" -eq 0 && -d "$REPO/session/shaders" ]]; then
    mkdir -p "$CONFIG_DIR/shaders"
    cp -R "$REPO/session/shaders/." "$CONFIG_DIR/shaders/"
fi
ACTIVE_TOML="$CONFIG_DIR/umbriel-desktop.toml"
TOML_TO_VALIDATE="$ACTIVE_TOML"
[[ -f "$TOML_TO_VALIDATE" ]] || TOML_TO_VALIDATE="$REPO/session/umbriel-desktop.toml"
if [[ -n "$UMBRIEL_LIB" ]]; then
    ld="$UMBRIEL_LIB"
    [[ -n "${LD_LIBRARY_PATH:-}" ]] && ld="$UMBRIEL_LIB:$LD_LIBRARY_PATH"
    env LD_LIBRARY_PATH="$ld" "$UMBRIEL" config validate -c "$TOML_TO_VALIDATE"
else
    "$UMBRIEL" config validate -c "$TOML_TO_VALIDATE"
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would symlink $HOME/.local/bin/mephisto -> $REPO/shell/bin/mephisto"
    echo "[dry-run] Would install bundled fonts into $HOME/.local/share/fonts/mephistoos"
    echo "[dry-run] Would install CozetteVector from its checksum-pinned font catalog entry"
    echo "[dry-run] Would create the built-in wallpaper if $HOME/Pictures/MephistoOS has no wallpaper"
    echo "[dry-run] Would install and apply the Mephisto-Classic cursor"
    echo "[dry-run] Would ensure $CONFIG_DIR and move untouched old copies of built-in plugins aside"
    in_input_group || echo "[dry-run] Would offer to add $ME to the 'input' group (Alt+Tab, Win tap, gestures)"
    echo "[dry-run] Would seed $ACTIVE_TOML from session/umbriel-desktop.toml if missing"
    exit 0
fi

# 3. Install user CLI and MephistoOS-only portal config (never affects niri/AngelOS)
mkdir -p "$HOME/.local/bin" "$CONFIG_DIR/plugins" "$CONFIG_DIR/backups" "$HOME/.config/xdg-desktop-portal"
MEPHISTO_CONFIG_DIR="$CONFIG_DIR" python3 -c 'import sys; sys.path.insert(0, sys.argv[1]); import toml_txn; toml_txn.desktop_toml_path()' "$REPO/adapter"
ln -sf "$REPO/shell/bin/mephisto" "$HOME/.local/bin/mephisto"
if [[ ! -f "$HOME/.config/xdg-desktop-portal/mephistoos-portals.conf" ]]; then
    cat >"$HOME/.config/xdg-desktop-portal/mephistoos-portals.conf" <<'EOF'
[preferred]
default=gtk
org.freedesktop.impl.portal.ScreenCast=umbriel
org.freedesktop.impl.portal.Screenshot=umbriel
EOF
else
    # Migrate the exact defaults written by older MephistoOS installers.
    if grep -Eq '^org\.freedesktop\.impl\.portal\.(ScreenCast|Screenshot)=wlr$' "$HOME/.config/xdg-desktop-portal/mephistoos-portals.conf"; then
        cp -a "$HOME/.config/xdg-desktop-portal/mephistoos-portals.conf" \
            "$HOME/.config/xdg-desktop-portal/mephistoos-portals.conf.bak.$(date +%Y%m%d-%H%M%S)"
        sed -i \
            -e 's/^org\.freedesktop\.impl\.portal\.ScreenCast=wlr$/org.freedesktop.impl.portal.ScreenCast=umbriel/' \
            -e 's/^org\.freedesktop\.impl\.portal\.Screenshot=wlr$/org.freedesktop.impl.portal.Screenshot=umbriel/' \
            "$HOME/.config/xdg-desktop-portal/mephistoos-portals.conf"
    fi
fi
echo "Installed CLI: $HOME/.local/bin/mephisto"

# Ship the fonts the UI loads from the repository to fontconfig too. In particular,
# CozetteVector is the default body face but comes from the pinned font catalog rather than
# the repository; installing it here makes the default UI usable on a clean Arch install.
FONT_DIR="$HOME/.local/share/fonts/mephistoos"
mkdir -p "$FONT_DIR"
find "$REPO/shell/data/fonts" -maxdepth 1 -type f \( -iname '*.ttf' -o -iname '*.otf' -o -iname '*.txt' \) \
    -exec install -m 644 -t "$FONT_DIR" -- {} +
if command -v fc-cache >/dev/null 2>&1; then
    fc-cache -f "$FONT_DIR" >/dev/null 2>&1 || echo "WARNING: font cache refresh failed; fonts will load after login." >&2
fi
if ! python3 "$REPO/shell/scripts/fonts.py" install cozette >/dev/null; then
    echo "WARNING: CozetteVector download failed; install it later in Settings → Appearance → Fonts." >&2
fi

# The public source checkout does not carry the large release wallpaper packs. Make sure a clean
# install still has a MephistoOS wallpaper, and keep any wallpaper the user already chose.
WALLPAPER="$HOME/Pictures/MephistoOS/00-sanctum/01-sanctum.bmp"
if [[ ! -e "$WALLPAPER" ]]; then
    if ! python3 "$REPO/shell/scripts/default-wallpaper.py" "$WALLPAPER"; then
        echo "WARNING: could not generate the default wallpaper; add one under ~/Pictures." >&2
    fi
fi

# 4. Seed or re-import sanitized AngelOS settings (with versioned backup)
if [[ "$IMPORT_ANGELOS" -eq 1 || ! -f "$CONFIG_DIR/settings.json" ]]; then
    if [[ -f "$CONFIG_DIR/settings.json" ]]; then
        cp -a "$CONFIG_DIR/settings.json" "$CONFIG_DIR/backups/settings.$(date +%Y%m%d-%H%M%S).json"
    fi
    if [[ -d "$HOME/.config/angelos" ]]; then
        seed_tmp="$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/mephisto-install.XXXXXX")"
        python3 "$REPO/session/copy_config.py" "$HOME" "$seed_tmp"
        cp -Rn "$seed_tmp/.config/angelos/." "$CONFIG_DIR/"
        if [[ -d "$seed_tmp/.local/share/fonts" ]]; then
            mkdir -p "$HOME/.local/share/fonts"
            cp -Rn "$seed_tmp/.local/share/fonts/." "$HOME/.local/share/fonts/" 2>/dev/null || true
        fi
        if [[ -d "$seed_tmp/.local/state/angelos" ]]; then
            mkdir -p "${MEPHISTO_STATE_DIR:-$HOME/.local/state/mephistoos}"
            cp -Rn "$seed_tmp/.local/state/angelos/." "${MEPHISTO_STATE_DIR:-$HOME/.local/state/mephistoos}/" 2>/dev/null || true
        fi
        if [[ -f "$seed_tmp/.cache/angelos/weather.json" ]]; then
            mkdir -p "${MEPHISTO_CACHE_DIR:-$HOME/.cache/mephistoos}"
            cp -n "$seed_tmp/.cache/angelos/weather.json" "${MEPHISTO_CACHE_DIR:-$HOME/.cache/mephistoos}/weather.json" 2>/dev/null || true
        fi
        rm -rf "$seed_tmp"
        echo "Imported sanitized profile into $CONFIG_DIR (original ~/.config/angelos untouched)."
    fi
fi

# Install the Classic theme's own pointer before the first login (the shell changes it with the
# theme from then on). Pillow is part of the bootstrap package set; nothing is downloaded. Keep
# an explicitly chosen cursor from an existing MephistoOS profile.
if python3 "$REPO/shell/scripts/cursors.py" install skin-classic >/dev/null; then
    cursor_theme=""
    if [[ -f "$CONFIG_DIR/settings.json" ]]; then
        cursor_theme="$(python3 -c 'import json,sys; print((json.load(open(sys.argv[1])).get("cursor") or {}).get("theme", ""))' "$CONFIG_DIR/settings.json" 2>/dev/null || true)"
    fi
    if [[ -z "$cursor_theme" || "$cursor_theme" == "Mephisto-Pixel" ]]; then
        if ! python3 "$REPO/shell/scripts/cursors.py" apply Mephisto-Classic 36 >/dev/null; then
            echo "WARNING: the cursor theme was installed but could not be applied; choose it in Settings → Cursor." >&2
        fi
    fi
else
    echo "WARNING: the default cursor could not be installed; choose or install one in Settings → Cursor." >&2
fi

# AngelOS profiles may say setup is complete even though MephistoOS's first-run app install
# never ran. When there is a saved app selection but no MephistoOS install record, reopen the
# wizard so its final step can install the selected apps. Preserve the selection and back up the
# profile before changing only this completion flag.
APP_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
APP_STATE="$APP_STATE_HOME/mephistoos/apps.json"
if [[ -f "$CONFIG_DIR/settings.json" && ! -f "$APP_STATE" ]]; then
    if python3 - "$CONFIG_DIR/settings.json" "$APP_STATE" <<'PY'
import json
import os
import shutil
import sys
from datetime import datetime
from pathlib import Path

settings = Path(sys.argv[1])
app_state = Path(sys.argv[2])
try:
    data = json.loads(settings.read_text(encoding="utf-8"))
except (OSError, ValueError):
    raise SystemExit(1)
setup = data.get("setup") or {}
if not isinstance(setup, dict) or setup.get("complete") is not True or not setup.get("apps"):
    raise SystemExit(1)
setup["complete"] = False
backup = settings.with_name("settings.json.bak.setup-" + datetime.now().strftime("%Y%m%d-%H%M%S"))
shutil.copy2(settings, backup)
tmp = settings.with_name(settings.name + ".pending")
tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
os.replace(tmp, settings)
print("resume")
PY
    then
        echo "Resuming first-run setup: selected apps have not been installed yet."
    fi
fi

# 5. Built-in plugins load from the repository. Older installers copied them to the user folder,
# where a copy hides every later update: move the untouched ones aside, keep the edited ones.
MEPHISTO_CONFIG_DIR="$CONFIG_DIR" python3 "$REPO/shell/scripts/plugin-copies.py" retire || true

# An update runs this without a terminal: no sudo when there is nothing to change.
if [[ "$NO_SESSION" -eq 0 && "$(realpath -m /usr/local/bin/mephistoos-session)" == "$SESSION_SCRIPT" ]] \
    && cmp -s "$REPO/session/mephistoos.desktop" /usr/share/wayland-sessions/mephistoos.desktop; then
    echo "Wayland session already registered."
elif [[ "$NO_SESSION" -eq 0 ]]; then
    echo ""
    echo "==> Registering MephistoOS Wayland session..."
    sudo install -d /usr/local/bin
    sudo ln -sfn -- "$SESSION_SCRIPT" /usr/local/bin/mephistoos-session
    if ! sudo test -x /usr/local/bin/mephistoos-session; then
        echo "ERROR: session launcher link is broken: /usr/local/bin/mephistoos-session" >&2
        echo "Expected target: $SESSION_SCRIPT" >&2
        exit 1
    fi
    sudo install -Dm644 "$REPO/session/mephistoos.desktop" /usr/share/wayland-sessions/mephistoos.desktop
fi

# Umbriel tells the shell when a key goes down, not when it is let go: Alt+Tab, the lone Win tap,
# Caps Lock, touchpad gestures and the mouse shake are read from /dev/input, which needs the `input`
# group. Any program of the user can read the keys then, so this is asked, never done silently.
# An update runs without a terminal (and with --no-session): nothing is asked there.
if [[ "$INPUT_GROUP" -eq 1 && "$NO_SESSION" -eq 0 ]] && ! in_input_group && [[ -t 1 ]] && { : </dev/tty; } 2>/dev/null; then
    echo ""
    echo "==> Keyboard access for Alt+Tab, the Win key and touchpad gestures"
    echo "    Чтобы Alt+Tab, клавиша Win и жесты работали как надо, оболочке нужен доступ к клавиатуре"
    echo "    (группа input). Учтите: нажатия клавиш тогда сможет читать любая ваша программа."
    echo "    The shell needs the 'input' group to see keys being let go. Note: any program you run"
    echo "    could then read the keys too. Without it Alt+Tab picks by a timer, Win tap and gestures are off."
    answer=""
    read -r -p "    Добавить / Add $ME to 'input'? [Y/n] " answer </dev/tty || answer=n
    case "$answer" in
        ""|[Yy]*|[Дд]*)
            if sudo usermod -aG input "$ME"; then
                echo "    Готово, заработает после перезахода. / Done, it takes effect after logging in again."
            else
                echo "WARNING: could not add $ME to the 'input' group." >&2
            fi
            ;;
    esac
fi

if [[ "$ENABLE_SDDM" -eq 1 ]]; then
    echo "==> Enabling SDDM for the next boot..."
    sudo systemctl enable --force sddm.service
fi

echo ""
echo "MephistoOS installation complete."
if [[ "$NO_SESSION" -eq 0 ]]; then
    echo "Wayland session registered: choose 'MephistoOS (Umbriel)' at your display manager."
fi
if [[ "$ENABLE_SDDM" -eq 1 ]]; then
    echo "SDDM is enabled for the next boot."
else
    echo "Your current display manager was left unchanged. Use --enable-sddm to enable SDDM."
    if [[ "$NO_SESSION" -eq 0 && ! -e /etc/systemd/system/display-manager.service ]]; then
        echo "WARNING: no login screen is enabled on this system: run ./install.sh --enable-sddm to get one." >&2
    fi
fi
if ! in_input_group; then
    echo "Tip: Alt+Tab, the lone Win tap and touchpad gestures need the 'input' group (then log in again):"
    echo "  sudo usermod -aG input $ME"
fi
