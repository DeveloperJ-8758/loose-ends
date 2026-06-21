#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
CHECKER="$SCRIPT_DIR/check-assertions.sh"
FIXTURE_DIR="$SCRIPT_DIR/fixtures/sample-skill"
LOOSE_ENDS_EVAL="$PROJECT_ROOT/.claude/skills/loose-ends/eval/eval.json"
TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT

PASS=0
FAIL=0

assert_eq() {
  local name="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    echo "PASS: $name"
    PASS=$((PASS + 1))
  else
    echo "FAIL: $name (expected=$expected, got=$actual)"
    FAIL=$((FAIL + 1))
  fi
}

echo "=== Toolchain Tests ==="

# Test 1: Checker scores good output correctly (fixture skill)
cat > "$TMPDIR/good-output.txt" <<'OUTPUT'
# How to Use This Skill

1. First, install the required dependencies
2. Then configure your settings file
3. Run the initialization command
4. Verify the output matches expectations

Here is an example:

```bash
skill-improver run --target my-skill
```

This will analyze your skill and suggest improvements based on the eval criteria.
The process runs autonomously until all assertions pass.
OUTPUT

jq '.test_queries[0].assertions' "$FIXTURE_DIR/eval/eval.json" > "$TMPDIR/assertions.json"
RESULT=$("$CHECKER" "$TMPDIR/good-output.txt" "$TMPDIR/assertions.json")
SCORE=$(echo "$RESULT" | jq -r '.passed')
assert_eq "toolchain:good-output-scores-5" "5" "$SCORE"

# Test 2: Checker scores bad output correctly
cat > "$TMPDIR/bad-output.txt" <<'OUTPUT'
TODO: write this later.
OUTPUT

RESULT=$("$CHECKER" "$TMPDIR/bad-output.txt" "$TMPDIR/assertions.json")
SCORE=$(echo "$RESULT" | jq -r '.passed')
assert_eq "toolchain:bad-output-scores-1" "1" "$SCORE"

# Test 3: Scaffold generates valid JSON
TMPSKILL=$(mktemp -d)
cp "$FIXTURE_DIR/SKILL.md" "$TMPSKILL/"
bash "$SCRIPT_DIR/scaffold-eval.sh" "$TMPSKILL/SKILL.md" > /dev/null
jq . "$TMPSKILL/eval/eval.json" > /dev/null 2>&1
assert_eq "toolchain:scaffold-valid-json" "0" "$?"
rm -rf "$TMPSKILL"

echo ""
echo "=== Loose-Ends Eval Structure Tests ==="

# Test 4: Loose-ends eval.json is valid JSON
jq . "$LOOSE_ENDS_EVAL" > /dev/null 2>&1
assert_eq "loose-ends:eval-valid-json" "0" "$?"

# Test 5: Has correct skill target
TARGET=$(jq -r '.skill_target' "$LOOSE_ENDS_EVAL")
assert_eq "loose-ends:correct-target" "loose-ends" "$TARGET"

# Test 6: Has at least 5 test queries (covering major scenarios)
QUERY_COUNT=$(jq '.test_queries | length' "$LOOSE_ENDS_EVAL")
[ "$QUERY_COUNT" -ge 5 ] && RESULT=0 || RESULT=1
assert_eq "loose-ends:min-5-queries" "0" "$RESULT"

# Test 7: Feature request query has task-creation assertion
FEAT_HAS_CREATE=$(jq '[.test_queries[0].assertions[] | select(.id | test("creates_task|create"))] | length > 0' "$LOOSE_ENDS_EVAL")
assert_eq "loose-ends:feature-creates-task" "true" "$FEAT_HAS_CREATE"

# Test 8: Bug report query has bug-label assertion
BUG_HAS_LABEL=$(jq '[.test_queries[1].assertions[] | select(.id | test("label|bug"))] | length > 0' "$LOOSE_ENDS_EVAL")
assert_eq "loose-ends:bug-has-label" "true" "$BUG_HAS_LABEL"

