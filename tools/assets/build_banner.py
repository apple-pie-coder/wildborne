#!/usr/bin/env python3
"""Puts the title onto the picture at the top of the front page.

    RES=1600x900 SHOT=promo_shot tools/photos.sh banner
    docker run --rm -v "$PWD:/game" wildborne-dev python3 tools/assets/build_banner.py PICTURE
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
picture = Image.open(sys.argv[1]).convert("RGB").resize((1600, 900))
picture = picture.crop((0, 40, 1600, 780))
font = ImageFont.truetype(str(ROOT / "assets/fonts/Marcellus-Regular.ttf"), 128)
at = (1130, 172)
shade = Image.new("L", picture.size, 0)
ImageDraw.Draw(shade).text(at, "Wildborne", font=font, fill=150, anchor="mm")
picture.paste((10, 18, 28), mask=shade.filter(ImageFilter.GaussianBlur(14)))
ImageDraw.Draw(picture).text(at, "Wildborne", font=font, fill=(246, 239, 222), anchor="mm")
picture.save(ROOT / "docs/pictures/banner.jpg", quality=88, optimize=True)
