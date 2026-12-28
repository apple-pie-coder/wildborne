#!/usr/bin/env bash
# Plays the real game on a virtual screen and photographs it into .cache/shots.
#   tools/photos.sh start,run pack,night     one container per argument, scenes separated by commas
#   RES=960x540 tools/photos.sh forest       smaller pictures are faster
cd "$(dirname "$0")/.." || exit 1
mkdir -p .cache/shots
for group in "$@"; do
  # No old picture may pass for a new one when a run fails.
  for scene in ${group//,/ }; do rm -f ".cache/shots/${scene#place_}.jpg" .cache/shots/"$scene"_*.jpg; done
  timeout 80 tools/wb shot --resolution "${RES:-1280x720}" --fixed-fps 12 res://tests/support/play_shot.tscn -- /game/.cache/shots ${group//,/ } 2>&1 \
    | grep -E 'SCRIPT|ERROR| ms: |at: [a-z_]+ \(res' | sed "s/^/[$group] /" &
done
wait
