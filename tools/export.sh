#!/usr/bin/env bash
# Exports the game for the named platforms (default: linux windows macos) into builds/,
# then smoke-tests the Linux build on a virtual screen. Exits with an error if anything fails.
set -euo pipefail
cd "$(dirname "$0")/.."
kind="${WB_EXPORT:-release}"
targets=("$@"); [ $# -gt 0 ] || targets=(linux windows macos)
declare -A name=([linux]=Linux [windows]=Windows [macos]=macOS [android]=Android)
declare -A file=([linux]=Wildborne.x86_64 [windows]=Wildborne.exe [macos]=Wildborne.zip [android]=Wildborne.apk)
for t in "${targets[@]}"; do
  out="builds/$t/${file[$t]}"; mkdir -p "builds/$t"; rm -f "$out"
  log="$(tools/wb godot --headless --export-"$kind" "${name[$t]}" "$out" 2>&1)" || { echo "$log" | tail -20; echo "$t: export FAILED"; exit 1; }
  # Godot can report success although something went wrong, so look for the file and the log.
  if [ ! -s "$out" ] || grep -q "ERROR" <<<"$log"; then grep -A2 "ERROR" <<<"$log" | head -20; echo "$t: export FAILED"; exit 1; fi
  echo "$t: exported, $(du -sh "builds/$t" | cut -f1)"
done
if [[ " ${targets[*]} " == *" linux "* ]]; then
  docker run --rm --init -v "$PWD/builds:/builds" -e HOME=/tmp/home wildborne-dev timeout 170 xvfb-run -a -s "-screen 0 1920x1080x24" \
    /builds/linux/Wildborne.x86_64 --audio-driver Dummy --resolution 320x180 -- --smoke-test /builds/linux-smoke.png 2>&1 | grep -E "smoke:|ERROR" | tee builds/linux-smoke.txt
  grep -q "smoke: PASS" builds/linux-smoke.txt
fi
