#!/usr/bin/env bash
# Packs what tools/export.sh made for a GitHub release, into builds/release (or $WB_RELEASE):
# one archive per system for new players, one game file per system for the updater with the
# list of its pieces, and the note that tells running games about them.   tools/release.sh "What is new in one line"
set -euo pipefail
cd "$(dirname "$0")/.."
version="$(sed -n 's|^config/version="\(.*\)"|\1|p' project.godot)"
engine="$(tools/wb godot --headless --script res://tools/engine_name.gd 2>/dev/null </dev/null | sed -n 's/^engine: //p')"
[ -n "$version" ] && [ -n "$engine" ] || { echo "The version or the engine is unknown"; exit 1; }
builds="${WB_BUILDS:-builds}"; out="${WB_RELEASE:-builds/release}"
rm -rf "$out"; mkdir -p "$out"
python3 -I - "$builds" "$out" "$version" "$engine" "${1:-}" <<'P'
import hashlib, json, os, shutil, subprocess, sys, tarfile, zipfile
builds, out, version, engine, headline = sys.argv[1:]
packs = {}

def pack(system, source):
    name = f"wildborne-{system}.pck"
    target = os.path.join(out, name)
    with source() as a, open(target, "wb") as b:
        shutil.copyfileobj(a, b, 1 << 20)
    with open(target, "rb") as f:
        packs[system] = {"name": name, "size": os.path.getsize(target), "sha256": hashlib.file_digest(f, "sha256").hexdigest()}

def fresh(info):
    # Nobody needs to know on which machine it was packed.
    info.uid = info.gid = 0
    info.uname = info.gname = ""
    return info

linux = os.path.join(builds, "linux")
if os.path.isdir(linux):
    with tarfile.open(os.path.join(out, f"Wildborne-{version}-linux.tar.gz"), "w:gz", compresslevel=6) as t:
        for name in ("Wildborne.x86_64", "Wildborne.pck"):
            t.add(os.path.join(linux, name), f"Wildborne/{name}", filter=fresh)
    pack("linux", lambda: open(os.path.join(linux, "Wildborne.pck"), "rb"))
windows = os.path.join(builds, "windows")
if os.path.isdir(windows):
    with zipfile.ZipFile(os.path.join(out, f"Wildborne-{version}-windows.zip"), "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for name in ("Wildborne.exe", "Wildborne.pck"):
            z.write(os.path.join(windows, name), f"Wildborne/{name}")
    pack("windows", lambda: open(os.path.join(windows, "Wildborne.pck"), "rb"))
macos = os.path.join(builds, "macos", "Wildborne.zip")
if os.path.isfile(macos):
    shutil.copyfile(macos, os.path.join(out, f"Wildborne-{version}-macos.zip"))
    pack("macos", lambda: zipfile.ZipFile(macos).open("Wildborne.app/Contents/Resources/Wildborne.pck"))
android = os.path.join(builds, "android", "Wildborne.apk")
if os.path.isfile(android):
    # Android has no updater. The note only lets the game say that this version is out.
    name = f"Wildborne-{version}-android.apk"
    shutil.copyfile(android, os.path.join(out, name))
    with open(android, "rb") as f:
        phone = {"name": name, "size": os.path.getsize(android), "sha256": hashlib.file_digest(f, "sha256").hexdigest()}
# Written by the game's own code, so that both sides mean the same by a piece.
os.environ["WB_DOCKER_ARGS"] = f"{os.environ.get('WB_DOCKER_ARGS', '')} -v {os.path.abspath(out)}:/release"
subprocess.run(["tools/wb", "godot", "--headless", "--script", "res://tools/pack_pieces.gd", "--"] + [f"/release/{p['name']}" for p in packs.values()], check=True, stdin=subprocess.DEVNULL)
for p in packs.values():
    name = p["name"].replace(".pck", ".pieces")
    with open(os.path.join(out, name), "rb") as f:
        p["pieces"] = {"name": name, "size": os.path.getsize(f.name), "sha256": hashlib.file_digest(f, "sha256").hexdigest()}
if os.path.isfile(android):
    packs["android"] = phone
with open(os.path.join(out, "update.json"), "w") as f:
    json.dump({"version": version, "headline": headline, "engine": engine, "packs": packs}, f, indent="\t")
P
echo "Version $version for $engine:"; du -h "$out"/* | sed "s|$out/||"
