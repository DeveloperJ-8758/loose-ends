#!/usr/bin/env bash
# lib.sh — shared helpers for the loose-ends scripts. Source it, don't run it.
#
# Two modes:
#   private (default)  The backlog is personal to this developer. Nothing that
#                      loose-ends or Backlog.md writes shows up in `git status`,
#                      so it cannot be committed to a team or client repo by
#                      accident. CLAUDE.md is left untouched.
#   shared             The backlog is committed and shared with the team, and
#                      Backlog.md may add its agent instructions to CLAUDE.md.
#                      Opt in per repo with `touch .loose-ends-shared`, or
#                      globally with `export LOOSE_ENDS_SHARED=1`.

BACKLOG_MARK_START='<!-- BACKLOG.MD GUIDELINES START -->'
BACKLOG_MARK_END='<!-- BACKLOG.MD GUIDELINES END -->'

# le_is_shared — true when this repo (cwd = repo root) is in shared mode.
le_is_shared() {
  [ "${LOOSE_ENDS_SHARED:-}" = "1" ] || [ -f .loose-ends-shared ]
}

# le_agent_instructions — value for `backlog init --agent-instructions`.
le_agent_instructions() {
  if le_is_shared; then echo "claude"; else echo "none"; fi
}

# le_init <project-name> — non-interactive `backlog init` for the current mode.
le_init() {
  backlog init "$1" --defaults \
    --agent-instructions "$(le_agent_instructions)" \
    --integration-mode cli --zero-padded-ids 2
}

# le_exclude <pattern> — add a pattern to this clone's .git/info/exclude.
# That file is local and never committed, so the project's .gitignore is not
# touched. Idempotent. Does nothing outside a git work tree.
le_exclude() {
  local pattern="$1" file
  file="$(git rev-parse --git-path info/exclude 2>/dev/null)" || return 0
  [ -n "$file" ] || return 0
  mkdir -p "$(dirname "$file")" 2>/dev/null || return 0
  [ -f "$file" ] && grep -qxF "$pattern" "$file" && return 0
  # Make sure we start on a fresh line if the file lacks a trailing newline.
  if [ -s "$file" ] && [ -n "$(tail -c1 "$file")" ]; then printf '\n' >> "$file"; fi
  printf '%s\n' "$pattern" >> "$file" 2>/dev/null || return 0
}

# le_keep_private — hide loose-ends' files from git in private mode.
# A backlog/ folder that is already tracked by git belongs to the team: it is
# left alone (and an exclude rule would not affect tracked files anyway).
le_keep_private() {
  le_is_shared && return 0
  le_exclude ".loose-ends-ignore"
  if [ -z "$(git ls-files -- backlog 2>/dev/null | head -n1)" ]; then
    le_exclude "backlog/"
  fi
}

# le_claude_md_has_uncommitted_block — true when CLAUDE.md carries a Backlog.md
# guidelines block that is not part of the last commit (i.e. a local addition).
le_claude_md_has_uncommitted_block() {
  [ -f CLAUDE.md ] || return 1
  grep -qF "$BACKLOG_MARK_START" CLAUDE.md || return 1
  if git show HEAD:CLAUDE.md 2>/dev/null | grep -qF "$BACKLOG_MARK_START"; then
    return 1
  fi
  return 0
}

# le_strip_claude_md_block — remove the Backlog.md guidelines block (and the
# blank lines it left behind at the end of the file) from CLAUDE.md. If the
# file ends up empty and is not tracked by git, it is removed.
le_strip_claude_md_block() {
  [ -f CLAUDE.md ] || return 0
  local tmp; tmp="$(mktemp)"
  awk -v s="$BACKLOG_MARK_START" -v e="$BACKLOG_MARK_END" '
    index($0, s) { skip = 1; next }
    index($0, e) { skip = 0; next }
    !skip { lines[++n] = $0 }
    END {
      while (n > 0 && lines[n] ~ /^[[:space:]]*$/) n--
      for (i = 1; i <= n; i++) print lines[i]
    }' CLAUDE.md > "$tmp"
  if [ ! -s "$tmp" ] && ! git ls-files --error-unmatch CLAUDE.md >/dev/null 2>&1; then
    rm -f CLAUDE.md "$tmp"
  else
    cat "$tmp" > CLAUDE.md && rm -f "$tmp"
  fi
}
