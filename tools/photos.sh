#!/usr/bin/env bash
# Plays the real game on a virtual screen and photographs it into .cache/shots.
#   tools/photos.sh start,run pack,night     one container per argument, scenes separated by commas
#   SHOT=place_shot tools/photos.sh caves    scenes from another script
#   RES=960x540 tools/photos.sh forest       smaller pictures are faster
cd "$(dirname "$0")/.." || exit 1
mkdir -p .cache/shots
# A mistake in the script would otherwise only show after the time is up.
if tools/wb godot --headless --quit-after 1 "res://tests/support/${SHOT:-play_shot}.tscn" 2>&1 | grep -A2 'Parse Error\|Compile Error'; then exit 1; fi
export WB_DOCKER_ARGS="--memory 3700m --memory-swap 3700m"
for group in "$@"; do
  # Each game takes over 3 GB, because the picture is drawn without a graphics card.
  while [ "$(jobs -rp | wc -l)" -ge 1 ]; do wait -n; done
  # No old picture may pass for a new one when a run fails.
  for scene in ${group//,/ }; do rm -f ".cache/shots/${scene#place_}.jpg" .cache/shots/"$scene"_*.jpg; done
  timeout 80 tools/wb shot --resolution "${RES:-1280x720}" --fixed-fps 12 "res://tests/support/${SHOT:-play_shot}.tscn" -- /game/.cache/shots ${group//,/ } 2>&1 \
    | grep -E 'SCRIPT|ERROR|Killed| ms: |at: [a-z_]+ \(res' | sed "s/^/[$group] /" &
done
wait
