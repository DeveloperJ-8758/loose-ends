#!/usr/bin/env bash
# setup-tracker.sh — bootstrap Backlog.md + the loose-ends discipline in a repo.
# Idempotent and conservative: it checks before changing anything and asks before
# initializing a repo or editing config. Run it from inside the target repo.
#
#   bash setup-tracker.sh              # interactive
#   bash setup-tracker.sh --yes        # assume yes to safe prompts
set -euo pipefail

ASSUME_YES="${1:-}"
ask() { # ask "question" -> returns 0 for yes
  [ "$ASSUME_YES" = "--yes" ] && return 0
  read -r -p "$1 [y/N] " a; [[ "$a" =~ ^[Yy]$ ]]
}
say() { printf '\033[36m• %s\033[0m\n' "$1"; }
warn() { printf '\033[33m! %s\033[0m\n' "$1"; }

# 1. Backlog.md present?
if ! command -v backlog >/dev/null 2>&1; then
  warn "Backlog.md is not installed."
  if command -v npm >/dev/null 2>&1 && ask "Install it now with: npm i -g backlog.md ?"; then
    npm i -g backlog.md
  else
    echo "Install it manually (npm i -g backlog.md | bun add -g backlog.md | brew install backlog-md) and re-run."
    exit 1
  fi
fi
say "Backlog.md $(backlog --version 2>/dev/null || echo '(version unknown)')"

# 2. Initialized in this repo?
if backlog board >/dev/null 2>&1; then
  say "Repo already initialized for Backlog.md."
else
  if ask "This repo isn't initialized. Run 'backlog init' now (non-interactive defaults)?"; then
    proj="$(basename "$PWD")"
    backlog init "$proj" --defaults \
      --agent-instructions claude --integration-mode cli --zero-padded-ids 2
    backlog config set remoteOperations false 2>/dev/null || true
    say "Initialized with defaults. Run 'backlog config' to customize."
    if ask "Seed a demo 'Welcome' task so the board isn't empty?"; then
      backlog task create "Welcome to your backlog board" \
        -d "Demo task from the loose-ends skill. Run 'backlog board' (Kanban) or 'backlog browser' (web UI). Delete this when you start real work." \
        --ac "Explored the board" --ac "Understood the task workflow"
    fi
  else
    echo "Skipping init. Nothing else to do until the repo is initialized."
    exit 0
  fi
fi

# 3. MCP wired into Claude Code?
if command -v claude >/dev/null 2>&1; then
  if claude mcp list 2>/dev/null | grep -qi backlog; then
    say "Backlog MCP already registered with Claude Code."
  elif ask "Register the Backlog MCP with Claude Code (user scope)?"; then
    claude mcp add backlog --scope user -- backlog mcp start
    say "MCP registered. Verify inside Claude Code with /mcp."
  fi
else
  warn "Claude Code CLI ('claude') not found on PATH — skipping MCP wiring."
fi

# 4. CLAUDE.md hook present? (init usually adds agent instructions; this is a safety net)
HOOK_MARK="loose-ends skill"
if [ -f CLAUDE.md ] && grep -q "$HOOK_MARK" CLAUDE.md; then
  say "CLAUDE.md already references the loose-ends discipline."
elif ask "Append the loose-ends tracking hook to CLAUDE.md?"; then
  cat >> CLAUDE.md <<'EOF'

## Task tracking (Backlog.md + loose-ends skill)
This repo uses Backlog.md as the single source of truth for tasks, bugs, and features.
- At the start of every session, read `backlog://workflow/overview` (MCP) — or run
  `backlog instructions overview` — then run `backlog board` to load current state.
- Manage all work through Backlog.md commands/MCP. Never hand-edit files under backlog/.
- Follow the loose-ends skill: a task for every piece of work, a bug-labelled task the
  moment any issue is found, honest status, and Done only when acceptance criteria and the
  Definition of Done are met.
EOF
  say "Hook appended to CLAUDE.md."
fi

echo
say "Done. Try:  backlog board   |   backlog browser   |   /mcp inside Claude Code"