#!/usr/bin/env bash
# MephistoOS self-test (offline, no compositor):
#   1. static checks (scripts/static-checks.sh: windows, imports, keys, .exe, py_compile…)
#   2. Python unit tests (tests/test_*.py: adapter, toml_txn, outputs, privacy, plugin manifests)
#   3. the offscreen QML UI harness (tests/ui/Driver.qml) is shipped separately; when it is not
#      present this script says so instead of pretending to run missing suites.
#
#   scripts/test-ui.sh [MephistoOS shell dir]      exit 0 = all good
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR="$(cd "${1:-"$SCRIPT_DIR/.."}" && pwd)"
[[ -f "$DIR/shell.qml" ]] || { echo "no MephistoOS shell in $DIR (shell.qml not found)"; exit 2; }

fail=0
ok()  { printf '  ✓ %s\n' "$*"; }
bad() { printf '  ✕ %s\n' "$*"; fail=1; }

echo "» MephistoOS self-test: $DIR"

# 1. static checks (shellcheck is skipped where it is not installed)
if out=$("$DIR/scripts/static-checks.sh" "$DIR" 2>&1); then
  printf '%s\n' "$out"
else
  printf '%s\n' "$out"
  fail=1
fi

# 2. Python unit tests
if out=$(PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s "$DIR/tests" -p 'test_*.py' 2>&1); then
  ok "python unit tests: $(printf '%s\n' "$out" | grep -E '^(Ran |OK)' | tr '\n' ' ' | sed 's/ *$//')"
else
  bad "python unit tests failed:"
  printf '%s\n' "$out" | tail -30 | sed 's/^/      /'
fi

# 3. offscreen QML/JS smoke harness (no compositor required)
if [[ -f "$DIR/tests/ui/Driver.qml" ]]; then
  if command -v qml6 >/dev/null 2>&1; then
    if out=$(QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen timeout 30 qml6 "$DIR/tests/ui/Driver.qml" 2>&1); then
      summary=$(printf '%s\n' "$out" | grep -o 'UI_SMOKE_DONE .*' | tail -1)
      if [[ -n "$summary" ]]; then
        ok "offscreen QML smoke tests: ${summary#UI_SMOKE_DONE }"
      else
        bad "offscreen QML smoke tests did not report completion:"
        printf '%s\n' "$out" | tail -20 | sed 's/^/      /'
      fi
    else
      bad "offscreen QML smoke tests failed:"
      printf '%s\n' "$out" | tail -20 | sed 's/^/      /'
    fi
  else
    echo "  – offscreen QML smoke tests skipped (qml6 not installed)"
  fi
else
  echo "  – offscreen QML UI harness (tests/ui/Driver.qml) is not in this checkout — skipped"
fi

if ((fail)); then echo "» SELF-TEST FAILED"; exit 1; fi
echo "» self-test passed"
