#!/usr/bin/env bash
# Lets a downloaded game update itself on the computer it was made for, without a screen: once
# by reloading and once by quitting and starting again. PROGRAM is a debug build that takes
# itself for an older one (WB_EXPORT=debug WB_VERSION=0.0.1 tools/export.sh), RELEASE the
# folder that tools/release.sh made, so what is tried are the very files that get published.
# Runs on Linux, macOS and in the Bash of Git for Windows, and needs Python.
#   tools/update_check.sh NAME PROGRAM RELEASE
# A failure is reported, but does not stop a release: whoever has an older game has its updater.
set -uo pipefail
name="$1"; program="$2"; release="$(cd "$3" && pwd)"; here="$(cd "$(dirname "$0")" && pwd)"
tell() { echo "::$1 title=$name::$2"; }
python="$(command -v python3 || command -v python)" || { tell warning "the update was not tried: no Python here"; exit 0; }
version="$(sed -n 's|.*"version": *"\([^"]*\)".*|\1|p' "$release/update.json" | head -1)"
top="$PWD/update"; rm -rf "$top"; mkdir -p "$top/site/latest/download" "$top/site/download/v$version"
cp "$release/update.json" "$top/site/latest/download/"; cp "$release"/wildborne-*.p* "$top/site/download/v$version/"
(cd "$top/site" && exec "$python" "$here/range_server.py" >"$top/server.log" 2>&1) & server=$!
trap 'kill $server 2>/dev/null; rm -rf "$top/site"' EXIT
sleep 2
export WILDBORNE_RELEASES=http://127.0.0.1:8000
limited() { "$@" & local game=$! waited=0; while kill -0 $game 2>/dev/null && [ $waited -lt 150 ]; do sleep 1; waited=$((waited + 1)); done; kill -9 $game 2>/dev/null; wait $game 2>/dev/null; }
for way in reload quit; do
  how="by reloading"; [ $way = reload ] || how="by quitting"
  folder="$top/$way"; mkdir -p "$folder"; seen="$folder"; command -v cygpath >/dev/null && seen="$(cygpath -m "$folder")"
  export WILDBORNE_PROBE="$seen" WILDBORNE_PROBE_WAY=$way; unset WILDBORNE_PROBE_LAST
  # Each way begins with the old game file again. On macOS it lies elsewhere in the bundle.
  pack="$(dirname "$program")/Wildborne.pck"; [ -f "$pack" ] || pack="$(dirname "$program")/../Resources/Wildborne.pck"
  [ -f "$top/old.pck" ] || cp "$pack" "$top/old.pck"; cp "$top/old.pck" "$pack"
  limited "$program" --headless --audio-driver Dummy >"$folder/first.log" 2>&1
  if [ $way = quit ]; then WILDBORNE_PROBE_LAST=1 limited "$program" --headless --audio-driver Dummy >"$folder/second.log" 2>&1
  else for i in $(seq 90); do [ -s "$folder/updated.txt" ] && break; sleep 1; done; fi
  now="$(cat "$folder/updated.txt" 2>/dev/null)"
  if [ "$now" = "$version" ]; then tell notice "updates itself $how: 0.0.1 came back as $now"
  else tell warning "the update $how did not work, came back as '${now:-nothing}': $(grep -ahE 'probe:|Update:|ERROR' "$folder"/*.log | head -8 | tr '\r\n' '  ' | cut -c1-700)"; fi
done
rm -f "$top/old.pck"
exit 0
