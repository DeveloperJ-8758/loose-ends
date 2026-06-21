# Setup — Backlog.md + loose-ends skill

One-time per machine and per repo. Confirm with the user before running anything that
initializes a repo or edits their config.

## 1. Install Backlog.md (once per machine)

```bash
npm i -g backlog.md      # or: bun add -g backlog.md   |   brew install backlog-md
backlog --version
```

## 2. Initialize in the repo (once per project)

```bash
cd /path/to/repo
backlog init "Project Name"      # add --no-git for non-code / local-only projects
```

The init wizard asks how to connect AI tools. Choose **MCP connector** to auto-configure
Claude Code (recommended for this skill), or **CLI instructions** if you prefer the agent
to call `backlog instructions overview` itself. Init also writes the agent instructions
automatically, so you usually do not need step 4's manual hook.

The wizard also offers advanced settings — this is where you set **Definition of Done**
defaults (see §5), web UI port, ID padding, and git workflow options.

## 3. Wire the MCP into Claude Code (if you skipped MCP during init)

```bash
claude mcp add backlog --scope user -- backlog mcp start
```

Use the server name `backlog` everywhere; it auto-detects the current project and returns
`backlog://init-required` when a directory is not initialized. Verify with `/mcp` inside
Claude Code. For other agents: `codex mcp add backlog -- backlog mcp start`,
`gemini mcp add backlog -s user backlog mcp start`.

If your setup can't set the MCP working directory, configure it manually with
`BACKLOG_CWD=/absolute/path/to/repo` (or args `["mcp","start","--cwd","/abs/path"]`).

## 4. CLAUDE.md hook (only needed if you added the MCP manually)

`backlog init` adds agent instructions for you. If you wired the MCP by hand instead,
add this to the repo's `CLAUDE.md` so every session is anchored:

```markdown
## Task tracking (Backlog.md + loose-ends skill)
This repo uses Backlog.md as the single source of truth for tasks, bugs, and features.
- At the start of every session, read `backlog://workflow/overview` (MCP) — or run
  `backlog instructions overview` — then run `backlog board` to load current state.
- Manage all work through Backlog.md commands/MCP. Never hand-edit files under backlog/.
- Follow the loose-ends skill: a task for every piece of work, a bug-labelled task the
  moment any issue is found, honest status, and Done only when acceptance criteria and the
  Definition of Done are met.
```

## 5. Definition of Done defaults (recommended)

Set project-wide DoD items so every new task carries the same completion bar. Easiest via
`backlog config` (interactive) or in the web UI (Settings → Definition of Done Defaults),
or by editing the project config file:

```yaml
# backlog.config.yml  (or backlog/config.yml)
definition_of_done:
  - Tests pass
  - Documentation updated
  - No regressions introduced
```

Per task you can add more with `--dod "..."` or disable defaults with `--no-dod-defaults`.

## 6. Installing the skill itself

Drop the `loose-ends/` folder into your Claude Code skills directory for the relevant
profile (e.g. `~/.claude/skills/loose-ends/`, or the `skills/` folder under the
`CLAUDE_CONFIG_DIR` you use for that account). Keep it in whichever profile — personal or
work — should have it; symlink it into both if you want it shared.

## Daily use (no setup)

```bash
backlog board                 # terminal Kanban
backlog browser               # web UI (default http://localhost:6420)
backlog task list --plain     # machine-readable list for the agent
backlog search "solr"         # fuzzy search tasks, docs, decisions
backlog board export status.md   # shareable markdown snapshot
```