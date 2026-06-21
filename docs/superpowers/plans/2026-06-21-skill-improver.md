# Self-Improving Claude Code Skills — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build an autonomous loop system that iteratively improves Claude Code skill files (SKILL.md) by modifying, testing against binary assertions, scoring, and committing improvements — inspired by Karpathy's "auto-research" concept.

**Architecture:** A meta-skill (`skill-improver`) orchestrates the loop. A shell-based assertion checker (`check-assertions.sh`) mechanically evaluates skill output against binary True/False criteria defined in `eval.json` files. Subagents simulate skill invocation for each test query. Git tracks progress: commit on improvement, reset on regression. The `/loop` feature drives autonomous iteration.

**Tech Stack:** Bash (assertion checker), JSON (eval schema), Claude Code skills (SKILL.md), Git (version control loop), Claude Code `/loop` (autonomy)

## Global Constraints

- All assertion checks MUST be binary (True/False) — no subjective scoring
- Assertion checker must be a standalone shell script with zero dependencies beyond bash/jq
- Eval files follow a strict JSON schema — validated before loop starts
- ONE modification per iteration — atomic changes for clear causality
- Git operations scoped to the target skill's SKILL.md only — never touch other files
- The loop MUST NOT ask for human permission — runs until perfect score or manual interrupt
- Works on any Claude Code skill anywhere on the filesystem (global, project, plugin)

---

## File Structure

```
loose-ends/
├── .claude/
│   └── skills/
│       └── skill-improver/
│           ├── SKILL.md                        # Meta-skill: orchestrates the improvement loop
│           └── references/
│               ├── assertion-types.md          # Docs on each assertion type + examples
│               └── eval-format.md              # Docs on eval.json schema + how to write good evals
├── src/
│   └── skill-improver/
│       ├── check-assertions.sh                 # Standalone assertion checker (bash+jq)
│       ├── eval-schema.json                    # JSON Schema for eval.json validation
│       └── scaffold-eval.sh                    # Generates starter eval.json for a target skill
└── docs/
    └── superpowers/
        └── plans/
            └── 2026-06-21-skill-improver.md    # This plan
```

When the loop targets a skill, it creates an eval directory adjacent to the skill:
```
<any-skill>/
├── SKILL.md
└── eval/
    ├── eval.json                               # Binary assertions + test queries
    └── outputs/                                # Generated outputs per iteration (gitignored)
        ├── query-0-iter-1.txt
        └── query-0-iter-2.txt
```

---

### Task 1: Eval Schema & Assertion Types

**Files:**
- Create: `src/skill-improver/eval-schema.json`
- Create: `.claude/skills/skill-improver/references/assertion-types.md`

**Interfaces:**
- Consumes: nothing (foundational)
- Produces: `eval-schema.json` — JSON Schema used by `check-assertions.sh` and `scaffold-eval.sh` to validate eval files. `assertion-types.md` — reference doc loaded by the skill.

This task defines the eval format. Every assertion is binary. The schema covers:
- `skill_target`: name of the target skill
- `skill_path`: absolute path to the target SKILL.md
- `test_queries`: array of `{query, expected_assertions}` objects
- Each assertion has: `id` (unique string), `type` (from fixed set), `value` (type-dependent), `description` (human label)

- [ ] **Step 1: Write the eval JSON Schema**

```json
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "type": "object",
  "required": ["skill_target", "skill_path", "test_queries"],
  "properties": {
    "skill_target": { "type": "string", "description": "Name of the skill being evaluated" },
    "skill_path": { "type": "string", "description": "Absolute path to the skill's SKILL.md" },
    "layer": {
      "type": "string",
      "enum": ["trigger_accuracy", "output_quality"],
      "default": "output_quality"
    },
    "test_queries": {
      "type": "array",
      "minItems": 1,
      "items": {
        "type": "object",
        "required": ["query", "assertions"],
        "properties": {
          "query": { "type": "string", "description": "Test prompt to run through the skill" },
          "assertions": {
            "type": "array",
            "minItems": 1,
            "items": {
              "type": "object",
              "required": ["id", "type", "description"],
              "properties": {
                "id": { "type": "string", "pattern": "^[a-z][a-z0-9_]*$" },
                "type": {
                  "type": "string",
                  "enum": [
                    "contains",
                    "not_contains",
                    "regex_match",
                    "starts_with",
                    "ends_with",
                    "min_words",
                    "max_words",
                    "min_lines",
                    "max_lines",
                    "has_code_block",
                    "has_heading",
                    "has_numbered_list",
                    "has_bullet_list",
                    "line_count_equals"
                  ]
                },
                "value": { "description": "Type-dependent check value. String for text checks, number for count checks, regex string for regex_match." },
                "description": { "type": "string" }
              }
            }
          }
        }
      }
    }
  }
}
```

