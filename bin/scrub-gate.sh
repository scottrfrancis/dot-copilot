#!/usr/bin/env bash
# Identity scrub gate: fail if any scrublist entry appears in a directory.
#   bin/scrub-gate.sh DIR [SCRUBLIST]
# SCRUBLIST defaults to $FIELD_KIT_SCRUBLIST, then ~/.config/field-kit.scrublist.
# Exit 0 when clean or when there is no scrublist (with a warning), 2 on a hit.
#
# The format is shared with tokometer's dev/leak_check.py, and both read it the
# same way: one case-insensitive extended regex per line, matched as a whole
# word (a letter or digit may not touch either end, so "AI[ -]?Lab" finds
# "The AI Lab" but not "available"). Lines starting with '#' are comments, and
# so is anything after whitespace and '#' on an entry line.
set -euo pipefail

DIR="${1:?usage: scrub-gate.sh DIR [SCRUBLIST]}"
SCRUBLIST="${2:-${FIELD_KIT_SCRUBLIST:-$HOME/.config/field-kit.scrublist}}"

if [ ! -f "$SCRUBLIST" ]; then
  echo "    WARNING: no scrublist at $SCRUBLIST — identity gate SKIPPED" >&2
  exit 0
fi

HITS=0; NPAT=0
while IFS= read -r line || [ -n "$line" ]; do
  entry="$(printf '%s' "$line" | sed -E 's/[[:space:]]+#.*$//; s/^[[:space:]]+//; s/[[:space:]]+$//')"
  case "$entry" in ""|"#"*) continue ;; esac
  NPAT=$((NPAT + 1))
  word="(^|[^[:alnum:]])(${entry})([^[:alnum:]]|$)"
  if files="$(grep -riIlE -- "$word" "$DIR" 2>/dev/null)"; then
    echo "SCRUB HIT: pattern '$entry' found in:" >&2
    printf '%s\n' "$files" >&2
    HITS=1
  fi
done < "$SCRUBLIST"

[ "$HITS" = "0" ] || { echo "scrub gate: ABORTED, scrub the files above" >&2; exit 2; }
echo "    clean against $NPAT pattern(s)"
