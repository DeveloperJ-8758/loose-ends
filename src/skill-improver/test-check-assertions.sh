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
    PASS=$((PASS + 1))
  else
    echo "FAIL: $name (expected passed=$expected_passed, got passed=$actual_passed)"
    echo "  Result: $result"
    FAIL=$((FAIL + 1))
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
