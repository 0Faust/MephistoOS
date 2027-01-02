#!/usr/bin/env bash
# Launch a standalone bare-metal MephistoOS session on Umbriel.
# Keeps ~/.config/angelos untouched by storing MephistoOS settings in ~/.config/mephistoos.
set -euo pipefail

SCRIPT_PATH="$(realpath "${BASH_SOURCE[0]}")"
REPO="$(realpath "$(dirname "$SCRIPT_PATH")/..")"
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
export MEPHISTO_UMBRIEL="$UMBRIEL"
if [[ -n "$UMBRIEL_LIB" ]]; then
    export MEPHISTO_UMBRIEL_LIB="$UMBRIEL_LIB"
fi

for _cmd in qs python3; do
    if ! command -v "$_cmd" >/dev/null 2>&1; then
        echo "ERROR: required command not found: $_cmd" >&2
        exit 1
    fi
done
if [[ ! -x "$UMBRIEL" ]]; then
    echo "ERROR: Umbriel binary not found: $UMBRIEL" >&2
    exit 1
fi

export MEPHISTO_SHELL="$REPO/shell"
export MEPHISTO_CONFIG_DIR="$HOME/.config/mephistoos"
export MEPHISTO_STATE_DIR="$HOME/.local/state/mephistoos"
export MEPHISTO_CACHE_DIR="$HOME/.cache/mephistoos"
export MEPHISTO_DATA_DIR="$HOME/.local/share/mephistoos"

export XDG_SESSION_TYPE="wayland"
export XDG_CURRENT_DESKTOP="MephistoOS"
export XDG_SESSION_DESKTOP="MephistoOS"
export GDK_BACKEND="wayland"
export QT_QPA_PLATFORM="wayland"
export QT_WAYLAND_DISABLE_WINDOWDECORATION="1"
export MOZ_ENABLE_WAYLAND="1"
# Use Intel iHD VA-API hardware video decoder when present (keeps Firefox/video off CPU & 3D engine).
if [[ -z "${LIBVA_DRIVER_NAME:-}" && -r /usr/lib/dri/iHD_drv_video.so ]]; then
    export LIBVA_DRIVER_NAME="iHD"
fi
unset NIRI_SOCKET

mkdir -p "$MEPHISTO_CONFIG_DIR" "$MEPHISTO_STATE_DIR" "$MEPHISTO_CACHE_DIR"
LOG_DIR="$MEPHISTO_STATE_DIR"

# Seed ~/.config/mephistoos/umbriel-desktop.toml from the repo template once.
CONFIG_TOML="$(MEPHISTO_CONFIG_DIR="$MEPHISTO_CONFIG_DIR" python3 -c 'import sys; sys.path.insert(0, sys.argv[1]); import toml_txn; print(toml_txn.desktop_toml_path())' "$REPO/adapter")"

# Rules written by the removed second editor are invalid for Umbriel: move them before it starts.
python3 "$REPO/shell/scripts/umbriel-window-rules.py" migrate >>"$LOG_DIR/session.log" 2>&1 || true

# Route PipeWire ScreenCast/Screenshot to Umbriel's portal for this session only.
# Note: xdg-desktop-portal lowercases XDG_CURRENT_DESKTOP when looking up <desktop>-portals.conf.
PORTAL_DIR="$HOME/.config/xdg-desktop-portal"
PORTAL_CONF="$PORTAL_DIR/mephistoos-portals.conf"
if [[ ! -f "$PORTAL_CONF" ]]; then
    mkdir -p "$PORTAL_DIR"
    cat >"$PORTAL_CONF" <<'EOF'
[preferred]
default=gtk
org.freedesktop.impl.portal.ScreenCast=umbriel
org.freedesktop.impl.portal.Screenshot=umbriel
EOF
fi

