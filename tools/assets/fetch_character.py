#!/usr/bin/env python3
"""Download the CC0 MakeHuman files that build_character.py needs, all pinned.

Only data released as CC0 is fetched. MakeHuman's program code (AGPL) is not used.
"""
import hashlib, io, os, sys, urllib.request, zipfile
ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "..", ".cache", "people"))
COMMIT = "a8bc2d54ff0ac92e78ff71431b1023eda42bf482"
SOURCE = f"https://codeload.github.com/makehumancommunity/makehuman/zip/{COMMIT}"
PACK = "https://files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip"
PACK_SHA256 = "b542127a8e25547c7c29c19f2d1d2adb9a664c80396ecd694095dbc8028a0107"
WANTED = ("LICENSE.ASSETS.md", "makehuman/data/3dobjs/", "makehuman/data/rigs/", *("makehuman/data/targets/%s/" % n for n in ("macrodetails", "head", "nose", "chin", "cheek", "mouth", "eyes", "forehead", "expression")))

def get(url):
    request = urllib.request.Request(url, headers={"User-Agent": "game-asset-fetcher/1.0"})
    return urllib.request.urlopen(request, timeout=110).read()

def unpack(data, folder, strip, wanted=("",)):
    count = 0
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        for entry in archive.infolist():
            name = "/".join(entry.filename.split("/")[strip:])
            if entry.is_dir() or not name or not name.startswith(tuple(wanted)): continue
            target = os.path.abspath(os.path.join(folder, name))
            if not target.startswith(os.path.abspath(folder) + os.sep): raise SystemExit("refusing path outside cache: " + name)
            os.makedirs(os.path.dirname(target), exist_ok=True); open(target, "wb").write(archive.read(entry)); count += 1
    return count

pack = get(PACK)
if hashlib.sha256(pack).hexdigest() != PACK_SHA256: raise SystemExit("checksum mismatch: " + PACK)
print(unpack(get(SOURCE), os.path.join(ROOT, "dl", "mh"), 1, WANTED), "base files,", unpack(pack, os.path.join(ROOT, "mhassets"), 0), "clothing and skin files")
