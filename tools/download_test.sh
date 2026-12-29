#!/usr/bin/env bash
# Plays the life of a downloaded game with real exports: version A runs, finds release B on
# a server that plays GitHub, downloads it, and comes back as B, once by reloading and once
# by quitting and starting again. Pictures and logs go to .cache/downloads.
#   tools/download_test.sh build    exports both versions (about a minute)
#   tools/download_test.sh play     plays with them
# With WB_SYSTEM=windows it plays the Windows build under Wine, where a file that is open cannot be replaced.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
system="${WB_SYSTEM:-linux}"
case "$system" in
  linux) preset="Linux"; program="Wildborne.x86_64"; image=wildborne-dev; run="" ;;
  windows) preset="Windows"; program="Wildborne.exe"; image=wildborne-wine; run="wine" ;;
  *) echo "linux or windows"; exit 1 ;;
esac
out="$PWD/.cache/downloads/$system"; mkdir -p "$out"
if [ "${1:-}" = build ]; then
  rm -rf "$out/a" "$out/b" "$out/project_b"; mkdir -p "$out/a" "$out/b" "$out/project_b"
  tar -c --exclude=./.git --exclude=./.cache --exclude=./builds . | tar -x -C "$out/project_b"; mkdir -p "$out/project_b/.cache"
  sed -i 's|^config/version=.*|config/version="9.9.9"|' "$out/project_b/project.godot"
  one() { docker run --rm --init -v "$1:/game" -v "$2:/out" -v "$PWD/.cache/home:/home/wb" wildborne-dev godot --headless --export-debug "$3" "/out/$4" >"$2.log" 2>&1; [ -s "$2/Wildborne.pck" ]; }
  mkdir -p "$out/project_a"; tar -c --exclude=./.git --exclude=./.cache --exclude=./builds . | tar -x -C "$out/project_a"
  one "$out/project_a" "$out/a" "$preset" "$program" & one "$out/project_b" "$out/b" "$preset" "$program" & failed=0; wait -n || failed=1; wait -n || failed=1
  rm -rf "$out/project_a"
  mkdir -p "$out/project_b/builds/$system"; mv "$out"/b/* "$out/project_b/builds/$system/"
  (cd "$out/project_b" && tools/release.sh "Deer, wolves and a map") || failed=1
  site="$out/b"; mkdir -p "$site/latest/download" "$site/download/v9.9.9"
  mv "$out/project_b/builds/release/update.json" "$site/latest/download/"; mv "$out/project_b/builds/release/wildborne-$system".* "$site/download/v9.9.9/"
  rm -rf "$out/project_b"; exit $failed
fi
play() {
  local way="$1"
  docker run --rm --init --network none --memory 3g --memory-swap 3g -v "$PWD/tools/range_server.py:/range_server.py:ro" -v "$out/a:/a:ro" -v "$out/b:/b:ro" -v "$out:/pictures" -e WAY="$way" -e PROGRAM="$program" -e RUN="$run" -e SYSTEM="$system" "$image" timeout "${WB_PLAY_LIMIT:-110}" bash -c '
    export HOME=/tmp/h; mkdir -p $HOME /tmp/game /pictures/$WAY; cp /a/* /tmp/game/
    (cd /b && python3 /range_server.py >/tmp/server.log 2>&1) & Xvfb :7 -screen 0 1280x720x24 >/dev/null 2>&1 & sleep 1
    export DISPLAY=:7 WILDBORNE_RELEASES=http://127.0.0.1:8000 WILDBORNE_PROBE=/pictures/$WAY WILDBORNE_PROBE_WAY=$WAY WINEDEBUG=-all
    [ -z "$RUN" ] || wineboot -i >/dev/null 2>&1; [ -z "$RUN" ] || export WILDBORNE_PROBE="Z:/pictures/$WAY"
    $RUN /tmp/game/$PROGRAM --audio-driver Dummy --resolution 1280x720 >/tmp/first.log 2>&1; echo "first game ended with $?"
    if [ $WAY = quit ]; then WILDBORNE_PROBE_LAST=1 $RUN /tmp/game/$PROGRAM --audio-driver Dummy --resolution 1280x720 >/tmp/second.log 2>&1
    else for i in $(seq ${WAIT:-60}); do [ -f /pictures/$WAY/updated.png ] && break; sleep 0.5; done; sleep 1; fi
    cat /tmp/first.log /tmp/second.log 2>/dev/null | grep -E "probe:|Update:|ERROR"; ls /tmp/game; grep -c pck /tmp/server.log
    cmp /tmp/game/Wildborne.pck /b/download/v9.9.9/wildborne-$SYSTEM.pck && echo "the game file is the new one"' >"$out/$way.log" 2>&1
}
rm -rf "$out/reload" "$out/quit"; for way in reload quit; do play "$way" & done; wait
failed=0
# Wine lacks one thing that Godot asks for and can do without.
for way in reload quit; do
  if grep -q "the game file is the new one" "$out/$way.log" && [ -f "$out/$way/updated.png" ] && ! grep ERROR "$out/$way.log" | grep -qv "CreateDispatcherQueueController" && grep -qE "ready, [0-5]\.[0-9] of" "$out/$way.log"; then echo "$way: PASS"; else echo "$way: FAIL"; cat "$out/$way.log"; failed=1; fi
done
exit $failed
