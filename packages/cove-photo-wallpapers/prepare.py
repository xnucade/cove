#!/usr/bin/env python3
"""Turn the downloaded originals into Plasma wallpaper packages.

usage: prepare.py <photos.json> <dir with originals> <out dir>

Each photo is cropped to 16:9 around its focus point, resized to the target size with
Lanczos, converted to sRGB if it carries another colour profile, and written as a JPEG
with a small screenshot.jpg for wallpaper pickers. A CREDITS file lists every photographer
and licence, and notes the modification (crop + resize) as CC BY / BY-SA require.
"""
import io
import json
import sys
from pathlib import Path

from PIL import Image, ImageCms, ImageOps

Image.MAX_IMAGE_PIXELS = None  # the Webb image is 123 MP; inputs are pinned by sha256


def to_srgb(im):
    icc = im.info.get("icc_profile")
    if not icc:
        return im.convert("RGB")
    src = ImageCms.ImageCmsProfile(io.BytesIO(icc))
    if "srgb" in ImageCms.getProfileDescription(src).lower().replace(" ", ""):
        return im.convert("RGB")
    return ImageCms.profileToProfile(im, src, ImageCms.createProfile("sRGB"), outputMode="RGB")


def crop_16_9(im, focus, aspect):
    w, h = im.size
    if w / h > aspect:
        cw, ch = round(h * aspect), h
    else:
        cw, ch = w, round(w / aspect)
    fx, fy = focus
    x = min(max(round(fx * w - cw / 2), 0), w - cw)
    y = min(max(round(fy * h - ch / 2), 0), h - ch)
    return im.crop((x, y, x + cw, y + ch))


def main():
    spec = json.loads(Path(sys.argv[1]).read_text())
    src_dir, out = Path(sys.argv[2]), Path(sys.argv[3])
    W, H = spec["size"]
    credits = [
        "Cove photo wallpapers",
        "",
        "All photos come from Wikimedia Commons. Cove cropped each one to 16:9 and resized it",
        f"to {W}x{H}; no other changes were made. Each adapted image is offered under the",
        "same licence as its original.",
        "",
    ]
    for p in spec["photos"]:
        im = Image.open(src_dir / p["file"])
        im = ImageOps.exif_transpose(im)
        im = to_srgb(im)
        im = crop_16_9(im, p.get("focus", [0.5, 0.5]), W / H)
        if im.width < W:
            sys.exit(f"{p['id']}: only {im.width}px wide after cropping, need {W}")
        full = im.resize((W, H), Image.LANCZOS, reducing_gap=3.0)

        pkg = out / p["id"]
        (pkg / "contents" / "images").mkdir(parents=True, exist_ok=True)
        full.save(pkg / "contents" / "images" / f"{W}x{H}.jpg", quality=92, optimize=True)
        full.resize((640, 360), Image.LANCZOS).save(pkg / "contents" / "screenshot.jpg", quality=88)

        meta = {
            "KPlugin": {
                "Id": p["id"],
                "Name": p["name"],
                "Description": p["caption"],
                "Authors": [{"Name": p["artist"]}],
                "License": p["license"],
                "Website": p["page"],
            }
        }
        (pkg / "metadata.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False) + "\n")

        credits += [
            f"{p['name']}: {p['caption']}",
            f"  Photo: {p['artist']}",
            f"  Licence: {p['licenseName']} <{p['licenseUrl']}>",
            f"  Source: {p['page']}",
            "",
        ]
        print(f"  {p['id']}: {(pkg / 'contents' / 'images' / f'{W}x{H}.jpg').stat().st_size // 1024} KiB")

    (out / "CREDITS").write_text("\n".join(credits))


if __name__ == "__main__":
    main()
