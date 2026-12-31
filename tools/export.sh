#!/usr/bin/env bash
# Exports the game for the named platforms (default: linux windows macos; also android) into builds/,
# then smoke-tests the Linux build on a virtual screen. Exits with an error if anything fails.
set -euo pipefail
cd "$(dirname "$0")/.."
kind="${WB_EXPORT:-release}"
targets=("$@"); [ $# -gt 0 ] || targets=(linux windows macos)
declare -A name=([linux]=Linux [windows]=Windows [macos]=macOS [android]=Android)
declare -A file=([linux]=Wildborne.x86_64 [windows]=Wildborne.exe [macos]=Wildborne.zip [android]=Wildborne.apk)
# Not in /tmp, which is a small disk made of memory on some computers.
mkdir -p .cache/tmp; work="$(mktemp -d -p "$PWD/.cache/tmp")"; trap 'rm -rf "$work"' EXIT
if [[ " ${targets[*]} " == *" android "* ]]; then source tools/android_key.sh; fi
# Android only installs a version over another one when its whole number is higher: 1.2.3 is 10203.
# WB_ANDROID_ABI=x86_64 makes a package for the emulator, and WB_ANDROID_ARGS are words the
# game is always started with, because nobody can type any on a phone.
prepare_android() {
  local version code
  version="$(sed -n 's|^config/version="\(.*\)"|\1|p' project.godot)"
  code="$(awk -F. '{ print $1 * 10000 + $2 * 100 + $3 }' <<<"$version")"
  sed -i "s|^version/code=.*|version/code=$code|" "$1"
  [ -z "${WB_ANDROID_ABI:-}" ] || sed -i -e "s|^architectures/arm64-v8a=.*|architectures/arm64-v8a=false|" -e "s|^architectures/$WB_ANDROID_ABI=.*|architectures/$WB_ANDROID_ABI=true|" "$1"
  [ -z "${WB_ANDROID_ARGS:-}" ] || sed -i "s|^version/code=.*|&\ncommand_line/extra_args=\"$WB_ANDROID_ARGS\"|" "$1"
  # A template whose game stays open when the phone finds another network.
  tools/android_template.py ".cache/home/.local/share/godot/export_templates/4.8.stable/android_$kind.apk" "$work/template.apk" >"$work/template.txt"
  sed -i "s|^version/code=.*|&\ncustom_template/$kind=\"/template.apk\"|" "$1"
}
export_one() {
  local t="$1" out="builds/$1/${file[$1]}" log image=wildborne-dev extra=()
  if [ "$t" = android ]; then image=wildborne-android; extra=("${android_key[@]}"); fi
  mkdir -p "builds/$t"; rm -f "$out"
  # Each platform exports from its own copy: Godot keeps working files in the project while exporting.
  mkdir -p "$work/$t"; tar -c --exclude=./.git --exclude=./.cache --exclude=./builds . | tar -x -C "$work/$t"
  # For tools/update_check.sh: a game that takes itself for an older one.
  [ -z "${WB_VERSION:-}" ] || sed -i "s|^config/version=.*|config/version=\"$WB_VERSION\"|" "$work/$t/project.godot"
  if [ "$t" = android ]; then prepare_android "$work/$t/export_presets.cfg"; extra+=(-v "$work/template.apk:/template.apk:ro"); fi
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
    /builds/linux/Wildborne.x86_64 --audio-driver Dummy --resolution 320x180 -- --smoke-test /builds/linux-smoke.png 2>&1 | tee "$work/played" | grep -E "smoke:|ERROR" | tee builds/linux-smoke.txt
  grep -q "smoke: PASS" builds/linux-smoke.txt && ! grep -q "FAIL" builds/linux-smoke.txt
  tr -d '\r' <"$work/played" | grep "^definition " | sort >"$work/theirs" || true
  # Every number in the exported game has to be the one in the project. All systems are packed the same way.
  docker run --rm --init -v "$PWD:/game" -v "$PWD/.cache/home:/home/wb" wildborne-dev godot --headless --script res://tools/definitions.gd 2>/dev/null </dev/null | tr -d '\r' | grep "^definition " | sort >"$work/ours"
  if [ ! -s "$work/ours" ] || ! diff "$work/ours" "$work/theirs" >"$work/differ"; then echo "The definitions in the exported game are not those of the project:"; head -20 "$work/differ"; exit 1; fi
  echo "definitions: the same as in the project"
fi
