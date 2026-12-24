---
name: init-context
description: Brings the right skill contexts (Design, Web, SEO...) into the current project. Use when a task calls for a context the project does not have yet (UX/UI, marketing site, SEO, video...), or when the user types /init-context or asks to add, change, create or clean up a project's contexts.
allowed-tools: Bash("${CLAUDE_SKILL_DIR}/scripts/read-context.sh" *) Bash("${CLAUDE_SKILL_DIR}/scripts/list-contexts.sh" *)
---

# init-context

A context is a folder `<root>/<Name>/.claude/` holding `skills/`, `agents/`, a `settings.json` (`enabledPlugins`)
and an `mcp.json` (`mcpServers`).
The root is `$CTX_ROOT`, or `~/Contexts` when unset. Talk to the user in their own language.

The session-start hook gives the linked and unlinked contexts. To refresh that list, or if it is missing:
`"${CLAUDE_SKILL_DIR}/scripts/list-contexts.sh" "<project>"`

## Automatic mode: a task needs a context that is not linked

1. Pick the fewest contexts that cover the task, usually one. Judge by meaning, not keywords.
   If a name is not enough to decide, look at what it holds:
   `"${CLAUDE_SKILL_DIR}/scripts/read-context.sh" <Name>`
2. Ask once with `AskUserQuestion`, naming the context and why this task needs it:
   - **Add to the project** (recommended): linked for this and later sessions.
   - **This task only**: nothing is written to the project.
   - **No**: carry on without it.
3. Apply the answer:
   - **Add**: run `"${CLAUDE_SKILL_DIR}/scripts/link-contexts.sh" "<project>" <Name>...`, then do the *After linking* checks.
   - **This task only**: list the skills of the context, then read and follow the ones the task needs, usually one or two.
     Run each command on its own, exactly like this: these are already allowed, other ways to read those files are not.
     `"${CLAUDE_SKILL_DIR}/scripts/read-context.sh" <Name>`
     `"${CLAUDE_SKILL_DIR}/scripts/read-context.sh" <Name> <skill>`
     `"${CLAUDE_SKILL_DIR}/scripts/read-context.sh" <Name> <skill> <file it refers to>`
   - **No**: do not ask again for this context in this session.
4. Do the task the user asked for.

If the user cannot be asked (non-interactive run, subagent), use **This task only**.
If the current folder is a parent of several projects, link into the project the task is about, never the parent.

## Manual mode: `/init-context`

1. Ask which contexts the project should have, with `AskUserQuestion` and `multiSelect: true`
   (4 options per question, 4 questions at most, grouped by theme). Say which ones are linked already and
   recommend those that fit the project's stack and README.
2. Preview: `"${CLAUDE_SKILL_DIR}/scripts/link-contexts.sh" --sync --dry-run "<project>" <Name>...`
3. `--sync` removes links, plugins and context MCP servers that do not come from the chosen contexts. If the preview shows
   `removed` or `plugin removed` lines, show them and get the user's agreement first.
4. Run the same command without `--dry-run`, then do the *After linking* checks.

## After linking

- Linked skills load in the current session only if `.claude/skills/` existed when it started. If the Skill tool answers
  `Unknown skill`, read `.claude/skills/<skill>/SKILL.md` and follow it; the skill loads normally from the next session.
- If the output has a `plugins` line, ask the user to type `/reload-plugins`. New agents may need a restart.
- If the output has `linked mcp/` lines, those servers connect from the next session.
- In a git repository, check that the links stay out of git: `git check-ignore -q .claude/skills`.
  If they are not ignored, tell the user; the links point to paths that only exist on their machine.
- Report what was linked and any `SKIPPED` line.

## MCP servers

A server defined at user scope loads in every project. To load it only through a context, move its definition to
`<root>/<Name>/.claude/mcp.json`, then run `claude mcp remove --scope user <server>`. Ask the user first.
Keep secrets out of that file: use `${VAR}` references.

## Creating a context

When the user has no context, or asks for a new one:

1. List their skills in `~/.claude/skills/` and propose a grouping by theme. Let them correct it.
2. Create `<root>/<Name>/.claude/skills/` and symlink each skill into it, using absolute paths.
3. A skill left in `~/.claude/skills/` still loads everywhere. To load it only through its context, its folder has to
   move elsewhere, for example `~/.claude/skill-library/`. Move only what the user agreed to.

Always link skills, never copy them.
