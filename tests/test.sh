#!/usr/bin/env bash
# Runs both scripts against throwaway folders. Usage: tests/test.sh
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" CTX_ROOT="$T/ctx root"
unset CLAUDE_PROJECT_DIR
P="$T/my project"; mkdir -p "$HOME" "$P" "$T/lib/ux" "$T/lib/vue" "$T/lib/extra"
list() { "$here/scripts/list-contexts.sh" "$P"; }
link() { "$here/scripts/link-contexts.sh" "$@"; }
has() { grep -qF -- "$2" <<<"$1" || { echo "FAIL: expected '$2' in:"; echo "$1"; exit 1; }; }
ok() { "$@" || { echo "FAIL: $*"; exit 1; }; }

has "$(list)" "no context in"

mkdir -p "$CTX_ROOT/Design/.claude/skills" "$CTX_ROOT/Web/.claude/skills" "$CTX_ROOT/Web/.claude/agents" \
         "$CTX_ROOT/Trip/.claude" "$CTX_ROOT/Empty/.claude/skills"
ln -s "$T/lib/ux" "$CTX_ROOT/Design/.claude/skills/ux"
ln -s "../../../../lib/vue" "$CTX_ROOT/Web/.claude/skills/vue"   # relative link
echo x > "$CTX_ROOT/Web/.claude/agents/rev.md"
echo '{"enabledPlugins":{"trip@x":true,"off@x":false}}' > "$CTX_ROOT/Trip/.claude/settings.json"

out="$(list)"; has "$out" "Linked to this project: none"; has "$out" "Not linked: Design, Trip, Web"

link --dry-run "$P" Design >/dev/null; ok test ! -e "$P/.claude"

mkdir -p "$P/.claude"; echo '{"model":"opus"}' > "$P/.claude/settings.json"
link "$P" Design Trip >/dev/null
out="$(list)"; has "$out" "Linked to this project: Design, Trip"; has "$out" "Not linked: Web"
ok test "$(jq -c . "$P/.claude/settings.json")" = '{"model":"opus","enabledPlugins":{"trip@x":true}}'

ln -s "$T/lib/extra" "$CTX_ROOT/Design/.claude/skills/extra"      # context grew: offered again
has "$(list)" "Not linked: Design, Web"

mkdir "$P/.claude/skills/mine"                                    # a real folder survives --sync
link --sync "$P" Web >/dev/null
ok test -d "$P/.claude/skills/mine"; ok test ! -L "$P/.claude/skills/ux"
ok test -d "$P/.claude/skills/vue"; ok test -f "$P/.claude/agents/rev.md"
has "$(list)" "Linked to this project: Web"

if link "$HOME" Web 2>/dev/null; then echo "FAIL: linked into home"; exit 1; fi
if link "$P" Nope 2>/dev/null; then echo "FAIL: unknown context accepted"; exit 1; fi
echo "all tests passed"