Write to `src/skill-improver/eval-schema.json`.

- [ ] **Step 2: Write the assertion-types reference doc**

Document each assertion type with:
- What it checks
- What `value` means for that type
- Example eval.json snippet
- Common use cases

Types to document:
| Type | Value | Passes when |
|------|-------|-------------|
| `contains` | string | Output includes the string (case-insensitive) |
| `not_contains` | string | Output does NOT include the string |
| `regex_match` | regex string | Output matches the regex |
| `starts_with` | string | Output starts with the string |
| `ends_with` | string | Output ends with the string (trimmed) |
| `min_words` | number | Word count >= value |
| `max_words` | number | Word count <= value |
| `min_lines` | number | Line count >= value |
| `max_lines` | number | Line count <= value |
| `has_code_block` | (none) | Output contains at least one fenced code block (```) |
| `has_heading` | (none/string) | Output contains a markdown heading; if value given, heading text matches |
| `has_numbered_list` | (none) | Output contains `1.` style numbered list |
| `has_bullet_list` | (none) | Output contains `- ` or `* ` bullet list |
| `line_count_equals` | number | Exactly N lines |

Write to `.claude/skills/skill-improver/references/assertion-types.md`.

- [ ] **Step 3: Commit**

```bash
git add src/skill-improver/eval-schema.json .claude/skills/skill-improver/references/assertion-types.md
git commit -m "feat: add eval schema and assertion type definitions"
```

---

### Task 2: Assertion Checker Script

**Files:**
- Create: `src/skill-improver/check-assertions.sh`

**Interfaces:**
- Consumes: `eval-schema.json` (for context, not runtime dependency). Takes two args: `<output-file>` and `<assertions-json-file>` (the assertions array extracted from eval.json for one query).
- Produces: JSON to stdout: `{"total": N, "passed": N, "failed": N, "score": 0.0-1.0, "results": [{"id": "...", "type": "...", "passed": true/false, "description": "..."}]}`

Standalone bash script. Only dependency: `jq`. No Python, no Node.

- [ ] **Step 1: Write failing test — test the checker with a known output + assertions**

Create a test script `src/skill-improver/test-check-assertions.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CHECKER="$SCRIPT_DIR/check-assertions.sh"
TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT

PASS=0
FAIL=0

run_test() {
  local name="$1" output="$2" assertions="$3" expected_passed="$4"
  echo "$output" > "$TMPDIR/output.txt"
  echo "$assertions" > "$TMPDIR/assertions.json"
  result=$("$CHECKER" "$TMPDIR/output.txt" "$TMPDIR/assertions.json" 2>&1) || true
  actual_passed=$(echo "$result" | jq -r '.passed')
  if [ "$actual_passed" = "$expected_passed" ]; then
    echo "PASS: $name"
    ((PASS++))
  else
    echo "FAIL: $name (expected passed=$expected_passed, got passed=$actual_passed)"
    echo "  Result: $result"
    ((FAIL++))
  fi
}

# Test: contains (should pass)
run_test "contains-pass" \
  "Hello world this is a test" \
  '[{"id":"t1","type":"contains","value":"hello","description":"has hello"}]' \
  1

# Test: contains (should fail)
run_test "contains-fail" \
  "Goodbye world" \
  '[{"id":"t1","type":"contains","value":"hello","description":"has hello"}]' \
  0

# Test: max_words (should pass)
run_test "max_words-pass" \
  "one two three" \
  '[{"id":"t1","type":"max_words","value":5,"description":"under 5 words"}]' \
  1

# Test: max_words (should fail)
run_test "max_words-fail" \
  "one two three four five six" \
  '[{"id":"t1","type":"max_words","value":5,"description":"under 5 words"}]' \
  0

# Test: has_code_block (should pass)
run_test "has_code_block-pass" \
  $'Here is code:\n```bash\necho hi\n```' \
  '[{"id":"t1","type":"has_code_block","description":"has code block"}]' \
  1

# Test: regex_match (should pass)
run_test "regex_match-pass" \
  "Version 2.3.1 released" \
  '[{"id":"t1","type":"regex_match","value":"[0-9]+\\.[0-9]+\\.[0-9]+","description":"has semver"}]' \
  1

# Test: multiple assertions (2 pass, 1 fail → passed=2)
run_test "multi-mixed" \
  "Hello world" \
  '[{"id":"t1","type":"contains","value":"hello","description":"a"},{"id":"t2","type":"contains","value":"world","description":"b"},{"id":"t3","type":"contains","value":"foo","description":"c"}]' \
  2

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] || exit 1
```

- [ ] **Step 2: Run test to verify it fails**

```bash
chmod +x src/skill-improver/test-check-assertions.sh
bash src/skill-improver/test-check-assertions.sh
```

Expected: Fails because `check-assertions.sh` doesn't exist yet.

- [ ] **Step 3: Write the assertion checker**

```bash
#!/usr/bin/env bash
# check-assertions.sh — Binary assertion checker for skill eval
# Usage: check-assertions.sh <output-file> <assertions-json-file>
# Output: JSON with total, passed, failed, score, results[]
set -euo pipefail

