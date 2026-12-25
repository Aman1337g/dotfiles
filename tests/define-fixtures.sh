#!/usr/bin/env bash
# tests/define-fixtures.sh - Asserts scripts/scripts/define against canned dictionary responses
# served by a local mock (tests/fixtures/define; synthetic text, not copied from Wiktionary).
# No real network access. Needs curl, jq, python3 and (for the terminal case) util-linux script.
# Run directly: bash tests/define-fixtures.sh

set -euo pipefail

for dep in curl jq python3; do
  command -v "$dep" >/dev/null 2>&1 || { echo "✗ $dep is required"; exit 1; }
done

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
DEFINE="$SCRIPT_DIR/../scripts/scripts/define"
FIXTURES="$SCRIPT_DIR/fixtures/define"

TMP="$(mktemp -d)"
server_pid=""
trap 'if [ -n "$server_pid" ]; then kill "$server_pid" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT

# Serves <root>/<path> with HTTP 200 (or the code in <path>.status), 404 when absent.
# Upper-case letters get a "^" prefix on disk (Yule -> ^Yule), so fixture names never collide
# on case-insensitive filesystems (Windows / macOS checkouts); define's cache does the same.
# Logs "<path> <User-Agent>" per request so cases can assert what was (not) fetched.
python3 - "$FIXTURES" "$TMP/port" "$TMP/requests.log" <<'PY' &
import http.server, os, re, sys
root, port_file, log_file = sys.argv[1:4]

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        rel = re.sub(r"[A-Z]", lambda m: "^" + m.group(), self.path.split("?")[0].lstrip("/"))
        path = os.path.normpath(os.path.join(root, rel))
        with open(log_file, "a") as log:
            log.write(f"{self.path} {self.headers.get('User-Agent', '')}\n")
        status, body = 404, b'{"title":"Not found"}'
        if path.startswith(root + os.sep) and os.path.isfile(path):
            with open(path, "rb") as f:
                status, body = 200, f.read()
            if os.path.isfile(path + ".status"):
                with open(path + ".status") as f:
                    status = int(f.read())
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass

server = http.server.HTTPServer(("127.0.0.1", 0), Handler)
with open(port_file + ".tmp", "w") as f:
    f.write(str(server.server_address[1]))
os.rename(port_file + ".tmp", port_file)
server.serve_forever()
PY
server_pid=$!
for _ in $(seq 50); do [ -s "$TMP/port" ] && break; sleep 0.1; done
[ -s "$TMP/port" ] || { echo "✗ mock server did not start"; exit 1; }
BASE="http://127.0.0.1:$(cat "$TMP/port")"
touch "$TMP/requests.log"

export DEFINE_WIKTIONARY_URL="$BASE/wikt" DEFINE_FREEDICT_URL="$BASE/free"
export XDG_CACHE_HOME="$TMP/cache" DEFINE_CACHE_DAYS=0
unset DISPLAY WAYLAND_DISPLAY NO_COLOR

fail=0
# check <expected rc> <description> <define args...>; output lands in $TMP/out
check() {
  local expected="$1" label="$2" actual=0
  shift 2
  "$DEFINE" "$@" </dev/null >"$TMP/out" 2>&1 || actual=$?
  if [ "$actual" = "$expected" ]; then
    echo "✓ $label"
  else
    echo "✗ $label: expected rc $expected, got $actual"
    sed 's/^/    /' "$TMP/out"
    fail=1
  fi
}
# has / lacks <fixed string>: assert on the last check's output
has() { grep -qF -- "$1" "$TMP/out" || { echo "  ✗ missing: $1"; sed 's/^/    /' "$TMP/out"; fail=1; }; }
lacks() { if grep -qF -- "$1" "$TMP/out"; then echo "  ✗ unexpected: $1"; fail=1; fi; }
requests() { wc -l <"$TMP/requests.log" | tr -d ' '; }

check 0 "yule follows its letter-case stub to Yule" yule
has "Yule  /juːl/"
has "(yule: Alternative letter-case form of Yule.)"
has "1. A midwinter festival; the Christmas season."
has '"We lit candles for Yule."'
has "Source: Wiktionary, CC BY-SA 4.0 - $BASE/wikt/wiki/Yule"
lacks "1. Alternative letter-case"
lacks "Not English"

check 0 "Yule as typed has no redirect note" Yule
lacks "(yule:"

check 0 "upper case falls back to lower case, then the stub" YULE
has "Yule  /juːl/"

