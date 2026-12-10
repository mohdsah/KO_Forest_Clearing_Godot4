#!/usr/bin/env bash
# Runs the V3 test suite and fails on ANY script/engine error, not only on FAIL lines.
#   GODOT=/path/to/godot tests/run_tests.sh
set -u
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$GODOT" --headless --path . --import >/dev/null 2>&1
LOG="$(mktemp)"
"$GODOT" --headless --fixed-fps 60 --path . -s tests/v3_test_runner.gd >"$LOG" 2>&1
CODE=$?
grep -E "PASS|FAIL|RESULT" "$LOG"
ERRS=$(grep -cE "SCRIPT ERROR|^ERROR" "$LOG")
echo "Engine/script errors: $ERRS"
if [ "$CODE" -ne 0 ] || [ "$ERRS" -ne 0 ]; then
  grep -E -A3 "SCRIPT ERROR|^ERROR" "$LOG" | head -40
  exit 1
fi
