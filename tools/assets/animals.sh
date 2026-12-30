#!/usr/bin/env bash
# Builds the animals with Blender, two at a time:  tools/assets/animals.sh [duck stag doe hare boar wolf fox pike perch trout mackerel cod flounder horse goat hen cock]
cd "$(dirname "$0")/../.." || exit 1
names=("$@"); [ $# -gt 0 ] || names=(duck stag doe hare boar wolf fox pike perch trout mackerel cod flounder horse goat hen cock)
printf '%s\n' "${names[@]}" | xargs -P 2 -I{} sh -c 'docker run --rm --init --network none -v "$PWD:/game" wildborne-blender blender -b --disable-autoexec --python /game/tools/assets/build_animals.py -- {} 2>&1 | grep -E "ANIMAL|Error|error|line [0-9]+" '
