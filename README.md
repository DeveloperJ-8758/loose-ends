
<p align="center">
<pre align="center">
    __                                           __    
   / /___  ____  ________        ___  ____  ____/ /____
  / / __ \/ __ \/ ___/ _ \______/ _ \/ __ \/ __  / ___/
 / / /_/ / /_/ (__  )  __/_____/  __/ / / / /_/ (__  ) 
/_/\____/\____/____/\___/      \___/_/ /_/\__,_/____/  
</pre>
</p>

<p align="center">
  <strong>Stop losing track of work in AI-assisted development.</strong>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/version-1.1.0-green" alt="Version">
  <img src="https://img.shields.io/badge/Claude%20Code-Plugin-7c3aed" alt="Claude Code Plugin">
  <img src="https://img.shields.io/badge/eval-34%2F36-brightgreen" alt="Eval Score">
</p>

---

## The Problem

When you're building with AI-assisted development, things fall through the cracks:

- **The AI doesn't track your tasks.** You ask Claude to build a feature, report a bug mid-conversation, then start something else — and none of it is recorded anywhere.
- **Context vanishes.** Long chat histories bury what was done, what's half-finished, and what was never started. Start a new session and it's all gone.
- **You lose the thread.** Was that bug ever fixed? Did the refactor finish? What were the acceptance criteria? Nobody knows — it was 300 messages ago.

