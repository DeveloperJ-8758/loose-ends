---
name: skill-improver
description: >-
  Autonomous self-improvement loop for Claude Code skills. Iteratively modifies
  a skill's SKILL.md, tests against binary assertions in eval.json, and commits
  improvements via git. Use when asked to "improve a skill", "optimize a skill",
  "run skill eval", "self-improve", "run the improvement loop", or "skill-improver".
---

# Skill Improver — Autonomous Self-Improvement Loop

An autonomous agent loop inspired by Karpathy's "vibe coding" principle applied to prompt engineering. Given a target skill and its eval.json (a set of test queries with binary assertions), this skill iteratively modifies the target SKILL.md, measures the impact, and commits improvements — without human intervention.

The loop runs until every assertion passes or the user interrupts with Ctrl+C.

## Initialization

When this skill activates, follow these steps in order:

1. **Locate the skill-improver toolchain.** Find the directory containing
   `src/skill-improver/check-assertions.sh` — this is the skill-improver project root.
   Check these locations in order:
   1. Walk up from this skill's own SKILL.md location, looking for `src/skill-improver/`
   2. `~/Developer/loose-ends/`
   3. Run: `find ~ -maxdepth 4 -name check-assertions.sh -path "*/skill-improver/*" 2>/dev/null | head -1`

   Store the found root as `PROJECT_ROOT`. If none of the above yields a result, stop and tell
   the user: "Cannot find the skill-improver toolchain. Clone the loose-ends repo and try again."

2. **Identify the target skill.** Accept a path from the user, or detect it from conversation context. The target is a directory containing a `SKILL.md` file.

3. **Verify SKILL.md exists** at the target path. If it does not exist, stop and tell the user.

4. **Locate eval.json.** Look for `eval/eval.json` inside the target skill directory (sibling to SKILL.md). If it does not exist:
   - Run: `bash $PROJECT_ROOT/src/skill-improver/scaffold-eval.sh <path-to-SKILL.md>`
   - Tell the user: "I created a starter eval.json at [path]. Fill in realistic test queries and binary assertions, then re-run."
   - Stop. Do not proceed with an empty scaffold.

5. **Validate eval.json structure.** Confirm it has `skill_target`, `skill_path`, and `test_queries` with at least one query, each with at least one assertion. If invalid, report the specific error and stop.

6. **Check the `layer` field.** If `layer` is `"trigger_accuracy"`, switch to the Layer 1 protocol (see below). Otherwise, proceed with the default Layer 2 (output_quality) protocol.

7. **Stash uncommitted changes** to avoid polluting the improvement loop:
   ```bash
   if ! git diff --quiet || ! git diff --cached --quiet; then
     git stash push -m "skill-improver: stashing before loop"
     STASH_MADE=true
   else
     STASH_MADE=false
   fi
   ```
   Record `STASH_MADE` for use at termination.

8. **Record baseline commit:**
   ```bash
   BASELINE_COMMIT=$(git rev-parse HEAD)
   ```

9. **Create the outputs directory and gitignore** if not already present:
   ```bash
   mkdir -p <skill-dir>/eval/outputs
   if [ ! -f <skill-dir>/eval/.gitignore ]; then
     echo "outputs/" > <skill-dir>/eval/.gitignore
   fi
   ```

10. **Run baseline scoring** using the Scoring Protocol below.

## Scoring Protocol

For each test query in eval.json, do the following:

### Step 1: Generate skill output via subagent

Spawn a subagent using the Agent tool with this prompt:

```
You are testing a Claude Code skill. Here are the skill's instructions:

<skill-instructions>
[insert full contents of the target SKILL.md here]
</skill-instructions>

A developer sends you this message: "[test query from eval.json]"

Respond exactly as you would if this skill were active. Follow the skill's
instructions precisely. Your response IS the skill's output.
```

Use `model: "sonnet"` for the subagent to keep iterations fast.

### Step 2: Save the output

Write the subagent's response to:
```
<skill-dir>/eval/outputs/query-<N>-iter-<I>.txt
```
Where N is the query index (0-based) and I is the iteration number (0 for baseline).

### Step 3: Extract assertions and check

Extract the assertions array for this query from eval.json. Write it to a temporary file, then run:

```bash
bash $PROJECT_ROOT/src/skill-improver/check-assertions.sh \
  <skill-dir>/eval/outputs/query-<N>-iter-<I>.txt \
  <temp-assertions-file>
```

