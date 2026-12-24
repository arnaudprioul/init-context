# init-context

A Claude Code plugin that loads the right skills for the task, and only those.

You group your skills into contexts: `Design`, `Web`, `SEO`, `Video`... Ask for a UX review and Claude picks `Design`. Ask for a marketing site and it picks `Web`. If the project does not have that context yet, Claude asks before adding it, so each project ends up with the contexts it uses and nothing else.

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
