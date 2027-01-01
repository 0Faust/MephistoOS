#!/usr/bin/env bash
# On-demand Voxtype dictation launcher (saves ~1.6 GB RAM while idle).
# If voxtype.service is running -> toggles recording immediately.
# If voxtype.service was auto-unloaded -> writes "loading" to the state file so
# VoxIndicator shows warmup status, starts the service, waits for readiness, and starts recording.
set -uo pipefail

BIN="${HOME}/.local/bin/voxtype"
if ! [[ -x "$BIN" ]]; then
  BIN="$(command -v voxtype || true)"
fi
[[ -n "$BIN" ]] || exit 1

RUN_DIR="${XDG_RUNTIME_DIR:-/tmp}/voxtype"
STATE_FILE="${RUN_DIR}/state"
SOCK_FILE="${RUN_DIR}/audio.sock"

if systemctl --user is-active --quiet voxtype.service 2>/dev/null && [[ -S "$SOCK_FILE" ]]; then
  exec "$BIN" record toggle
fi

mkdir -p -- "$RUN_DIR"
printf 'loading\n' >"$STATE_FILE"

if ! systemctl --user cat voxtype.service >/dev/null 2>&1; then
  "$BIN" setup systemd >/dev/null 2>&1 || true
  systemctl --user disable voxtype.service >/dev/null 2>&1 || true
fi
systemctl --user start voxtype.service >/dev/null 2>&1 || {
  printf 'idle\n' >"$STATE_FILE"
  exit 1
}

# Wait up to 12s for the daemon socket and model load to complete
for _ in $(seq 1 60); do
  if [[ -S "$SOCK_FILE" ]]; then
    st="$(cat "$STATE_FILE" 2>/dev/null || true)"
    if [[ "$st" == "idle" ]]; then
      break
    fi
  fi
  sleep 0.2
done

exec "$BIN" record toggle
