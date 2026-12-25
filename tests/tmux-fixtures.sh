#!/usr/bin/env bash
# tests/tmux-fixtures.sh - Asserts tmux/.tmux.conf is appearance-only: it loads cleanly, key bindings
# and the prefix match stock tmux, every changed option is a display option (plus monitor-activity and
# one true-colour terminal feature), no stock option or hook changes, and the status bar runs
# no shell commands. Uses private sockets in a temp TMUX_TMPDIR, so running servers aren't touched.
# Run directly: bash tests/tmux-fixtures.sh [config] (needs tmux; defaults to tmux/.tmux.conf).

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
CONF="${1:-$SCRIPT_DIR/../tmux/.tmux.conf}"

command -v tmux >/dev/null || { echo "✗ tmux is not installed"; exit 1; }

TMP="$(mktemp -d)"
export TMUX_TMPDIR="$TMP"
unset TMUX TMUX_PANE
stock=(tmux -L stock -f /dev/null)
themed=(tmux -L themed -f /dev/null)
trap '"${stock[@]}" kill-server 2>/dev/null || true; "${themed[@]}" kill-server 2>/dev/null || true; rm -rf "$TMP"' EXIT

"${stock[@]}" new-session -d -s t -x 100 -y 30
"${themed[@]}" new-session -d -s t -x 100 -y 30

fail=0
pass() { echo "✓ $1"; }
flunk() {
  echo "✗ $1"
  if [ -n "${2:-}" ]; then printf '    %s\n' "${2//$'\n'/$'\n'    }"; fi
  fail=1
}

# source-file prints every parse/option error and exits nonzero on any.
if out=$("${themed[@]}" source-file "$CONF" 2>&1) && [ -z "$out" ]; then
  pass "$(tmux -V): config loads without errors"
else
  flunk "config has errors" "$out"
fi

stock_keys=$("${stock[@]}" list-keys)
themed_keys=$("${themed[@]}" list-keys)
if [ "$stock_keys" = "$themed_keys" ]; then
  pass "key bindings identical to stock ($(wc -l <<<"$themed_keys") bindings)"
else
  flunk "key bindings differ from stock (+ added/changed, - removed)" \
    "$(comm -3 <(sort <<<"$stock_keys") <(sort <<<"$themed_keys") | sed 's/^\t/+ /; t; s/^/- /')"
fi

prefix=$("${themed[@]}" show -gv prefix)
if [ "$prefix" = C-b ]; then pass "prefix is C-b"; else flunk "prefix is $prefix, expected C-b"; fi

# Every option the config changes must be a display option or one of its own @user options. The list
# names only what the config sets, so a new option has to be added here on purpose.
appearance='^(@(pill_[lr]|i_[a-z]+|mode|win_fg)|status-(style|left|right|left-length)|window-status-[a-z-]+|pane-(active-)?border-style|mode-style|copy-mode-[a-z-]*style|message-(style|command-style)|popup-border-style|menu-([a-z]+-)?style|clock-mode-colour|display-panes-(active-)?colour|monitor-activity|terminal-features)$'
opt_diff() { # $1: -13 = lines only in themed (added/changed), -23 = stock lines the config replaced or dropped
  for scope in -g -gw -s; do
    comm "$1" <("${stock[@]}" show "$scope" | sort) <("${themed[@]}" show "$scope" | sort)
  done
}
added=$(opt_diff -13)
changed=$(awk '{print $1}' <<<"$added" | sed 's/\[[0-9]*\]$//' | sort -u)
if [ -z "$changed" ]; then
  flunk "config changes no options (not loaded?)"
elif out=$(grep -vE "$appearance" <<<"$changed"); then
  flunk "non-appearance options changed" "$out"
else
  pass "only appearance options changed ($(wc -l <<<"$changed") options)"
fi

# Unsetting a stock entry (e.g. `set -su terminal-features[0]`) only shows up as a missing stock line.
if out=$(comm -23 <(opt_diff -23 | awk '{print $1}' | sort -u) <(awk '{print $1}' <<<"$added" | sort -u) | grep .); then
  flunk "stock options removed" "$out"
else
  pass "no stock options removed"
fi

# terminal-features can also change key handling (extkeys, ignorefkeys), so pin the one entry added.
tf=$(grep '^terminal-features' <<<"$added" || true)
if [ -z "$tf" ] || [ "$tf" = "terminal-features[9] xterm-256color:RGB" ]; then
  pass "terminal-features only adds xterm-256color:RGB"
else
  flunk "unexpected terminal-features change" "$tf"
fi

# Hooks are options too (`set -g after-new-window ...` works) but `show` leaves them out.
if [ "$("${stock[@]}" show-hooks -g)" = "$("${themed[@]}" show-hooks -g)" ] &&
  [ "$("${stock[@]}" show-hooks -gw)" = "$("${themed[@]}" show-hooks -gw)" ]; then
  pass "no hooks added"
else
  flunk "hooks differ from stock"
fi

# Only option setters and %if blocks: no bind, set-hook, run-shell, source-file, new-session (auto-launch)...
# and no `;`, which would chain any of those onto a set line.
code=$(grep -vE '^[[:space:]]*(#|$)' "$CONF")
out=$(
  grep -vE '^[[:space:]]*(set|setw|set-option|set-window-option|%if|%endif)([[:space:]]|$)' <<<"$code" || true
  grep -F ';' <<<"$code" || true
)
if [ -n "$out" ]; then
  flunk "config runs commands other than set/setw" "$out"
else
  pass "config only sets options"
fi

if out=$(for scope in -g -gw -s; do "${themed[@]}" show "$scope"; done | grep -F '#('); then
  flunk "status formats must not run shell commands (#(...))" "$out"
else
  pass "no #(...) shell commands in formats"
fi

# tmux expands #D #F #H #I #P #S #T #W inside formats, so an upper-case colour like #D8DEE9 turns into
# a pane id; lower-case hex is never an alias.
if out=$(grep -oE '#[0-9A-Fa-f]{6}\b' <<<"$code" | grep '[A-F]' | sort -u); then
  flunk "hex colours must be lower-case (#D/#F... are format aliases)" "$out"
else
  pass "hex colours are lower-case"
fi

exit "$fail"