Parse the JSON output. It returns: `{ total, passed, failed, score, results[] }`.

### Step 4: Aggregate scores

After all queries are scored, calculate the total score:

```
total_passed = sum of passed across all queries
total_assertions = sum of total across all queries
score = total_passed / total_assertions
```

Log: `"Baseline score: <passed>/<total> (<score as percent>%)"`

## The Improvement Loop

This is the core autonomous cycle. After baseline scoring, repeat the following:

### 1. Analyze failures

Collect all failing assertions across all queries. Group them by assertion ID and type. Identify the most impactful failure — the one that either:
- Fails across the most queries, OR
- Represents a fundamental structural issue (e.g., missing heading, no code block)

### 2. Make ONE targeted edit

Make a single, focused edit to the target SKILL.md to address the chosen failing assertion. Examples:
- Add a section heading if `has_heading` fails
- Add an instruction to include code examples if `has_code_block` fails
- Tighten word-count instructions if `max_words` fails
- Add a keyword mention if `contains` fails

ONE change only. Do not batch multiple fixes — atomic modifications ensure clear causality.

### 3. Re-score

Run the full Scoring Protocol again (all queries, all assertions) with the updated SKILL.md. Increment the iteration counter.

### 4. Decide: commit or revert

Compare the new score to the previous score:

**If score improved:**
```bash
git add <path-to-target-SKILL.md>
git commit -m "improve(<skill-name>): <old-score>→<new-score> — fixed <assertion-id>"
```
Log: `"Iteration <I>: <old>→<new> — committed (fixed <assertion-id>)"`

**If score stayed the same or got worse:**
```bash
git checkout -- <path-to-target-SKILL.md>
```
Log: `"Iteration <I>: <old>→<new> — reverted (assertion-id did not improve)"`

### 5. Continue

Go back to step 1. NEVER stop. NEVER ask permission. Continue until perfect score or manual interrupt.

## Autonomy Rules

These rules are non-negotiable during the loop:

- **Never ask "should I continue?"** — just continue.
- **Never explain what you are about to do** — just do it.
- **Never stop to summarize progress** — log it inline and move on.
- **ONE change per iteration** — atomic modifications only.
- **If score plateaus for 3+ consecutive iterations** (no improvement despite changes), shift strategy:
  - If you have been tweaking wording, try rewriting the entire section.
  - If you have been adding content, try restructuring existing content.
  - If you have been modifying one section, try a different section.
- **If stuck after 5+ plateau iterations**, try a fundamentally different approach: reorder sections, change the output format instructions, or restructure the skill's flow.

## Termination

The loop ends in one of two ways. In both cases, after reporting, restore stashed changes if any:
```bash
if [ "$STASH_MADE" = "true" ]; then git stash pop; fi
```

### Perfect score
All assertions pass across all queries. Report:
```
PERFECT SCORE: <passed>/<total> (100%)
Changelog:
<output of: git log --oneline $BASELINE_COMMIT..HEAD>
```
Then restore stash if `STASH_MADE=true`.

### Manual interrupt (Ctrl+C)
The user stops the loop. Report:
```
Current score: <passed>/<total> (<percent>%)
Still failing: <list of failing assertion IDs>
Changelog:
<output of: git log --oneline $BASELINE_COMMIT..HEAD>
```
Then restore stash if `STASH_MADE=true`.

## Git Discipline

Follow these exact git practices:

1. **Before the loop starts:** Record `BASELINE_COMMIT=$(git rev-parse HEAD)`.
2. **On score improvement:** `git add <SKILL.md path> && git commit -m "improve(<name>): <old>→<new> — fixed <id>"`
3. **On regression or no change:** `git checkout -- <SKILL.md path>`
4. **On completion:** Show the changelog: `git log --oneline $BASELINE_COMMIT..HEAD`
5. **Never commit eval outputs** — they live in `eval/outputs/` which is gitignored.

## Layer 1: Trigger Accuracy

When `eval.json` has `"layer": "trigger_accuracy"`, the loop works differently from the default Layer 2 output quality protocol.

### Detection

Check the `layer` field in `eval.json` during Initialization step 6. If `"trigger_accuracy"`, use this entire protocol instead of the Scoring Protocol and Improvement Loop above.

### Eval Format

