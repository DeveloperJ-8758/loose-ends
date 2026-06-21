# Eval Format Reference

This document describes the `eval.json` format used by the skill-improver loop. Each eval file defines a set of test queries and binary assertions that measure a skill's output quality or trigger accuracy.

## Structure

```json
{
  "skill_target": "my-skill",
  "skill_path": "/absolute/path/to/.claude/skills/my-skill/SKILL.md",
  "layer": "output_quality",
  "test_queries": [
    {
      "query": "A realistic user prompt",
      "assertions": [
        {
          "id": "unique_snake_case_id",
          "type": "contains",
          "value": "expected text",
          "description": "Human-readable label for this check"
        }
      ]
    }
  ]
}
```

### Top-level fields

| Field | Required | Description |
|-------|----------|-------------|
| `skill_target` | Yes | Name of the skill being evaluated (matches YAML frontmatter `name`) |
| `skill_path` | Yes | Absolute path to the skill's SKILL.md file |
| `layer` | No | `"output_quality"` (default) or `"trigger_accuracy"` |
| `test_queries` | Yes | Array of test query objects (at least one) |

### Test query fields

| Field | Required | Description |
|-------|----------|-------------|
| `query` | Yes | The user prompt to send to the skill |
| `assertions` | Yes | Array of assertion objects (at least one) |

### Assertion fields

| Field | Required | Description |
|-------|----------|-------------|
| `id` | Yes | Unique snake_case identifier (e.g., `has_code_example`) |
| `type` | Yes | One of the supported assertion types (see below) |
| `value` | Depends | Required for text/count checks; omit for boolean presence checks |
| `description` | Yes | Human-readable label explaining what this assertion validates |

## Supported Assertion Types

See `assertion-types.md` in this directory for the full reference. Summary:

- **Text checks:** `contains`, `not_contains`, `regex_match`, `starts_with`, `ends_with`
- **Count checks:** `min_words`, `max_words`, `min_lines`, `max_lines`, `line_count_equals`
- **Structural checks:** `has_code_block`, `has_heading`, `has_numbered_list`, `has_bullet_list`

## Writing Good Test Queries

Test queries simulate real user prompts. They are the inputs to the skill being evaluated.

### Guidelines

1. **Use realistic phrasing.** Write queries the way a real developer would type them, including casual language, typos-free but informal tone, and varying levels of detail.

2. **Cover the happy path first.** Start with 2-3 queries that represent the most common use case for the skill.

3. **Include edge cases.** Add queries that test boundary conditions:
   - Very short prompts ("improve my skill")
   - Prompts with extra context ("improve the drupal-expert skill, it's not mentioning cache tags")
   - Prompts that are adjacent but should still trigger correctly

4. **Include negative cases for Layer 1.** When testing trigger accuracy, include queries that should NOT activate the skill to verify it does not over-match.

5. **Aim for 3-7 queries per eval.** Fewer than 3 gives insufficient coverage. More than 7 slows the loop without adding much signal.

### Example queries

```json
"test_queries": [
  {
    "query": "Help me set up a new Drupal module with dependency injection",
    "assertions": [...]
  },
  {
    "query": "drupal module",
    "assertions": [...]
  },
  {
    "query": "I need to create a custom block plugin that pulls data from an external API",
    "assertions": [...]
  }
]
```

## Writing Good Assertions

Assertions must be **binary** and **mechanically verifiable**. The check-assertions.sh script evaluates them — no human judgment involved.

### The Golden Rule

If you cannot write a bash script to check it, it is not a valid assertion.

### Good assertions

These are concrete, measurable, and unambiguous:

```json
{"id": "mentions_dependency_injection", "type": "contains", "value": "dependency injection", "description": "Response mentions dependency injection"}
{"id": "includes_code", "type": "has_code_block", "description": "Response includes a code example"}
{"id": "stays_concise", "type": "max_words", "value": 500, "description": "Response is under 500 words"}
{"id": "has_steps", "type": "has_numbered_list", "description": "Response provides numbered steps"}
{"id": "mentions_service_yaml", "type": "contains", "value": ".services.yml", "description": "Response references the services YAML file"}
{"id": "no_drupal7", "type": "not_contains", "value": "drupal 7", "description": "Response does not reference Drupal 7"}
```

