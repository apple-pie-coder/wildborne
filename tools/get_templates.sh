#!/usr/bin/env bash
# Fetches Godot's export templates for Linux, Windows, macOS and Android, checks them, and puts them
# where the Docker image looks for them.   tools/get_templates.sh [target folder]
# With WB_IOS=1 also the one that tools/xcode_project.sh needs.
set -euo pipefail
cd "$(dirname "$0")/.."
version=4.8; target="${1:-.cache/home/.local/share/godot/export_templates/$version.stable}"
wanted=(version.txt linux_debug.x86_64 linux_release.x86_64 windows_debug_x86_64.exe windows_release_x86_64.exe macos.zip android_debug.apk android_release.apk)
[ -z "${WB_IOS:-}" ] || wanted+=(ios.zip)
complete=1; for f in "${wanted[@]}"; do [ -s "$target/$f" ] || complete=0; done
[ "$complete" = 0 ] || { echo "The templates are there already"; exit 0; }
mkdir -p .cache/tmp; work="$(mktemp -d -p "$PWD/.cache/tmp")"; trap 'rm -rf "$work"' EXIT
base="https://github.com/godotengine/godot-builds/releases/download/$version-stable"; file="Godot_v$version-stable_export_templates.tpz"
curl -fsSL --retry 3 -o "$work/$file" "$base/$file"
(cd "$work" && curl -fsSL "$base/SHA512-SUMS.txt" | grep " $file\$" | sha512sum -c -)
mkdir -p "$target"; unzip -qjo "$work/$file" "${wanted[@]/#/templates/}" -d "$target"
ls -la "$target"
