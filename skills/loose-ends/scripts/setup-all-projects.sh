#!/usr/bin/env bash
# setup-all-projects.sh — one-time backfill: initialize Backlog.md (with defaults)
# in every git repo found under the given directories.
#
#   bash setup-all-projects.sh ~/QED-Projects ~/Developer
#   bash setup-all-projects.sh ~/code --depth 4 --dry-run
#
# Skips repos that carry a .loose-ends-ignore marker. Repos that are already
# initialized are not re-initialized, but a personal backlog found there is
# hidden from git (private mode is the default; see lib.sh).
set -euo pipefail

# shellcheck source=lib.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

DEPTH=3
DRY_RUN=0
ROOTS=()

while [ $# -gt 0 ]; do
  case "$1" in
    --depth) DEPTH="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help)
      echo "Usage: setup-all-projects.sh [--depth N] [--dry-run] <dir> [<dir>...]"
      exit 0 ;;
    *) ROOTS+=("$1"); shift ;;
  esac
done

if [ "${#ROOTS[@]}" -eq 0 ]; then
  echo "Error: provide at least one directory to scan." >&2
  echo "Usage: setup-all-projects.sh [--depth N] [--dry-run] <dir> [<dir>...]" >&2
  exit 1
fi

command -v backlog >/dev/null 2>&1 || {
  echo "Error: backlog not installed. Run: npm i -g backlog.md" >&2
  exit 1
}

INIT=0; SKIP=0

for root in "${ROOTS[@]}"; do
  [ -d "$root" ] || { echo "! skip (not a dir): $root"; continue; }
  # Find .git directories up to DEPTH levels deep; the repo root is its parent.
  while IFS= read -r gitdir; do
    repo="$(dirname "$gitdir")"
    name="$(basename "$repo")"

    if [ -f "$repo/.loose-ends-ignore" ]; then
      echo "- skip (opted out): $repo"; SKIP=$((SKIP+1)); continue
    fi
    if [ -d "$repo/backlog" ] && [ -f "$repo/backlog/config.yml" ]; then
      [ "$DRY_RUN" = "1" ] || ( cd "$repo" && le_keep_private ) || true
      echo "- skip (already init): $repo"; SKIP=$((SKIP+1)); continue
    fi

    if [ "$DRY_RUN" = "1" ]; then
      echo "~ would init: $repo"; INIT=$((INIT+1)); continue
    fi

    echo "+ init: $repo"
    (
      cd "$repo" &&
      le_init "$name" >/dev/null 2>&1 &&
      backlog config set remoteOperations false >/dev/null 2>&1 || true
      le_keep_private
      backlog task create "Welcome to your backlog board" \
        -d "Demo task from the loose-ends skill. Run 'backlog board' or 'backlog browser'. Delete when you start real work." \
        --ac "Explored the board" --ac "Understood the task workflow" >/dev/null 2>&1 || true
    ) && INIT=$((INIT+1)) || { echo "  ! init failed: $repo"; }
  done < <(find "$root" -maxdepth "$DEPTH" -type d -name .git 2>/dev/null)
done

echo ""
echo "Done. Initialized: $INIT  ·  Skipped: $SKIP"
