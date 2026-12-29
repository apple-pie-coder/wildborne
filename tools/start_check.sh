#!/usr/bin/env bash
# Starts a finished build on the computer it was made for and lets it play itself for a moment
# (scripts/debug/smoke_test.gd): once without a screen, which has to work, and once drawing,
# which the computers of a build service without a graphics card may refuse. Runs on Linux,
# macOS and in the Bash of Git for Windows.   tools/start_check.sh NAME PROGRAM [picture.png]
set -uo pipefail
name="$1"; program="$2"; picture="${3:-start.png}"
folder="$PWD"; command -v cygpath >/dev/null && folder="$(cygpath -m "$PWD")"
play() {
  local limit="$1" log="$2" game waited=0; shift 2
  rm -f "$log"; : >"$log"
  "$program" --log-file "$folder/$log" --audio-driver Dummy "$@" >"$log.out" 2>&1 & game=$!
  while kill -0 $game 2>/dev/null && [ $waited -lt "$limit" ]; do sleep 2; waited=$((waited + 2)); done
  kill -0 $game 2>/dev/null && { kill -9 $game; echo "smoke: FAIL stopped after $limit s" >>"$log"; }
  wait $game 2>/dev/null
  # Some systems only write one of the two.
  grep -q "smoke:" "$log" || cat "$log.out" >>"$log"
  grep -aE "smoke:|ERROR|Error" "$log" | head -60
  grep -q "smoke: PASS" "$log" && ! grep -q "smoke: FAIL" "$log"
}
# Anybody can read these lines on GitHub without signing in.
tell() { echo "::$1 title=$name::$2"; }
echo "--- $name without a screen"
if play 400 plain.log --headless -- --smoke-test; then tell notice "starts, plays, saves and loads: $(grep -m1 -a 'smoke: ' plain.log | tr -d '\r')"
else tell error "does not run: $(tail -c 700 plain.log | tr '\r\n' '  ')"; exit 1; fi
echo "--- $name drawing"
if play "${WB_DRAW_LIMIT:-1100}" drawn.log --resolution 640x360 -- --smoke-test "$folder/$picture"; then tell notice "draws the world as well: $(grep -m1 -a 'smoke: ' drawn.log | tr -d '\r')"
else tell warning "could not be drawn here: $( (grep -aE 'smoke: FAIL .|ERROR|Error' drawn.log | head -6; tail -n 2 drawn.log) | tr '\r\n' '  ' | cut -c1-900)"; [ -z "${WB_MUST_DRAW:-}" ] || exit 1; fi