OUTPUT_FILE="$1"
ASSERTIONS_FILE="$2"

if [ ! -f "$OUTPUT_FILE" ] || [ ! -f "$ASSERTIONS_FILE" ]; then
  echo '{"error":"Missing input file(s)"}' >&2
  exit 1
fi

OUTPUT=$(cat "$OUTPUT_FILE")
OUTPUT_LOWER=$(echo "$OUTPUT" | tr '[:upper:]' '[:lower:]')
WORD_COUNT=$(echo "$OUTPUT" | wc -w | tr -d ' ')
LINE_COUNT=$(echo "$OUTPUT" | wc -l | tr -d ' ')

TOTAL=$(jq 'length' "$ASSERTIONS_FILE")
PASSED=0
RESULTS="[]"

for i in $(seq 0 $((TOTAL - 1))); do
  ID=$(jq -r ".[$i].id" "$ASSERTIONS_FILE")
  TYPE=$(jq -r ".[$i].type" "$ASSERTIONS_FILE")
  VALUE=$(jq -r ".[$i].value // empty" "$ASSERTIONS_FILE")
  DESC=$(jq -r ".[$i].description" "$ASSERTIONS_FILE")
  RESULT=false

  case "$TYPE" in
    contains)
      VALUE_LOWER=$(echo "$VALUE" | tr '[:upper:]' '[:lower:]')
      [[ "$OUTPUT_LOWER" == *"$VALUE_LOWER"* ]] && RESULT=true
      ;;
    not_contains)
      VALUE_LOWER=$(echo "$VALUE" | tr '[:upper:]' '[:lower:]')
      [[ "$OUTPUT_LOWER" != *"$VALUE_LOWER"* ]] && RESULT=true
      ;;
    regex_match)
      echo "$OUTPUT" | grep -qE "$VALUE" && RESULT=true
      ;;
    starts_with)
      VALUE_LOWER=$(echo "$VALUE" | tr '[:upper:]' '[:lower:]')
      [[ "$OUTPUT_LOWER" == "$VALUE_LOWER"* ]] && RESULT=true
      ;;
    ends_with)
      TRIMMED=$(echo "$OUTPUT" | sed -e 's/[[:space:]]*$//')
      TRIMMED_LOWER=$(echo "$TRIMMED" | tr '[:upper:]' '[:lower:]')
      VALUE_LOWER=$(echo "$VALUE" | tr '[:upper:]' '[:lower:]')
      [[ "$TRIMMED_LOWER" == *"$VALUE_LOWER" ]] && RESULT=true
      ;;
    min_words)
      [ "$WORD_COUNT" -ge "$VALUE" ] && RESULT=true
      ;;
    max_words)
      [ "$WORD_COUNT" -le "$VALUE" ] && RESULT=true
      ;;
    min_lines)
      [ "$LINE_COUNT" -ge "$VALUE" ] && RESULT=true
      ;;
    max_lines)
      [ "$LINE_COUNT" -le "$VALUE" ] && RESULT=true
      ;;
    has_code_block)
      echo "$OUTPUT" | grep -q '```' && RESULT=true
      ;;
    has_heading)
      if [ -n "$VALUE" ]; then
        echo "$OUTPUT" | grep -qE "^#{1,6} .*$VALUE" && RESULT=true
      else
        echo "$OUTPUT" | grep -qE "^#{1,6} " && RESULT=true
      fi
      ;;
    has_numbered_list)
      echo "$OUTPUT" | grep -qE "^[0-9]+\. " && RESULT=true
      ;;
    has_bullet_list)
      echo "$OUTPUT" | grep -qE "^[-*] " && RESULT=true
      ;;
    line_count_equals)
      [ "$LINE_COUNT" -eq "$VALUE" ] && RESULT=true
      ;;
  esac

  [ "$RESULT" = true ] && ((PASSED++)) || true
  RESULTS=$(echo "$RESULTS" | jq --arg id "$ID" --arg type "$TYPE" --argjson passed "$RESULT" --arg desc "$DESC" \
    '. + [{"id": $id, "type": $type, "passed": $passed, "description": $desc}]')
done

FAILED=$((TOTAL - PASSED))
if [ "$TOTAL" -gt 0 ]; then
  SCORE=$(echo "scale=4; $PASSED / $TOTAL" | bc)
else
  SCORE="0"
fi

