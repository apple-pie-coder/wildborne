#!/usr/bin/env bash
# Plays an update from end to end with the files as they are now: a game that runs from a Git
# folder notices a push, installs it beside itself, reloads into it and goes on in the same
# save. Pictures and logs go to .cache/updates.  tools/update_test.sh [menu] [game]
cd "$(dirname "$0")/.." || exit 1
ways=("$@"); [ $# -gt 0 ] || ways=(menu game)
out="$PWD/.cache/updates"; mkdir -p "$out"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
git init -q --bare -b main "$work/hub"; git init -q -b main "$work/maker"
git ls-files -co --exclude-standard -z | xargs -0 cp --parents -t "$work/maker" 2>/dev/null
save() { git -C "$work/maker" add -A; git -C "$work/maker" -c user.name=Test -c user.email=test@example.invalid commit -qm "$1"; git -C "$work/maker" push -q "$work/hub" HEAD:main; }
save "The version being played"
for way in "${ways[@]}"; do
  mkdir -p "$work/$way"; git clone -q "$work/hub" "$work/$way/player"; git -C "$work/$way/player" remote set-url origin /work/hub
  mkdir -p "$work/$way/player/.godot"; cp -r .godot/. "$work/$way/player/.godot/"
done
sed -i 's|^config/version=.*|config/version="9.9.9"|' "$work/maker/project.godot"
cp "$work/maker/assets/audio/pickup.wav" "$work/maker/assets/audio/brand_new_sound.wav"
save "A push that arrived while the game was running"
cat >"$work/screen.py" <<'P'
# Turns the memory of the virtual screen into a picture. Fails while it is still one flat colour.
import struct, sys
from PIL import Image
data = open("/tmp/fb/Xvfb_screen0", "rb").read()
head = struct.unpack(">25I", data[:100])
start = head[0] + head[19] * 12
picture = Image.frombuffer("RGB", (head[4], head[5]), data[start:start + head[12] * head[5]], "raw", "BGRX", head[12], 1)
picture.save(sys.argv[1], quality=92)
sys.exit(0 if len(picture.resize((64, 36)).getcolors(4000)) > 600 else 1)
P
play() {
  local way="$1" size=1280x720; [ "$way" = game ] && size=960x540
  # Without xvfb-run, because the screen has to outlive the first game.
  # The limit keeps a shortage of memory inside this test.
  docker run --rm --init --memory 3g --memory-swap 3g -v "$work:/work" -v "$out:/out" -e HOME=/work/$way -e WAY="$way" -e SIZE="$size" wildborne-dev timeout 125 bash -c '
    mkdir -p /tmp/fb; Xvfb :7 -screen 0 1600x900x24 -fbdir /tmp/fb >/dev/null 2>&1 & sleep 1; export DISPLAY=:7
    godot --audio-driver Dummy --resolution $SIZE --path /work/$WAY/player res://tests/support/update_play.tscn -- /out $WAY 2>&1
    code=$?; echo "first game ended with $code after $SECONDS s"; [ $code = 0 ] || exit 1
    until python3 /work/screen.py /out/after_$WAY.jpg; do sleep 0.5; done; sleep 2; python3 /work/screen.py /out/after_$WAY.jpg
    for one in /proc/[0-9]*/cmdline; do tr "\0" " " <$one; echo; done 2>/dev/null | grep "^[^ ]*godot --path"
    echo "most memory used: $(( $(cat /sys/fs/cgroup/memory.peak) / 1048576 )) MB"
    echo "second game shows itself after $SECONDS s"' >"$out/$way.log" 2>&1
}
# One after the other: a game and the install beside it need up to 2 GB together.
for way in "${ways[@]}"; do play "$way"; done
failed=0
# What comes after the last line is only the screen being taken away from the second game.
for way in "${ways[@]}"; do sed -i '/^second game shows itself/q' "$out/$way.log"; done
for way in "${ways[@]}"; do
  got="$(sed -n 's|^config/version="\(.*\)"|\1|p' "$work/$way/player/project.godot")"
  if [ "$got" = 9.9.9 ] && [ -f "$work/$way/player/.cache/update/project.godot" ] && ls "$work/$way/player/.godot/imported/" | grep -q brand_new_sound && grep -q -- "--updated" "$out/$way.log" && grep -q "^second game" "$out/$way.log" && ! grep -q "FAIL\|ERROR:" "$out/$way.log"; then echo "$way: PASS, runs version $got"; else echo "$way: FAIL, has version $got"; tail -15 "$out/$way.log"; failed=1; fi
done
exit $failed