check 0 "lower case falls back to the Capitalised title" kubernetes
has "Kubernetes"
has "1. A container orchestration system."

check 0 "selection punctuation is trimmed" "(yule),"
has "Yule  /juːl/"
check 0 "typographic quotes and ellipsis are trimmed" '“yule…”'
has "Yule  /juːl/"
check 0 "no-break and zero-width spaces from a web selection are trimmed" $'\xe2\x80\x8byule\xc2\xa0'
has "Yule  /juːl/"

check 0 "run: senses cleaned, merged, Symbol hidden, capped at 3" run
has "run  /rʌn/"
has "  1. To move fast."
has '     "Run to the station!"'
has "  2. To move on foot quickly."
has "  3. To flow, as water & other liquids — or sand."
has "  (+3 more: define --all)"
lacks "Symbol"
lacks "/wrong/"
[ "$(grep -c '^Verb$' "$TMP/out")" = 1 ] || { echo "  ✗ Verb groups not merged"; fail=1; }

check 0 "--all shows every sense and the Symbol group" --all run
has "  4. To operate (a machine); to execute."
has "  6. To extend in a direction."
has "Symbol"
lacks "more: define --all"

check 0 "piped output has no escape codes" run
if grep -q $'\033' "$TMP/out"; then echo "  ✗ escape codes in piped output"; fail=1; fi

check 0 "control characters in dictionary text are stripped" escapes
has "1. Safe [31mtext]0;pwned here 2J."
if LC_ALL=C grep -q $'[\001-\010\016-\037\177]\|\033\|\302\233' "$TMP/out"; then echo "  ✗ control characters reached the output"; fail=1; fi

check 0 "self-referencing stub is shown, not followed forever" selfref
has "1. Alternative form of selfref"

check 0 "stub whose target is missing is shown as is" dangling
has "1. Obsolete spelling of nowhere"

check 0 "stub chains are followed (two hops)" twohop
has "lemma"
has "(twohop: plural of onehop)"
has "1. The headword the stubs lead to."
lacks "mw-parser-output"
lacks "Alternative spelling"

: >"$TMP/requests.log"
check 0 "stub with several lemmas is listed, not followed" split
has "1. plural of alpha"
has "2. plural of beta"
lacks "(split:"
if grep -qE '/(alpha|beta) ' "$TMP/requests.log"; then echo "  ✗ followed one of several targets"; fail=1; fi

check 0 "failed hop keeps the stub and says why" hopfail
has "1. Alternative form of Hopdown"
has "(could not load 'Hopdown': HTTP 503)"

check 1 "unknown word" nosuchword
has "no English definition found for 'nosuchword'"
check 1 "entry without an English section" frenchonly
check 1 "entry whose senses are all empty" blank

check 0 "server error falls back to the Free Dictionary API" servererror
has "(Wiktionary unavailable (HTTP 500); using the Free Dictionary API)"
has "1. A fallback sense from the second source."
has "Source: Free Dictionary API (Wiktionary data), CC BY-SA 3.0 - https://en.wiktionary.org/wiki/servererror"

check 0 "Wiktionary miss asks the Free Dictionary API" freeonly
has "(not found on Wiktionary; using the Free Dictionary API)"
has "1. A sense only the second source has."

check 1 "Wiktionary down and Free Dictionary miss is not found" downmiss
has "Wiktionary unavailable: HTTP 500"

check 1 "Wiktionary miss and Free Dictionary down says so" freedown
has "(Free Dictionary API unavailable: HTTP 503)"

check 1 "malformed JSON falls back, then reports not found" malformed
has "checked the Free Dictionary API"

DEFINE_WIKTIONARY_URL="http://127.0.0.1:9" DEFINE_FREEDICT_URL="http://127.0.0.1:9" \
  check 3 "no network: distinct exit status" run
has "dictionaries unavailable (Wiktionary: connection failed; Free Dictionary API: connection failed)"

: >"$TMP/requests.log"
check 1 "special characters are URL-encoded" "C++ a/b"
grep -qF "/definition/C%2B%2B_a%2Fb " "$TMP/requests.log" || { echo "  ✗ title not encoded"; cat "$TMP/requests.log"; fail=1; }
grep -qF "dotfiles-define/" "$TMP/requests.log" || { echo "  ✗ no descriptive User-Agent"; fail=1; }

