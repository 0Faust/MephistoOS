#!/usr/bin/env bash
# MephistoOS pre-commit gate: staged QML lint, Python ruff, shellcheck.
# Install once:
#   ln -sf ../../shell/scripts/pre-commit.sh .git/hooks/pre-commit
# Bypass (use sparingly): SKIP_MEPHISTO_PRECOMMIT=1 git commit ...
set -euo pipefail

[[ -n "${SKIP_MEPHISTO_PRECOMMIT:-}" ]] && exit 0

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
cd "$ROOT"

mapfile -t staged < <(git diff --cached --name-only --diff-filter=ACMR)
(( ${#staged[@]} )) || exit 0

status=0

qml_files=()
py_files=()
sh_files=()
for f in "${staged[@]}"; do
  [[ -f "$f" ]] || continue
  case "$f" in
    *.qml) qml_files+=("$f") ;;
    *.py) py_files+=("$f") ;;
    *.sh) sh_files+=("$f") ;;
  esac
done

if (( ${#qml_files[@]} )); then
  echo "» QML lint (staged changes)"
  linter="$ROOT/.agents/skills/qt-qml-review/references/lint-scripts/qt_qml_lint.py"
  if [[ -f "$linter" ]]; then
    # qmllint cannot resolve MephistoOS's qs.* import tree without the
    # quickshell harness; qml-check.sh is the authoritative compile check.
    if ! python3 "$linter" --summary --diff=--cached; then
      status=1
    fi
  else
    echo "  – qt-qml-review linter not found; QML not checked" >&2
  fi
fi

if (( ${#py_files[@]} )); then
  echo "» ruff"
  if command -v ruff >/dev/null 2>&1; then
    if ! ruff check --select E9,F63,F7,F82 "${py_files[@]}"; then
      status=1
    fi
  else
    echo "  – ruff not installed; Python not checked" >&2
  fi
fi

if (( ${#sh_files[@]} )); then
  echo "» shellcheck"
  if command -v shellcheck >/dev/null 2>&1; then
    legacy="$ROOT/shell/scripts/shellcheck-legacy.txt"
    checked=()
    for f in "${sh_files[@]}"; do
      if [[ -f "$legacy" ]] && grep -qxF "$f" "$legacy"; then
        echo "  – $f is in shellcheck-legacy.txt"
        continue
      fi
      checked+=("$f")
    done
    if (( ${#checked[@]} )) && ! shellcheck -f gcc "${checked[@]}"; then
      status=1
    fi
  else
    echo "  – shellcheck not installed; shell scripts not checked" >&2
  fi
fi

if (( status )); then
  echo "pre-commit: fixes required; commit blocked." >&2
  echo "Bypass only when intentional: SKIP_MEPHISTO_PRECOMMIT=1 git commit ..." >&2
fi
exit "$status"
