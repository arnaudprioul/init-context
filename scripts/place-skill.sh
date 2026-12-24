#!/usr/bin/env bash
# Puts a new skill or plugin in a context, or records that it stays global.
# Usage: place-skill.sh <skill_dir | plugin@marketplace> <Context>
#        place-skill.sh --global <skill_dir | plugin@marketplace>
# A skill found in the global folder is moved to the library (if it is a link, its target stays in place);
# from anywhere else it is copied. Nothing is ever overwritten.
set -euo pipefail
CTX_ROOT="${CTX_ROOT:-$HOME/Contexts}"
config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"; library="$config/skill-library"; known="$CTX_ROOT/.global"
fail() { echo "ERROR $1" >&2; exit 1; }
[ $# = 2 ] || { echo "usage: $0 <skill_dir | plugin@marketplace> <Context>  |  $0 --global <skill_dir | plugin@marketplace>" >&2; exit 2; }
command -v jq >/dev/null || fail "jq is required"
if [ "$1" = --global ]; then what="$2"; ctx=""; else what="$1"; ctx="$2"; fi
if [ -n "$ctx" ]; then
  case "$ctx" in */*|.*) fail "invalid context: $ctx";; esac
  [ -d "$CTX_ROOT/$ctx" ] || fail "unknown context: $ctx"
fi

enable() { # settings_file plugin true|false. Written in place: the file may be a link
  [ -f "$1" ] || { mkdir -p "$(dirname "$1")"; echo '{}' > "$1"; }
  local new; new="$(jq --arg p "$2" --argjson v "$3" '.enabledPlugins[$p] = $v' "$1")"
  printf '%s\n' "$new" > "$1"
}
remember() { # name kept global or not
  mkdir -p "$CTX_ROOT"; touch "$known"
  local rest; rest="$(grep -vxF -- "$1" "$known" || true)"
  { [ -z "$rest" ] || printf '%s\n' "$rest"; [ -n "$ctx" ] || printf '%s\n' "$1"; } > "$known"
}

if [ ! -d "$what" ] && [[ "$what" =~ ^[^/@]+@[^/@]+$ ]]; then
  if [ -n "$ctx" ]; then
    enable "$CTX_ROOT/$ctx/.claude/settings.json" "$what" true
    enable "$config/settings.json" "$what" false
  else
    enable "$config/settings.json" "$what" true
  fi
  remember "$what"; echo "placed     $what  (${ctx:-global})"; exit 0
fi

[ -f "$what/SKILL.md" ] || fail "no SKILL.md in $what"
parent="$(cd "$(dirname "$what")" && pwd -P)"; name="$(basename "$what")"; src="$parent/$name"
case "$name" in .*) fail "invalid skill name: $name";; esac
global="$(cd "$config/skills" 2>/dev/null && pwd -P || echo "$config/skills")"
lib="$(cd "$library" 2>/dev/null && pwd -P || echo "$library")"

if [ -z "$ctx" ]; then
  if [ "$parent" != "$global" ]; then
    [ ! -e "$global/$name" ] && [ ! -L "$global/$name" ] || fail "$name already exists in $global"
    mkdir -p "$global"; cp -R "$src" "$global/$name"
  fi
  remember "$name"; echo "placed     $name  (global)"; exit 0
fi

link="$CTX_ROOT/$ctx/.claude/skills/$name"
[ ! -e "$link" ] && [ ! -L "$link" ] || fail "$name already exists in $ctx"
if [ "$parent" = "$global" ] && [ -L "$src" ]; then target="$(cd "$src" && pwd -P)"
elif [ "$parent" = "$lib" ]; then target="$src"
else
  target="$lib/$name"
  [ ! -e "$target" ] && [ ! -L "$target" ] || fail "$name already exists in $lib"
fi
mkdir -p "$(dirname "$link")" "$library"
if [ "$parent" = "$global" ]; then
  if [ -L "$src" ]; then rm "$src"; else mv "$src" "$target"; fi
elif [ "$parent" != "$lib" ]; then cp -R "$src" "$target"; fi
ln -s "$target" "$link"
remember "$name"; echo "placed     $name  ($ctx)"
