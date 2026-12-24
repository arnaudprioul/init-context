# init-context

A Claude Code plugin that loads the right skills for the task, and only those.

You group your skills into contexts: `Design`, `Web`, `SEO`, `Video`... Ask for a UX review and Claude picks `Design`. Ask for a marketing site and it picks `Web`. If the project does not have that context yet, Claude asks before adding it, so each project ends up with the contexts it uses and nothing else.

## Why use it

- **Claude uses your skills more often.** With 175 skills loaded at once, it opened a relevant one in 28 of 48 tasks. With only the right context linked: 47 of 48.
- **Sessions start lighter.** 18.1k tokens with no context linked, or 21.4k with four, against 24.9k with every skill loaded.
- **Skill descriptions stay whole.** Claude Code caps the skill list and shortens descriptions past that cap. Our 175 skills needed 34.4k tokens and were cut to 9.9k. Four contexts (22 skills) needed 6.1k and fit.
- **Small requests stay quiet.** Across 32 runs of simple requests such as "rename this title", the plugin never stepped in.
- **New skills land in the right place.** Claude reads a skill before installing it, looks for duplicates and suggests a context.
- **You stay in control.** Claude asks before it adds a context, and links stay on your machine.

The plugin itself costs about 450 tokens per session.

### What we measured

24 file-editing tasks and 8 simple requests, each run once per setup on Sonnet 5.6 and Opus 5.6:

| Setup | Relevant skill opened | Cost of the 48 task runs | Cost of the 16 simple runs |
|---|---|---|---|
| All 175 skills loaded, no plugin | 28 of 48 | $10.82 | $1.69 |
| Right context linked | 47 of 48 | $9.64 | $1.07 |
| Context not linked, read for this task only | 43 of 48 | $10.69 | $0.88 |

Before you rely on these numbers:

- "Relevant" means that the skill belongs to the context we expected. We did not grade the quality of the results.
- "Right context linked" is the best case: one context, chosen for the task.
- **This task only** reads more tokens than a linked context. Add the context if you will need it again.
- For quick questions that need no file, Claude often answers without opening any skill, with or without the plugin.
- With only a handful of skills, you have little to gain.

## Install

In a Claude Code session:

```
/plugin install init-context --marketplace arnaudprioul/init-context
```

Or from your shell:

```sh
claude plugin marketplace add arnaudprioul/init-context
claude plugin install init-context@init-context
```

This installs the skill and its hook together. It needs Claude Code 2.1.275 or later, `bash` and [`jq`](https://jqlang.org).

## How it works

1. When a session starts, a hook tells Claude which contexts exist and which ones the project already has.
2. You ask for something. Claude picks the matching context from what you mean, not from keywords.
3. If the project has it, Claude uses its skills. If not, you choose:
   - **Add to the project**: its skills, agents and plugins are linked in `.claude/`, and its MCP servers are added for this project only.
   - **This task only**: Claude reads the skills it needs and writes nothing.
   - **No**: Claude carries on without it.

Run the skill yourself (`/init-context`) to choose all the contexts of a project at once, or to remove some. You see a preview before anything is removed.

## Adding a skill

Ask Claude to install a skill, a plugin or an MCP server. It then:

1. Reads the content and its scripts, and tells you about network access, secrets or duplicates.
2. Suggests a context and says why. You can pick another one, create one, or keep it global.
3. Files it there once you agree, and offers to add that context to the project.

If the link leads to a full application instead of a skill, Claude says so and also asks which folder to install it in. Nothing is installed before you answer.

Installed something yourself with `npx skills add` or `/plugin install`? At the next session Claude notices the new global skill or plugin and offers to sort it. MCP servers you add yourself are not detected. What you keep global is remembered in `~/Contexts/.global`, and so is everything that was there before your first session with contexts.

## Contexts

A context is a folder in `~/Contexts`:

```
~/Contexts/
  Design/.claude/
    skills/          links to your skills
    agents/          links to your agents (optional)
    settings.json    {"enabledPlugins": {"name@marketplace": true}} (optional)
    mcp.json         {"mcpServers": {"name": {...}}} (optional)
  Web/.claude/
    ...
```

No contexts yet? Run the skill and Claude will suggest a grouping of the skills you already have. This repository ships no skills of its own besides `init-context`.

To keep contexts somewhere else, set `CTX_ROOT` in `~/.claude/settings.json`, using an absolute path:

```json
{ "env": { "CTX_ROOT": "/Users/me/my-contexts" } }
```

## Good to know

- Skills are linked, never copied. Edit one and every project gets the change.
- Add `.claude/skills/` and `.claude/agents/` to your `.gitignore`: the links only work on your machine.
- Newly enabled plugins need `/reload-plugins`.
- The first time a project gets a context, its skills appear as `/commands` from the next session. Claude can already follow them in the current one.
- When a context gains a skill, Claude offers it again to the projects that use it.
- MCP servers are added at local scope: they stay on your machine and never touch the repository. They connect from the next session.
- Contexts cannot be linked into your home folder, because that would load them everywhere.

## Development

Clone the repository and link it into your personal skills. Claude Code then loads the skill and the hook from your working copy:

```sh
git clone https://github.com/arnaudprioul/init-context.git
ln -s "$PWD/init-context" ~/.claude/skills/init-context
init-context/tests/test.sh
```

## License

MIT
