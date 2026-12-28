#!/usr/bin/env bash
# Runs every test suite side by side, each with its own user folder. Fails if one does.
cd "$(dirname "$0")/.." || exit 1
logs="$(mktemp -d)"; trap 'rm -rf "$logs"' EXIT
suites=("unit"); for f in tests/integration/test_*.gd; do suites+=("integration $(basename "$f" .gd)"); done
run() { docker run --rm --init -v "$PWD:/game" -e HOME=/tmp/h wildborne-dev timeout 90 godot --headless --fixed-fps 60 res://tests/test_runner.tscn -- $1 >"$logs/${1// /_}" 2>&1; echo $? >"$logs/${1// /_}.code"; }
failed=0; i=0
for s in "${suites[@]}"; do run "$s" & i=$((i + 1)); [ $((i % 4)) -eq 0 ] && wait; done; wait
for s in "${suites[@]}"; do
  log="$logs/${s// /_}"; code="$(cat "$log.code")"
  printf '%-32s %s\n' "$s" "$(grep 'tests passed' "$log" || echo 'did not finish')"
  if [ "$code" != 0 ] || ! grep -q ' 0 failures' "$log" || grep -q 'SCRIPT ERROR\|Parse Error' "$log"; then failed=1; grep -E 'FAIL|SCRIPT ERROR|Parse Error|at: .*res://' "$log" | head -20; fi
done
exit $failed
