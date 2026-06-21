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
SKILL_NAME=$(sed -n '/^---$/,/^---$/p' "$SKILL_PATH" | grep '^name:' | sed 's/^name: *//')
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
