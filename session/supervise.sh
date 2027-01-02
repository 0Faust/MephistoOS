#!/usr/bin/env bash
# Keep one program of the MephistoOS session running.
#
#   supervise.sh LOG CMDLINE -- COMMAND…   run COMMAND, its output in LOG; restart it when it ends
#   supervise.sh --rotate LOG              LOG -> LOG.1 … LOG.5
#
# CMDLINE is the program's full command line as `ps` shows it. `mephisto restart` starts a copy of
# its own: while one is running no second copy is started, and it is stopped with the session.
# Who looks for a copy and starts one holds LOG.lock meanwhile, so the two never start at once.
# The pause between restarts grows 1, 2, 4 … 30 s and starts over after a minute of running.
# SIGTERM stops the program, then this script; so does the end of the session script itself.
set -uo pipefail

KEEP=5
MAX_PAUSE=30
STEADY=60

rotate() {
    local log="$1" n
    [[ -s "$log" ]] || return 0
    for ((n = KEEP - 1; n >= 1; n--)); do
        [[ -e "$log.$n" ]] && mv -f "$log.$n" "$log.$((n + 1))"
    done
    mv -f "$log" "$log.1"
}

if [[ "${1:-}" == "--rotate" && $# -eq 2 ]]; then
    rotate "$2"
    exit 0
fi
if [[ $# -lt 4 || "$3" != "--" ]]; then
    echo "usage: supervise.sh LOG CMDLINE -- COMMAND… | --rotate LOG" >&2
    exit 2
fi

LOG="$1"
# pgrep takes a regular expression: the command line literally
MATCH="$(printf '%s' "$2" | sed 's/[][\.*^$+?(){}|/]/\\&/g')"
shift 3

child=""
pause_pid=""

# Copies of the program in this session only: a test or nested session runs the same command line
# in a runtime directory of its own, and neither may wait for the other's program or stop it.
others() {
    local pid dir found=1
    for pid in $(pgrep -u "$(id -u)" -xf -- "$MATCH"); do
        dir="$(tr '\0' '\n' 2>/dev/null <"/proc/$pid/environ" | sed -n 's/^XDG_RUNTIME_DIR=//p')" 2>/dev/null
        [[ "$dir" == "${XDG_RUNTIME_DIR:-}" ]] || continue
        echo "$pid"
        found=0
    done
    return "$found"
}

stop() {
    trap - TERM INT
    [[ -n "$pause_pid" ]] && kill "$pause_pid" 2>/dev/null
    local pids n
    pids="$child $(others | tr '\n' ' ')"
    # shellcheck disable=SC2086  # a list of pids
    kill $pids 2>/dev/null
    for ((n = 0; n < 30; n++)); do
        # shellcheck disable=SC2086
        kill -0 $pids 2>/dev/null || break
        sleep 0.1
    done
    # shellcheck disable=SC2086
    kill -KILL $pids 2>/dev/null
    exit 0
}
trap stop TERM INT

# a pause that a signal ends at once (bash runs a trap only after a foreground sleep is over)
pause() {
    sleep "$1" 9>&- &
    pause_pid="$!"
    wait "$pause_pid"
    pause_pid=""
}

delay=1
again=0
while :; do
    exec 9>"$LOG.lock"
    flock -w 5 9
    # not `others | head`: with two matches the closed pipe would read as "none" (pipefail), and a
    # process the shell is just starting is such a second match until its exec
    if ((again)) && other="$(others)" && [[ -n "$other" ]]; then
        other="${other%%$'\n'*}"
        exec 9>&-
        # wait for that one: looking through every process again each 2 s cost more than the shell
        # itself. A number taken over by another program is noticed by the full look once a minute
        for ((n = 0; n < 30; n++)); do
            kill -0 "$PPID" 2>/dev/null || stop
            kill -0 "$other" 2>/dev/null || break
            pause 2
        done
        delay=1
        continue
    fi
    again=1
    rotate "$LOG"
    started="$SECONDS"
    "$@" >"$LOG" 2>&1 </dev/null 9>&- &
    child="$!"
    # until it can be seen under its own name
    for ((n = 0; n < 20; n++)); do
        others >/dev/null && break
        kill -0 "$child" 2>/dev/null || break
        sleep 0.05
    done
    exec 9>&-
    wait "$child"
    code="$?"
    child=""
    ran=$((SECONDS - started))
    ((ran >= STEADY)) && delay=1
    echo "[supervise] ended with code $code after ${ran}s; restart in ${delay}s" >>"$LOG"
    pause "$delay"
    delay=$((delay * 2 > MAX_PAUSE ? MAX_PAUSE : delay * 2))
    kill -0 "$PPID" 2>/dev/null || stop
done
