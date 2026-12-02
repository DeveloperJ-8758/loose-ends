# Setup — Backlog.md + loose-ends skill

## Auto-setup (default when installed as a plugin)

When loose-ends is installed as a plugin, a `SessionStart` hook runs
[`scripts/auto-setup.sh`](../scripts/auto-setup.sh) on every session start. The first time
you open Claude Code in a git repo, it silently runs `backlog init --defaults`, disables
remote operations, and seeds a demo task. Already-initialized repos are skipped instantly.

## Private by default

loose-ends treats the backlog as **your own record**: what you did in this repo and how.
In a team or client repository it must not show up in anyone else's `git status`, so by
default every setup path (the hook, `setup-tracker.sh`, `setup-all-projects.sh`, and the
skill itself):

- runs `backlog init` with `--agent-instructions none`, so the project's `CLAUDE.md` is
  not modified (the skill already carries that guidance);
- adds `backlog/` to `.git/info/exclude`, a local-only ignore file that is never
  committed, so the project's `.gitignore` is not touched either.

After setup, `git status` shows nothing from loose-ends or Backlog.md.

**Already set up before this existed?** Run `bash scripts/setup-tracker.sh` in the repo.
It hides the existing `backlog/` folder and offers to remove the Backlog.md block that an
earlier init appended to `CLAUDE.md` (only if that block was never committed).

**Want to share the backlog with your team instead?** Opt in:

```bash
touch .loose-ends-shared          # per repo (commit this file)
export LOOSE_ENDS_SHARED=1        # globally
```

In shared mode nothing is excluded, `backlog init` writes its agent instructions to
`CLAUDE.md`, and you commit `backlog/` like any other project file. A repo where
`backlog/` is already tracked by git is always left alone.

Guards: it only acts inside a git work tree and only when `backlog` is installed.

Opt out:
```bash
touch .loose-ends-ignore          # per repo
export LOOSE_ENDS_NO_AUTOINIT=1   # globally
```

Backfill existing repos in bulk with [`scripts/setup-all-projects.sh`](../scripts/setup-all-projects.sh):
```bash
bash scripts/setup-all-projects.sh --dry-run ~/code   # preview
bash scripts/setup-all-projects.sh ~/code ~/work       # run
```

The sections below cover the underlying manual steps and advanced configuration. Confirm
with the user before running anything that initializes a repo or edits their config.

## 1. Install Backlog.md (once per machine)

```bash
npm i -g backlog.md      # or: bun add -g backlog.md   |   brew install backlog-md
backlog --version
```

## 2. Initialize in the repo (once per project)

### Quick setup (recommended — what the skill runs for you)

The loose-ends skill detects an uninitialized repo and runs this one-shot, **no prompts**:

```bash
cd /path/to/repo
backlog init "$(basename "$PWD")" --defaults \
  --agent-instructions none --integration-mode cli --zero-padded-ids 2
backlog config set remoteOperations false   # silences the no-remote warning
echo 'backlog/' >> "$(git rev-parse --git-path info/exclude)"   # keep it private
```

(Shared mode: use `--agent-instructions claude` and skip the last line.)

Add `--no-git` for non-code / local-only projects. The `--defaults` flag accepts sensible
values for every advanced setting; tweak any of them later with `backlog config set <key>`.

### Interactive setup (for custom config)

If you want a custom task prefix, Definition of Done defaults, web UI port, or MCP
integration, run the wizard instead and answer the prompts:

```bash
backlog init "Project Name"
```

The wizard asks how to connect AI tools. Choose **MCP connector** to auto-configure
Claude Code, or **CLI instructions** if you prefer the agent to call
`backlog instructions overview` itself. Init writes the agent instructions automatically,
so you usually do not need step 4's manual hook. Advanced settings (Definition of Done — see
§5, web UI port, ID padding, git workflow) are configured here too.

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

## 4. CLAUDE.md hook (shared mode only, and only if you added the MCP manually)

In private mode skip this step: it changes a file the project tracks.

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