### Bad assertions (do NOT use these)

These require subjective judgment that a script cannot perform:

| What you wrote | Why it is bad |
|---------------|---------------|
| "Response is compelling" | Subjective — what counts as "compelling"? |
| "Sounds professional" | Subjective — no script can evaluate tone |
| "Code is correct" | Requires execution/compilation to verify |
| "Follows best practices" | Ambiguous — which practices? |
| "Is helpful" | Subjective — helpfulness is in the eye of the reader |
| "Good formatting" | Vague — use `has_heading`, `has_code_block`, etc. instead |

### Tips for assertion design

1. **Start with structural assertions.** `has_code_block`, `has_heading`, `has_numbered_list` are easy wins that enforce output format.

2. **Use `contains` for key concepts.** If the skill should always mention "cache tags", assert it.

3. **Use `not_contains` for guardrails.** Prevent deprecated terms, off-topic references, or forbidden patterns.

4. **Use word/line count bounds to control length.** A skill that should give brief answers needs `max_words`. A skill that should be thorough needs `min_words`.

5. **Use `regex_match` sparingly.** It is powerful but fragile. Prefer `contains` unless you need pattern flexibility.

6. **Each assertion should test one thing.** Do not try to combine checks — the loop works best when it can isolate which single assertion a change fixed.

## Layer 1 vs Layer 2

### Layer 1: Trigger Accuracy (`"layer": "trigger_accuracy"`)

Tests whether the skill's YAML frontmatter (name, description, trigger phrases) correctly identifies when the skill should activate.

- **Queries** represent user prompts that should or should not trigger the skill.
- **Assertions** check the trigger behavior (does the description match? are keywords present?).
- **The loop modifies** the YAML frontmatter — not the skill body.

Use Layer 1 when a skill is not activating reliably, is activating for wrong prompts, or when you want to tune the description.

### Layer 2: Output Quality (`"layer": "output_quality"`)

Tests whether the skill produces correct, well-structured output when activated.

- **Queries** represent user prompts that have already triggered the skill.
- **Assertions** check the content, structure, and format of the response.
- **The loop modifies** the skill's body instructions — not the YAML frontmatter.

Use Layer 2 when a skill triggers correctly but its output needs improvement.

## Complete Example

```json
{
  "skill_target": "drupal-expert",
  "skill_path": "/home/user/.claude/skills/drupal-expert/SKILL.md",
  "layer": "output_quality",
  "test_queries": [
    {
      "query": "How do I create a custom block plugin in Drupal 10?",
      "assertions": [
        {
          "id": "mentions_block_plugin",
          "type": "contains",
          "value": "BlockBase",
          "description": "Response mentions the BlockBase class"
        },
        {
          "id": "has_code",
          "type": "has_code_block",
          "description": "Response includes code example"
        },
        {
          "id": "mentions_annotation",
          "type": "contains",
          "value": "@Block",
          "description": "Response mentions the @Block annotation"
        },
        {
          "id": "reasonable_length",
          "type": "max_words",
          "value": 600,
          "description": "Response stays focused and under 600 words"
        }
      ]
    },
    {
      "query": "Set up dependency injection in a Drupal service",
      "assertions": [
        {
          "id": "mentions_services_yml",
          "type": "contains",
          "value": ".services.yml",
          "description": "References the services YAML file"
        },
        {
          "id": "mentions_container",
          "type": "contains",
          "value": "service container",
          "description": "Mentions the service container"
        },
        {
          "id": "has_constructor",
          "type": "contains",
          "value": "__construct",
          "description": "Shows constructor injection pattern"
        },
        {
          "id": "has_code",
          "type": "has_code_block",
          "description": "Response includes code example"
        }
      ]
    }
  ]
}
```