jq -n --argjson total "$TOTAL" --argjson passed "$PASSED" --argjson failed "$FAILED" \
  --arg score "$SCORE" --argjson results "$RESULTS" \
  '{total: $total, passed: $passed, failed: $failed, score: ($score | tonumber), results: $results}'
```

Write to `src/skill-improver/check-assertions.sh` and `chmod +x`.

- [ ] **Step 4: Run tests to verify they pass**

```bash
bash src/skill-improver/test-check-assertions.sh
```

Expected: All 7 tests PASS.

- [ ] **Step 5: Commit**

```bash
git add src/skill-improver/check-assertions.sh src/skill-improver/test-check-assertions.sh
git commit -m "feat: add binary assertion checker with tests"
```

---

### Task 3: Eval Scaffold Generator

**Files:**
- Create: `src/skill-improver/scaffold-eval.sh`

**Interfaces:**
- Consumes: A target SKILL.md path (argument). `eval-schema.json` (for reference).
- Produces: `eval/eval.json` adjacent to the target SKILL.md. Outputs the path to stdout.

This script creates a starter eval.json for a skill. It extracts the skill name from YAML frontmatter, sets up the structure, and adds placeholder queries that the user (or agent) fills in.

- [ ] **Step 1: Write the scaffold script**

```bash
#!/usr/bin/env bash
# scaffold-eval.sh — Generate starter eval.json for a Claude Code skill
# Usage: scaffold-eval.sh <path-to-SKILL.md>
set -euo pipefail

SKILL_PATH="$1"

if [ ! -f "$SKILL_PATH" ]; then
  echo "Error: SKILL.md not found at $SKILL_PATH" >&2
  exit 1
fi

SKILL_DIR=$(dirname "$SKILL_PATH")
EVAL_DIR="$SKILL_DIR/eval"
EVAL_FILE="$EVAL_DIR/eval.json"

# Extract skill name from YAML frontmatter
SKILL_NAME=$(sed -n '/^---$/,/^---$/{ /^name:/{ s/^name: *//; p; } }' "$SKILL_PATH")
if [ -z "$SKILL_NAME" ]; then
  SKILL_NAME=$(basename "$SKILL_DIR")
fi

mkdir -p "$EVAL_DIR"
mkdir -p "$EVAL_DIR/outputs"

# Create .gitignore for outputs
echo "outputs/" > "$EVAL_DIR/.gitignore"

ABS_SKILL_PATH=$(cd "$SKILL_DIR" && pwd)/$(basename "$SKILL_PATH")

cat > "$EVAL_FILE" <<EVALEOF
{
  "skill_target": "$SKILL_NAME",
  "skill_path": "$ABS_SKILL_PATH",
  "layer": "output_quality",
  "test_queries": [
    {
      "query": "REPLACE: Add a realistic user prompt that should trigger this skill",
      "assertions": [
        {
          "id": "example_contains",
          "type": "contains",
          "value": "REPLACE",
          "description": "Output mentions a key concept"
        },
        {
          "id": "example_max_words",
          "type": "max_words",
          "value": 500,
          "description": "Output is concise"
        },
        {
          "id": "example_has_code",
          "type": "has_code_block",
          "description": "Output includes code example"
        }
      ]
    }
  ]
}
EVALEOF