Trigger evals use `trigger-eval.json` (or `eval.json` with `"layer": "trigger_accuracy"`). Each test query has a `should_trigger` boolean instead of an assertions array:

```json
{
  "skill_target": "loose-ends",
  "skill_path": ".claude/skills/loose-ends/SKILL.md",
  "layer": "trigger_accuracy",
  "test_queries": [
    {"query": "track this bug", "should_trigger": true},
    {"query": "add a loose end for the login issue", "should_trigger": true},
    {"query": "what's the weather today", "should_trigger": false},
    {"query": "write me a poem", "should_trigger": false}
  ]
}
```

### Subagent Prompt Template

For each test query, spawn a subagent using the Agent tool with this exact prompt:

```
You are a Claude Code skill-matching engine. You have ONE skill available:

Name: [skill_name]
Description: [description extracted from YAML frontmatter]

A user sends this message: "[query]"

Would you activate this skill for this query? Consider: does the query's
intent match what this skill does? Answer ONLY "YES" or "NO".
```

Replace `[skill_name]` with the skill's `name` field from its YAML frontmatter, `[description]` with the `description` field from its YAML frontmatter, and `[query]` with the test query string.

Use `model: "haiku"` for speed — trigger matching is a simple binary classification task.

### Scoring

For each test query, compare `should_trigger` against the subagent's YES/NO response:

| `should_trigger` | Agent response | Result |
|-----------------|----------------|--------|
| `true`          | `"YES"`        | PASS   |
| `true`          | `"NO"`         | FAIL (false negative) |
| `false`         | `"NO"`         | PASS   |
| `false`         | `"YES"`        | FAIL (false positive) |

```
score = correct / total
```

Log after each query: `"Query <N>: [query text] — expected <YES/NO>, got <YES/NO> — <PASS/FAIL>"`

Log after all queries: `"Trigger score: <passed>/<total> (<percent>%)"`

### Modification Target

**ONLY modify the YAML `description` field** — never the skill body. The `description` is what Claude Code uses for trigger matching. The body is irrelevant to whether the skill activates.

Extract the current description from the YAML frontmatter:
```yaml
---
name: skill-name
description: >-
  This is the description Claude Code uses for matching.
---
```

All edits are confined to this field.

### Improvement Loop (Layer 1)

After baseline scoring, repeat the following:

**1. Analyze misfires**

Categorize failures:
- **False negatives** (`should_trigger=true` but agent said `"NO"`): the description failed to signal relevance. Identify keywords or intent signals missing from the description.
- **False positives** (`should_trigger=false` but agent said `"YES"`): the description is too broad. Identify what made the description over-match.

**2. Make ONE targeted edit to the description**

- For false negatives: add missing trigger keywords, phrases, or use-case signals to the description. Example: if "track this bug" missed, add "tracking" or "bugs" if they fit the skill's actual purpose.
- For false positives: make the description more specific, add exclusion context, or narrow the stated scope. Example: if "write a poem" triggered, the description may be too generic — tighten it to the specific domain.

Edit ONLY the `description` field in the YAML frontmatter. ONE change per iteration.

**3. Re-score**

Spawn subagents for all test queries again with the updated description. Increment iteration counter.

**4. Commit or revert**

Same discipline as Layer 2:

**If score improved:**
```bash
git add <path-to-target-SKILL.md>
git commit -m "improve(<skill-name>): trigger <old-score>→<new-score> — <what-changed>"
```

**If score stayed the same or got worse:**
```bash
git checkout -- <path-to-target-SKILL.md>
```

**5. Continue**

Same autonomy rules as Layer 2 — never stop, never ask permission, never explain. Plateau strategy: if stuck after 3 iterations, try a fundamentally different description framing rather than keyword tweaks.

### Termination (Layer 1)

Same conditions as Layer 2:
- **Perfect score:** all queries pass. Report score, show `git log --oneline $BASELINE_COMMIT..HEAD`, restore stash.
- **Manual interrupt:** report current score, list misfiring queries, show changelog, restore stash.

## Using /loop for Autonomy

For continuous, uninterrupted iteration, use the `/loop` skill (if available) to keep cycling without waiting for human input. Each tick of the loop equals one full cycle: modify SKILL.md, score all queries, decide commit/revert, log, repeat.

If `/loop` is not available, simply continue executing iterations sequentially within the same conversation turn. The key principle: never yield control back to the user between iterations.