# Seed ~/.config/mephistoos once from ~/.config/angelos (read-only source, no secrets).
if [[ ! -f "$MEPHISTO_CONFIG_DIR/settings.json" && -d "$HOME/.config/angelos" ]]; then
    SEED_TMP="$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/mephisto-seed.XXXXXX")"
    if python3 "$REPO/session/copy_config.py" "$HOME" "$SEED_TMP" >>"$LOG_DIR/session.log" 2>&1; then
        cp -Rn "$SEED_TMP/.config/angelos/." "$MEPHISTO_CONFIG_DIR/" 2>/dev/null || true
        if [[ -d "$SEED_TMP/.local/share/fonts" ]]; then
            mkdir -p "$HOME/.local/share/fonts"
            cp -Rn "$SEED_TMP/.local/share/fonts/." "$HOME/.local/share/fonts/" 2>/dev/null || true
        fi
        if [[ -d "$SEED_TMP/.local/state/angelos" ]]; then
            mkdir -p "$MEPHISTO_STATE_DIR"
            cp -Rn "$SEED_TMP/.local/state/angelos/." "$MEPHISTO_STATE_DIR/" 2>/dev/null || true
        fi
        if [[ -f "$SEED_TMP/.cache/angelos/weather.json" ]]; then
            mkdir -p "$MEPHISTO_CACHE_DIR"
            cp -n "$SEED_TMP/.cache/angelos/weather.json" "$MEPHISTO_CACHE_DIR/weather.json" 2>/dev/null || true
        fi
    fi
    rm -rf "$SEED_TMP"
fi

# Built-in plugins load from the repository: untouched old copies in the user folder would hide updates.
mkdir -p "$MEPHISTO_CONFIG_DIR/plugins"
# the removed story's saves, once, before the new shell writes its files without them
python3 "$REPO/shell/scripts/story-archive.py" once >/dev/null 2>&1 || true
python3 "$REPO/shell/scripts/settings-move.py" >>"$LOG_DIR/session.log" 2>&1 || true
python3 "$REPO/shell/scripts/plugin-copies.py" retire >>"$LOG_DIR/session.log" 2>&1 || true

# Generate runtime Umbriel config with privacy block_capture rules.
RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
RUNTIME_TOML="$RUNTIME_DIR/mephistoos-umbriel.toml"
PRIVACY_JSON="$MEPHISTO_CONFIG_DIR/privacy.json"
if [[ ! -f "$PRIVACY_JSON" && -f "$HOME/.config/angelos/privacy.json" ]]; then
    PRIVACY_JSON="$HOME/.config/angelos/privacy.json"
fi
PRIVATE_APPS="$(python3 "$REPO/session/preview_policy.py" --when-enabled "$PRIVACY_JSON" "$CONFIG_TOML" "$RUNTIME_TOML")"
export MEPHISTO_PRIVATE_APPS="$PRIVATE_APPS"

COMPOSITOR_PID=""
ADAPTER_PID=""
SHELL_PID=""

cleanup() {
    local pid
    # The supervisors stop the shell and the adapter themselves, before the compositor goes.
    for pid in "$SHELL_PID" "$ADAPTER_PID"; do
        [[ -n "$pid" ]] && kill "$pid" 2>/dev/null || true
    done
    for pid in "$SHELL_PID" "$ADAPTER_PID"; do
        [[ -n "$pid" ]] && wait "$pid" 2>/dev/null || true
    done
    if [[ -n "$COMPOSITOR_PID" ]] && kill -0 "$COMPOSITOR_PID" 2>/dev/null; then
        kill "$COMPOSITOR_PID" 2>/dev/null || true
    fi
}
trap cleanup EXIT INT TERM

# Start Umbriel with its private wlroots 0.20 library path (only for Umbriel).
UMBRIEL_LD="$UMBRIEL_LIB"
if [[ -n "$UMBRIEL_LD" && -n "${LD_LIBRARY_PATH:-}" ]]; then
    UMBRIEL_LD="$UMBRIEL_LIB:$LD_LIBRARY_PATH"
fi

# Remember sockets that already exist so a stale or another session's socket is not picked.
BEFORE_SOCKS="$(for c in "$RUNTIME_DIR"/umbriel-*.sock; do [[ -S "$c" ]] && printf '%s\n' "$c"; done || true)"

if [[ -n "$UMBRIEL_LD" ]]; then
    env LD_LIBRARY_PATH="$UMBRIEL_LD" "$UMBRIEL" -c "$RUNTIME_TOML" >"$LOG_DIR/compositor.log" 2>&1 &
else
    "$UMBRIEL" -c "$RUNTIME_TOML" >"$LOG_DIR/compositor.log" 2>&1 &
fi
COMPOSITOR_PID="$!"

