#!/usr/bin/env python3
"""Lets models share their pictures. A built model carries every picture inside, so the same
wood lay in seven files and seven times in graphics memory. This moves the pictures of all
models built here to assets/shared, once each, and leaves a link in the model. Run it after
new models were built, before texture_formats.py:

    docker run --rm -v "$PWD:/game" wildborne-dev python3 tools/assets/share_pictures.py

A picture is named after what is in it, so a changed one gets a new name, and pictures that
no model uses any more are deleted. Animals do not share anything and stay as they are.
"""
import hashlib
import json
import os
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets"
SHARED = ASSETS / "shared"
FOLDERS = ("building", "characters", "items", "nature", "places")
ENDINGS = {"image/jpeg": ".jpg", "image/png": ".png"}
# With small versions for the distance. Godot fills in the rest, texture_formats.py the format.
NOTE = '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://%s"\n\n[params]\n\n%s'


def read(path: Path) -> tuple[dict, bytes]:
    data = path.read_bytes()
    length = struct.unpack("<I", data[12:16])[0]
    start = 20 + length
    return json.loads(data[20:start]), data[start + 8:]


def write(path: Path, j: dict, binary: bytes) -> None:
    text = json.dumps(j, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(binary)) + struct.pack("<II", len(text), 0x4E4F534A) + text
                     + struct.pack("<II", len(binary), 0x004E4942) + binary)


def share(path: Path) -> int:
    """Moves what is still inside to the shared folder. Returns how many pictures that were."""
    j, binary = read(path)
    inside = [image for image in j.get("images", []) if "bufferView" in image]
    if not inside:
        return 0
    gone = set()
    for number, image in enumerate(j["images"]):
        if "bufferView" not in image:
            continue
        view = j["bufferViews"][image["bufferView"]]
        start = view.get("byteOffset", 0)
        picture = binary[start:start + view["byteLength"]]
        name = hashlib.sha256(picture).hexdigest()[:12] + ENDINGS[image["mimeType"]]
        own = path.with_name(f"{path.stem}_{image.get('name', f'img{number}')}{ENDINGS[image['mimeType']]}")
        target = SHARED / name
        if not target.exists():
            SHARED.mkdir(exist_ok=True)
            target.write_bytes(picture)
        note = target.with_name(name + ".import")
        if not note.exists():
            old = own.with_name(own.name + ".import")
            params = re.search(r"^\[params\]\n+(.*)", old.read_text(), re.M | re.S).group(1) if old.exists() else "compress/mode=2\nmipmaps/generate=true\n"
            note.write_text(NOTE % (target.relative_to(ROOT), params))
        gone.add(image.pop("bufferView"))
        image.pop("mimeType")
        image["uri"] = os.path.relpath(target, path.parent)
        # What Godot unpacked for this model alone.
        for left in (own, own.with_name(own.name + ".import")):
            left.unlink(missing_ok=True)
    kept, new_binary, moved = [], bytearray(), {}
    for number, view in enumerate(j["bufferViews"]):
        if number in gone:
            continue
        start = view.get("byteOffset", 0)
        new_binary += b"\0" * (-len(new_binary) % 4)
        moved[number] = len(kept)
        kept.append({**view, "byteOffset": len(new_binary)})
        new_binary += binary[start:start + view["byteLength"]]
    new_binary += b"\0" * (-len(new_binary) % 4)
    for accessor in j.get("accessors", []):
        if "bufferView" in accessor:
            accessor["bufferView"] = moved[accessor["bufferView"]]
    j["bufferViews"] = kept
    j["buffers"] = [{"byteLength": len(new_binary)}]
    write(path, j, bytes(new_binary))
    return len(inside)


def main() -> None:
    models = [path for folder in FOLDERS for path in sorted((ASSETS / folder).rglob("*.glb"))]
    if "--check" in sys.argv:
        inside = {path.name: sum("bufferView" in image for image in read(path)[0].get("images", [])) for path in models}
        used = {image["uri"].rsplit("/", 1)[-1] for path in models for image in read(path)[0].get("images", []) if "uri" in image}
        there = {path.name for path in SHARED.iterdir() if path.suffix != ".import"} if SHARED.exists() else set()
        print(f"{sum(inside.values())} pictures still inside models, {len(used - there)} missing, {len(there - used)} unused")
        sys.exit(1 if sum(inside.values()) or used != there else 0)
    count = sum(share(path) for path in models)
    used = {image["uri"].rsplit("/", 1)[-1] for path in models for image in read(path)[0].get("images", []) if "uri" in image}
    for path in list(SHARED.iterdir()) if SHARED.exists() else []:
        if path.name.removesuffix(".import") not in used:
            path.unlink()
    # What an earlier version of a model had more of.
    for path in models:
        for left in path.parent.glob(f"{path.stem}_img*"):
            left.unlink()
    print(f"{count} pictures moved, {len(used)} shared by {len(models)} models")


main()
