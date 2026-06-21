# loose-ends

## What This Project Does

A self-improving loop system for Claude Code skills, inspired by Karpathy's "auto-research" concept. An autonomous agent iteratively modifies skill files, tests against binary assertions, commits improvements, and rolls back regressions — until the skill reaches a perfect score. This closes the gap between initial skill implementation and production-ready quality by automating the refinement cycle.

## Quick Start

Follow these three steps to improve any Claude Code skill:

### 1. Scaffold the evaluation file
```bash
bash src/skill-improver/scaffold-eval.sh /path/to/my-skill/SKILL.md
```
This generates a starter `eval/eval.json` file in the skill's directory with placeholders for test queries and assertions.

### 2. Write test queries and assertions
Edit `eval/eval.json` to add:
- **Real test queries** (3–7 queries that cover the happy path and edge cases)
- **Binary assertions** (concrete, mechanically verifiable checks)

See [eval-format.md](/.claude/skills/skill-improver/references/eval-format.md) for detailed guidance and examples.

### 3. Invoke the improvement loop
```bash
/skill-improver target=/path/to/my-skill/SKILL.md
```
The loop runs autonomously. Watch as it:
- Analyzes failing assertions
- Makes one change to the skill
- Tests all queries and scores the results
- Commits improvements or rolls back regressions
- Repeats until perfect score or you press Ctrl+C

## How to Write Eval Files

### Overview

An eval file (`eval.json`) is a JSON document that defines:
1. **The skill being improved** (name and path)
2. **The layer being tested** (trigger accuracy or output quality)
3. **Test queries** (realistic prompts that exercise the skill)
4. **Assertions** (binary checks on the skill's response)

Start with [eval-format.md](/.claude/skills/skill-improver/references/eval-format.md) for structure and examples.

### Assertion Types

All assertions must be **binary** and **mechanically verifiable** — no subjective judgment. The loop uses a bash script to evaluate them; if you cannot write a script to check it, it is not a valid assertion.

Supported types include:
- **Text checks:** `contains`, `not_contains`, `regex_match`, `starts_with`, `ends_with`
- **Count checks:** `min_words`, `max_words`, `min_lines`, `max_lines`, `line_count_equals`
- **Structural checks:** `has_code_block`, `has_heading`, `has_numbered_list`, `has_bullet_list`

See [assertion-types.md](/.claude/skills/skill-improver/references/assertion-types.md) for the complete reference with examples of each type.

### Emphasis: Binary Assertions Only

The loop cannot improve output that requires subjective judgment (e.g., "sounds professional," "feels helpful," "is creative"). Design assertions around measurable properties: word counts, keyword presence, structure, format, and forbidden content. This is the fundamental constraint of the binary loop model.

## How the Loop Works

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

Each iteration modifies **one aspect** of the skill — either the YAML frontmatter (Layer 1) or the body instructions (Layer 2) — to address a specific failing assertion.

## Two Layers

### Layer 1: Trigger Accuracy
Tests whether the skill's YAML frontmatter correctly identifies when it should activate.
- **Modifies:** Skill name, description, and trigger keywords in the YAML header
- **Use when:** A skill is not triggering reliably or triggers for wrong prompts

### Layer 2: Output Quality
Tests whether the skill produces correct, well-structured output when activated.
- **Modifies:** The skill's body instructions and examples
- **Use when:** The skill triggers correctly but its output needs improvement

See [eval-format.md](/.claude/skills/skill-improver/references/eval-format.md#layer-1-vs-layer-2) for more detail on choosing a layer.

## Limitations & Human Oversight

The binary loop excels at structure and measurable properties. Humans must validate substance.

| Automated (binary loop handles) | Human review needed |
|---|---|
| Structural format (headings, lists, code blocks) | Creative quality / "feel" |
| Word/line counts | Tone of voice nuance |
| Required keyword presence | Complex context usage |
| Forbidden content absence | Whether instructions are actually helpful |
| Trigger description keyword coverage | Edge case behavior in real usage |

The binary loop gets structure right. Humans validate substance. Always run a skill through real-world usage before shipping.

## Project Structure

```
loose-ends/
├── README.md                              (this file)
├── src/skill-improver/
│   ├── scaffold-eval.sh                   (generates starter eval.json)
│   ├── check-assertions.sh                (evaluates assertions for a query)
│   ├── eval-schema.json                   (JSON schema for eval files)
│   ├── test-check-assertions.sh           (unit tests for assertion checks)
│   ├── test-e2e.sh                        (end-to-end loop test)
│   └── fixtures/
│       └── sample-skill/                  (example skill with eval)
│
├── .claude/skills/skill-improver/
│   ├── SKILL.md                           (the skill definition)
│   └── references/
│       ├── eval-format.md                 (eval file structure guide)
│       └── assertion-types.md             (full assertion type reference)
```

### Key Files

- **`src/skill-improver/scaffold-eval.sh`** — Generates a starter eval.json template for any skill
- **`src/skill-improver/check-assertions.sh`** — Bash utility that evaluates all assertions for a query against skill output
- **`.claude/skills/skill-improver/SKILL.md`** — The skill definition (runnable in Claude Code via `/skill-improver`)
- **`/.claude/skills/skill-improver/references/eval-format.md`** — Complete guide to eval.json structure and best practices
- **`/.claude/skills/skill-improver/references/assertion-types.md`** — Reference for all 14 assertion types with examples

---

**Start improving your skills:** `bash src/skill-improver/scaffold-eval.sh /path/to/your-skill/SKILL.md`