check 2 "only punctuation" "..."
check 2 "control characters" "$(printf 'a\001b')"
check 2 "overlong input" "$(printf 'x%.0s' $(seq 101))"
check 2 "unknown option" --bogus
check 0 "--help" --help

# Keybinding path: no word, no terminal, a display. Test doubles stand in for the desktop tools
# (xclip returns $CLIP; zenity copies the file it was asked to show; notify-send keeps its body).
mkdir -p "$TMP/bin"
# shellcheck disable=SC2016 # $CLIP / $a belong to the generated scripts
printf '#!/bin/sh\nprintf "%%s" "$CLIP"\n' >"$TMP/bin/xclip"
# shellcheck disable=SC2016
printf '#!/bin/sh\nfor a; do case "$a" in --filename=*) cp "${a#--filename=}" "%s/zenity.out" ;; esac; done\n' "$TMP" >"$TMP/bin/zenity"
# shellcheck disable=SC2016
printf '#!/bin/sh\nfor a; do :; done\nprintf "%%s\\n" "$a" >"%s/notify.out"\n' "$TMP" >"$TMP/bin/notify-send"
chmod +x "$TMP/bin/xclip" "$TMP/bin/zenity" "$TMP/bin/notify-send"
CLIP="Apple" DISPLAY=:0 PATH="$TMP/bin:$PATH" check 0 "selection opens a window; capitalised selection prefers lower case"
if [ -s "$TMP/zenity.out" ]; then cp "$TMP/zenity.out" "$TMP/out"; else echo "  ✗ zenity was not given the result"; fail=1; fi
has "1. A round fruit with crisp flesh."
check 0 "a typed capitalised word keeps its case" Apple
has "1. A fictional company name."
CLIP="this is a whole sentence copied by mistake" DISPLAY=:0 PATH="$TMP/bin:$PATH" \
  check 2 "a long selection is not sent to the dictionaries"
has "selection does not look like a word"
CLIP="R&D <b" DISPLAY=:0 PATH="$TMP/bin:$PATH" check 1 "a GUI error escapes markup in the selection"
grep -qxF "no English definition found for 'R&amp;D &lt;b'." "$TMP/notify.out" ||
  { echo "  ✗ notification not escaped: $(cat "$TMP/notify.out" 2>/dev/null)"; fail=1; }

# Terminal output: colour and hanging-indent wrapping (only when stdout is a tty).
if command -v script >/dev/null 2>&1; then
  TERM=xterm script -qec "stty cols 40; '$DEFINE' run" /dev/null >"$TMP/out" 2>&1 </dev/null || true
  if grep -q $'\033\\[1m' "$TMP/out"; then echo "✓ terminal: colour"; else echo "✗ terminal: no colour"; fail=1; fi
  if grep -qE '^ {5}— or sand\.' "$TMP/out"; then echo "✓ terminal: wrapped with a hanging indent"; else
    echo "✗ terminal: not wrapped"; sed 's/^/    /' "$TMP/out"; fail=1
  fi
  NO_COLOR=1 TERM=xterm script -qec "'$DEFINE' run" /dev/null >"$TMP/out" 2>&1 </dev/null || true
  if grep -q $'\033' "$TMP/out"; then echo "✗ terminal: NO_COLOR ignored"; fail=1; else echo "✓ terminal: NO_COLOR"; fi
else
  echo "- terminal cases skipped (no util-linux script)"
fi

# Cache: a fresh entry saves both requests, an expired one is refetched, bad bodies are never kept.
export DEFINE_CACHE_DAYS=14
check 0 "cache: first lookup" Yule
before=$(requests)
check 0 "cache: second lookup served from cache" Yule
[ "$(requests)" = "$before" ] || { echo "  ✗ cache hit still made requests"; fail=1; }
[ -e "$XDG_CACHE_HOME/define/wikt-def-^Yule" ] || { echo "  ✗ cache key not case-marked"; ls "$XDG_CACHE_HOME/define"; fail=1; }
touch -d '20 days ago' "$XDG_CACHE_HOME/define/wikt-def-^Yule" "$XDG_CACHE_HOME/define/wikt-src-^Yule"
check 0 "cache: expired entries are refetched" Yule
[ "$(requests)" -gt "$before" ] || { echo "  ✗ expired entry not refetched"; fail=1; }
check 1 "cache: malformed body" malformed
[ ! -e "$XDG_CACHE_HOME/define/wikt-def-malformed" ] || { echo "  ✗ malformed body was cached"; fail=1; }

exit "$fail"
