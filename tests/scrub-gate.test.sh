#!/usr/bin/env bash
# Tests for bin/scrub-gate.sh, the field kit's identity scrub gate.
#   bash tests/scrub-gate.test.sh
# The scrublist format is shared with tokometer's dev/leak_check.py: one
# case-insensitive extended regex per line, matched as a whole word, with
# '# ' comment lines and trailing '  # note' comments. Names here are made up.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GATE="$SCRIPT_DIR/../bin/scrub-gate.sh"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/scrub-gate-test.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
FAILED=0

# run_gate <scrublist text> <file text>: sets STATUS and OUT
run_gate() {
  rm -rf "$WORK/kit"; mkdir -p "$WORK/kit"
  printf '%s\n' "$1" > "$WORK/scrublist"
  printf '%s\n' "$2" > "$WORK/kit/notes.md"
  set +e
  OUT="$(bash "$GATE" "$WORK/kit" "$WORK/scrublist" 2>&1)"
  STATUS=$?
  set -e
}

expect() {   # expect <name> <status wanted>
  if [ "$STATUS" -eq "$2" ]; then echo "ok   $1"
  else echo "FAIL $1: status $STATUS, wanted $2"; printf '%s\n' "$OUT" | sed 's/^/     /'; FAILED=1; fi
}

run_gate "Globex      # a client, with a note after it" "Work for Globex this week."
expect "an entry with a trailing comment still matches" 2

run_gate "Initech[ -]?Corp" "Initech Corp and InitechCorp"
expect "an extended regex entry matches" 2

run_gate "AI[ -]?Lab" "The service is available."
expect "an entry does not match inside a longer word" 0

run_gate "hooli" "see hooli_app/config.py"
expect "an underscore ends a word, as in the tokometer gate" 2

run_gate "$(printf '# a comment line\n\nGlobex   # note\nInitech')" "nothing to see"
expect "comments and blank lines are not patterns" 0
case "$OUT" in *"clean against 2 pattern(s)"*) echo "ok   only the two entries count";;
  *) echo "FAIL only the two entries count: $OUT"; FAILED=1;; esac

run_gate "GLOBEX" "globex"
expect "matching ignores case" 2

[ "$FAILED" -eq 0 ] && echo "all passed" || { echo "FAILED"; exit 1; }
