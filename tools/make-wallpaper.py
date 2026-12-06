#!/usr/bin/env python3
"""Generate the Cove wallpaper (light + dark) as soft blurred colour fields.

Usage: python3 tools/make-wallpaper.py   (from the repo root; needs Pillow)
"""
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageChops

W, H = 3840, 2160
SMALL = (480, 270)
OUT = Path(__file__).resolve().parent.parent / "files/system/usr/share/wallpapers/Cove/contents"

THEMES = {
    "images": {  # light
        "base": (226, 236, 248),
        "blobs": [((0.15, 0.80), 0.55, (120, 186, 255)), ((0.85, 0.20), 0.50, (255, 196, 170)),
                  ((0.70, 0.85), 0.45, (130, 222, 210)), ((0.30, 0.15), 0.40, (196, 180, 255))],
    },
    "images_dark": {
        "base": (14, 18, 34),
        "blobs": [((0.15, 0.80), 0.55, (32, 78, 170)), ((0.85, 0.20), 0.50, (110, 52, 120)),
                  ((0.70, 0.85), 0.45, (16, 110, 120)), ((0.30, 0.15), 0.40, (60, 50, 140))],
    },
}

def render(spec):
    img = Image.new("RGB", SMALL, spec["base"])
    for (cx, cy), r, colour in spec["blobs"]:
        layer = Image.new("RGB", SMALL, spec["base"])
        mask = Image.new("L", SMALL, 0)
        rx, ry = r * SMALL[0], r * SMALL[0] * 0.8
        x, y = cx * SMALL[0], cy * SMALL[1]
        ImageDraw.Draw(mask).ellipse((x - rx, y - ry, x + rx, y + ry), fill=210)
        ImageDraw.Draw(layer).rectangle((0, 0, *SMALL), fill=colour)
        img = Image.composite(layer, img, mask.filter(ImageFilter.GaussianBlur(70)))
    img = img.filter(ImageFilter.GaussianBlur(30)).resize((W, H), Image.BICUBIC)
    # Fine grain hides 8-bit banding in the gradients.
    noise = Image.effect_noise((W, H), 6).convert("RGB")
    grey = Image.new("RGB", (W, H), (128, 128, 128))
    return ImageChops.add(img, ImageChops.subtract(noise, grey), 1.0, 0)

random.seed(7)
for folder, spec in THEMES.items():
    path = OUT / folder / f"{W}x{H}.jpg"
    path.parent.mkdir(parents=True, exist_ok=True)
    render(spec).save(path, quality=90, optimize=True)
    print(path.relative_to(OUT.parent.parent.parent.parent.parent.parent), path.stat().st_size // 1024, "KB")