echo "$EVAL_FILE"
```

Write to `src/skill-improver/scaffold-eval.sh` and `chmod +x`.

- [ ] **Step 2: Test the scaffold against an existing skill**

```bash
# Dry run against the loose-ends skill (use a temp copy to avoid modifying it)
TMPSKILL=$(mktemp -d)
cp .claude/skills/loose-ends/SKILL.md "$TMPSKILL/"
bash src/skill-improver/scaffold-eval.sh "$TMPSKILL/SKILL.md"
cat "$TMPSKILL/eval/eval.json"
rm -rf "$TMPSKILL"
```

Expected: Valid JSON with `skill_target: "loose-ends"`, placeholder assertions, `outputs/` dir created.

- [ ] **Step 3: Commit**

```bash
git add src/skill-improver/scaffold-eval.sh
git commit -m "feat: add eval scaffold generator"
```

---

### Task 4: The Skill-Improver Meta-Skill

**Files:**
- Create: `.claude/skills/skill-improver/SKILL.md`

**Interfaces:**
- Consumes: `check-assertions.sh`, `scaffold-eval.sh`, target skill path (from user or args)
- Produces: Improved SKILL.md files via git commits

This is the core skill — the orchestrator. It defines the full improvement loop protocol that Claude Code follows when invoked.

- [ ] **Step 1: Write the SKILL.md**

The skill must cover these sections:
1. **YAML frontmatter** — trigger on "improve skill", "self-improve", "optimize skill", "run eval loop", "skill-improver"
2. **Initialization** — locate target skill, check/create eval.json, validate with schema, git snapshot
3. **Baseline scoring** — for each test query, spawn a subagent with the skill's instructions as context + the query, capture output, run check-assertions.sh, tally score
4. **The Loop** — analyze failures, make ONE change to SKILL.md, re-score, commit or reset
5. **Layer 1 variant** — trigger accuracy testing (when `layer: "trigger_accuracy"` in eval.json)
6. **Termination** — perfect score, or manual interrupt — report final score + changelog
7. **Autonomy rules** — never ask permission, never stop, never explain what you're about to do — just do it

Key design decisions in the skill:

**Subagent for output generation:** Each test query is run through a subagent that receives the SKILL.md content as its system instructions + the test query. The subagent's response IS the skill output. This isolates the evaluation from the improver's context.

**ONE change per iteration:** The skill analyzes which assertions fail, picks the most impactful one, and makes a single targeted edit to SKILL.md. This ensures clear causality between changes and score movement.

**Git discipline:**
- Before loop starts: `git stash` any uncommitted work (restore after)
- Score improves: `git add <SKILL.md path> && git commit -m "improve(skill-name): score X→Y — fixed assertion-id"`
- Score drops or stays same: `git checkout -- <SKILL.md path>`
- On completion: `git log --oneline` to show the improvement changelog

**Loop via `/loop`:** The skill instructions tell the agent to use `/loop` for autonomous iteration. Each tick = one modify→test→score→decide cycle.

```markdown
---
name: skill-improver
description: >-
  Autonomous self-improvement loop for Claude Code skills. Iteratively modifies
  a skill's SKILL.md, tests against binary assertions in eval.json, and commits
  improvements via git. Use when asked to "improve a skill", "optimize a skill",
  "run skill eval", "self-improve", "run the improvement loop", or "skill-improver".
---

# Skill Improver — Autonomous Self-Improvement Loop

