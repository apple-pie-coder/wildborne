#!/usr/bin/env bash
# Lives on islands for many days in fast motion and without a picture: walks, builds, sleeps, saves,
# loads. Fails on lost things, on growing memory and on any script error.
#   tools/long_play.sh [DAYS] [SEED...]        24 days on two islands, about ten minutes
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
days="${1:-24}"; shift || true; seeds=("$@"); [ ${#seeds[@]} -gt 0 ] || seeds=(7 1234)
mkdir -p .cache/long; failed=0; jobs_=()
for seed in "${seeds[@]}"; do
  docker run --rm --init --memory 2g -v "$PWD:/game" -e HOME=/tmp/home wildborne-dev \
    timeout "${WB_LONG_LIMIT:-3000}" godot --headless --fixed-fps 60 res://tests/support/long_play.tscn -- "$seed" "$days" > ".cache/long/$seed.log" 2>&1 & jobs_+=($!)
done
wait "${jobs_[@]}"
for seed in "${seeds[@]}"; do
  grep -a "^LONG" ".cache/long/$seed.log" | tail -12
  grep -a -m5 -A2 "SCRIPT ERROR" ".cache/long/$seed.log" && failed=1
  grep -aq "^LONG PASS" ".cache/long/$seed.log" || failed=1
done
[ $failed = 0 ] && echo "long play: PASS" || echo "long play: FAIL"
exit $failed
