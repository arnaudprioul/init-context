#!/usr/bin/env bash
# Usage: link-contexts.sh [--sync] [--dry-run] <project_dir> <Context> [<Context>...]
# Links the skills and agents, and enables the plugins, of the chosen contexts in <project_dir>/.claude/.
# --sync    : also removes skill/agent links and plugins that do not come from the chosen contexts
#             (symlinks only, never a real file or folder).
# --dry-run : prints what would be done, changes nothing.
set -euo pipefail
CTX_ROOT="${CTX_ROOT:-$HOME/Contexts}"
SYNC=0; DRY=0
while [ $# -gt 0 ]; do case "$1" in --sync) SYNC=1; shift;; --dry-run) DRY=1; shift;; *) break;; esac; done
[ $# -ge 2 ] || { echo "usage: $0 [--sync] [--dry-run] <project_dir> <Context>..." >&2; exit 2; }
command -v jq >/dev/null || { echo "ERROR jq is required" >&2; exit 1; }
proj="$(cd "$1" && pwd -P)"; shift
[ "$proj" != "$(cd "$HOME" && pwd -P)" ] || { echo "ERROR $proj is the home folder: linking there would make the contexts global" >&2; exit 1; }
for ctx in "$@"; do [ -d "$CTX_ROOT/$ctx" ] || { echo "ERROR unknown context: $ctx" >&2; exit 1; }; done

run() { if [ "$DRY" = 1 ]; then echo "  (dry-run) $*"; else "$@"; fi; }
settings="$proj/.claude/settings.json"
run mkdir -p "$proj/.claude"
[ -f "$settings" ] || run sh -c "echo '{}' > '$settings'"

wanted=""; wanted_plugins="{}"
for ctx in "$@"; do
  dir="$CTX_ROOT/$ctx/.claude"
  for kind in skills agents; do
    for s in "$dir/$kind"/*; do
      [ -e "$s" ] || continue
      name="$(basename "$s")"; dest="$proj/.claude/$kind/$name"
      target="$(readlink "$s" || echo "$s")"
      case "$target" in /*) ;; *) target="$s";; esac  # a relative link only resolves from the context
      wanted="$wanted $kind/$name "
      if [ -L "$dest" ]; then echo "already    $kind/$name"
      elif [ -e "$dest" ]; then echo "SKIPPED    $kind/$name (a real file already exists, not a link)"
      else run mkdir -p "$proj/.claude/$kind"; run ln -s "$target" "$dest"; echo "linked     $kind/$name  ($ctx)"; fi
    done
  done
  if [ -f "$dir/settings.json" ]; then
    p="$(jq -c '(.enabledPlugins // {}) | with_entries(select(.value == true))' "$dir/settings.json")"
    wanted_plugins="$(jq -nc --argjson a "$wanted_plugins" --argjson b "$p" '$a + $b')"
  fi
done

if [ "$SYNC" = 1 ]; then
  for kind in skills agents; do
    for dest in "$proj/.claude/$kind"/*; do
      [ -L "$dest" ] || continue
      name="$(basename "$dest")"
      case "$wanted" in *" $kind/$name "*) ;; *) run rm "$dest"; echo "removed    $kind/$name";; esac
    done
  done
fi

if [ -f "$settings" ]; then
  if [ "$SYNC" = 1 ]; then
    filter='.enabledPlugins = $p'
    jq -r --argjson p "$wanted_plugins" '(.enabledPlugins // {}) | keys[] | select($p[.] == null)' "$settings" | sed 's/^/plugin removed  /'
  else
    filter='.enabledPlugins = ((.enabledPlugins // {}) + $p)'
  fi
  [ "$wanted_plugins" != "{}" ] && echo "plugins    $(jq -r 'keys | join(", ")' <<<"$wanted_plugins")"
  if [ "$DRY" = 0 ]; then
    tmp="$(mktemp)"; jq --argjson p "$wanted_plugins" "$filter" "$settings" > "$tmp" && mv "$tmp" "$settings"
  fi
fi
exit 0