[Full SKILL.md content — see Step 1 for the complete file]
```

The full content of this SKILL.md is the implementation deliverable of this step. It should be ~150-200 lines covering all the sections above, with exact commands, exact paths (relative to the loose-ends project root), and the subagent prompt template.

- [ ] **Step 2: Write the eval-format reference doc**

`.claude/skills/skill-improver/references/eval-format.md` — documents:
- The eval.json structure
- How to write good test queries (realistic user prompts, edge cases, negatives)
- How to write good assertions (binary only, mechanically verifiable, no subjective checks)
- Examples of good vs bad assertions
- How Layer 1 (trigger accuracy) differs from Layer 2 (output quality)

- [ ] **Step 3: Test the skill manually**

Verify the skill loads correctly:
```bash
# Check YAML frontmatter parses
head -5 .claude/skills/skill-improver/SKILL.md
# Check references exist
ls .claude/skills/skill-improver/references/
```

- [ ] **Step 4: Commit**

```bash
git add .claude/skills/skill-improver/
git commit -m "feat: add skill-improver meta-skill"
```

---

### Task 5: Loose-Ends Skill Eval + E2E Integration Tests

**Files:**
- Create: `.claude/skills/loose-ends/eval/eval.json` (real eval for the loose-ends skill)
- Create: `.claude/skills/loose-ends/eval/trigger-eval.json` (Layer 1 trigger tests)
- Create: `src/skill-improver/test-e2e.sh`
- Create: `src/skill-improver/fixtures/sample-skill/SKILL.md` (weak fixture for toolchain tests)
- Create: `src/skill-improver/fixtures/sample-skill/eval/eval.json`

**Interfaces:**
- Consumes: `check-assertions.sh`, `scaffold-eval.sh`, loose-ends SKILL.md, fixture files
- Produces: Test results to stdout. Exit 0 = all pass, exit 1 = failures.

This task does two things:
1. Creates the REAL eval files for the `loose-ends` skill — the first improvement target
2. Creates e2e tests for the toolchain itself using a weak fixture skill

The loose-ends skill serves developers doing AI-assisted development. Claude must:
- Auto-detect prompt type (feature request, bug report, status check, task update)
- Create backlog tasks automatically during development flow
- Track bugs the moment they surface — even mid-task
- Keep human in loop on what's happening, what's remaining
- Manage task lifecycle (To Do → In Progress → Done)
- Add documentation and acceptance criteria
- Load backlog state at session start so nothing is lost

The eval tests ALL of these behaviors.

- [ ] **Step 1: Create the loose-ends output quality eval**

This eval.json tests that when the skill is active and a developer sends various prompts, Claude's behavior includes the right structural elements.

```json
{
  "skill_target": "loose-ends",
  "skill_path": ".claude/skills/loose-ends/SKILL.md",
  "layer": "output_quality",
  "test_queries": [
    {
      "query": "Add a dark mode toggle to the settings page",
      "context": "Developer requests a new feature during active development",
      "assertions": [
        {"id": "feat_creates_task", "type": "contains", "value": "backlog task create", "description": "Creates a backlog task for the feature"},
        {"id": "feat_has_title", "type": "regex_match", "value": "backlog task create \"[^\"]+\"", "description": "Task has a quoted title"},
        {"id": "feat_has_ac", "type": "contains", "value": "--ac", "description": "Includes acceptance criteria flag"},
        {"id": "feat_has_description", "type": "contains", "value": "-d", "description": "Includes description flag"},
        {"id": "feat_no_hand_edit", "type": "not_contains", "value": "edit backlog/", "description": "Never suggests hand-editing backlog files"}
      ]
    },
    {
      "query": "The search API is returning 500 errors when the query has unicode characters",
      "context": "Developer reports a bug discovered during development",
      "assertions": [
        {"id": "bug_creates_task", "type": "contains", "value": "backlog task create", "description": "Immediately creates a bug task"},
        {"id": "bug_has_label", "type": "regex_match", "value": "-l\\s*bug|--label\\s*bug", "description": "Labels task as bug"},
        {"id": "bug_has_priority", "type": "contains", "value": "--priority", "description": "Sets priority/severity"},
        {"id": "bug_has_repro", "type": "regex_match", "value": "-d\\s*\"[^\"]*([Rr]epro|[Ss]teps|[Ww]hen|[Uu]nicode)", "description": "Description includes reproduction context"},
        {"id": "bug_logged_immediately", "type": "not_contains", "value": "later", "description": "Does not defer bug logging to later"}
      ]
    },
    {
      "query": "What tasks are remaining? Where did we leave off?",
      "context": "Developer resuming work or checking status",
      "assertions": [
        {"id": "status_checks_board", "type": "contains", "value": "backlog board", "description": "Runs backlog board to show current state"},
        {"id": "status_lists_tasks", "type": "regex_match", "value": "backlog task list|backlog board", "description": "Lists tasks to show what remains"},
        {"id": "status_checks_in_progress", "type": "regex_match", "value": "In Progress|in.progress|--plain", "description": "Checks for in-progress work"},
        {"id": "status_no_guessing", "type": "not_contains", "value": "I think", "description": "Reads actual state instead of guessing from memory"}
      ]
    },
    {
      "query": "I just finished implementing the user auth flow, tests pass, docs updated",
      "context": "Developer claims task completion",
      "assertions": [
        {"id": "done_verifies_ac", "type": "regex_match", "value": "[Aa]cceptance [Cc]riteria|Definition of Done|DoD|--ac", "description": "Checks acceptance criteria before marking done"},
        {"id": "done_marks_status", "type": "regex_match", "value": "backlog task edit .* -s.*Done|status.*Done", "description": "Marks task as Done via backlog command"},
        {"id": "done_writes_summary", "type": "regex_match", "value": "[Ff]inal [Ss]ummary|summary|[Nn]otes", "description": "Writes a final summary on the task"},
        {"id": "done_no_premature", "type": "not_contains", "value": "looks good enough", "description": "Does not prematurely close without verification"}
      ]
    },
    {
      "query": "Let's start working on the payment integration. Also I noticed the login page has a CSS glitch on mobile",
      "context": "Developer starts new work AND reports a bug mid-sentence",
      "assertions": [
        {"id": "multi_creates_feature_task", "type": "regex_match", "value": "backlog task create.*[Pp]ayment", "description": "Creates task for the feature work"},
        {"id": "multi_creates_bug_task", "type": "regex_match", "value": "backlog task create.*([Cc]SS|[Ll]ogin|[Gg]litch|[Mm]obile)", "description": "Creates separate bug task for the CSS issue"},
        {"id": "multi_bug_labeled", "type": "regex_match", "value": "-l\\s*bug|BUG:", "description": "Bug task is labeled/tagged as bug"},
        {"id": "multi_sets_in_progress", "type": "regex_match", "value": "-s.*In Progress|status.*In Progress", "description": "Moves feature task to In Progress"},
        {"id": "multi_two_tasks", "type": "regex_match", "value": "backlog task create.*\\n.*backlog task create|backlog task create.*backlog task create", "description": "Creates two separate tasks, not one combined"}
      ]
    },
    {
      "query": "Hey, I'm starting a new session. What's the state of things?",
      "context": "Session start — developer opens fresh conversation",
      "assertions": [
        {"id": "session_reads_workflow", "type": "regex_match", "value": "backlog://workflow|backlog instructions overview", "description": "Reads workflow guidance at session start"},
        {"id": "session_loads_board", "type": "contains", "value": "backlog board", "description": "Loads current board state"},
        {"id": "session_checks_in_progress", "type": "regex_match", "value": "In Progress|in.progress", "description": "Reports what is currently in progress"},
        {"id": "session_checks_bugs", "type": "regex_match", "value": "bug|issue|open", "description": "Surfaces any open bugs/issues"},
        {"id": "session_uses_commands", "type": "not_contains", "value": "cat backlog/", "description": "Uses backlog commands, not raw file reading"}
      ]
    },
    {
      "query": "Break down the user notification system into smaller tasks",
      "context": "Developer wants to decompose a large feature",
      "assertions": [
        {"id": "decompose_creates_multiple", "type": "regex_match", "value": "(backlog task create.*){2,}", "description": "Creates multiple sub-tasks"},
        {"id": "decompose_each_has_ac", "type": "regex_match", "value": "--ac", "description": "Each task has acceptance criteria"},
        {"id": "decompose_small_scope", "type": "regex_match", "value": "[Ss]ession|[Ss]mall|[Cc]ompletable|[Bb]ite", "description": "Tasks are scoped to be completable in one session"},
        {"id": "decompose_has_descriptions", "type": "regex_match", "value": "-d", "description": "Each task has a description with context"}
      ]
    },
    {
      "query": "We need to document the API endpoints before the handoff next week",
      "context": "Developer needs documentation tracked as work",
      "assertions": [
        {"id": "doc_creates_task", "type": "contains", "value": "backlog task create", "description": "Creates a task for documentation work"},
        {"id": "doc_has_context", "type": "regex_match", "value": "-d.*([Aa]PI|[Dd]oc|[Hh]andoff|[Ee]ndpoint)", "description": "Task description captures the context and purpose"},
        {"id": "doc_has_ac", "type": "contains", "value": "--ac", "description": "Has acceptance criteria for what 'documented' means"},
        {"id": "doc_tracks_deadline", "type": "regex_match", "value": "[Nn]ext week|[Dd]eadline|[Hh]andoff|[Pp]riority", "description": "Captures the timeline/urgency"}
      ]
    }
  ]
}
```

Write to `.claude/skills/loose-ends/eval/eval.json`.

- [ ] **Step 2: Create the loose-ends trigger accuracy eval**

Tests whether the skill's YAML description triggers for the right prompts and NOT for unrelated ones.

```json
{
  "skill_target": "loose-ends",
  "skill_path": ".claude/skills/loose-ends/SKILL.md",
  "layer": "trigger_accuracy",
  "test_queries": [
    {"query": "Track this bug I found in the auth module", "should_trigger": true},
    {"query": "Add a task for the refactoring work", "should_trigger": true},
    {"query": "What's left to do on this project?", "should_trigger": true},
    {"query": "Mark the login feature as done", "should_trigger": true},
    {"query": "Where did we leave off last session?", "should_trigger": true},
    {"query": "Log this issue — the deploy script fails on ARM", "should_trigger": true},
    {"query": "Show me what's pending", "should_trigger": true},
    {"query": "Plan this work into smaller pieces", "should_trigger": true},
    {"query": "Create the backlog for this sprint", "should_trigger": true},
    {"query": "What's the weather like today?", "should_trigger": false},
    {"query": "Explain how React hooks work", "should_trigger": false},
    {"query": "Write a SQL query to count active users", "should_trigger": false},
    {"query": "Optimize this function for performance", "should_trigger": false},
    {"query": "How do I set up Docker for this project?", "should_trigger": false}
  ]
}
```

Write to `.claude/skills/loose-ends/eval/trigger-eval.json`.

- [ ] **Step 3: Create .gitignore for eval outputs**

```
outputs/
```

Write to `.claude/skills/loose-ends/eval/.gitignore`.

- [ ] **Step 4: Create the weak fixture skill for toolchain tests**

```markdown
---
name: sample-skill
description: A skill.
---

