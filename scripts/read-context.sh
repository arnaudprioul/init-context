#!/usr/bin/env bash
# Reads a context without linking it. Read-only, and never outside the skill's own folder.
# Usage: read-context.sh                            the skill names of every context
#        read-context.sh <Context>                  names and descriptions of its skills
#        read-context.sh <Context> <skill> [<file>]  its SKILL.md, or another file of that skill
set -euo pipefail
CTX_ROOT="${CTX_ROOT:-$HOME/Contexts}"
fail() { echo "ERROR $1" >&2; exit 1; }
[ $# -le 3 ] || { echo "usage: $0 [<Context> [<skill> [<file>]]]" >&2; exit 2; }
if [ $# = 0 ]; then
  for dir in "$CTX_ROOT"/*/; do
    [ -d "$dir" ] || continue
    names="$(for f in "$dir".claude/skills/*/SKILL.md; do if [ -f "$f" ]; then basename "$(dirname "$f")"; fi; done | paste -sd, - | sed 's/,/, /g')"
    echo "$(basename "$dir"): $names"
  done
  exit 0
fi
for name in "$1" "${2:-ok}"; do case "$name" in */*|.*|"") fail "invalid name: $name";; esac; done
skills="$CTX_ROOT/$1/.claude/skills"
[ -d "$CTX_ROOT/$1" ] || fail "unknown context: $1"

if [ $# = 1 ]; then
  for f in "$skills"/*/SKILL.md; do
    [ -f "$f" ] || continue
    # the description may span several indented lines
    awk -v name="$(basename "$(dirname "$f")")" '
      NR > 1 && /^---/ { exit }
      /^description:/ { on = 1; sub(/^description:[ \t]*/, ""); if ($0 ~ /^[>|][+-]?[ \t]*$/) next; d = $0; next }
      on && /^[^ \t]/ { on = 0 }
      on { sub(/^[ \t]+/, ""); d = d (d == "" ? "" : " ") $0 }
      END { gsub(/^["\047]|["\047]$/, "", d); print name ": " d }' "$f"
  done
  exit 0
fi

dir="$(cd "$skills/$2" 2>/dev/null && pwd -P)" || fail "unknown skill: $1/$2"
file="$dir/${3:-SKILL.md}"
[ -f "$file" ] && [ ! -L "$file" ] || fail "no such file in $2: ${3:-SKILL.md}"
case "$(cd "$(dirname "$file")" && pwd -P)/" in "$dir"/*) cat "$file";; *) fail "outside the skill: $3";; esac
