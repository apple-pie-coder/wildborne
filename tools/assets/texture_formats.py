#!/usr/bin/env python3
"""Decides how every texture of the 3D world is kept in graphics memory, and writes that
into its .import file. Run it after new models were built and share_pictures.py has run:

    docker run --rm -v "$PWD:/game" wildborne-dev python3 tools/assets/texture_formats.py

Uncompressed, the textures took over 600 MB. Compressed they take a quarter (skin, fur and
bark that is seen from close by) or an eighth of that. Pictures of the interface stay as they are.
"""
import re
import sys
from pathlib import Path

from PIL import Image, ImageStat

ROOT = Path(__file__).resolve().parents[2]
# Seen from close by, with fine shades that the smaller format would turn into steps.
FINE = ("assets/animals", "assets/characters")
PLAIN = ("assets/shared", "assets/items", "assets/building", "assets/places", "assets/nature")
# Larger than anybody can see: relief under layers of fur, a fish as long as an arm, a hen.
LIMITS = {
    "wolf_wolf_coat.jpg": 1024, "wolf_wolf_fur.jpg": 1024, "fox_fox_coat.jpg": 1024, "fox_fox_fur.jpg": 1024,
    "pike_ESOX-V2.png": 512, "pike_scales.png": 512, "hen_UV-Texture.jpg": 512, "hen_ChickenNorm.jpg": 512, "cock_Rooster-UV.jpg": 512,
    "horse_HorseMain4k00Norm00-small.jpg": 512,
}
# Icons and pictures without mipmaps belong to the interface or are cut out by shaders that need clean edges.


def is_normal_map(picture: Image.Image) -> bool:
    small = picture.convert("RGB").resize((64, 64))
    red, green, blue = ImageStat.Stat(small).mean
    return abs(red - 128) < 10 and abs(green - 128) < 10 and blue > 205


def main() -> None:
    changed = 0
    kinds = {"normal": 0, "fine": 0, "plain": 0}
    for folder in FINE + PLAIN:
        for note in sorted((ROOT / folder).rglob("*.import")):
            text = note.read_text()
            if 'importer="texture"' not in text or "mipmaps/generate=true" not in text:
                continue
            kind = "normal" if is_normal_map(Image.open(note.with_suffix(""))) else ("fine" if folder in FINE else "plain")
            kinds[kind] += 1
            new = text
            for key, value in (("mode", "2"), ("high_quality", "true" if kind == "fine" else "false"), ("normal_map", "1" if kind == "normal" else "2")):
                new = re.sub(rf"^compress/{key}=.*$", f"compress/{key}={value}", new, flags=re.M)
            new = re.sub(r"^process/size_limit=.*$", f"process/size_limit={LIMITS.get(note.stem, 0)}", new, flags=re.M)
            if new != text:
                changed += 1
                note.write_text(new)
    print(f"{changed} changed, now {kinds}")
    if "--check" in sys.argv and changed:
        sys.exit(1)


main()
