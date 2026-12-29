#!/usr/bin/env bash
# Makes an Xcode project of the game for iPhone and iPad and packs it into
# builds/release/Wildborne-VERSION-xcode.zip. Building the app itself needs Xcode on a Mac:
# docs/DEPLOYMENT.md says how. The first time it needs WB_IOS=1 tools/get_templates.sh.
#   tools/xcode_project.sh
set -euo pipefail
cd "$(dirname "$0")/.."
kind="${WB_EXPORT:-release}"; version="$(sed -n 's|^config/version="\(.*\)"|\1|p' project.godot)"
mkdir -p .cache/tmp builds/release; work="$(mktemp -d -p .cache/tmp)"; trap 'rm -rf "$work"' EXIT
mkdir -p "$work/project" "$work/out"; tar -c --exclude=./.git --exclude=./.cache --exclude=./builds . | tar -x -C "$work/project"
log="$(docker run --rm --init -v "$PWD/$work/project:/game" -v "$PWD/$work/out:/out" -v "$PWD/.cache/home:/home/wb" wildborne-dev \
  godot --headless --export-"$kind" iPhone /out/Wildborne.ipa 2>&1)" || true
project="$work/out/Wildborne.xcodeproj/project.pbxproj"
if [ ! -s "$project" ] || [ ! -s "$work/out/Wildborne.pck" ]; then echo "$log" | tail -30; echo "xcode: export FAILED"; exit 1; fi
grep -E "ERROR|WARNING" <<<"$log" | sort -u | head -10 || true
# Godot insists on a team. Whoever opens the project chooses their own in Xcode.
sed -i 's/= AAAAAAAAAA;/= "";/' "$project"; sed -i 's/AAAAAAAAAA//' "$work/out/Wildborne/export_options.plist"
python3 -I tools/check_xcode_project.py "$work/out"
out="builds/release/Wildborne-$version-xcode.zip"; rm -f "$out"
mv "$work/out" "$work/Wildborne-xcode"
python3 -I - "$work" "$out" <<'P'
import os, sys, zipfile
top, out = sys.argv[1:]
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
    for folder, _, files in os.walk(os.path.join(top, "Wildborne-xcode")):
        for name in sorted(files):
            path = os.path.join(folder, name)
            z.write(path, os.path.relpath(path, top))
P
echo "$out: $(du -h "$out" | cut -f1)"