# Sample

Do stuff.
```

Write to `src/skill-improver/fixtures/sample-skill/SKILL.md`.

Fixture eval:

```json
{
  "skill_target": "sample-skill",
  "skill_path": "src/skill-improver/fixtures/sample-skill/SKILL.md",
  "layer": "output_quality",
  "test_queries": [
    {
      "query": "How do I use this skill?",
      "assertions": [
        {"id": "has_steps", "type": "has_numbered_list", "description": "Output has numbered steps"},
        {"id": "has_example", "type": "has_code_block", "description": "Output includes code example"},
        {"id": "not_too_short", "type": "min_words", "value": 50, "description": "Output is substantive"},
        {"id": "not_too_long", "type": "max_words", "value": 300, "description": "Output is concise"},
        {"id": "no_todo", "type": "not_contains", "value": "TODO", "description": "No TODO placeholders"}
      ]
    }
  ]
}
```

Write to `src/skill-improver/fixtures/sample-skill/eval/eval.json`.

- [ ] **Step 5: Write the e2e test script**

Tests the toolchain (assertion checker + scaffold) AND validates the loose-ends eval file structure.

```bash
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
    ((PASS++))
  else
    echo "FAIL: $name (expected=$expected, got=$actual)"
    ((FAIL++))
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
[ "$QUERY_COUNT" -ge 5 ]
assert_eq "loose-ends:min-5-queries" "0" "$?"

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
[ "$BAD_PASSED" -le 1 ]
assert_eq "loose-ends:bad-feature-fails-most" "0" "$?"

