#!/usr/bin/env bash
# auto-setup.sh — SessionStart hook for the loose-ends plugin.
# Silently initializes Backlog.md (with sensible defaults) in the current repo
# the first time a session starts there. Idempotent and conservative: it bails
# out quietly unless it is safe and useful to initialize.
#
# Private by default: the backlog is kept out of git via .git/info/exclude and
# CLAUDE.md is not modified, so nothing can leak into a team or client repo.
#
# Opt out per repo:    touch .loose-ends-ignore   (in the repo root)
# Opt out globally:    export LOOSE_ENDS_NO_AUTOINIT=1
# Share with the team: touch .loose-ends-shared   (or export LOOSE_ENDS_SHARED=1)
set -euo pipefail

# shellcheck source=lib.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

# 1. Backlog.md must be installed — we cannot initialize without it.
command -v backlog >/dev/null 2>&1 || exit 0

# 2. Global opt-out.
[ "${LOOSE_ENDS_NO_AUTOINIT:-}" = "1" ] && exit 0

# 3. Must be inside a git work tree — never pollute /tmp, $HOME, etc.
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

# Move to the repo root so init lands in the right place.
REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
cd "$REPO_ROOT" || exit 0

# 4. Per-repo opt-out marker. Keep the marker itself out of git too.
if [ -f .loose-ends-ignore ]; then
  le_is_shared || le_exclude ".loose-ends-ignore"
  exit 0
fi

# 5. Already initialized? Fast path — stay quiet and cheap. Still make sure an
#    existing personal backlog is hidden from git (covers repos set up before
#    private mode existed).
if [ -d backlog ] && [ -f backlog/config.yml ]; then
  le_keep_private
  exit 0
fi
if backlog board >/dev/null 2>&1; then
  le_keep_private
  exit 0
fi

# 6. Initialize with defaults (no interactive prompts).
PROJECT_NAME="$(basename "$REPO_ROOT")"
if ! le_init "$PROJECT_NAME" >/dev/null 2>&1; then
  # Init failed (e.g. permissions, unusual state) — fail quiet, don't break the session.
  exit 0
fi

backlog config set remoteOperations false >/dev/null 2>&1 || true
le_keep_private

backlog task create "Welcome to your backlog board" \
  -d "Demo task from the loose-ends skill. Run 'backlog board' (Kanban) or 'backlog browser' (web UI). Delete this when you start real work." \
  --ac "Explored the board" --ac "Understood the task workflow" >/dev/null 2>&1 || true

# This line is surfaced to Claude as session context.
if le_is_shared; then
  echo "loose-ends: initialized shared Backlog.md tracking for '$PROJECT_NAME' (opt out: touch .loose-ends-ignore)"
else
  echo "loose-ends: initialized private Backlog.md tracking for '$PROJECT_NAME' — backlog/ is hidden from git and must not be committed (opt out: touch .loose-ends-ignore)"
fi
