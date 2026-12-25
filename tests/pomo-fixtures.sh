#!/usr/bin/env bash
# tests/pomo-fixtures.sh - Asserts pomo's argument handling and pomo-stats (bash/.bash_aliases)
# without a tty or a real timer: every case exits before the first countdown.
# Run directly: bash tests/pomo-fixtures.sh

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
ALIASES="$SCRIPT_DIR/../bash/.bash_aliases"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP"

fail=0
# check <expected rc> <description> <command run after sourcing .bash_aliases>
check() {
  local expected="$1" label="$2" cmd="$3" actual=0
  bash -c "source \"\$1\"; $cmd" _ "$ALIASES" </dev/null >"$TMP/out" 2>&1 || actual=$?
  if [ "$actual" = "$expected" ]; then
    echo "✓ $label"
  else
    echo "✗ $label: expected rc $expected, got $actual"
    sed 's/^/    /' "$TMP/out"
    fail=1
  fi
}

check 0 "--help exits 0" "pomo --help"
check 1 "zero minutes is rejected" "pomo task 0"
check 1 "non-numeric minutes are rejected" "pomo task 1 abc"
check 1 "negative cycles are rejected" "pomo task 1 1 -2"
check 1 "fractional long break is rejected" "pomo task 1 1 1 1.5"
check 1 "helpers don't leak into the calling shell" \
  "pomo task 0; type -t countdown send_alert >/dev/null"
check 0 "pomo-stats without a log" "pomo-stats | grep -q 'No Pomodoro sessions logged yet'"
check 0 "re-sourcing over the old pomo-stats alias" \
  "alias pomo-stats=true; source \"\$1\"; [ \"\$(type -t pomo-stats)\" = function ]"

exit "$fail"
