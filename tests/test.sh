#!/usr/bin/env bash
# Runs both scripts against throwaway folders. Usage: tests/test.sh
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" CTX_ROOT="$T/ctx root"
unset CLAUDE_PROJECT_DIR CLAUDE_CONFIG_DIR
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

ln -sfn "$T/gone" "$P/.claude/skills/ux"                          # the skill moved: the broken link is repaired
link "$P" Design >/dev/null; ok test -d "$P/.claude/skills/ux"
rm "$CTX_ROOT/Design/.claude/skills/extra"

mkdir "$P/.claude/skills/mine"                                    # a real folder survives --sync
link --sync "$P" Web >/dev/null
ok test -d "$P/.claude/skills/mine"; ok test ! -L "$P/.claude/skills/ux"
ok test -d "$P/.claude/skills/vue"; ok test -f "$P/.claude/agents/rev.md"
has "$(list)" "Linked to this project: Web"

# MCP servers: a stub stands in for the claude CLI and edits the same file
mkdir "$T/bin"; cat > "$T/bin/claude" <<'S'
#!/usr/bin/env bash
f="$HOME/.claude.json"; [ -f "$f" ] || echo '{}' > "$f"
case "$2" in
  add-json) jq --arg p "$(pwd -P)" --arg n "$5" --argjson v "$6" '.projects[$p].mcpServers[$n]=$v' "$f";;
  remove) jq --arg p "$(pwd -P)" --arg n "$5" 'del(.projects[$p].mcpServers[$n])' "$f";;
esac > "$f.new" && mv "$f.new" "$f"
S
chmod +x "$T/bin/claude"; export PATH="$T/bin:$PATH"
servers() { jq -r --arg p "$(cd "$P" && pwd -P)" '.projects[$p].mcpServers | keys | join(",")' "$HOME/.claude.json"; }
mkdir -p "$CTX_ROOT/Media/.claude"
echo '{"mcpServers":{"img":{"command":"x","args":["a b"]},"pics":{"type":"http","url":"https://e.x/mcp"}}}' > "$CTX_ROOT/Media/.claude/mcp.json"
has "$(list)" "Not linked: Design, Media, Trip"
link --dry-run "$P" Media >/dev/null; ok test ! -e "$HOME/.claude.json"
link "$P" Media >/dev/null; ok test "$(servers)" = "img,pics"
has "$(list)" "Linked to this project: Media, Web"
(cd "$P" && claude mcp add-json --scope local own '{"command":"y"}')
link --sync "$P" Web >/dev/null; ok test "$(servers)" = "own"      # the user's own server survives --sync

# reading a context without linking it: descriptions, one skill, one of its files, and nothing outside the skill
read_ctx() { "$here/scripts/read-context.sh" "$@"; }
printf -- '---\nname: ux\ndescription: >-\n  Reviews a\n  flow.\nlicense: MIT\n---\nBODY\n' > "$T/lib/ux/SKILL.md"
mkdir "$T/lib/ux/refs"; echo REF > "$T/lib/ux/refs/a b.md"; echo SECRET > "$T/lib/secret"; ln -s "$T/lib/secret" "$T/lib/ux/leak"
printf -- '---\ndescription: "Vue rules"\n---\n' > "$T/lib/vue/SKILL.md"
ok test "$(read_ctx Design)" = "ux: Reviews a flow."
ok test "$(read_ctx Web)" = "vue: Vue rules"
has "$(read_ctx Design ux)" "BODY"; ok test "$(read_ctx Design ux "refs/a b.md")" = REF
for bad in "Design ux ../secret" "Design ux leak" "Design ../ux" ".. Design" "Design nope" "Nope"; do
  # shellcheck disable=SC2086
  if read_ctx $bad >/dev/null 2>&1; then echo "FAIL: read-context accepted '$bad'"; exit 1; fi
done

# placing new skills and plugins
place() { "$here/scripts/place-skill.sh" "$@"; }
refuse() { if "$@" >/dev/null 2>&1; then echo "FAIL: accepted: $*"; exit 1; fi; }
G="$HOME/.claude"; mkdir -p "$G/skills"
new_skill() { mkdir -p "$1"; echo "BODY" > "$1/SKILL.md"; }
has "$(read_ctx)" "Web: vue"; has "$(read_ctx)" "Design: ux"                                    # no argument: every skill name, by context
new_skill "$G/skills/old"; echo '{"model":"m","enabledPlugins":{"p@m":true,"off@m":false}}' > "$G/settings.json"
rm -f "$CTX_ROOT/.global"
if grep -q "Not sorted" <<<"$(list)"; then echo "FAIL: first run must not report existing skills"; exit 1; fi
ok test "$(xargs < "$CTX_ROOT/.global")" = "old p@m"
new_skill "$G/skills/fresh"; new_skill "$T/agents/npx"; ln -s "../../../agents/npx" "$G/skills/npx"
mkdir "$G/skills/not-a-skill"
jq '.enabledPlugins["q@m"]=true' "$G/settings.json" > "$T/s" && cp "$T/s" "$G/settings.json"
has "$(list)" "Not sorted yet: fresh, npx, q@m"
refuse place "$G/skills/fresh" Nope; ok test -d "$G/skills/fresh"
place "$G/skills/fresh" Design >/dev/null                          # real folder: moved to the library
ok test ! -e "$G/skills/fresh"; ok test -f "$G/skill-library/fresh/SKILL.md"; has "$(read_ctx Design fresh)" BODY
place "$G/skills/npx" Design >/dev/null                            # link: its target stays where its installer put it
ok test ! -L "$G/skills/npx"; ok test -f "$T/agents/npx/SKILL.md"; has "$(read_ctx Design npx)" BODY
place q@m Web >/dev/null                                           # plugin: off globally, on in the context
ok test "$(jq -c . "$G/settings.json")" = '{"model":"m","enabledPlugins":{"p@m":true,"off@m":false,"q@m":false}}'
ok test "$(jq -c .enabledPlugins "$CTX_ROOT/Web/.claude/settings.json")" = '{"q@m":true}'
new_skill "$T/dl/down"; place "$T/dl/down" Web >/dev/null          # download: copied
ok test -f "$T/dl/down/SKILL.md"; has "$(read_ctx Web down)" BODY
new_skill "$T/dl/fresh"; refuse place "$T/dl/fresh" Web            # same name already in the library
refuse place "$T/dl" Web; refuse place "$T/dl/nope" Web
new_skill "$G/skills/keep"; has "$(list)" "Not sorted yet: keep"
place --global "$G/skills/keep" >/dev/null; place --global q@m >/dev/null
ok test -f "$G/skills/keep/SKILL.md"; ok test "$(jq '.enabledPlugins["q@m"]' "$G/settings.json")" = true
if grep -q "Not sorted" <<<"$(list)"; then echo "FAIL: a skill kept global is reported again"; exit 1; fi
new_skill "$T/dl/glob"; place --global "$T/dl/glob" >/dev/null; ok test -f "$G/skills/glob/SKILL.md"
place "$G/skills/keep" Design >/dev/null; if grep -qx keep "$CTX_ROOT/.global"; then echo "FAIL: keep is no longer global"; exit 1; fi

if link "$HOME" Web 2>/dev/null; then echo "FAIL: linked into home"; exit 1; fi
if link "$P" Nope 2>/dev/null; then echo "FAIL: unknown context accepted"; exit 1; fi
echo "all tests passed"