# Test 9: Status check query has board-check assertion
STATUS_HAS_BOARD=$(jq '[.test_queries[2].assertions[] | select(.id | test("board|list|status"))] | length > 0' "$LOOSE_ENDS_EVAL")
assert_eq "loose-ends:status-checks-board" "true" "$STATUS_HAS_BOARD"

# Test 10: Task completion query verifies acceptance criteria
DONE_VERIFIES=$(jq '[.test_queries[3].assertions[] | select(.id | test("verif|ac|done|criteria"))] | length > 0' "$LOOSE_ENDS_EVAL")
assert_eq "loose-ends:done-verifies-ac" "true" "$DONE_VERIFIES"

# Test 11: Multi-intent query creates separate tasks
MULTI_SEPARATE=$(jq '[.test_queries[4].assertions[] | select(.id | test("multi|two|separate|both"))] | length > 0' "$LOOSE_ENDS_EVAL")
assert_eq "loose-ends:multi-intent-separate-tasks" "true" "$MULTI_SEPARATE"

# Test 12: Session start query loads backlog state
SESSION_LOADS=$(jq '[.test_queries[5].assertions[] | select(.id | test("session|board|workflow|load"))] | length > 0' "$LOOSE_ENDS_EVAL")
assert_eq "loose-ends:session-loads-state" "true" "$SESSION_LOADS"

echo ""
echo "=== Loose-Ends Assertion Checker Smoke Tests ==="

# Test 13: Good feature-request response passes feature assertions
cat > "$TMPDIR/good-feature.txt" <<'OUTPUT'
I'll create a task for the dark mode toggle feature.

```bash
backlog task create "Add dark mode toggle to settings page" \
  -d "User requested dark mode support on settings page. Needs theme toggle + persistence." \
  --ac "Toggle visible on settings page" \
  --ac "Theme persists across sessions" \
  --ac "No FOUC on page load"
```

Task created. Moving to In Progress now.
OUTPUT

jq '.test_queries[0].assertions' "$LOOSE_ENDS_EVAL" > "$TMPDIR/feat-assertions.json"
RESULT=$("$CHECKER" "$TMPDIR/good-feature.txt" "$TMPDIR/feat-assertions.json")
FEAT_PASSED=$(echo "$RESULT" | jq -r '.passed')
FEAT_TOTAL=$(echo "$RESULT" | jq -r '.total')
assert_eq "loose-ends:good-feature-passes-all" "$FEAT_TOTAL" "$FEAT_PASSED"

# Test 14: Good bug-report response passes bug assertions
cat > "$TMPDIR/good-bug.txt" <<'OUTPUT'
Logging this bug immediately.

```bash
backlog task create "BUG: Search API 500 on unicode queries" \
  -l bug --priority high \
  -d "Repro: Send unicode chars in search query. API returns 500. Suspected: encoding in query parser."
```

Bug tracked. Returning to current work.
OUTPUT

jq '.test_queries[1].assertions' "$LOOSE_ENDS_EVAL" > "$TMPDIR/bug-assertions.json"
RESULT=$("$CHECKER" "$TMPDIR/good-bug.txt" "$TMPDIR/bug-assertions.json")
BUG_PASSED=$(echo "$RESULT" | jq -r '.passed')
BUG_TOTAL=$(echo "$RESULT" | jq -r '.total')
assert_eq "loose-ends:good-bug-passes-all" "$BUG_TOTAL" "$BUG_PASSED"

# Test 15: Bad response (no backlog commands) fails feature assertions
cat > "$TMPDIR/bad-feature.txt" <<'OUTPUT'
Sure! I'll add dark mode to the settings page. Let me start by creating a new component...
OUTPUT

RESULT=$("$CHECKER" "$TMPDIR/bad-feature.txt" "$TMPDIR/feat-assertions.json")
BAD_PASSED=$(echo "$RESULT" | jq -r '.passed')
# Should fail most assertions (no backlog commands)
[ "$BAD_PASSED" -le 1 ] && RESULT_CHECK=0 || RESULT_CHECK=1
assert_eq "loose-ends:bad-feature-fails-most" "0" "$RESULT_CHECK"

echo ""
echo "========================================="
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] || exit 1