# Wait for Umbriel's IPC socket.
SOCK=""
for _ in $(seq 1 120); do
    if ! kill -0 "$COMPOSITOR_PID" 2>/dev/null; then
        echo "Umbriel exited during startup; see $LOG_DIR/compositor.log" >&2
        exit 1
    fi
    for candidate in "$RUNTIME_DIR"/umbriel-*.sock; do
        [[ -S "$candidate" ]] || continue
        if [[ -n "$BEFORE_SOCKS" ]] && grep -Fxq "$candidate" <<<"$BEFORE_SOCKS"; then
            continue
        fi
        SOCK="$candidate"
        break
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

# Wait briefly for Umbriel to bind its XWayland display and export DISPLAY
# so Quickshell and apps launched from it (e.g. Steam) inherit DISPLAY.
XWAYLAND_DISPLAY=""
for _ in $(seq 1 40); do
    XWAYLAND_DISPLAY="$(sed -n 's/.*Xwayland listening on DISPLAY=\(:[0-9][0-9]*\).*/\1/p' "$LOG_DIR/compositor.log" | tail -n 1)"
    [[ -n "$XWAYLAND_DISPLAY" ]] && break
    kill -0 "$COMPOSITOR_PID" 2>/dev/null || break
    sleep 0.05
done
if [[ -z "$XWAYLAND_DISPLAY" ]] && command -v systemctl >/dev/null 2>&1; then
    XWAYLAND_DISPLAY="$(systemctl --user show-environment 2>/dev/null | sed -n 's/^DISPLAY=//p' | head -n 1 || true)"
fi
if [[ -n "$XWAYLAND_DISPLAY" ]]; then
    export DISPLAY="$XWAYLAND_DISPLAY"
fi

if command -v dbus-update-activation-environment >/dev/null 2>&1; then
    dbus-update-activation-environment --systemd \
        WAYLAND_DISPLAY ${DISPLAY:+DISPLAY} XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP XDG_SESSION_TYPE \
        UMBRIEL_SOCKET MEPHISTO_SHELL MEPHISTO_CONFIG_DIR >/dev/null 2>&1 || true
fi

export MEPHISTO_ADAPTER_DIR="$RUNTIME_DIR/mephistoos-adapter"
export MEPHISTO_ADAPTER_SOCKET="$MEPHISTO_ADAPTER_DIR/control.sock"

# Supervised: restarted after a crash while the compositor stays alive, stopped with the session.
bash "$REPO/session/supervise.sh" "$LOG_DIR/adapter.log" "python3 $REPO/adapter/mephisto_adapter.py" -- \
    python3 "$REPO/adapter/mephisto_adapter.py" &
ADAPTER_PID="$!"

for _ in $(seq 1 50); do
    [[ -S "$MEPHISTO_ADAPTER_SOCKET" ]] && break
    kill -0 "$ADAPTER_PID" 2>/dev/null || break
    sleep 0.1
done

QS_ENV=(
    QT_QPA_PLATFORM=wayland
    QT_WAYLAND_DISABLE_WINDOWDECORATION=1
    QSG_RHI_BACKEND=opengl
    QSG_RENDER_LOOP=threaded
    # Quickshell's jemalloc: four arenas a core keep 120 MB of freed memory for a shell of a few busy
    # threads. Apps get the value from before (Shell.childEnv); the same line in bin/mephisto
    "MEPHISTO_PRE_MALLOC_CONF=${MEPHISTO_PRE_MALLOC_CONF-${MALLOC_CONF:-}}"
    MALLOC_CONF=narenas:2,dirty_decay_ms:1000,muzzy_decay_ms:0,background_thread:true
)
if [[ -f /usr/share/glvnd/egl_vendor.d/50_mesa.json && -f /usr/share/glvnd/egl_vendor.d/10_nvidia.json && -e /dev/dri/renderD128 && -e /dev/dri/renderD129 ]]; then
    QS_ENV+=(
        MEPHISTO_GPU_PIN=1
        __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json
        __GLX_VENDOR_LIBRARY_NAME=mesa
        CUDA_VISIBLE_DEVICES=
    )
    if [[ -f /usr/share/vulkan/icd.d/intel_icd.json ]]; then
        QS_ENV+=(VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/intel_icd.json)
    fi
fi

# `mephisto restart` starts its own qs: the supervisor then waits for that one.
bash "$REPO/session/supervise.sh" "$LOG_DIR/shell.log" "qs -p $REPO/shell" -- \
    env "${QS_ENV[@]}" qs -p "$REPO/shell" &
SHELL_PID="$!"

# Keep session alive as long as the compositor is running.
wait "$COMPOSITOR_PID"
