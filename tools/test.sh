#!/usr/bin/env bash
# Runs every test suite side by side, each with its own user folder. Fails if one does.
cd "$(dirname "$0")/.." || exit 1
logs="$(mktemp -d)"; trap 'rm -rf "$logs"' EXIT
# The longest files first, so that none of them is left running alone at the end.
suites=(); for f in $(ls -S tests/integration/test_*.gd); do
  name="$(basename "$f" .gd)"; tests=$(grep -c '^func test_' "$f"); parts=$(((tests + 4) / 5))
  # Every test starts the whole game, so five of them are enough for one process.
  # These take long for each test, or hardly any time.
  case "$name" in test_updates|test_downloads) parts=1 ;; test_nonsense_saves) parts=$tests ;; test_solid) parts=$(((tests + 1) / 2)) ;; test_caves) parts=$tests ;; esac
  for i in $(seq "$parts"); do suites+=("integration $name $i/$parts"); done
done
suites+=("unit test_places 1/2" "unit test_places 2/2" "unit test_building" "unit !test_building,test_places")
run() { start=$SECONDS; docker run --rm --init --memory 1200m --memory-swap 1200m -v "$PWD:/game" -e HOME=/tmp/h wildborne-dev timeout "${WB_LIMIT:-100}" godot --headless --fixed-fps 60 res://tests/test_runner.tscn -- $1 >"$logs/${1//[ \/]/_}" 2>&1; echo $? >"$logs/${1//[ \/]/_}.code"; echo $((SECONDS - start)) >"$logs/${1//[ \/]/_}.time"; }
failed=0
# Four at a time, and the next one starts as soon as a place is free.
for s in "${suites[@]}"; do while [ "$(jobs -rp | wc -l)" -ge 4 ]; do wait -n; done; run "$s" & done; wait
for s in "${suites[@]}"; do
  log="$logs/${s//[ \/]/_}"; code="$(cat "$log.code")"
  printf '%-36s %3ss  %s\n' "$s" "$(cat "$log.time")" "$(grep 'tests passed' "$log" || echo 'did not finish')"
  if [ "$code" != 0 ] || ! grep -q ' 0 failures' "$log" || grep -q 'SCRIPT ERROR\|Parse Error' "$log"; then
    # The whole log stays, because a crash inside the engine may not come back when it is asked to.
    mkdir -p .cache/failed; cp "$log" .cache/failed/
    failed=1; said="$(grep -E 'FAIL|SCRIPT ERROR|Parse Error|at: .*res://' "$log" | head -20)"; [ -n "$said" ] || said="$(tail -5 "$log")"; echo "$said"
    # On GitHub also as a message that can be read without signing in.
    [ -z "$GITHUB_ACTIONS" ] || echo "::error title=$s (exit $code after $(cat "$log.time") s)::$(echo "$said" | cut -c1-300 | head -8 | sed ':a;N;$!ba;s/\n/%0A/g')"
  fi
done
exit $failed
