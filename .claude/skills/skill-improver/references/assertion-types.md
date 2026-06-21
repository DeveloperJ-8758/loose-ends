# Assertion Types Reference

Each assertion in an eval file is binary — it either passes or fails. This document describes each supported assertion type, what it checks, what the `value` field means, and example snippets.

---

## contains

**What it checks:** The output includes a specific substring (case-insensitive).

**`value`:** String to search for.

**Passes when:** The output contains the string anywhere, regardless of case.

**Common use cases:** Verify a required term, keyword, or phrase appears in the response.

```json
{
  "id": "mentions_commit",
  "type": "contains",
  "value": "git commit",
  "description": "Response mentions git commit"
}
```

---

## not_contains

**What it checks:** The output does NOT include a specific substring.

**`value`:** String that must be absent.

**Passes when:** The string is not found anywhere in the output.

**Common use cases:** Ensure a deprecated term, forbidden phrase, or off-topic content is absent.

```json
{
  "id": "no_console_log",
  "type": "not_contains",
  "value": "console.log",
  "description": "Response does not include console.log"
}
```

---

## regex_match

**What it checks:** The output matches a regular expression.

**`value`:** A regex pattern string (JavaScript/POSIX ERE compatible).

**Passes when:** The regex finds a match anywhere in the output.

**Common use cases:** Check for specific formats (dates, URLs, semver), structural patterns, or flexible text patterns.

```json
{
  "id": "has_version_number",
  "type": "regex_match",
  "value": "v[0-9]+\\.[0-9]+\\.[0-9]+",
  "description": "Response includes a semver version string"
}
```

---

## starts_with

**What it checks:** The output begins with a specific string.

**`value`:** String that must appear at the start of the output.

**Passes when:** The output (after leading whitespace trim) starts with the given string.

**Common use cases:** Validate a specific greeting, header, or required opening phrase.

```json
{
  "id": "starts_with_summary",
  "type": "starts_with",
  "value": "## Summary",
  "description": "Response opens with a Summary heading"
}
```

---

## ends_with

**What it checks:** The output ends with a specific string.

**`value`:** String that must appear at the end of the output.

**Passes when:** The output (after trailing whitespace trim) ends with the given string.

**Common use cases:** Verify a closing phrase, sign-off, or required footer text.

```json
{
  "id": "ends_with_note",
  "type": "ends_with",
  "value": "Co-Authored-By:",
  "description": "Response ends with co-author attribution"
}
```

---

## min_words

**What it checks:** The output contains at least N words.

**`value`:** Number — minimum acceptable word count.

**Passes when:** Word count of the output >= value.

**Common use cases:** Ensure the response is sufficiently detailed and not a terse one-liner.

```json
{
  "id": "sufficient_length",
  "type": "min_words",
  "value": 100,
  "description": "Response is at least 100 words"
}
```

---

## max_words

**What it checks:** The output contains no more than N words.

**`value`:** Number — maximum acceptable word count.

**Passes when:** Word count of the output <= value.

**Common use cases:** Enforce brevity constraints or check that a summary didn't balloon into a wall of text.

```json
{
  "id": "concise_response",
  "type": "max_words",
  "value": 250,
  "description": "Response stays under 250 words"
}
```

---

## min_lines

**What it checks:** The output spans at least N lines.

**`value`:** Number — minimum acceptable line count.

**Passes when:** Line count of the output >= value.

**Common use cases:** Ensure multi-step instructions or lists have enough lines to be meaningful.

```json
{
  "id": "multi_line_output",
  "type": "min_lines",
  "value": 5,
  "description": "Response spans at least 5 lines"
}
```

---

## max_lines

**What it checks:** The output spans no more than N lines.

**`value`:** Number — maximum acceptable line count.

**Passes when:** Line count of the output <= value.

**Common use cases:** Ensure a summary or one-shot answer stays compact.

```json
{
  "id": "short_answer",
  "type": "max_lines",
  "value": 20,
  "description": "Response is no more than 20 lines"
}
```

---

## has_code_block

**What it checks:** The output contains at least one fenced code block (triple backticks).

**`value`:** Not used. Omit or set to null.

**Passes when:** The output contains ` ``` ` (opening triple backtick fence).

**Common use cases:** Verify that code examples, commands, or snippets are formatted as code blocks.

```json
{
  "id": "includes_code_example",
  "type": "has_code_block",
  "description": "Response includes at least one fenced code block"
}
```

---

## has_heading

**What it checks:** The output contains a Markdown heading (`#`, `##`, etc.).

**`value`:** Optional string. If provided, at least one heading must contain that text (case-insensitive). If omitted, any heading satisfies the assertion.

**Passes when:** A line beginning with `#` exists; if `value` is set, that heading line includes the value text.

**Common use cases:** Validate that structured responses use headings, or that a specific section heading is present.

```json
{
  "id": "has_usage_heading",
  "type": "has_heading",
  "value": "Usage",
  "description": "Response includes a Usage section heading"
}
```

---

## has_numbered_list

**What it checks:** The output contains a numbered (ordered) list.

**`value`:** Not used. Omit or set to null.

**Passes when:** The output contains a line matching the pattern `1.` (Markdown ordered list item).

**Common use cases:** Ensure step-by-step instructions are formatted as a numbered list.

```json
{
  "id": "steps_are_numbered",
  "type": "has_numbered_list",
  "description": "Response uses a numbered list for steps"
}
```

---

## has_bullet_list

**What it checks:** The output contains a bullet (unordered) list.

**`value`:** Not used. Omit or set to null.

**Passes when:** The output contains a line starting with `- ` or `* ` (Markdown unordered list item).

**Common use cases:** Verify that options, considerations, or items are presented as a bullet list.

```json
{
  "id": "options_are_bulleted",
  "type": "has_bullet_list",
  "description": "Response presents options as a bullet list"
}
```

---

## line_count_equals

**What it checks:** The output has exactly N lines.

**`value`:** Number — exact expected line count.

**Passes when:** Line count of the output == value.

**Common use cases:** Enforce strict format compliance for structured outputs, templates, or single-line responses.

```json
{
  "id": "exactly_one_line",
  "type": "line_count_equals",
  "value": 1,
  "description": "Response is exactly one line"
}
```

---

## min_occurrences

**What it checks:** A regex pattern matches at least N lines of the output.

**`value`:** Regex string to match (extended POSIX, line-oriented).

**`count`:** Number — minimum number of matching lines required (default 1).

**Passes when:** The number of lines matching the pattern is >= `count`.

**Common use cases:** Verify the output performs a repeated action — e.g. emits two or more `backlog task create` commands when decomposing work or handling a multi-intent request. Use this instead of `regex_match` whenever the requirement is "happens at least N times," since `regex_match` is line-oriented and cannot count occurrences across lines.

```json
{
  "id": "creates_multiple_tasks",
  "type": "min_occurrences",
  "value": "backlog task create",
  "count": 2,
  "description": "Creates at least two separate tasks"
}
```

---

## Quick Reference Table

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
| `has_code_block` | (none) | Output contains at least one fenced code block |
| `has_heading` | (none/string) | Output contains a heading; if value given, heading text matches |
| `has_numbered_list` | (none) | Output contains `1.` style numbered list |
| `has_bullet_list` | (none) | Output contains `- ` or `* ` bullet list |
| `line_count_equals` | number | Exactly N lines |
| `min_occurrences` | regex string (+ `count`) | At least `count` lines match the pattern |
