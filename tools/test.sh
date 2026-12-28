#!/usr/bin/env bash
# Runs every test suite side by side, each with its own user folder. Fails if one does.
cd "$(dirname "$0")/.." || exit 1
logs="$(mktemp -d)"; trap 'rm -rf "$logs"' EXIT
# The longest files first, so that none of them is left running alone at the end.
suites=(); for f in $(ls -S tests/integration/test_*.gd); do suites+=("integration $(basename "$f" .gd)"); done
suites+=("unit test_building" "unit !test_building")
run() { start=$SECONDS; docker run --rm --init --memory 1200m --memory-swap 1200m -v "$PWD:/game" -e HOME=/tmp/h wildborne-dev timeout 90 godot --headless --fixed-fps 60 res://tests/test_runner.tscn -- $1 >"$logs/${1// /_}" 2>&1; echo $? >"$logs/${1// /_}.code"; echo $((SECONDS - start)) >"$logs/${1// /_}.time"; }
failed=0
# Four at a time, and the next one starts as soon as a place is free.
for s in "${suites[@]}"; do while [ "$(jobs -rp | wc -l)" -ge 4 ]; do wait -n; done; run "$s" & done; wait
for s in "${suites[@]}"; do
  log="$logs/${s// /_}"; code="$(cat "$log.code")"
  printf '%-32s %3ss  %s\n' "$s" "$(cat "$log.time")" "$(grep 'tests passed' "$log" || echo 'did not finish')"
  if [ "$code" != 0 ] || ! grep -q ' 0 failures' "$log" || grep -q 'SCRIPT ERROR\|Parse Error' "$log"; then failed=1; grep -E 'FAIL|SCRIPT ERROR|Parse Error|at: .*res://' "$log" | head -20; fi
done
exit $failed