**loose-ends** fixes this. It gives Claude a persistent backlog board (powered by [Backlog.md](https://github.com/MrLesk/Backlog.md)) to track every task, bug, and decision — across sessions, across context resets, across conversations.

Nothing gets lost. Every loose end gets tied up.

## How It Works

When you talk to Claude with loose-ends installed, it automatically:

| You say... | Claude does... |
|---|---|
| "Add a dark mode toggle" | Creates a backlog task with description + acceptance criteria |
| "The search API returns 500 on unicode" | Logs a bug immediately — even mid-task |
| "Where did we leave off?" | Loads the board and reports what's in progress |
| "That auth flow is done, tests pass" | Verifies acceptance criteria, then marks it Done |
| "Break this into smaller tasks" | Decomposes into session-sized subtasks |

## Demo

<p align="center">
  <img src="backlog.gif" alt="loose-ends in action" width="800">
</p>

**You ask Claude to build a feature:**

```
> Add a dark mode toggle to the settings page

Creating a backlog task...

$ backlog task create "Add dark mode toggle to settings page" \
    -d "User requested dark mode support. Needs theme toggle + persistence." \
    --ac "Toggle visible on settings page" \
    --ac "Theme persists across sessions" \
    --ac "No FOUC on page load"

Task created. Moving to In Progress.
```

**A bug surfaces mid-conversation:**

```
> Also, I noticed the login page has a CSS glitch on mobile

Logging this bug before it gets lost.

$ backlog task create "BUG: Login page CSS glitch on mobile" \
    -l bug --priority high \
    -d "CSS layout breaks on mobile viewport. Noticed during settings work."

Bug tracked. Continuing with dark mode implementation.
```

**Next session — nothing is lost:**

```
> Hey, where did we leave off?

$ backlog board

┌─────────┬──────────────────────────────────────┬──────┐
│ To Do   │ In Progress                          │ Done │
├─────────┼──────────────────────────────────────┼──────┤
│         │ Add dark mode toggle to settings     │      │
│         │   ├── AC: Toggle visible ✓           │      │
│         │   ├── AC: Theme persists ✗           │      │
│         │   └── AC: No FOUC ✗                  │      │
├─────────┼──────────────────────────────────────┼──────┤
│ BUG:    │                                      │      │
│ Login   │                                      │      │
│ CSS     │                                      │      │
│ glitch  │                                      │      │
└─────────┴──────────────────────────────────────┴──────┘

Dark mode toggle is in progress — 1 of 3 acceptance criteria met.
One open bug: login page CSS glitch on mobile (high priority).
```

## Install

```
/plugin marketplace add DeveloperJ-8758/loose-ends
/plugin install loose-ends@loose-ends
```

Restart Claude Code. The skill activates automatically.

**Prerequisite:** Install [Backlog.md](https://github.com/MrLesk/Backlog.md) on your machine:
```bash
npm i -g backlog.md
```
That's the only manual step. A `SessionStart` hook handles `backlog init` for you — see [Zero-config auto-setup](#zero-config-auto-setup) below.

**Manual install (no plugin):** copy `skills/loose-ends/` into `~/.claude/skills/`.

## Zero-config auto-setup

Once installed, the plugin initializes Backlog.md **automatically** the first time you open
Claude Code in a repo — no wizard, no prompts. A `SessionStart` hook runs
[`auto-setup.sh`](skills/loose-ends/scripts/auto-setup.sh), which:

1. Checks Backlog.md is installed and you're inside a git repo (skips otherwise)
2. Skips repos that are already initialized — fast and silent
3. Runs `backlog init --defaults`, disables remote ops, and seeds a demo task
4. Keeps it private: adds `backlog/` to `.git/info/exclude` and leaves `CLAUDE.md` alone

It only ever touches **git repositories**, so it never pollutes `/tmp` or your home directory.

**Opt out** when you don't want a repo tracked:

```bash
touch .loose-ends-ignore          # per repo
export LOOSE_ENDS_NO_AUTOINIT=1   # globally (add to your shell profile)
```

### Private by default

Your backlog is **your own record** of what you did and how. On a team or client repo it
should never land in a commit, so loose-ends keeps it out of git without touching the
project: `backlog/` goes into `.git/info/exclude` (local to your clone, never committed),
and Backlog.md is told not to write into `CLAUDE.md`. After setup, `git status` is clean.

Set up a repo before this existed? Run `bash skills/loose-ends/scripts/setup-tracker.sh`
there once: it hides the folder and offers to remove the block an earlier init added to
`CLAUDE.md`.

**Share the backlog with your team instead** — opt in, then commit `backlog/` as usual:

```bash
touch .loose-ends-shared          # per repo (commit this file)
export LOOSE_ENDS_SHARED=1        # globally
```

**Backfill existing repos** in one shot:

```bash
# preview first
bash skills/loose-ends/scripts/setup-all-projects.sh --dry-run ~/code
# then run it
bash skills/loose-ends/scripts/setup-all-projects.sh ~/code ~/work
```

Want custom config (task prefix, Definition of Done, web port)? Run the interactive
`backlog init` yourself, or `backlog config` afterward. See the
[setup guide](skills/loose-ends/references/setup.md).

## Features

- **Zero-config auto-setup** — a SessionStart hook initializes Backlog.md the first time you open a repo. No wizard, no prompts
- **Private by default** — your backlog stays out of git and the project's files stay untouched; sharing with a team is one opt-in away
- **Auto-detects intent** — feature request, bug report, status check, task completion, decomposition
- **Logs bugs immediately** — even mid-task, even mid-sentence. The core guarantee: open issues never evaporate
- **Session continuity** — loads board state at every session start so context is reloaded, not guessed
- **Acceptance criteria** — every task gets observable, verifiable criteria. Tasks aren't "done" until they're met
- **Task decomposition** — breaks large features into session-sized subtasks
- **Single source of truth** — all state lives in Backlog.md, readable by humans and machines

## Triggers

The skill activates on prompts like:
`"track this"` · `"add a task"` · `"log a bug"` · `"mark done"` · `"what's left"` · `"where did we leave off"` · `"plan this work"` · `"show the board"` · `"what's pending"`

---

<details>
<summary><strong>Development: the skill-improver harness</strong></summary>

### How This Skill Was Built

The rest of this repo is the **skill-improver**: a self-improving loop for Claude Code skills, inspired by Karpathy's "auto-research" concept. An autonomous agent iteratively modifies a skill file, tests against binary assertions, commits improvements, and rolls back regressions — until the skill reaches a target score.

It was used to harden the loose-ends skill itself (32/36 → 34/36 on its eval).

### Quick Start

```bash
# 1. Scaffold eval for any skill
bash src/skill-improver/scaffold-eval.sh /path/to/my-skill/SKILL.md

# 2. Edit eval/eval.json — add test queries + binary assertions

# 3. Run the loop
/skill-improver target=/path/to/my-skill/SKILL.md
```

### How the Loop Works

```
START → Compute baseline score (0–100%)
        ↓
     LOOP:
        ├─ Analyze failing assertions
        ├─ Generate one targeted change to SKILL.md
        ├─ Save change and test all queries
        ├─ Compute new score
        ├─ Score improved? ─→ git commit ✓
        │
        └─ Score dropped? ─→ git checkout (rollback)
        ↓
     Perfect score (100%) or Ctrl+C to stop
```

### Assertion Types

All assertions are **binary** and **mechanically verifiable**:
- **Text checks:** `contains`, `not_contains`, `regex_match`, `starts_with`, `ends_with`
- **Count checks:** `min_words`, `max_words`, `min_lines`, `max_lines`, `line_count_equals`
- **Structural checks:** `has_code_block`, `has_heading`, `has_numbered_list`, `has_bullet_list`

See [assertion-types.md](.claude/skills/skill-improver/references/assertion-types.md) and [eval-format.md](.claude/skills/skill-improver/references/eval-format.md) for full reference.

### Project Structure

```
loose-ends/
├── skills/loose-ends/                     THE PUBLISHED SKILL
│   ├── SKILL.md                           Skill definition + triggers
│   ├── references/setup.md                Backlog.md setup guide
│   └── eval/                              Binary-assertion eval
│
├── src/skill-improver/                    DEVELOPMENT HARNESS
│   ├── scaffold-eval.sh                   Generates starter eval.json
│   ├── check-assertions.sh                Evaluates assertions
│   ├── eval-schema.json                   JSON schema for eval files
│   └── test-check-assertions.sh           Unit tests
│
└── .claude/skills/skill-improver/
    ├── SKILL.md                           Skill-improver definition
    └── references/                        Docs
```

</details>

## License

[MIT](LICENSE)
