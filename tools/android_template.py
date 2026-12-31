#!/usr/bin/env python3
"""Makes a copy of Godot's Android template whose game stays open when the phone changes its network.

Android closes and reopens an activity whenever something changes that its manifest does not name.
A game of Godot does not survive that: it ends. The template names language, size, font and more,
but not the mobile network, which changes at a border, with another SIM card, and a few seconds after
a phone was started for the first time.

    tools/android_template.py android_release.apk copy.apk
"""
import struct
import sys
import zipfile

CONFIG_CHANGES = 0x0101001F
# mcc and mnc (the network), touchscreen, colorMode
ADDED = 0x0001 | 0x0002 | 0x0008 | 0x4000
XML, RESOURCE_MAP, START_ELEMENT = 0x0003, 0x0180, 0x0102


def with_more_changes(manifest: bytes) -> tuple[bytes, list[tuple[int, int]]]:
    """The manifest in Android's binary form, and what every activity had before and has now."""
    data = bytearray(manifest)
    kind, header, size = struct.unpack_from("<HHI", data, 0)
    if kind != XML or size != len(data):
        sys.exit("this is not a manifest in Android's binary form")
    ids: tuple[int, ...] = ()
    found = []
    at = header
    while at < size:
        kind, header, length = struct.unpack_from("<HHI", data, at)
        if length < 8 or at + length > size:
            sys.exit("the manifest is damaged")
        if kind == RESOURCE_MAP:
            ids = struct.unpack_from(f"<{(length - header) // 4}I", data, at + header)
        elif kind == START_ELEMENT:
            body = at + header
            first, step, count = struct.unpack_from("<HHH", data, body + 8)
            for i in range(count):
                attribute = body + first + i * step
                name = struct.unpack_from("<I", data, attribute + 4)[0]
                if name < len(ids) and ids[name] == CONFIG_CHANGES:
                    before = struct.unpack_from("<I", data, attribute + 16)[0]
                    struct.pack_into("<I", data, attribute + 16, before | ADDED)
                    found.append((before, before | ADDED))
        at += length
    return bytes(data), found


def main(source: str, target: str) -> None:
    changed = []
    with zipfile.ZipFile(source) as old, zipfile.ZipFile(target, "w") as new:
        for entry in old.infolist():
            data = old.read(entry)
            if entry.filename == "AndroidManifest.xml":
                data, changed = with_more_changes(data)
            # Every file stays packed or unpacked as it was: Android insists on it for some. Godot
            # packs them again, so it may be done quickly here.
            new.writestr(entry, data, compress_type=entry.compress_type, compresslevel=1)
    if not changed:
        sys.exit("no activity in the template says which changes it sits out")
    print("template: " + ", ".join(f"{before:#x} is now {now:#x}" for before, now in changed))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(*sys.argv[1:])