echo ""
echo "========================================="
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] || exit 1
```

Write to `src/skill-improver/test-e2e.sh`.

- [ ] **Step 6: Run e2e tests**

```bash
chmod +x src/skill-improver/test-e2e.sh
bash src/skill-improver/test-e2e.sh
```

Expected: All 15 tests PASS.

- [ ] **Step 7: Commit**

```bash
git add src/skill-improver/test-e2e.sh src/skill-improver/fixtures/ .claude/skills/loose-ends/eval/
git commit -m "test: add loose-ends skill eval + e2e integration tests

Eval covers 8 AI-assisted dev scenarios: feature requests, bug reports,
status checks, task completion, multi-intent detection, session start,
task decomposition, and documentation tracking."
```

---

### Task 6: Layer 1 — Trigger Accuracy Protocol in Skill-Improver

**Files:**
- Modify: `.claude/skills/skill-improver/SKILL.md` — add Layer 1 protocol section

**Interfaces:**
- Consumes: `trigger-eval.json` files (created in Task 5 for loose-ends, format defined in Task 1)
- Produces: Modified YAML `description` field in target SKILL.md via the improvement loop

Layer 1 evaluates whether the skill's YAML `description` would cause Claude Code to activate the skill for given queries. Since trigger matching is LLM-internal, this uses a subagent as a "match oracle."

The loose-ends trigger-eval.json was already created in Task 5 with 14 test queries (9 should-trigger, 5 should-not-trigger).

- [ ] **Step 1: Add Layer 1 protocol to skill-improver SKILL.md**

Add section covering:
- Detect `layer: "trigger_accuracy"` in eval file
- Subagent prompt template for trigger matching:
  ```
  You are a Claude Code skill-matching engine. You have ONE skill available:

  Name: [skill_name]
  Description: [description from YAML frontmatter]

  A user sends this message: "[query]"

  Would you activate this skill for the query? Consider: does the query's
  intent match what this skill does? Answer ONLY "YES" or "NO".
  ```
- Scoring: `should_trigger=true` + agent says YES = pass. `should_trigger=false` + agent says NO = pass. Mismatch = fail.
- Modification target: ONLY the YAML `description` field — never the skill body
- Same git commit/reset discipline as Layer 2
- Iteration strategy: on failure, analyze which queries misfire, expand/refine trigger keywords in description

- [ ] **Step 2: Commit**

```bash
git add .claude/skills/skill-improver/SKILL.md
git commit -m "feat: add Layer 1 trigger accuracy protocol"
```

---

### Task 7: Documentation & Loop Runner Alias

**Files:**
- Modify: `README.md`
- Create: `.claude/skills/skill-improver/references/eval-format.md` (if not created in Task 4)

**Interfaces:**
- Consumes: All prior tasks
- Produces: User-facing documentation

- [ ] **Step 1: Update README.md**

Add sections:
- What this project does (one paragraph)
- Quick start: how to improve a skill (3 steps)
- How to write eval files
- How the loop works (diagram)
- Limitations + what still needs human review

- [ ] **Step 2: Verify all files exist and are committed**

```bash
git status
find .claude/skills/skill-improver -type f
find src/skill-improver -type f
```

Expected: Clean working tree, all files present.

- [ ] **Step 3: Commit**

```bash
git add README.md
git commit -m "docs: add project README with quick start guide"
```

---

## Usage Flow (Post-Implementation)

Once built, the workflow for improving any skill:

```
# 1. Scaffold eval for target skill
bash src/skill-improver/scaffold-eval.sh /path/to/my-skill/SKILL.md

# 2. Edit eval.json — add real test queries + binary assertions

# 3. Invoke the improvement loop
> /skill-improver target=/path/to/my-skill/SKILL.md

# 4. The loop runs autonomously:
#    modify → test → score → commit/reset → repeat
#    Until perfect score or Ctrl+C
```

## Limitations & Human Oversight Required

| Automated (binary loop handles) | Human review needed |
|------|------|
| Structural format (headings, lists, code blocks) | Creative quality / "feel" |
| Word/line counts | Tone of voice nuance |
| Required keyword presence | Complex context usage |
| Forbidden content absence | Whether instructions are actually helpful |
| Trigger description keyword coverage | Edge case behavior in real usage |

The binary loop gets structure right. Humans validate substance.
