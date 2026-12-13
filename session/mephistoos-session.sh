#!/usr/bin/env bash
# Launch a standalone bare-metal MephistoOS session on Umbriel.
# Keeps ~/.config/angelos untouched by storing MephistoOS settings in ~/.config/mephistoos.
set -euo pipefail

SCRIPT_PATH="$(realpath "${BASH_SOURCE[0]}")"
REPO="$(realpath "$(dirname "$SCRIPT_PATH")/..")"
if [[ -n "${MEPHISTO_UMBRIEL:-}" ]]; then
    UMBRIEL="$MEPHISTO_UMBRIEL"
elif [[ -x "$HOME/umbriel-current/build/umbriel" ]]; then
    UMBRIEL="$HOME/umbriel-current/build/umbriel"
else
    UMBRIEL="$HOME/umbriel-ae24886b/build/umbriel"
fi
UMBRIEL_LIB="$HOME/mephisto-build-deps/wlroots020/usr/lib"

export MEPHISTO_SHELL="$REPO/shell"
export MEPHISTO_CONFIG_DIR="$HOME/.config/mephistoos"
export MEPHISTO_STATE_DIR="$HOME/.local/state/mephistoos"
export MEPHISTO_CACHE_DIR="$HOME/.cache/mephistoos"

export XDG_SESSION_TYPE="wayland"
export XDG_CURRENT_DESKTOP="MephistoOS"
export XDG_SESSION_DESKTOP="MephistoOS"
export GDK_BACKEND="wayland"
export QT_QPA_PLATFORM="wayland"
export QT_WAYLAND_DISABLE_WINDOWDECORATION="1"
unset NIRI_SOCKET

mkdir -p "$MEPHISTO_CONFIG_DIR" "$MEPHISTO_STATE_DIR" "$MEPHISTO_CACHE_DIR"
LOG_DIR="$MEPHISTO_STATE_DIR"

# Route PipeWire ScreenCast/Screenshot to xdg-desktop-portal-wlr for XDG_CURRENT_DESKTOP=MephistoOS only.
PORTAL_DIR="$HOME/.config/xdg-desktop-portal"
PORTAL_CONF="$PORTAL_DIR/MephistoOS-portals.conf"
if [[ ! -f "$PORTAL_CONF" ]]; then
    mkdir -p "$PORTAL_DIR"
    cat >"$PORTAL_CONF" <<'EOF'
[preferred]
default=gtk
org.freedesktop.impl.portal.ScreenCast=wlr
org.freedesktop.impl.portal.Screenshot=wlr
EOF
fi

# Seed ~/.config/mephistoos once from ~/.config/angelos (read-only source, no secrets).
if [[ ! -f "$MEPHISTO_CONFIG_DIR/settings.json" && -d "$HOME/.config/angelos" ]]; then
    SEED_TMP="$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/mephisto-seed.XXXXXX")"
    if python3 "$REPO/session/copy_config.py" "$HOME" "$SEED_TMP" >>"$LOG_DIR/session.log" 2>&1; then
        cp -Rn "$SEED_TMP/.config/angelos/." "$MEPHISTO_CONFIG_DIR/" 2>/dev/null || true
    fi
    rm -rf "$SEED_TMP"
fi

# Refresh built-in MephistoOS plugins (cleaned of excluded themes) without touching user plugins.
if [[ -d "$REPO/shell/plugins" ]]; then
    mkdir -p "$MEPHISTO_CONFIG_DIR/plugins"
    rm -rf "$MEPHISTO_CONFIG_DIR/plugins/mac-eq" "$MEPHISTO_CONFIG_DIR/plugins/skin-morph"
    cp -R "$REPO/shell/plugins/." "$MEPHISTO_CONFIG_DIR/plugins/" 2>/dev/null || true
fi

# Generate runtime Umbriel config with privacy block_capture rules.
RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
RUNTIME_TOML="$RUNTIME_DIR/mephistoos-umbriel.toml"
PRIVACY_JSON="$MEPHISTO_CONFIG_DIR/privacy.json"
if [[ ! -f "$PRIVACY_JSON" && -f "$HOME/.config/angelos/privacy.json" ]]; then
    PRIVACY_JSON="$HOME/.config/angelos/privacy.json"
fi
PRIVATE_APPS="$(python3 "$REPO/session/preview_policy.py" --when-enabled "$PRIVACY_JSON" "$REPO/session/umbriel-desktop.toml" "$RUNTIME_TOML")"
export MEPHISTO_PRIVATE_APPS="$PRIVATE_APPS"

COMPOSITOR_PID=""
ADAPTER_PID=""
SHELL_PID=""

cleanup() {
    local pid
    for pid in "$SHELL_PID" "$ADAPTER_PID" "$COMPOSITOR_PID"; do
        if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
            kill "$pid" 2>/dev/null || true
        fi
    done
}
trap cleanup EXIT INT TERM

# Start Umbriel with its private wlroots 0.20 library path (only for Umbriel).
UMBRIEL_LD="$UMBRIEL_LIB"
if [[ -n "${LD_LIBRARY_PATH:-}" ]]; then
    UMBRIEL_LD="$UMBRIEL_LIB:$LD_LIBRARY_PATH"
fi

env LD_LIBRARY_PATH="$UMBRIEL_LD" "$UMBRIEL" -c "$RUNTIME_TOML" >"$LOG_DIR/compositor.log" 2>&1 &
COMPOSITOR_PID="$!"

# Wait for Umbriel's IPC socket.
SOCK=""
for _ in $(seq 1 120); do
    if ! kill -0 "$COMPOSITOR_PID" 2>/dev/null; then
        echo "Umbriel exited during startup; see $LOG_DIR/compositor.log" >&2
        exit 1
    fi
    for candidate in "$RUNTIME_DIR"/umbriel-*.sock; do
        if [[ -S "$candidate" ]]; then
            SOCK="$candidate"
            break
        fi
    done
    [[ -n "$SOCK" ]] && break
    sleep 0.1
done

if [[ -z "$SOCK" ]]; then
    echo "Timed out waiting for Umbriel IPC socket" >&2
    exit 1
fi

SOCK_NAME="$(basename "$SOCK")"
WAYLAND_NAME="${SOCK_NAME#umbriel-}"
WAYLAND_NAME="${WAYLAND_NAME%.sock}"
export WAYLAND_DISPLAY="$WAYLAND_NAME"
export UMBRIEL_SOCKET="$SOCK"

if command -v dbus-update-activation-environment >/dev/null 2>&1; then
    dbus-update-activation-environment --systemd \
        WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP XDG_SESSION_TYPE \
        UMBRIEL_SOCKET MEPHISTO_SHELL MEPHISTO_CONFIG_DIR >/dev/null 2>&1 || true
fi

export MEPHISTO_ADAPTER_DIR="$RUNTIME_DIR/mephistoos-adapter"
export MEPHISTO_ADAPTER_SOCKET="$MEPHISTO_ADAPTER_DIR/control.sock"
python3 "$REPO/adapter/mephisto_adapter.py" >"$LOG_DIR/adapter.log" 2>&1 &
ADAPTER_PID="$!"

for _ in $(seq 1 50); do
    [[ -S "$MEPHISTO_ADAPTER_SOCKET" ]] && break
    kill -0 "$ADAPTER_PID" 2>/dev/null || break
    sleep 0.1
done

env QML_DISABLE_DISK_CACHE=1 qs -p "$REPO/shell" >"$LOG_DIR/shell.log" 2>&1 &
SHELL_PID="$!"

# Keep session alive as long as the compositor is running.
wait "$COMPOSITOR_PID"
