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
      echo "$OUTPUT" | grep -qE -- "$VALUE" && RESULT=true
      ;;
    min_occurrences)
      COUNT=$(jq -r ".[$i].count // 1" "$ASSERTIONS_FILE")
      ACTUAL=$(echo "$OUTPUT" | grep -cE -- "$VALUE" || true)
      [ "$ACTUAL" -ge "$COUNT" ] && RESULT=true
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
        echo "$OUTPUT" | grep -qE -- "^#{1,6} .*$VALUE" && RESULT=true
      else
        echo "$OUTPUT" | grep -qE -- "^#{1,6} " && RESULT=true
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

  [ "$RESULT" = true ] && PASSED=$((PASSED + 1)) || true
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
