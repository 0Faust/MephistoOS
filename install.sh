#!/usr/bin/env bash
# MephistoOS installer (safe, idempotent, never touches ~/.config/angelos or ~/.config/niri).
#
# Usage:
#   ./install.sh                  Install user CLI (~/.local/bin/mephisto), validate config,
#                                 seed ~/.config/mephistoos if missing, print SDDM session commands.
#   ./install.sh --dry-run        Check dependencies and validate config without writing anything.
#   ./install.sh --import-angelos Re-import sanitized settings from ~/.config/angelos with backup.
#   ./install.sh --uninstall      Remove ~/.local/bin/mephisto and print system session removal cmd.
set -euo pipefail

SCRIPT_PATH="$(realpath "${BASH_SOURCE[0]}")"
REPO="$(realpath "$(dirname "$SCRIPT_PATH")")"
if [[ -n "${MEPHISTO_UMBRIEL:-}" ]]; then
    UMBRIEL="$MEPHISTO_UMBRIEL"
elif [[ -x "$HOME/umbriel-current/build/umbriel" ]]; then
    UMBRIEL="$HOME/umbriel-current/build/umbriel"
else
    UMBRIEL="$HOME/umbriel-ae24886b/build/umbriel"
fi
UMBRIEL_LIB="$HOME/mephisto-build-deps/wlroots020/usr/lib"
CONFIG_DIR="${MEPHISTO_CONFIG_DIR:-$HOME/.config/mephistoos}"

DRY_RUN=0
IMPORT_ANGELOS=0
UNINSTALL=0

for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=1 ;;
        --import-angelos) IMPORT_ANGELOS=1 ;;
        --uninstall) UNINSTALL=1 ;;
        -h|--help)
            sed -n '2,10p' "$SCRIPT_PATH" | sed 's/^# \?//'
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
    else
        rm -f "$HOME/.local/bin/mephisto"
        echo "Removed $HOME/.local/bin/mephisto (~/.config/mephistoos and ~/.config/angelos untouched)."
    fi
    echo "To also remove the SDDM Wayland session entry (optional):"
    echo "  sudo rm -f /usr/share/wayland-sessions/mephistoos.desktop /usr/local/bin/mephistoos-session"
    exit 0
fi

# 1. Dependency checks
missing_required=()
missing_optional=()
for cmd in qs python3; do
    command -v "$cmd" >/dev/null 2>&1 || missing_required+=("$cmd")
done
if [[ ! -x "$UMBRIEL" ]]; then
    echo "ERROR: Umbriel binary not found: $UMBRIEL" >&2
    exit 1
fi
for cmd in grim slurp wl-copy wl-paste wtype setpriv tesseract wf-recorder; do
    command -v "$cmd" >/dev/null 2>&1 || missing_optional+=("$cmd")
done
if [[ ! -f /usr/share/xdg-desktop-portal/portals/wlr.portal ]]; then
    missing_optional+=("xdg-desktop-portal-wlr")
fi
if [[ "${#missing_required[@]}" -gt 0 ]]; then
    echo "ERROR: required tools missing: ${missing_required[*]}" >&2
    exit 1
fi
if [[ "${#missing_optional[@]}" -gt 0 ]]; then
    echo "WARNING: optional tools missing (some features will not work): ${missing_optional[*]}" >&2
fi

# 2. Validate Umbriel desktop TOML before touching anything
ld="$UMBRIEL_LIB"
[[ -n "${LD_LIBRARY_PATH:-}" ]] && ld="$UMBRIEL_LIB:$LD_LIBRARY_PATH"
env LD_LIBRARY_PATH="$ld" "$UMBRIEL" config validate -c "$REPO/session/umbriel-desktop.toml"

if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would symlink $HOME/.local/bin/mephisto -> $REPO/shell/bin/mephisto"
    echo "[dry-run] Would ensure $CONFIG_DIR and sync built-in plugins"
    exit 0
fi

# 3. Install user CLI and MephistoOS-only portal config (never affects niri/AngelOS)
mkdir -p "$HOME/.local/bin" "$CONFIG_DIR/plugins" "$CONFIG_DIR/backups" "$HOME/.config/xdg-desktop-portal"
ln -sf "$REPO/shell/bin/mephisto" "$HOME/.local/bin/mephisto"
if [[ ! -f "$HOME/.config/xdg-desktop-portal/mephistoos-portals.conf" ]]; then
    cat >"$HOME/.config/xdg-desktop-portal/mephistoos-portals.conf" <<'EOF'
[preferred]
default=gtk
org.freedesktop.impl.portal.ScreenCast=wlr
org.freedesktop.impl.portal.Screenshot=wlr
EOF
fi
echo "Installed CLI: $HOME/.local/bin/mephisto"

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

# 5. Sync cleaned built-in plugins
rm -rf "$CONFIG_DIR/plugins/mac-eq" "$CONFIG_DIR/plugins/skin-morph"
cp -R "$REPO/shell/plugins/." "$CONFIG_DIR/plugins/"

echo ""
echo "User install complete. To register the SDDM session (requires sudo):"
echo "  sudo ln -sf $REPO/session/mephistoos-session.sh /usr/local/bin/mephistoos-session"
echo "  sudo install -m 644 $REPO/session/mephistoos.desktop /usr/share/wayland-sessions/mephistoos.desktop"
