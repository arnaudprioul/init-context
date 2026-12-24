#!/usr/bin/env bash
# SessionStart hook: tells Claude which contexts exist and which are already linked to the project.
# Its stdout is added to Claude's context. Usage: list-contexts.sh [project_dir]
set -uo pipefail
CTX_ROOT="${CTX_ROOT:-$HOME/Contexts}"
proj="${1:-${CLAUDE_PROJECT_DIR:-$PWD}}"

plugins() { # enabled plugins of a settings file, one per line
  [ -f "$1" ] && jq -r '(.enabledPlugins // {}) | to_entries[] | select(.value == true) | .key' "$1" 2>/dev/null
}

linked=""; missing=""
project_plugins="$(plugins "$proj/.claude/settings.json")"
real="$(cd "$proj" 2>/dev/null && pwd -P)"
project_mcp="$(jq -r --arg p "$real" '.projects[$p].mcpServers // {} | keys[]' "${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json" 2>/dev/null)"
for dir in "$CTX_ROOT"/*/; do
  [ -d "$dir" ] || continue
  name="${dir%/}"; name="${name##*/}"; found=0; ok=1
  for item in "$dir.claude/skills"/* "$dir.claude/agents"/*; do
    [ -e "$item" ] || continue
    found=1
    [ -e "$proj/.claude/${item#"$dir.claude/"}" ] || ok=0
  done
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    found=1
    grep -qxF -- "$p" <<<"$project_plugins" || ok=0
  done <<<"$(plugins "$dir.claude/settings.json")"
  if [ -f "$dir.claude/mcp.json" ]; then
    while IFS= read -r m; do
      [ -n "$m" ] || continue
      found=1
      grep -qxF -- "$m" <<<"$project_mcp" || ok=0
    done <<<"$(jq -r '.mcpServers // {} | keys[]' "$dir.claude/mcp.json" 2>/dev/null)"
  fi
  [ "$found" = 1 ] || continue
  if [ "$ok" = 1 ]; then linked="$linked, $name"; else missing="$missing, $name"; fi
done

if [ -z "$linked$missing" ]; then
  echo "init-context: no context in $CTX_ROOT yet. Do not bring it up; if the user asks for contexts, use the init-context skill to create the first ones."
  exit 0
fi

# Global skills and plugins that nobody sorted. Those present on the first run are taken as they are.
config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"; known="$CTX_ROOT/.global"
globals() {
  for f in "$config/skills"/*/SKILL.md; do
    [ -f "$f" ] || continue
    f="${f%/SKILL.md}"; [ "${f##*/}" = init-context ] || echo "${f##*/}"
  done
  plugins "$config/settings.json" | grep -v '^init-context@'
}
unsorted=""
if [ -e "$known" ]; then
  while IFS= read -r g; do
    [ -n "$g" ] && ! grep -qxF -- "$g" "$known" && unsorted="$unsorted, $g"
  done <<<"$(globals)"
else
  globals > "$known" 2>/dev/null
fi

linked="${linked#, }"; missing="${missing#, }"
cat <<TXT
init-context: the user's skills are grouped into contexts in $CTX_ROOT.
Linked to this project: ${linked:-none}
Not linked: ${missing:-none}
Before starting a task, pick the context(s) it needs from its meaning (UX or UI work: a design context; coding a marketing site: a web context).
- Linked: use its skills.
- Not linked: apply "Automatic mode" of the init-context skill before starting. It asks the user whether to add the context.
- No match, or a trivial request: carry on and say nothing about contexts.
- Asked to install a skill, plugin, MCP server or standalone app (not a project dependency): apply "Placing a new skill" of the init-context skill first.
TXT
[ -z "$unsorted" ] || echo "Not sorted yet: ${unsorted#, }. They load in every project. End your first reply of the session, even to a trivial request, with one line naming them and offering to sort them (\"Placing a new skill\"). Do not repeat it."
exit 0
