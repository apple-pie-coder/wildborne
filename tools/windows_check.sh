#!/usr/bin/env bash
# Lets the Windows build play itself under Wine, without a screen and drawing (4 minutes).
# The picture and the logs go to .cache/windows.   tools/windows_check.sh
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
docker image inspect wildborne-wine >/dev/null 2>&1 || docker build -q -t wildborne-wine tools/docker/wine
mkdir -p .cache/windows
docker run --rm --init --memory "${WB_MEMORY:-4400m}" --network none -v "$PWD:/game:ro" -v "$PWD/.cache/windows:/out" -w /out wildborne-wine timeout 700 bash -c '
  export HOME=/tmp/home; mkdir -p $HOME; xvfb-run -a wineboot -i >/dev/null 2>&1
  # Wine shows the folders of this computer as drive Z.
  printf "#!/bin/sh\nexec wine /game/builds/windows/Wildborne.exe \"\$@\"\n" >/tmp/run; printf "#!/bin/sh\necho Z:\$2\n" >/usr/local/bin/cygpath; chmod +x /tmp/run /usr/local/bin/cygpath
  WB_MUST_DRAW=1 WB_DRAW_LIMIT=500 xvfb-run -a -s "-screen 0 1280x720x24" /game/tools/start_check.sh "Windows (Wine)" /tmp/run windows.png'
