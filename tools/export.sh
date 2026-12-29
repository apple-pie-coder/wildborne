#!/usr/bin/env bash
# Exports the game for the named platforms (default: linux windows macos; also android) into builds/,
# then smoke-tests the Linux build on a virtual screen. Exits with an error if anything fails.
set -euo pipefail
cd "$(dirname "$0")/.."
kind="${WB_EXPORT:-release}"
targets=("$@"); [ $# -gt 0 ] || targets=(linux windows macos)
declare -A name=([linux]=Linux [windows]=Windows [macos]=macOS [android]=Android)
declare -A file=([linux]=Wildborne.x86_64 [windows]=Wildborne.exe [macos]=Wildborne.zip [android]=Wildborne.apk)
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
if [[ " ${targets[*]} " == *" android "* ]]; then source tools/android_key.sh; fi
export_one() {
  local t="$1" out="builds/$1/${file[$1]}" log image=wildborne-dev extra=()
  if [ "$t" = android ]; then image=wildborne-android; extra=("${android_key[@]}"); fi
  mkdir -p "builds/$t"; rm -f "$out"
  # Each platform exports from its own copy: Godot keeps working files in the project while exporting.
  mkdir -p "$work/$t"; tar -c --exclude=./.git --exclude=./.cache --exclude=./builds . | tar -x -C "$work/$t"
  log="$(docker run --rm --init -v "$work/$t:/game" -v "$PWD/builds:/game/builds" -e HOME=/home/wb -v "$PWD/.cache/home:/home/wb" "${extra[@]}" $image \
    godot --headless --export-"$kind" "${name[$t]}" "$out" 2>&1)" || { echo "$log" | tail -20; echo "$t: export FAILED"; return 1; }
  # Godot can report success although something went wrong, so look for the file and the log.
  if [ ! -s "$out" ] || grep -q "ERROR" <<<"$log"; then grep -A2 "ERROR" <<<"$log" | head -20; echo "$t: export FAILED"; return 1; fi
  echo "$t: exported, $(du -sh "builds/$t" | cut -f1)"
}
jobs=(); for t in "${targets[@]}"; do export_one "$t" & jobs+=($!); done
failed=0; for j in "${jobs[@]}"; do wait "$j" || failed=1; done; [ "$failed" = 0 ] || exit 1
if [[ " ${targets[*]} " == *" linux "* ]]; then
  # Compiling shaders in software takes most of a first run, over three minutes, so their cache is
  # kept. Saves are deleted by the test. GitHub's computers are slower and get more time.
  mkdir -p .cache/smoke_home
  docker run -t --rm --init -v "$PWD/builds:/builds" -v "$PWD/.cache/smoke_home:/tmp/home" -e HOME=/tmp/home wildborne-dev timeout "${WB_SMOKE_LIMIT:-260}" xvfb-run -a -s "-screen 0 1920x1080x24" \
    /builds/linux/Wildborne.x86_64 --audio-driver Dummy --resolution 320x180 -- --smoke-test /builds/linux-smoke.png 2>&1 | grep -E "smoke:|ERROR" | tee builds/linux-smoke.txt
  grep -q "smoke: PASS" builds/linux-smoke.txt && ! grep -q "FAIL" builds/linux-smoke.txt
fi
