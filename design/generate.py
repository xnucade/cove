#!/usr/bin/env python3
"""Cove design generator.

Reads design/tokens.json and writes every themed asset Cove ships into an output tree
(scripts/build.sh uses build/generated). Packages copy from that tree; no other file in the
repo hardcodes a colour.

    design/generate.py --out build/generated      # everything
    design/generate.py --check                    # contrast check only
    design/generate.py --out X --skip wallpapers  # faster iteration
    design/generate.py --render IN OUT            # fill @token.path@ placeholders in a template

Output layout:
    tokens.env                      shell-sourceable values (PKGBUILDs, scripts)
    branding/                       logo (SVG + PNG sizes)
    plasma/color-schemes/           CoveLight.colors, CoveDark.colors
    plasma/kdeglobals               /etc/xdg/kdeglobals (light scheme + fonts + defaults)
    aurorae/CoveLight|CoveDark/     window decoration
    plasma/desktoptheme/cove/       Plasma Style: glass panels, popups, tooltips (both modes)
    kstyle/covemetrics.h            menu metrics compiled into the Cove widget style
    konsole/                        terminal colour schemes
    qml/CoveTokens.js               tokens for every QML surface (SDDM, installer, launcher, splash)
    calamares/stylesheet.qss        installer widget styling
    plymouth/cove/                  boot splash
    grub/cove/                      boot menu theme (fonts are made by the package with grub-mkfont)
    wallpapers/<Id>/                Plasma wallpaper packages with light + dark variants
    sounds/cove/                    freedesktop sound theme
    lookandfeel/org.cove.desktop[.dark]/   Global Themes: defaults, desktop layout, splash
    sddm/cove/                      login screen (Qt 6)
    lockscreen/LockScreen.qml       lock screen (cove-themes puts it over Plasma's)

Needs Python 3.10+ and Pillow (wallpapers, PNG assets).
"""
from __future__ import annotations

import argparse
import json
import math
import random
import shutil
import struct
import sys
import wave
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOKENS_PATH = ROOT / "design" / "tokens.json"
MODES = ("light", "dark")
SCHEME_NAME = {"light": "CoveLight", "dark": "CoveDark"}
SCHEME_TITLE = {"light": "Cove Light", "dark": "Cove Dark"}


# --------------------------------------------------------------------------- colour maths
def rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    if len(h) != 6:
        raise ValueError(f"bad colour {h!r}")
    return tuple(int(h[i : i + 2], 16) for i in (0, 2, 4))  # type: ignore[return-value]


def hexc(c) -> str:
    return "#%02X%02X%02X" % tuple(max(0, min(255, round(v))) for v in c[:3])


def mix(a, b, t: float):
    a, b = (rgb(a) if isinstance(a, str) else a), (rgb(b) if isinstance(b, str) else b)
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def luminance(c) -> float:
    c = rgb(c) if isinstance(c, str) else c

    def ch(v):
        v /= 255
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4

    r, g, b = (ch(v) for v in c)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b) -> float:
    la, lb = luminance(a), luminance(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def kde(c) -> str:
    c = rgb(c) if isinstance(c, str) else c
    return "%d,%d,%d" % tuple(c)


def f01(c) -> str:
    c = rgb(c) if isinstance(c, str) else c
    return ", ".join("%.4f" % (v / 255) for v in c)


# --------------------------------------------------------------------------- helpers
def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def ini(sections: list[tuple[str, dict]]) -> str:
    out = []
    for name, keys in sections:
        out.append(f"[{name}]")
        out += [f"{k}={v}" for k, v in keys.items()]
        out.append("")
    return "\n".join(out)


def qt_font(spec: dict) -> str:
    """Qt 6 QFont::toString() form, as KDE stores it."""
    weight = spec.get("weight", 400)
    return f"{spec['family']},{spec['size']},-1,5,{weight},0,0,0,0,0,0,0,0,0,0,1"


# --------------------------------------------------------------------------- contrast check
def check_contrast(t: dict) -> list[str]:
    errors, rows = [], []
    for mode in MODES:
        pal = t["color"][mode]
        for fg, bg, minimum in t["contrast"]["pairs"]:
            r = contrast(pal[fg], pal[bg])
            ok = r + 1e-9 >= minimum
            rows.append(f"  {'ok ' if ok else 'BAD'} {mode:5} {fg:>20} on {bg:<16} {r:5.2f} (min {minimum})")
            if not ok:
                errors.append(f"{mode}: {fg} on {bg} is {r:.2f}:1, needs {minimum}:1")
    for a in t.get("accents", {}).get("list", []):
        r = contrast("#FFFFFF", a["color"])
        ok = r + 1e-9 >= 4.5
        rows.append(f"  {'ok ' if ok else 'BAD'} accent {'white on ' + a['name']:>26} {r:5.2f} (min 4.5)")
        if not ok:
            errors.append(f"accent {a['name']}: white on {a['color']} is {r:.2f}:1, needs 4.5:1")
    print("Contrast (WCAG 2.x):")
    print("\n".join(rows))
    return errors


# --------------------------------------------------------------------------- logo
# The mark: a disc of water with two wave strokes. Geometry lives here once and is emitted as
# SVG and rasterised for Plymouth/GRUB. Coordinates are in a 64x64 box.
LOGO_WAVES = [
    # (cubic segments [(p0, c1, c2, p1), ...], stroke width, opacity)
    ([((10, 36), (16, 30), (22, 30), (28, 36)), ((28, 36), (34, 42), (40, 42), (46, 36)), ((46, 36), (52, 30), (54, 31), (54, 31))], 5.0, 1.0),
    ([((14, 46), (19, 42), (23, 42), (28, 46)), ((28, 46), (33, 50), (38, 50), (42, 46)), ((42, 46), (46, 42), (49, 42), (49, 42))], 4.0, 0.6),
]


def logo_svg(t: dict) -> str:
    b = t["color"]["brand"]
    paths = []
    for segs, width, op in LOGO_WAVES:
        d = "M%g %g " % segs[0][0] + " ".join("C%g %g %g %g %g %g" % (*s[1], *s[2], *s[3]) for s in segs)
        paths.append(
            f'  <path d="{d}" fill="none" stroke="{b["foam"]}" stroke-opacity="{op}" stroke-width="{width}" stroke-linecap="round"/>'
        )
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">\n'
        "  <defs>\n"
        '    <linearGradient id="g" x1="0" y1="0" x2="0" y2="1">\n'
        f'      <stop offset="0" stop-color="{b["shallow"]}"/>\n'
        f'      <stop offset="1" stop-color="{b["deep"]}"/>\n'
        "    </linearGradient>\n"
        "  </defs>\n"
        '  <circle cx="32" cy="32" r="30" fill="url(#g)"/>\n' + "\n".join(paths) + "\n</svg>\n"
    )


def logo_qml_data() -> dict:
    """The logo's waves for QML (Shape + PathSvg on a 64-unit grid). length lets a dashed stroke
    draw the wave on (the intro animation)."""
    waves = []
    for segs, width, op in LOGO_WAVES:
        d = "M%g %g " % segs[0][0] + " ".join("C%g %g %g %g %g %g" % (*s[1], *s[2], *s[3]) for s in segs)
        pts = [p for s in segs for p in bezier(*s, n=64)]
        length = sum(math.dist(a, b) for a, b in zip(pts, pts[1:]))
        waves.append({"d": d, "width": width, "opacity": op, "length": round(length, 2)})
    return {"viewBox": 64, "circle": {"cx": 32, "cy": 32, "r": 30}, "waves": waves}


def bezier(p0, c1, c2, p1, n=24):
    for i in range(n + 1):
        u = i / n
        a, b, c, d = (1 - u) ** 3, 3 * u * (1 - u) ** 2, 3 * u * u * (1 - u), u**3
        yield (a * p0[0] + b * c1[0] + c * c2[0] + d * p1[0], a * p0[1] + b * c1[1] + c * c2[1] + d * p1[1])


def logo_png(t: dict, size: int, mono: str | None = None):
    """Rasterise the logo (4x supersampled). mono=colour draws a flat single-colour version."""
    from PIL import Image, ImageDraw

    ss = 4
    S = size * ss
    k = S / 64
    b = t["color"]["brand"]
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    if mono is None:
        grad = Image.new("RGBA", (1, 256))
        for y in range(256):
            grad.putpixel((0, y), (*mix(b["shallow"], b["deep"], y / 255), 255))
        grad = grad.resize((S, S))
        mask = Image.new("L", (S, S), 0)
        ImageDraw.Draw(mask).ellipse([2 * k, 2 * k, 62 * k, 62 * k], fill=255)
        img.paste(grad, (0, 0), mask)
        wave_col = rgb(b["foam"])
    else:
        wave_col = rgb(mono)
    draw = ImageDraw.Draw(img)
    for segs, width, op in LOGO_WAVES:
        pts = []
        for s in segs:
            pts += [(x * k, y * k) for x, y in bezier(*s)]
        layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        w = width * k
        ld.line(pts, fill=(*wave_col, round(255 * op)), width=round(w), joint="curve")
        for p in (pts[0], pts[-1]):
            ld.ellipse([p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2], fill=(*wave_col, round(255 * op)))
        img = Image.alpha_composite(img, layer)
    return img.resize((size, size), Image.LANCZOS)


def gen_branding(t: dict, out: Path, skip: set) -> None:
    write(out / "branding" / "cove-logo.svg", logo_svg(t))
    write(out / "branding" / "cove-logo-symbolic.svg", logo_symbolic_svg())
    # Cove's own apps keep their icons under any icon theme (cove-branding puts these in hicolor).
    import coveicons

    drawn = coveicons.icon_files(t)
    for icon in coveicons.OWN_APPS:
        write(out / "branding" / f"{icon}.svg", drawn[("scalable/apps", icon)])
    if "png" in skip:
        return
    for s in (64, 128, 256, 512):
        p = out / "branding" / f"cove-logo-{s}.png"
        p.parent.mkdir(parents=True, exist_ok=True)
        logo_png(t, s).save(p)


def logo_symbolic_svg() -> str:
    """Monochrome logo for the top bar. Plasma recolours icons that use the
    "current-color-scheme" stylesheet + ColorScheme-Text class, so it follows light/dark."""
    paths = []
    for segs, width, op in LOGO_WAVES:
        d = "M%g %g " % segs[0][0] + " ".join("C%g %g %g %g %g %g" % (*s[1], *s[2], *s[3]) for s in segs)
        paths.append(
            f'  <path class="ColorScheme-Text" d="{d}" fill="none" stroke="currentColor" stroke-opacity="{op}" '
            f'stroke-width="{width}" stroke-linecap="round"/>'
        )
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">\n'
        '  <style type="text/css" id="current-color-scheme">.ColorScheme-Text { color:#232629; }</style>\n'
        '  <circle class="ColorScheme-Text" cx="32" cy="32" r="29" fill="none" stroke="currentColor" stroke-width="4"/>\n'
        + "\n".join(paths) + "\n</svg>\n"
    )


# --------------------------------------------------------------------------- icon themes
# Thin chevrons in place of the base theme's filled triangles (the top bar's "more" arrow, Plasma
# popups, spin boxes). Same 16 px grid and stroke as the symbolic set; recoloured by KDE through
# the ColorScheme-Text class, so one drawing serves light and dark.
CHEVRONS = {
    "down": "M4 6.25 8 10.25 12 6.25",
    "up": "M4 9.75 8 5.75 12 9.75",
    "left": "M9.75 4 5.75 8 9.75 12",
    "right": "M6.25 4 10.25 8 6.25 12",
}


def chevron_svg(d: str) -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16">\n'
        '  <style type="text/css" id="current-color-scheme">.ColorScheme-Text { color:#232629; }</style>\n'
        f'  <path class="ColorScheme-Text" d="{d}" fill="none" stroke="currentColor" stroke-width="1.6" '
        'stroke-linecap="round" stroke-linejoin="round"/>\n'
        "</svg>\n"
    )


def gen_icons(t: dict, out: Path) -> None:
    """Cove / Cove-Dark: a layer over the base icon theme (theme.iconsBase) with the icons Cove
    draws itself: chevrons, the dock's apps, Trash and the folders (design/coveicons.py).
    Everything else comes from the base."""
    import coveicons

    drawn = coveicons.icon_files(t)
    contexts = {"scalable/apps": "Applications", "scalable/places": "Places", "scalable/mimetypes": "MimeTypes"}
    for mode in ("light", "dark"):
        name = t["theme"]["icons"][mode]
        base = t["theme"]["iconsBase"][mode]
        d = out / "icons" / name
        fallback = "breeze-dark" if mode == "dark" else "breeze"
        write(
            d / "index.theme",
            ini(
                [
                    (
                        "Icon Theme",
                        {
                            "Name": "Cove" if mode == "light" else "Cove Dark",
                            "Comment": f"Cove's icons: Cove's own apps, folders and chevrons over {base}",
                            "Inherits": f"{base},{fallback},hicolor",
                            "Directories": ",".join(["symbolic/actions", *contexts]),
                            # Lets KDE recolour the ColorScheme-Text drawings to the palette.
                            "FollowsColorScheme": "true",
                            "Hidden": "false",
                        },
                    ),
                    (
                        "symbolic/actions",
                        {"Context": "Actions", "Size": "16", "MinSize": "8", "MaxSize": "512", "Type": "Scalable"},
                    ),
                    *(
                        (sub, {"Context": ctx, "Size": "64", "MinSize": "8", "MaxSize": "512", "Type": "Scalable"})
                        for sub, ctx in contexts.items()
                    ),
                ]
            ),
        )
        for (sub, icon), svg in drawn.items():
            write(d / sub / f"{icon}.svg", svg)
        for direction, path in CHEVRONS.items():
            svg = chevron_svg(path)
            for icon in (f"arrow-{direction}-symbolic", f"pan-{direction}-symbolic"):
                write(d / "symbolic" / "actions" / f"{icon}.svg", svg)


# --------------------------------------------------------------------------- Plasma colour schemes
def scheme_groups(t: dict, mode: str) -> list[tuple[str, dict]]:
    p = t["color"][mode]
    dark = mode == "dark"
    button_bg = hexc(mix(p["chrome"], p["text"], 0.07)) if dark else p["surface"]
    hover = p["accentHover"]
    focus = p["accent"]

    def group(bg, bg_alt, fg, fg_inactive, extra=None):
        g = {
            "BackgroundAlternate": kde(bg_alt),
            "BackgroundNormal": kde(bg),
            "DecorationFocus": kde(focus),
            "DecorationHover": kde(hover),
            "ForegroundActive": kde(p["accent"] if not dark else p["link"]),
            "ForegroundInactive": kde(fg_inactive),
            "ForegroundLink": kde(p["link"]),
            "ForegroundNegative": kde(p["negative"]),
            "ForegroundNeutral": kde(p["neutral"]),
            "ForegroundNormal": kde(fg),
            "ForegroundPositive": kde(p["positive"]),
            "ForegroundVisited": kde(p["visited"]),
        }
        g.update(extra or {})
        return g

    comp = t["color"]["dark"]
    groups = [
        (
            "ColorEffects:Disabled",
            {
                "Color": kde(p["background"]),
                "ColorAmount": "0",
                "ColorEffect": "0",
                "ContrastAmount": "0.65",
                "ContrastEffect": "1",
                "IntensityAmount": "0.1",
                "IntensityEffect": "2",
            },
        ),
        (
            "ColorEffects:Inactive",
            {
                # false: a list without focus (a sidebar next to the files) keeps the solid accent
                # selection instead of KColorScheme's window-tinted one.
                "ChangeSelectionColor": "false",
                "Color": kde(p["background"]),
                "ColorAmount": "0.025",
                "ColorEffect": "2",
                "ContrastAmount": "0.1",
                "ContrastEffect": "2",
                "Enable": "false",
                "IntensityAmount": "0",
                "IntensityEffect": "0",
            },
        ),
        ("Colors:Button", group(button_bg, p["surfaceAlt"], p["text"], p["textSecondary"])),
        (
            "Colors:Complementary",
            group(
                p["complementary"],
                hexc(mix(p["complementary"], p["complementaryText"], 0.05)),
                p["complementaryText"],
                comp["textSecondary"],
                {"ForegroundLink": kde(comp["link"]), "ForegroundActive": kde(comp["link"])},
            ),
        ),
        # Header = the window background: title bar, toolbars and page headers are one surface,
        # with no band across the top of the window.
        ("Colors:Header", group(p["background"], p["surfaceAlt"], p["chromeText"], p["textSecondary"])),
        ("Colors:Header][Inactive", group(p["background"], p["surfaceAlt"], p["chromeText"], p["chromeTextInactive"])),
        (
            "Colors:Selection",
            group(
                p["accent"],
                p["accentHover"],
                p["onAccent"],
                hexc(mix(p["onAccent"], p["accent"], 0.25)),
                {
                    "ForegroundActive": kde(p["onAccent"]),
                    "ForegroundLink": kde(p["onAccent"]),
                    "ForegroundVisited": kde(p["onAccent"]),
                    "ForegroundNegative": kde(p["onAccent"]),
                    "ForegroundNeutral": kde(p["onAccent"]),
                    "ForegroundPositive": kde(p["onAccent"]),
                },
            ),
        ),
        ("Colors:Tooltip", group(p["tooltip"], p["surfaceAlt"], p["tooltipText"], p["textSecondary"])),
        ("Colors:View", group(p["surface"], p["surfaceAlt"], p["text"], p["textSecondary"])),
        ("Colors:Window", group(p["background"], p["surfaceAlt"], p["text"], p["textSecondary"])),
        (
            "WM",
            {
                "activeBackground": kde(p["background"]),
                "activeBlend": kde(p["chromeText"]),
                "activeForeground": kde(p["chromeText"]),
                "inactiveBackground": kde(p["background"]),
                "inactiveBlend": kde(p["chromeTextInactive"]),
                "inactiveForeground": kde(p["chromeTextInactive"]),
            },
        ),
    ]
    return groups


def gen_plasma(t: dict, out: Path) -> None:
    for mode in MODES:
        groups = scheme_groups(t, mode) + [
            ("General", {"ColorScheme": SCHEME_NAME[mode], "Name": SCHEME_TITLE[mode], "shadeSortColumn": "true"}),
            ("KDE", {"contrast": "4"}),
        ]
        write(out / "plasma" / "color-schemes" / f"{SCHEME_NAME[mode]}.colors", ini(groups))

    # /etc/xdg/kdeglobals: KDE only themes apps from the [Colors:*] groups present in kdeglobals,
    # so the default scheme is written out in full, not just named.
    f = t["font"]
    kdeglobals = scheme_groups(t, "light") + [
        (
            "General",
            {
                "ColorScheme": SCHEME_NAME["light"],
                "font": qt_font(f["ui"]),
                "menuFont": qt_font(f["ui"]),
                "toolBarFont": qt_font(f["ui"]),
                "smallestReadableFont": qt_font(f["small"]),
                "fixed": qt_font(f["mono"]),
                "AccentColor": kde(t["color"]["light"]["accent"]),
                "TerminalApplication": "konsole",
                "TerminalService": "org.kde.konsole.desktop",
            },
        ),
        (
            "KDE",
            {
                "LookAndFeelPackage": "org.cove.desktop",
                "DefaultLightLookAndFeel": "org.cove.desktop",
                "DefaultDarkLookAndFeel": "org.cove.desktop.dark",
                "AutomaticLookAndFeel": "true",
                "widgetStyle": "Cove",
                "contrast": "4",
                "SingleClick": "false",
                "AnimationDurationFactor": str(t["motion"]["speedFactor"]),
            },
        ),
        ("WM", {"activeFont": qt_font(f["title"])}),
        ("Icons", {"Theme": t["theme"]["icons"]["light"]}),
        ("Sounds", {"Theme": "cove", "Enable": "true"}),
        # One place per setting: wallpapers are chosen in Settings → Appearance, so System
        # Settings' Wallpaper page is hidden (the desktop's right-click menu opens Appearance too).
        ("KDE Control Module Restrictions", {"kcm_wallpaper": "false"}),
    ]
    # [WM] appears twice (colours + font); merge.
    merged: dict[str, dict] = {}
    for name, keys in kdeglobals:
        merged.setdefault(name, {}).update(keys)
    write(out / "plasma" / "kdeglobals", ini(list(merged.items())))


# --------------------------------------------------------------------------- Aurorae decoration
def _stops(start: float, length_px: float, color: str, alpha: float, outline: str, outline_alpha: float) -> str:
    """Gradient stops for a shadow that starts at offset `start` (the window edge) and fades out by 1.0.
    The first pixel past the edge is a hairline outline."""
    px = (1 - start) / length_px  # one pixel in offset units
    s = [
        (0.0, color, 0.0) if start > 0 else None,
        (start, outline, outline_alpha),
        (start + px, outline, outline_alpha),
        (min(1, start + px * 1.01), color, alpha),
    ]
    for i in range(1, 9):
        u = i / 8
        s.append((start + px + (1 - start - px) * u, color, alpha * math.exp(-4.6 * u * u) * (1 - u)))
    if start > 0:
        # Inside the corner radius (under the fill) keep it solid so no seam shows.
        s[0] = (0.0, outline, outline_alpha)
    return "".join(
        f'<stop offset="{o:.5f}" stop-color="{c}" stop-opacity="{a:.4f}"/>' for o, c, a in (x for x in s if x)
    )


def aurorae_decoration(t: dict, mode: str) -> str:
    p = t["color"][mode]
    S = t["shadow"]["window"]["size"]
    R = t["radius"]["window"]
    # The decoration draws no shadow or outline: the rounded-corners effect draws both around the
    # clipped window, so they follow its radius. Two sets (ours square-ish, its rounded) showed as
    # stray outlines at the corners. Padding S is kept so the frame geometry stays the same.
    base_alpha = 0.0
    o_alpha = 0.0
    parts = []
    defs = []
    gid = [0]

    def lin(x1, y1, x2, y2, start, length, alpha, oa):
        gid[0] += 1
        defs.append(
            f'<linearGradient id="g{gid[0]}" gradientUnits="userSpaceOnUse" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">'
            f'{_stops(start, length, p["shadow"], alpha, p["outline"], oa)}</linearGradient>'
        )
        return f"url(#g{gid[0]})"

    def rad(cx, cy, r, start, length, alpha, oa):
        gid[0] += 1
        defs.append(
            f'<radialGradient id="g{gid[0]}" gradientUnits="userSpaceOnUse" cx="{cx}" cy="{cy}" fx="{cx}" fy="{cy}" r="{r}">'
            f'{_stops(start, length, p["shadow"], alpha, p["outline"], oa)}</radialGradient>'
        )
        return f"url(#g{gid[0]})"

    def frame(prefix: str, fill: str, alpha: float, oa: float, oy: int) -> None:
        M = S + R  # left/right/top margin; bottom margin is S
        X = {"l": 0, "c": 200, "r": 400}  # columns of the sprite sheet
        Y = {"t": oy, "m": oy + 100, "b": oy + 200}

        def piece(name, x, y, w, h, body):
            parts.append(
                f'<g id="{prefix}-{name}"><rect x="{x}" y="{y}" width="{w}" height="{h}" fill="#000" fill-opacity="0"/>{body}</g>'
            )

        # top-left: rounded window corner centred at (x+M, y+M) radius R, shadow beyond it
        x, y = X["l"], Y["t"]
        g = rad(x + M, y + M, M, R / M, S, alpha, oa)
        piece(
            "topleft",
            x, y, M, M,
            f'<rect x="{x}" y="{y}" width="{M}" height="{M}" fill="{g}"/>'
            f'<path d="M{x + S} {y + M} A{R} {R} 0 0 1 {x + M} {y + S} L{x + M} {y + M} Z" fill="{fill}"/>',
        )
        # top-right (mirror)
        x = X["r"]
        g = rad(x, y + M, M, R / M, S, alpha, oa)
        piece(
            "topright",
            x, y, M, M,
            f'<rect x="{x}" y="{y}" width="{M}" height="{M}" fill="{g}"/>'
            f'<path d="M{x} {y + S} A{R} {R} 0 0 1 {x + R} {y + M} L{x} {y + M} Z" fill="{fill}"/>',
        )
        # top edge: shadow above, title fill below
        x = X["c"]
        g = lin(0, y + S, 0, y, 0, S, alpha, oa)
        piece("top", x, y, 4, M, f'<rect x="{x}" y="{y}" width="4" height="{S}" fill="{g}"/><rect x="{x}" y="{y + S}" width="4" height="{R}" fill="{fill}"/>')
        # left / right edges: shadow + R px of fill (hidden under the client below the title)
        y = Y["m"]
        g = lin(X["l"] + S, 0, X["l"], 0, 0, S, alpha, oa)
        piece("left", X["l"], y, M, 4, f'<rect x="{X["l"]}" y="{y}" width="{S}" height="4" fill="{g}"/><rect x="{X["l"] + S}" y="{y}" width="{R}" height="4" fill="{fill}"/>')
        g = lin(X["r"] + R, 0, X["r"] + M, 0, 0, S, alpha, oa)
        piece("right", X["r"], y, M, 4, f'<rect x="{X["r"]}" y="{y}" width="{R}" height="4" fill="{fill}"/><rect x="{X["r"] + R}" y="{y}" width="{S}" height="4" fill="{g}"/>')
        piece("center", X["c"], y, 4, 4, f'<rect x="{X["c"]}" y="{y}" width="4" height="4" fill="{fill}"/>')
        # bottom: square window corners (Aurorae can't clip the client), shadow only
        y = Y["b"]
        g1 = rad(X["l"] + S, y, S, 0, S, alpha, oa)
        g2 = lin(0, y, 0, y + S, 0, S, alpha, oa)
        piece("bottomleft", X["l"], y, M, S, f'<rect x="{X["l"]}" y="{y}" width="{S}" height="{S}" fill="{g1}"/><rect x="{X["l"] + S}" y="{y}" width="{R}" height="{S}" fill="{g2}"/>')
        g1 = rad(X["r"] + R, y, S, 0, S, alpha, oa)
        g2 = lin(0, y, 0, y + S, 0, S, alpha, oa)
        piece("bottomright", X["r"], y, M, S, f'<rect x="{X["r"]}" y="{y}" width="{R}" height="{S}" fill="{g2}"/><rect x="{X["r"] + R}" y="{y}" width="{S}" height="{S}" fill="{g1}"/>')
        g2 = lin(0, y, 0, y + S, 0, S, alpha, oa)
        piece("bottom", X["c"], y, 4, S, f'<rect x="{X["c"]}" y="{y}" width="4" height="{S}" fill="{g2}"/>')

    fac = t["shadow"]["window"]["inactiveFactor"]
    # The title bar is the window's own background colour, so it runs straight into the toolbar.
    frame("decoration", p["background"], base_alpha, o_alpha, 0)
    frame("decoration-inactive", p["background"], base_alpha * fac, o_alpha, 400)
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="600" height="700">\n<defs>'
        + "".join(defs)
        + "</defs>\n"
        + "\n".join(parts)
        + "\n</svg>\n"
    )


GLYPHS = {  # drawn in a 24 x 24 box centred on the segment
    "close": '<path d="M8.2 8.2 L15.8 15.8 M15.8 8.2 L8.2 15.8" fill="none" stroke="{c}" stroke-opacity="{a}" stroke-width="1.8" stroke-linecap="round"/>',
    "minimize": '<path d="M7.6 12 L16.4 12" fill="none" stroke="{c}" stroke-opacity="{a}" stroke-width="1.8" stroke-linecap="round"/>',
    # Maximise is a solid tile; restore is that tile with a second one peeking out behind it.
    "maximize": '<rect x="7.6" y="7.6" width="8.8" height="8.8" rx="2.4" fill="{c}" fill-opacity="{a}"/>',
    "restore": '<rect x="10.4" y="6.8" width="7" height="7" rx="2" fill="{c}" fill-opacity="{a}" opacity="0.4"/>'
    '<rect x="6.6" y="10.2" width="7.6" height="7.6" rx="2.2" fill="{c}" fill-opacity="{a}"/>',
}

# Where each button sits in the pill. Cove always writes the order minimise, maximise, close (on
# either side), so the three segments join into one capsule.
_PILL_PART = {"minimize": "left", "maximize": "mid", "restore": "mid", "close": "right"}


def _pill_segment(part: str, W: float, H: float, inset: float) -> str:
    """Path for one segment of the control pill, shrunk by `inset` on its outer edges only (the
    sides that meet the next segment stay flush, so the pieces join without a seam)."""
    f, o = _fmt, inset
    r = H / 2
    if part == "left":
        return f"M{f(r)} {f(o)}H{f(W)}V{f(H - o)}H{f(r)}A{f(r - o)} {f(r - o)} 0 0 1 {f(r)} {f(o)}Z"
    if part == "right":
        return f"M0 {f(o)}H{f(W - r)}A{f(r - o)} {f(r - o)} 0 0 1 {f(W - r)} {f(H - o)}H0Z"
    return f"M0 {f(o)}H{f(W)}V{f(H - o)}H0Z"


def aurorae_button(t: dict, mode: str, kind: str) -> str:
    """Window controls: minimise, maximise and close share one capsule at the right of the title
    bar (each button is a segment of it). Glyphs are always visible, so they read without colour.
    Hover lights a round spot behind the glyph; close's spot is coral."""
    p = t["color"][mode]
    wc = t["windowControls"]
    W, H = wc["segment"], wc["height"]
    dark = mode == "dark"
    part = _PILL_PART[kind]
    fill = hexc(mix(p["background"], p["text"], wc["fillDark"])) if dark else p["surface"]
    rim = (p["outline"], wc["outlineDark"] if dark else wc["outlineLight"])
    glyph_c = p["windowButton"]
    hot = p["windowClose"] if kind == "close" else glyph_c
    spot = (p["windowClose"], 1.0) if kind == "close" else (glyph_c, wc["hoverAlpha"])
    spot_down = (hexc(mix(p["windowClose"], p["shadow"], 0.18)), 1.0) if kind == "close" else (glyph_c, wc["pressedAlpha"])
    hot_fg = p["onWindowButton"] if kind == "close" else glyph_c
    states = {  # state: (spot (colour, alpha) or None, glyph colour, glyph alpha, pill alpha)
        "active": (None, glyph_c, 0.82, 1.0),
        "hover": (spot, hot_fg, 1.0, 1.0),
        "pressed": (spot_down, hot_fg, 1.0, 1.0),
        "inactive": (None, glyph_c, 0.42, 0.7),
        "hover-inactive": (spot, hot_fg, 1.0, 0.7),
        "pressed-inactive": (spot_down, hot_fg, 1.0, 0.7),
        "deactivated": (None, glyph_c, 0.22, 1.0),
        "deactivated-inactive": (None, glyph_c, 0.16, 0.7),
    }
    _ = hot
    # Glyphs in the end caps move a little towards the middle so they sit in the visual centre.
    cx = W / 2 + {"left": 1.5, "mid": 0, "right": -1.5}[part]
    d = wc["spot"]
    parts = []
    for i, (state, (sp, gc, ga, pa)) in enumerate(states.items()):
        x = i * (W + 8)
        body = f'<rect width="{W}" height="{H}" fill="#000" fill-opacity="0"/>'
        # The rim is a ring (outer shape minus inner), so nothing lies under the fill and the joins
        # between segments stay clean at any position.
        outer, inner = _pill_segment(part, W, H, 0), _pill_segment(part, W, H, 1)
        body += f'<path d="{inner}" fill="{fill}" fill-opacity="{pa:.3f}"/>'
        body += f'<path d="{outer}{inner}" fill-rule="evenodd" fill="{rim[0]}" fill-opacity="{rim[1] * pa:.3f}"/>'
        if sp:
            body += f'<circle cx="{_fmt(cx)}" cy="{_fmt(H / 2)}" r="{_fmt(d / 2)}" fill="{sp[0]}" fill-opacity="{sp[1]}"/>'
        body += f'<g transform="translate({_fmt(cx - 12)} {_fmt(H / 2 - 12)})">{GLYPHS[kind].format(c=gc, a=ga)}</g>'
        parts.append(f'<g id="{state}-center" transform="translate({x} 0)">{body}</g>')
    w = len(states) * (W + 8)
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{H}">\n' + "\n".join(parts) + "\n</svg>\n"


def gen_aurorae(t: dict, out: Path, version: str) -> None:
    sp = t["space"]
    S, R = t["shadow"]["window"]["size"], t["radius"]["window"]
    wc = t["windowControls"]
    title_h = wc["height"]
    edge = (sp["titlebarHeight"] - title_h) // 2
    for mode in MODES:
        name = SCHEME_NAME[mode]
        p = t["color"][mode]
        d = out / "aurorae" / name
        write(d / "decoration.svg", aurorae_decoration(t, mode))
        for kind in ("close", "minimize", "maximize", "restore"):
            write(d / f"{kind}.svg", aurorae_button(t, mode, kind))
        write(
            d / f"{name}rc",
            ini(
                [
                    (
                        "General",
                        {
                            "ActiveTextColor": kde(p["chromeText"]),
                            "InactiveTextColor": kde(p["chromeTextInactive"]),
                            "TitleAlignment": "Center",
                            "TitleVerticalAlignment": "Center",
                            "Animation": str(t["motion"]["fast"]),
                            "Shadow": "true",
                            "UseTextShadow": "false",
                            "HaloActive": "false",
                            "HaloInactive": "false",
                        },
                    ),
                    (
                        "Layout",
                        {
                            "BorderLeft": 0,
                            "BorderRight": 0,
                            "BorderBottom": 0,
                            "TitleEdgeTop": edge,
                            "TitleEdgeBottom": sp["titlebarHeight"] - title_h - edge,
                            "TitleEdgeLeft": wc["edge"],
                            "TitleEdgeRight": wc["edge"],
                            "TitleEdgeTopMaximized": edge,
                            "TitleEdgeBottomMaximized": sp["titlebarHeight"] - title_h - edge,
                            "TitleEdgeLeftMaximized": wc["edge"],
                            "TitleEdgeRightMaximized": wc["edge"],
                            "TitleBorderLeft": 12,
                            "TitleBorderRight": 12,
                            "TitleHeight": title_h,
                            "ButtonWidth": wc["segment"],
                            "ButtonHeight": wc["height"],
                            "ButtonSpacing": 0,
                            "ButtonMarginTop": 0,
                            "ButtonMarginTopMaximized": 0,
                            "ExplicitButtonSpacer": 10,
                            "PaddingTop": S,
                            "PaddingBottom": S,
                            "PaddingLeft": S,
                            "PaddingRight": S,
                        },
                    ),
                ]
            ),
        )
        write(
            d / "metadata.desktop",
            ini(
                [
                    (
                        "Desktop Entry",
                        {
                            "Name": SCHEME_TITLE[mode],
                            "Comment": f"Cove window decoration ({mode})",
                            "X-KDE-PluginInfo-Name": name,
                            "X-KDE-PluginInfo-Author": "Cove",
                            "X-KDE-PluginInfo-Version": version,
                            "X-KDE-PluginInfo-License": "CC-BY-SA-4.0",
                            "X-KDE-PluginInfo-Website": "https://github.com/xnucade/cove",
                        },
                    )
                ]
            ),
        )
        _ = R


# --------------------------------------------------------------------------- Plasma Style
# One Plasma Style ("cove") serves light and dark: every colour comes from the active colour
# scheme through Plasma's current-color-scheme stylesheet, so only alphas and shapes live here.
#
# KSvg frame anatomy, per prefix P ("" or "header-" ...):
#   P-topleft P-top P-topright P-left P-center P-right P-bottomleft P-bottom P-bottomright
#   P-hint-{top,bottom,left,right}-margin   content margins (else the border size)
#   mask-P<piece>                          opaque shape KWin blurs behind (rounded blur)
#   shadow-<piece>, shadow-hint-*-margin   KWin shadow tiles around the window
# Panels also read thick-* (applet padding) and floating-* (the gap a floating panel keeps).
# Pieces are sized by their bounding boxes, so _Sheet lays them out without overlap.
PLASMA_STYLE_ID = "cove"
_SCHEME_CSS = (
    '<style id="current-color-scheme" type="text/css">'
    ".ColorScheme-Text{color:#232629;}.ColorScheme-Background{color:#eff0f1;}"
    ".ColorScheme-ViewBackground{color:#fcfcfc;}.ColorScheme-Highlight{color:#3daee9;}"
    ".ColorScheme-NegativeText{color:#da4453;}"
    "</style>"
)
_EDGE = 4  # length of the stretched edge / centre pieces


class _Sheet:
    def __init__(self) -> None:
        self.parts: list[str] = []
        self.defs: list[str] = []
        self.x = self.y = self.row = self.width = 0
        self.n = 0

    def _slot(self, w: float, h: float) -> tuple[float, float]:
        if self.x and self.x + w > 640:
            self.x, self.y, self.row = 0, self.y + self.row + 10, 0
        x, y = self.x, self.y
        self.x += w + 10
        self.row = max(self.row, h)
        self.width = max(self.width, self.x)
        return x, y

    def gid(self) -> str:
        self.n += 1
        return f"g{self.n}"

    def add(self, id_: str, w: float, h: float, body: str) -> None:
        """body is drawn in local 0..w x 0..h space."""
        x, y = self._slot(w, h)
        self.parts.append(f'<g id="{id_}" transform="translate({x} {y})">{body}</g>')

    def hint(self, id_: str, w: float, h: float) -> None:
        x, y = self._slot(w, h)
        self.parts.append(f'<rect id="{id_}" x="{x}" y="{y}" width="{w}" height="{h}" fill="#ff00ff"/>')

    def svg(self) -> str:
        h = self.y + self.row + 10
        return (
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.width}" height="{h}">\n'
            f"{_SCHEME_CSS}\n<defs>{''.join(self.defs)}</defs>\n" + "\n".join(self.parts) + "\n</svg>\n"
        )


_CORNERS = ("topleft", "topright", "bottomright", "bottomleft")


def _turn(i: int, n: float):
    """Map a point drawn for the top-left corner of an n x n piece onto corner i (tl, tr, br, bl).
    Exact coordinates instead of an SVG rotate(), whose rounding leaves a 1 px seam between pieces."""
    return [
        lambda x, y: (x, y),
        lambda x, y: (n - y, x),
        lambda x, y: (n - x, n - y),
        lambda x, y: (y, n - x),
    ][i]


def _fmt(v: float) -> str:
    return f"{v:.3f}".rstrip("0").rstrip(".")


def _arc(f, x0, y0, r, x1, y1) -> str:
    """Path for a clockwise arc from (x0, y0) to (x1, y1), mapped through f."""
    a, b = f(x0, y0)
    c, d = f(x1, y1)
    return f"M{_fmt(a)} {_fmt(b)}A{_fmt(r)} {_fmt(r)} 0 0 1 {_fmt(c)} {_fmt(d)}"


def _ring(f, R: float, inset: float) -> str:
    """Filled 1 px quarter ring for the top-left corner, `inset` px in from the edge, mapped through f.
    Filled rather than stroked: a stroke's width counts toward the element's bounds and KSvg sizes the
    border from them, which leaves a seam."""
    r0, r1 = R - inset, R - inset - 1
    a, b = f(R, inset + 1)
    c, d = f(inset + 1, R)
    return f"{_arc(f, inset, R, r0, R, inset)}L{_fmt(a)} {_fmt(b)}A{_fmt(r1)} {_fmt(r1)} 0 0 0 {_fmt(c)} {_fmt(d)}Z"


def _box(f, x, y, w, h) -> str:
    """rect attributes for an axis-aligned box mapped through f."""
    (a, b), (c, d) = f(x, y), f(x + w, y + h)
    return f'x="{_fmt(min(a, c))}" y="{_fmt(min(b, d))}" width="{_fmt(abs(c - a))}" height="{_fmt(abs(d - b))}"'


def _paint(kind: str, alpha: float) -> str:
    """Fill attributes: 'bg' / 'text' follow the colour scheme, 'mask' is opaque black."""
    if kind == "mask":
        return 'fill="#000000"'
    cls = {
        "bg": "ColorScheme-Background",
        "text": "ColorScheme-Text",
        "accent": "ColorScheme-Highlight",
        "negative": "ColorScheme-NegativeText",
    }[kind]
    return f'class="{cls}" fill="currentColor" fill-opacity="{alpha:.3f}"'


def _plasma_frame(
    sh: _Sheet,
    prefix: str,
    R: int,
    fill: tuple[str, float],
    line: float = 0.0,
    sheen: float = 0.0,
    rounded=(1, 1, 1, 1),
    lines=(1, 1, 1, 1),
) -> None:
    """A rounded frame. rounded = corners (tl, tr, br, bl); lines = hairline on (top, right, bottom, left).
    line is the hairline alpha (ColorScheme-Text); sheen a white highlight just inside the top edge."""
    E, F = _EDGE, _paint(*fill)
    ln = 'class="ColorScheme-Text" fill="currentColor" fill-opacity="%.3f"' % line
    for i, name in enumerate(_CORNERS):
        # Drawn as the top-left corner and mapped into place. Local top = side i, local left = side i-1.
        f = _turn(i, R)
        top_line, left_line = lines[i], lines[(i + 3) % 4]
        if rounded[i]:
            cx, cy = f(R, R)
            body = f'<path d="{_arc(f, 0, R, R, R, 0)}L{_fmt(cx)} {_fmt(cy)}Z" {F}/>'
            if line and (top_line or left_line):
                body += f'<path d="{_ring(f, R, 0)}" {ln}/>'
            if sheen and i in (0, 1):
                g = sh.gid()
                sh.defs.append(  # fades from the top edge downwards
                    f'<linearGradient id="{g}" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="0" y2="{R}">'
                    f'<stop offset="0" stop-color="#fff" stop-opacity="{sheen:.3f}"/>'
                    f'<stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>'
                )
                body += f'<path d="{_ring(f, R, 1)}" fill="url(#{g})"/>'
        else:
            body = f'<rect width="{R}" height="{R}" {F}/>'
            if line and top_line:
                body += f'<rect {_box(f, 0, 0, R, 1)} {ln}/>'
            if line and left_line:
                body += f'<rect {_box(f, 0, 0, 1, R)} {ln}/>'
        sh.add(f"{prefix}{name}", R, R, body)

    def edge(name, w, h, line_rect, sheen_rect=None):
        body = f'<rect width="{w}" height="{h}" {F}/>'
        if line and line_rect:
            x, y, lw, lh = line_rect
            body += f'<rect x="{x}" y="{y}" width="{lw}" height="{lh}" {ln}/>'
        if sheen and sheen_rect:
            x, y, lw, lh = sheen_rect
            body += f'<rect x="{x}" y="{y}" width="{lw}" height="{lh}" fill="#fff" fill-opacity="{sheen:.3f}"/>'
        sh.add(f"{prefix}{name}", w, h, body)

    edge("top", E, R, lines[0] and (0, 0, E, 1), rounded[0] and (0, 1, E, 1))
    edge("right", R, E, lines[1] and (R - 1, 0, 1, E))
    edge("bottom", E, R, lines[2] and (0, R - 1, E, 1))
    edge("left", R, E, lines[3] and (0, 0, 1, E))
    sh.add(f"{prefix}center", E, E, f'<rect width="{E}" height="{E}" {F}/>')


def _plasma_margins(sh: _Sheet, prefix: str, top: int, bottom: int, left: int, right: int) -> None:
    sh.hint(f"{prefix}hint-top-margin", 4, top)
    sh.hint(f"{prefix}hint-bottom-margin", 4, bottom)
    sh.hint(f"{prefix}hint-left-margin", left, 4)
    sh.hint(f"{prefix}hint-right-margin", right, 4)


def _plasma_shadow(sh: _Sheet, R: int, S: int, alpha: float) -> None:
    """KWin shadow tiles for a rounded rect of radius R: a Gaussian falloff S px wide that starts at the
    frame edge. Corner tiles reach R px under the frame and are clear there, because glass is see-through."""
    E, M = _EDGE, S + R
    sigma = S / 3

    def stops(start: float) -> str:
        out = []
        if start > 0:
            out += [(0.0, 0.0), (start, 0.0)]
        n = 14
        for k in range(n + 1):
            d = S * k / n  # distance from the edge in px
            out.append((start + (1 - start) * k / n, alpha * math.erfc(d / (math.sqrt(2) * sigma))))
        out[-1] = (1.0, 0.0)
        return "".join(f'<stop offset="{o:.5f}" stop-color="#000" stop-opacity="{a:.4f}"/>' for o, a in out)

    for i, name in enumerate(_CORNERS):
        cx, cy = _turn(i, M)(M, M)  # the frame's corner centre
        gi = sh.gid()
        sh.defs.append(
            f'<radialGradient id="{gi}" gradientUnits="userSpaceOnUse" cx="{cx}" cy="{cy}" fx="{cx}" fy="{cy}" r="{M}">'
            f"{stops(R / M)}</radialGradient>"
        )
        sh.add(f"shadow-{name}", M, M, f'<rect width="{M}" height="{M}" fill="url(#{gi})"/>')
    for name, (w, h, x1, y1, x2, y2) in {
        "top": (E, S, 0, S, 0, 0),
        "bottom": (E, S, 0, 0, 0, S),
        "left": (S, E, S, 0, 0, 0),
        "right": (S, E, 0, 0, S, 0),
    }.items():
        g = sh.gid()
        sh.defs.append(
            f'<linearGradient id="{g}" gradientUnits="userSpaceOnUse" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">{stops(0)}</linearGradient>'
        )
        sh.add(f"shadow-{name}", w, h, f'<rect width="{w}" height="{h}" fill="url(#{g})"/>')
    _plasma_margins(sh, "shadow-", S, S, S, S)


def _plasma_surface(
    t: dict,
    R: int,
    alpha: float,
    shadow: tuple[int, float],
    margins: tuple[int, int, int, int],
    panel: bool = False,
    line: float | None = None,
    sheen: float | None = None,
) -> str:
    g = t["glass"]
    line = g["hairline"] if line is None else line
    sheen = (g["highlight"] if alpha < 1 else 0) if sheen is None else sheen
    sh = _Sheet()
    sh.hint("hint-stretch-borders", 4, 4)
    _plasma_frame(sh, "", R, ("bg", alpha), line=line, sheen=sheen)
    _plasma_frame(sh, "mask-", R, ("mask", 1))
    _plasma_margins(sh, "", *margins)
    _plasma_shadow(sh, R, *shadow)
    if panel:
        sp = t["space"]
        sh.add("thick-center", 4, 4, '<rect width="4" height="4" fill="#000" fill-opacity="0"/>')
        _plasma_margins(sh, "thick-", 4, 4, 6, 6)
        # Floating gap: top bar keeps panelGap from the screen edge, the dock dockGap.
        sh.add("floating-center", 4, 4, '<rect width="4" height="4" fill="#000" fill-opacity="0"/>')
        _plasma_margins(sh, "floating-", sp["panelGap"], sp["dockGap"], sp["panelGap"], sp["panelGap"])
    return sh.svg()


def _plasma_tasks(t: dict) -> str:
    """Dock task tiles (widgets/tasks). Icons stand on the glass with no tile of their own: running
    apps get a short, faint pill under the icon and the focused app a longer, bright one. Hovering
    shows a soft rounded tile inset from the cell. Launchers that are not running draw nothing.

    The pill's ends live in the bottom corners and its middle in the stretched bottom edge, so it
    keeps round ends at any width. The side borders are wider than the tile's corner so the pill
    stays short; the focused app's narrower borders make its pill longer. Every piece carries a
    clear rect of its full size because KSvg sizes pieces from their bounding box."""
    dk = t["dock"]
    P, R, B = dk["tileInset"], dk["tileRadius"], dk["pill"]  # inset, tile radius, pill thickness
    T = Bh = P + R  # top / bottom border height
    lift = 2  # gap between the pill and the tile's bottom edge
    y0 = Bh - P - lift - B  # pill top inside the bottom border
    states = {  # prefix: (tile (kind, alpha) or None, pill (kind, alpha) or None, side border width)
        "normal": (None, ("text", dk["pillAlpha"]), dk["pillSide"]),
        "focus": (None, ("text", 0.95), dk["pillSideFocus"]),
        "minimized": (None, ("text", dk["pillAlpha"] * 0.5), dk["pillSide"]),
        "attention": (("negative", 0.16), ("negative", 0.9), dk["pillSideFocus"]),
        "progress": (("accent", 0.22), None, dk["pillSide"]),
        "hover": (("text", dk["hoverAlpha"]), ("text", dk["pillAlpha"]), dk["pillSide"]),
        "launcher-hover": (("text", dk["hoverAlpha"]), None, dk["pillSide"]),
        "normal-hover": (("text", dk["hoverAlpha"]), ("text", dk["pillAlpha"]), dk["pillSide"]),
        "focus-hover": (("text", dk["hoverAlpha"]), ("text", 0.95), dk["pillSideFocus"]),
        "minimized-hover": (("text", dk["hoverAlpha"]), ("text", dk["pillAlpha"] * 0.5), dk["pillSide"]),
        "attention-hover": (("negative", 0.22), ("negative", 0.9), dk["pillSideFocus"]),
    }
    f = _fmt
    clear = 'fill="#000" fill-opacity="0"'
    E = _EDGE
    sh = _Sheet()
    sh.hint("hint-stretch-borders", 4, 4)
    for prefix, (tint, pill, L) in states.items():
        L = max(L, P + R)
        F = _paint(*tint) if tint else None
        Q = _paint(*pill) if pill else None
        r = B / 2

        def piece(name: str, w: float, h: float, tile: str = "", cap: str = "") -> None:
            body = f'<rect width="{f(w)}" height="{f(h)}" {clear}/>'
            if F and tile:
                body += f'<path d="{tile}" {F}/>'
            if Q and cap:
                body += f'<path d="{cap}" {Q}/>'
            sh.add(prefix + "-" + name, w, h, body)

        # Corners: the tile's rounded corner, then a flat run out to the side border's inner edge.
        piece("topleft", L, T, f"M{f(P)} {f(T)}L{f(P)} {f(P + R)}A{R} {R} 0 0 1 {f(P + R)} {f(P)}L{f(L)} {f(P)}L{f(L)} {f(T)}Z")
        piece("topright", L, T, f"M0 {f(P)}L{f(L - P - R)} {f(P)}A{R} {R} 0 0 1 {f(L - P)} {f(P + R)}L{f(L - P)} {f(T)}L0 {f(T)}Z")
        piece(
            "bottomleft", L, Bh,
            f"M{f(P)} 0L{f(P)} {f(Bh - P - R)}A{R} {R} 0 0 0 {f(P + R)} {f(Bh - P)}L{f(L)} {f(Bh - P)}L{f(L)} 0Z",
            f"M{f(L)} {f(y0)}A{f(r)} {f(r)} 0 0 0 {f(L)} {f(y0 + B)}Z",
        )
        piece(
            "bottomright", L, Bh,
            f"M0 0L{f(L - P)} 0L{f(L - P)} {f(Bh - P - R)}A{R} {R} 0 0 1 {f(L - P - R)} {f(Bh - P)}L0 {f(Bh - P)}Z",
            f"M0 {f(y0)}A{f(r)} {f(r)} 0 0 1 0 {f(y0 + B)}Z",
        )
        piece("top", E, T, f"M0 {f(P)}H{E}V{f(T)}H0Z")
        piece("bottom", E, Bh, f"M0 0H{E}V{f(Bh - P)}H0Z", f"M0 {f(y0)}H{E}V{f(y0 + B)}H0Z")
        piece("left", L, E, f"M{f(P)} 0H{f(L)}V{E}H{f(P)}Z")
        piece("right", L, E, f"M0 0H{f(L - P)}V{E}H0Z")
        piece("center", E, E, f"M0 0H{E}V{E}H0Z")
        # The icon keeps clear of the pill; the side margins are the real gap, not the border width.
        _plasma_margins(sh, prefix + "-", P + 2, Bh - y0 + 1, P + 2, P + 2)
    return sh.svg()


def _plasma_heading(t: dict) -> str:
    """Popup header/footer band (widgets/plasmoidheading): reaches the popup edges, so its outer
    corners use the popup radius. A faint tint and a hairline separate it from the content."""
    R, line = t["radius"]["popup"], t["glass"]["hairline"]
    sh = _Sheet()
    sh.hint("hint-stretch-borders", 4, 4)
    _plasma_frame(sh, "header-", R, ("text", 0.035), line=line * 0.8, rounded=(1, 1, 0, 0), lines=(0, 0, 1, 0))
    _plasma_frame(sh, "footer-", R, ("text", 0.035), line=line * 0.8, rounded=(0, 0, 1, 1), lines=(1, 0, 0, 0))
    _plasma_margins(sh, "", 6, 6, 6, 6)
    return sh.svg()


def _plasma_menubaritem(t: dict) -> str:
    """Global menu titles in the top bar (widgets/menubaritem): the same accent pill as the Cove
    widget style draws in menus. The applet draws the title in the highlighted-text colour on hover
    as well as when open, so hover is near-solid accent too; at rest there is nothing."""
    R, m = t["radius"]["menuItem"], t["menu"]
    sh = _Sheet()
    sh.hint("hint-stretch-borders", 4, 4)
    for prefix, alpha in (("normal-", 0.0), ("hover-", m["barHoverAlpha"]), ("pressed-", 1.0)):
        _plasma_frame(sh, prefix, R, ("accent", alpha))
        _plasma_margins(sh, prefix, 2, 2, 8, 8)
    return sh.svg()


def _plasma_ring(sh: _Sheet, prefix: str, R: float, W: float, paint: tuple[str, float]) -> None:
    """A rounded ring W px wide whose outer edge has radius R, clear inside (focus and hover
    outlines). Filled shapes with exact coordinates, like _plasma_frame, so KSvg leaves no seams."""
    E, F = _EDGE, _paint(*paint)
    clear = 'fill="#000" fill-opacity="0"'
    for i, name in enumerate(_CORNERS):
        f = _turn(i, R)
        r1 = R - W
        a, b = f(R, W)
        c, d = f(W, R)
        ring = f"{_arc(f, 0, R, R, R, 0)}L{_fmt(a)} {_fmt(b)}A{_fmt(r1)} {_fmt(r1)} 0 0 0 {_fmt(c)} {_fmt(d)}Z"
        sh.add(f"{prefix}{name}", R, R, f'<rect width="{R}" height="{R}" {clear}/><path d="{ring}" {F}/>')
    sh.add(f"{prefix}top", E, R, f'<rect width="{E}" height="{R}" {clear}/><rect width="{E}" height="{W}" {F}/>')
    sh.add(f"{prefix}bottom", E, R, f'<rect width="{E}" height="{R}" {clear}/><rect y="{_fmt(R - W)}" width="{E}" height="{W}" {F}/>')
    sh.add(f"{prefix}left", R, E, f'<rect width="{R}" height="{E}" {clear}/><rect width="{W}" height="{E}" {F}/>')
    sh.add(f"{prefix}right", R, E, f'<rect width="{R}" height="{E}" {clear}/><rect x="{_fmt(R - W)}" width="{W}" height="{E}" {F}/>')
    sh.add(f"{prefix}center", E, E, f'<rect width="{E}" height="{E}" {clear}/>')


_FLUSH = 0.001  # a margin of "nothing": KSvg reads margins from hint sizes and 0 is not a size


def _plasma_button(t: dict) -> str:
    """Buttons in Plasma popups (widgets/button). Raised buttons are a soft tinted tile with a
    hairline, darker when pressed and a touch brighter under the pointer; flat (tool) buttons show
    the same tile only under the pointer. Keyboard focus is an accent ring just outside the button
    (ButtonFocus draws "focus" outside by its margins)."""
    R, c = t["radius"]["control"], t["controls"]
    W = c["focusRing"]
    sh = _Sheet()
    sh.hint("hint-stretch-borders", 4, 4)
    line = c["plasmaOutline"]
    _plasma_frame(sh, "normal-", R, ("text", c["plasmaFill"]), line=line)
    _plasma_margins(sh, "normal-", 5, 5, 8, 8)
    _plasma_frame(sh, "pressed-", R, ("text", c["plasmaPressed"]), line=line)
    _plasma_margins(sh, "pressed-", 5, 5, 8, 8)
    _plasma_frame(sh, "mask-normal-", R, ("mask", 1))
    _plasma_frame(sh, "hover-", R, ("text", c["plasmaHover"] - c["plasmaFill"]))
    _plasma_margins(sh, "hover-", _FLUSH, _FLUSH, _FLUSH, _FLUSH)
    _plasma_ring(sh, "focus-", R + W, W, ("accent", 1))
    _plasma_margins(sh, "focus-", W, W, W, W)
    _plasma_ring(sh, "toolbutton-focus-", R + W, W, ("accent", 1))
    _plasma_margins(sh, "toolbutton-focus-", W, W, W, W)
    _plasma_frame(sh, "toolbutton-hover-", R, ("text", c["plasmaHover"]))
    _plasma_margins(sh, "toolbutton-hover-", 5, 5, 5, 5)
    _plasma_frame(sh, "toolbutton-pressed-", R, ("text", c["plasmaPressed"]))
    _plasma_margins(sh, "toolbutton-pressed-", 5, 5, 5, 5)
    _plasma_frame(sh, "shadow-", R, ("text", 0))  # no drop shadow: buttons sit flat on the glass
    _plasma_margins(sh, "shadow-", _FLUSH, _FLUSH, _FLUSH, _FLUSH)
    return sh.svg()


def _plasma_lineedit(t: dict) -> str:
    """Text fields in Plasma popups (widgets/lineedit), e.g. the launcher's search: the same tile as a
    button; a stronger hairline under the pointer and an accent ring inside the edge when focused."""
    R, c = t["radius"]["control"], t["controls"]
    W = c["focusRing"]
    sh = _Sheet()
    sh.hint("hint-stretch-borders", 4, 4)
    sh.hint("hint-focus-over-base", 4, 4)
    _plasma_frame(sh, "base-", R, ("text", c["plasmaFill"]), line=c["plasmaOutline"])
    _plasma_margins(sh, "base-", 6, 6, 8, 8)
    _plasma_ring(sh, "hover-", R, 1, ("text", c["plasmaOutline"] * 2))
    _plasma_ring(sh, "focus-", R, W, ("accent", 1))
    _plasma_ring(sh, "focusframe-", R, W, ("accent", 1))
    for p in ("hover-", "focus-", "focusframe-"):
        _plasma_margins(sh, p, _FLUSH, _FLUSH, _FLUSH, _FLUSH)
    return sh.svg()


def _plasma_viewitem(t: dict) -> str:
    """List and grid items in Plasma popups (widgets/viewitem): the launcher, network list,
    clipboard. A soft rounded tile under the pointer; the selected item is tinted with the accent."""
    R, c = t["radius"]["tile"], t["controls"]
    sh = _Sheet()
    sh.hint("hint-stretch-borders", 4, 4)
    for prefix, paint in (
        ("normal-", ("text", 0)),
        ("hover-", ("text", c["plasmaHover"])),
        ("selected-", ("accent", c["tileSelected"])),
        ("selected+hover-", ("accent", c["tileSelectedHover"])),
    ):
        _plasma_frame(sh, prefix, R, paint)
        _plasma_margins(sh, prefix, 4, 4, 6, 6)
    return sh.svg()


def _plasma_tabbar(t: dict) -> str:
    """The active tab (widgets/tabbar), which Plasma also uses to mark an open applet in a panel:
    a soft rounded tile instead of an accent underline, so an open item in the dock or top bar
    looks like the hover tile and the launcher's tabs read as a segmented control."""
    R, c = t["radius"]["tile"], t["controls"]
    sh = _Sheet()
    sh.hint("hint-stretch-borders", 4, 4)
    for side in ("north", "south", "east", "west"):
        prefix = f"{side}-active-tab-"
        _plasma_frame(sh, prefix, R, ("text", c["plasmaHover"]))
        _plasma_margins(sh, prefix, 4, 4, 8, 8)
    return sh.svg()


def gen_plasmastyle(t: dict, out: Path, version: str) -> None:
    g, r, s = t["glass"], t["radius"], t["shadow"]
    d = out / "plasma" / "desktoptheme" / PLASMA_STYLE_ID
    write(
        d / "metadata.json",
        json.dumps(
            {
                "KPackageStructure": "Plasma/Theme",
                "KPlugin": {
                    "Authors": [{"Name": "Cove"}],
                    "Description": "Glass panels, popups and tooltips that follow the colour scheme",
                    "Id": PLASMA_STYLE_ID,
                    "License": "CC-BY-SA-4.0",
                    "Name": "Cove",
                    "Version": version,
                    "Website": "https://github.com/xnucade/cove",
                },
                "X-Plasma-API-Minimum-Version": "6.0",
            },
            indent=4,
        )
        + "\n",
    )
    # The blur effect gives the glass its depth; Plasma's contrast pass would grey it out.
    write(
        d / "plasmarc",
        ini(
            [
                ("AdaptiveTransparency", {"enabled": "true"}),
                ("BlurBehindEffect", {"enabled": "true"}),
                ("ContrastEffect", {"enabled": "false"}),
            ]
        ),
    )
    panel = (r["panel"], (s["panel"]["size"], s["panel"]["alpha"]), (4, 4, 6, 6))
    popup = (r["popup"], (s["popup"]["size"], s["popup"]["alpha"]), (6, 6, 6, 6))
    tip = (r["tooltip"], (round(s["popup"]["size"] * 0.6), s["popup"]["alpha"] * 0.8), (6, 6, 8, 8))
    variants = {  # folder -> opacity: translucent/ when blur is on, base without blur
        "translucent/": lambda key: g[key],
        "": lambda key: g["baseOpacity"],
    }
    # solid/ is Plasma's "opaque" panel background. Only the dock is set to opaque (the top bar is
    # always translucent), so solid/ is the dock's own look: a denser glass slab, not a flat fill.
    dk = t["dock"]
    write(
        d / "solid/widgets/panel-background.svg",
        _plasma_surface(
            t, r["dock"], dk["opacity"], (dk["shadowSize"], dk["shadowAlpha"]),
            (6, 6, dk["padding"], dk["padding"]), panel=True, line=dk["hairline"], sheen=dk["highlight"],
        ),
    )
    for folder, op in variants.items():
        R, sha, m = panel
        write(d / f"{folder}widgets/panel-background.svg", _plasma_surface(t, R, op("panelOpacity"), sha, m, panel=True))
        R, sha, m = popup
        write(d / f"{folder}dialogs/background.svg", _plasma_surface(t, R, op("popupOpacity"), sha, m))
        R, sha, m = tip
        write(d / f"{folder}widgets/tooltip.svg", _plasma_surface(t, R, op("tooltipOpacity"), sha, m))
    # Popups and tooltips opened from an opaque panel (the dock) look under solid/ too; without
    # these they fell back to Breeze's flat, square-ish card. They get the same glass as everywhere
    # else, so the dock's app grid matches the top bar's menus.
    R, sha, m = popup
    write(d / "solid/dialogs/background.svg", _plasma_surface(t, R, g["popupOpacity"], sha, m))
    R, sha, m = tip
    write(d / "solid/widgets/tooltip.svg", _plasma_surface(t, R, g["tooltipOpacity"], sha, m))
    write(d / "widgets/plasmoidheading.svg", _plasma_heading(t))
    # The dock is the only panel that shows task tiles, and an opaque panel looks under solid/.
    write(d / "widgets/tasks.svg", _plasma_tasks(t))
    write(d / "solid/widgets/tasks.svg", _plasma_tasks(t))
    write(d / "widgets/menubaritem.svg", _plasma_menubaritem(t))
    write(d / "widgets/button.svg", _plasma_button(t))
    write(d / "widgets/lineedit.svg", _plasma_lineedit(t))
    write(d / "widgets/viewitem.svg", _plasma_viewitem(t))
    write(d / "widgets/tabbar.svg", _plasma_tabbar(t))


# --------------------------------------------------------------------------- Widget style
def gen_kstyle(t: dict, out: Path) -> None:
    """Constants for the Cove widget style (packages/cove-style: Breeze's style with Cove's menus,
    buttons and control radius). The patch includes this header, so geometry and colours come from
    the tokens too."""
    r, m, g, c, fl = t["radius"], t["menu"], t["glass"], t["controls"], t["files"]
    ints = {
        "ControlRadius": r["control"],
        "CardRadius": r["card"],
        "FilesCardGap": fl["cardGap"],
        "CheckRadius": c["checkRadius"],
        "MenuRadius": r["menu"],
        "MenuItemRadius": r["menuItem"],
        "MenuCheckWidth": m["checkWidth"],
        "MenuBarGap": m["barGap"],
        "SeparatorInset": m["separatorInset"],
    }
    reals = {
        "MenuOutlineAlpha": g["hairline"],
        "SeparatorAlpha": m["separatorAlpha"],
        "ShortcutOpacity": m["shortcutOpacity"],
        "BarHoverAlpha": m["barHoverAlpha"],
        "ButtonOutlineMix": c["outlineMix"],
        "ButtonHoverMix": c["hoverMix"],
        "FlatHoverAlpha": c["flatHoverAlpha"],
        "AccentHoverMix": c["accentHoverMix"],
        "AccentPressMix": c["accentPressMix"],
        "TileSelectedAlpha": c["tileSelected"],
        "FilesCardOutlineAlpha": fl["cardOutlineAlpha"],
        "PathAlpha": fl["pathAlpha"],
    }
    lines = ["// Generated by design/generate.py from design/tokens.json. Do not edit.", "#pragma once", "", "namespace Cove", "{"]
    lines += [f"constexpr int {k} = {int(v)};" for k, v in ints.items()]
    lines += [f"constexpr double {k} = {float(v)!r};" for k, v in reals.items()]
    lines += ["}", ""]
    write(out / "kstyle" / "covemetrics.h", "\n".join(lines))


# --------------------------------------------------------------------------- Konsole
def gen_konsole(t: dict, out: Path) -> None:
    for mode in MODES:
        p = t["color"][mode]
        dark = mode == "dark"
        bg, fg = p["surface"], p["text"]
        cyan = hexc(mix(p["link"], p["positive"], 0.5))
        ansi = [
            p["text"] if not dark else hexc(mix(p["surface"], p["text"], 0.25)),
            p["negative"],
            p["positive"],
            p["neutral"],
            p["accent"] if not dark else p["link"],
            p["visited"],
            cyan,
            p["textSecondary"] if not dark else p["text"],
        ]
        groups = [
            ("Background", {"Color": kde(bg)}),
            ("BackgroundFaint", {"Color": kde(bg)}),
            ("BackgroundIntense", {"Color": kde(p["surfaceAlt"])}),
            ("Foreground", {"Color": kde(fg)}),
            ("ForegroundFaint", {"Color": kde(p["textSecondary"])}),
            ("ForegroundIntense", {"Color": kde(fg)}),
        ]
        for i, c in enumerate(ansi):
            intense = hexc(mix(c, "#FFFFFF" if dark else "#000000", 0.18)) if i not in (0, 7) else hexc(mix(c, bg, -0.15))
            faint = hexc(mix(c, bg, 0.35))
            groups += [
                (f"Color{i}", {"Color": kde(c)}),
                (f"Color{i}Faint", {"Color": kde(faint)}),
                (f"Color{i}Intense", {"Color": kde(intense)}),
            ]
        # A touch of glass: the terminal is the one content surface allowed to blur, and only
        # faintly, so text keeps its contrast.
        opacity = "%.2f" % t["glass"]["terminalOpacity"]
        groups.append(("General", {"Anchor": "0.5,0.5", "Blur": "true", "ColorRandomization": "false", "Description": SCHEME_TITLE[mode], "FillStyle": "Tile", "Opacity": opacity, "Wallpaper": "", "WallpaperFlipType": "NoFlip", "WallpaperOpacity": "1"}))
        write(out / "konsole" / f"{SCHEME_NAME[mode]}.colorscheme", ini(groups))
    # Two profiles; cove-terminal-theme makes the one matching light/dark mode the default.
    for mode, (file, name) in {"light": ("Cove.profile", "Cove"), "dark": ("Cove Dark.profile", "Cove Dark")}.items():
        write(
            out / "konsole" / file,
            ini(
                [
                    ("Appearance", {"ColorScheme": SCHEME_NAME[mode], "Font": qt_font(t["font"]["mono"])}),
                    ("General", {"Name": name, "Parent": "FALLBACK/", "TerminalMargin": str(t["space"]["terminalMargin"]), "TerminalCenter": "false"}),
                    ("Scrolling", {"HistoryMode": "2", "ScrollBarPosition": "1"}),
                    ("Cursor Options", {"CursorShape": "1"}),
                ]
            ),
        )


# --------------------------------------------------------------------------- QML tokens
def gen_qml(t: dict, out: Path) -> None:
    data = {
        "light": t["color"]["light"],
        "dark": t["color"]["dark"],
        "brand": t["color"]["brand"],
        "font": t["font"],
        "radius": t["radius"],
        "space": t["space"],
        "motion": {k: v for k, v in t["motion"].items() if not k.startswith("$")},
        "defaultWallpaper": t["defaultWallpaper"],
        "wallpaperImage": "{}x{}.jpg".format(*t["wallpaperSize"]),
        "accents": t["accents"]["list"],
        "glass": {k: v for k, v in t["glass"].items() if not k.startswith("$")},
        "theme": t["theme"],
        "dock": {k: v for k, v in t["dock"].items() if not k.startswith("$")},
        "capsule": {k: v for k, v in t["capsule"].items() if not k.startswith("$")},
        "launcher": {k: v for k, v in t["launcher"].items() if not k.startswith("$")},
        "status": {k: v for k, v in t["status"].items() if not k.startswith("$")},
        "clock": {k: v for k, v in t["clock"].items() if not k.startswith("$")},
        "logo": logo_qml_data(),
    }
    body = ["// Generated by design/generate.py from design/tokens.json. Do not edit.", ".pragma library", ""]
    for k, v in data.items():
        body.append(f"var {k} = {json.dumps(v, indent=2)};")
    body.append("")
    body.append("function palette(isDark) { return isDark ? dark : light; }")
    body.append("")
    write(out / "qml" / "CoveTokens.js", "\n".join(body))


# --------------------------------------------------------------------------- Calamares
def gen_calamares(t: dict, out: Path) -> None:
    """Qt-widget parts of the installer (the disk page, the install progress) styled to match the
    QML pages in installer/branding/cove (CoveUi.js: same page colour, hairlines, pills)."""
    p = t["color"]["light"]
    f = t["font"]["ui"]
    bg, card, line, line_strong, accent_soft = "#F7F8FC", "#FFFFFF", "#E2E6EE", "#CBD1DC", "#EAF0FD"
    qss = f"""/* Generated by design/generate.py from design/tokens.json. Do not edit. */
QWidget {{
    font-family: "{f['family']}";
    font-size: {f['size'] + 1}pt;
    color: {p['text']};
}}
#mainApp, #mainApp > QWidget, QStackedWidget, #slideshow, QTabWidget::pane {{
    background: {bg};
    border: none;
}}
QLabel {{ background: transparent; }}
QLabel#welcomeLabel, QLabel#pageTitle {{ font-size: 22pt; font-weight: 600; }}
QPushButton {{
    background: {card};
    border: 1px solid {line};
    border-radius: 17px;
    padding: 8px 20px;
    min-height: 18px;
}}
QPushButton:hover {{ border-color: {line_strong}; }}
QPushButton:focus {{ border: 2px solid {p['accent']}; }}
QPushButton:pressed {{ background: {accent_soft}; }}
QPushButton:disabled {{ color: {p['textDisabled']}; background: {bg}; }}
QLineEdit, QComboBox, QSpinBox, QPlainTextEdit, QTextEdit {{
    background: {card};
    border: 1px solid {line};
    border-radius: 12px;
    padding: 8px 12px;
    selection-background-color: {p['accent']};
    selection-color: {p['onAccent']};
}}
QLineEdit:hover, QComboBox:hover, QSpinBox:hover {{ border-color: {line_strong}; }}
QLineEdit:focus, QComboBox:focus, QSpinBox:focus {{ border: 2px solid {p['accent']}; }}
QComboBox::drop-down {{ border: none; width: 30px; }}
QComboBox QAbstractItemView {{
    background: {card};
    border: 1px solid {line};
    border-radius: 12px;
    padding: 4px;
    selection-background-color: {accent_soft};
    selection-color: {p['accent']};
    outline: none;
}}
QListView, QTreeView, QTableView {{
    background: {card};
    alternate-background-color: {bg};
    border: 1px solid {line};
    border-radius: 16px;
    padding: 4px;
    selection-background-color: {accent_soft};
    selection-color: {p['accent']};
    outline: none;
}}
QHeaderView::section {{
    background: {card};
    color: {p['textSecondary']};
    border: none;
    border-bottom: 1px solid {line};
    padding: 6px 8px;
}}
QRadioButton, QCheckBox {{ spacing: 10px; background: transparent; }}
QRadioButton::indicator, QCheckBox::indicator {{
    width: 18px; height: 18px;
    border: 1.5px solid {line_strong};
    background: {card};
}}
QRadioButton::indicator {{ border-radius: 10px; }}
QCheckBox::indicator {{ border-radius: 6px; }}
QRadioButton::indicator:hover, QCheckBox::indicator:hover {{ border-color: {p['accent']}; }}
QRadioButton::indicator:checked {{
    border: 1.5px solid {p['accent']};
    background: qradialgradient(cx:0.5, cy:0.5, radius:0.5, fx:0.5, fy:0.5,
                                stop:0 {p['accent']}, stop:0.42 {p['accent']}, stop:0.5 {card}, stop:1 {card});
}}
QCheckBox::indicator:checked {{ border: 1.5px solid {p['accent']}; background: {p['accent']}; }}
QScrollBar:vertical {{ background: transparent; width: 10px; margin: 2px; }}
QScrollBar::handle:vertical {{ background: {line_strong}; border-radius: 3px; min-height: 32px; margin: 0 2px; }}
QScrollBar::add-line, QScrollBar::sub-line, QScrollBar::add-page, QScrollBar::sub-page {{ background: none; height: 0; }}
QProgressBar {{
    background: {line};
    border: none;
    border-radius: 3px;
    max-height: 6px;
    min-height: 6px;
    text-align: center;
    color: transparent;
}}
QProgressBar::chunk {{ background: {p['accent']}; border-radius: 3px; }}
/* Installing: a thin line under the slideshow, and the current step beneath it. */
QProgressBar#exec-progress {{ margin: 0 96px 0 136px; }}  /* + the log button on the right */
QLabel#exec-message {{
    color: {p['textSecondary']};
    font-size: {f['size']}pt;
    padding: 6px 136px 22px 136px;
}}
QToolBar {{ background: transparent; border: none; }}
QToolButton {{ background: transparent; border: none; border-radius: 10px; padding: 4px; }}
QToolButton:hover {{ background: {line}; }}
QToolTip {{ background: {p['tooltip']}; color: {p['tooltipText']}; border: 1px solid {line}; border-radius: 8px; padding: 4px 8px; }}
"""
    write(out / "calamares" / "stylesheet.qss", qss)


# --------------------------------------------------------------------------- Plymouth
def rounded_rect_png(w: int, h: int, radius: int, color: str, alpha: float = 1.0, outline: str | None = None):
    from PIL import Image, ImageDraw

    ss = 4
    img = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 0, w * ss - 1, h * ss - 1], radius=radius * ss, fill=(*rgb(color), round(255 * alpha)),
                        outline=(*rgb(outline), 255) if outline else None, width=ss if outline else 0)
    return img.resize((w, h), Image.LANCZOS)


# The dark aurora behind the boot splash, live welcome and first-login hello (Aurora.qml):
# colour, strength, size (fraction of the longer side) and position (fractions).
AURORA_DARK_BASE = ("#04070F", "#0A1230")


def aurora_dark_washes(t: dict) -> list[tuple[str, float, float, float, float]]:
    b = t["color"]["brand"]
    return [
        (b["deep"], 0.95, 0.85, 0.18, 0.78),
        (b["shallow"], 0.55, 0.70, 0.78, 0.22),
        ("#6B4BE0", 0.45, 0.65, 0.62, 0.86),
        (b["coral"], 0.28, 0.50, 0.90, 0.70),
        ("#2EC4D6", 0.30, 0.55, 0.10, 0.18),
    ]


def aurora_png(t: dict, w: int, h: int):
    """A still of the dark aurora, small (it is all gradient) and scaled up at boot."""
    from PIL import Image, ImageDraw, ImageFilter

    img = Image.new("RGB", (1, 256))
    for y in range(256):
        img.putpixel((0, y), mix(AURORA_DARK_BASE[0], AURORA_DARK_BASE[1], y / 255))
    img = img.resize((w, h), Image.BILINEAR).convert("RGBA")
    side = max(w, h)
    for colour, alpha, size, x, y in aurora_dark_washes(t):
        r = side * size / 2
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).ellipse([x * w - r * 0.55, y * h - r * 0.55, x * w + r * 0.55, y * h + r * 0.55],
                                     fill=round(255 * alpha * 0.85))
        mask = mask.filter(ImageFilter.GaussianBlur(r * 0.42))
        layer = Image.new("RGBA", (w, h), (*rgb(colour), 255))
        layer.putalpha(mask)
        img = Image.alpha_composite(img, layer)
    # A little darker in the middle so the logo and text read cleanly.
    vignette = Image.new("L", (w, h), 0)
    ImageDraw.Draw(vignette).ellipse([w * 0.3, h * 0.28, w * 0.7, h * 0.72], fill=110)
    vignette = vignette.filter(ImageFilter.GaussianBlur(side * 0.09))
    shade = Image.new("RGBA", (w, h), (*rgb(AURORA_DARK_BASE[0]), 255))
    shade.putalpha(vignette)
    return Image.alpha_composite(img, shade).convert("RGB")


def glow_png(t: dict, size: int):
    """Soft halo for behind the logo."""
    from PIL import Image, ImageDraw, ImageFilter

    S = size
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).ellipse([S * 0.3, S * 0.3, S * 0.7, S * 0.7], fill=150)
    mask = mask.filter(ImageFilter.GaussianBlur(S * 0.11))
    img = Image.new("RGBA", (S, S), (*rgb(t["color"]["brand"]["shallow"]), 255))
    img.putalpha(mask)
    return img


def gen_plymouth(t: dict, out: Path, skip: set) -> None:
    d = out / "plymouth" / "cove"
    p = t["color"]["dark"]
    write(
        d / "cove.plymouth",
        ini(
            [
                ("Plymouth Theme", {"Name": "Cove", "Description": "Cove boot splash", "ModuleName": "script"}),
                ("script", {"ImageDir": "/usr/share/plymouth/themes/cove", "ScriptFile": "/usr/share/plymouth/themes/cove/cove.script"}),
            ]
        ),
    )
    script = f"""// Generated by design/generate.py from design/tokens.json. Do not edit.
// The aurora wakes up, the logo rises in with a slow breathing glow, and a thin line under it
// fills as the boot goes on. A password box takes the line's place when a disk asks for one.

Window.SetBackgroundTopColor({f01(AURORA_DARK_BASE[0])});
Window.SetBackgroundBottomColor({f01(AURORA_DARK_BASE[1])});

scale = 1;
if (Window.GetHeight() > 1400) scale = 2;
cx = Window.GetX() + Window.GetWidth() / 2;
cy = Window.GetY() + Window.GetHeight() / 2;

// Scaled once; it is a still image.
aurora.image = Image("aurora.png").Scale(Window.GetWidth(), Window.GetHeight());
aurora.sprite = Sprite(aurora.image);
aurora.sprite.SetPosition(Window.GetX(), Window.GetY(), -10);
aurora.sprite.SetOpacity(0);

logo.image = Image("logo.png");
glow.image = Image("glow.png");
if (scale == 2) {{
    logo.image = Image("logo@2x.png");
    glow.image = Image("glow@2x.png");
}}
logo.sprite = Sprite(logo.image);
logo.x = cx - logo.image.GetWidth() / 2;
logo.y = cy - logo.image.GetHeight() / 2 - 24 * scale;
logo.sprite.SetPosition(logo.x, logo.y, 2);
logo.sprite.SetOpacity(0);
glow.sprite = Sprite(glow.image);
glow.sprite.SetPosition(cx - glow.image.GetWidth() / 2, logo.y + logo.image.GetHeight() / 2 - glow.image.GetHeight() / 2, 1);
glow.sprite.SetOpacity(0);

track.image = Image("track.png");
fill.image = Image("fill.png");
bar.w = 180 * scale;
bar.h = 4 * scale;
bar.x = cx - bar.w / 2;
bar.y = logo.y + logo.image.GetHeight() + 56 * scale;
track.sprite = Sprite(track.image.Scale(bar.w, bar.h));
track.sprite.SetPosition(bar.x, bar.y, 3);
track.sprite.SetOpacity(0);
fill.sprite = Sprite();
fill.sprite.SetPosition(bar.x, bar.y, 4);
showbar = 1;
if (Plymouth.GetMode() != "boot") showbar = 0;   // shutdown, reboot, updates: logo only

frame = 0;       // 50 per second
target = 0;      // progress from Plymouth
shown = 0;       // eased towards target
logo_in = 0;
prompting = 0;

fun ease_out(x) {{
    if (x <= 0) return 0;
    if (x >= 1) return 1;
    return 1 - (1 - x) * (1 - x) * (1 - x);
}}

fun refresh_callback() {{
    frame = frame + 1;
    aurora.sprite.SetOpacity(ease_out(frame / 90));
    logo_in = ease_out((frame - 25) / 55);
    logo.sprite.SetOpacity(logo_in);
    logo.sprite.SetY(logo.y + (1 - logo_in) * 18 * scale);
    // breathe: ~5 s a cycle
    glow.sprite.SetOpacity(logo_in * (0.55 + 0.3 * Math.Sin(frame * 0.025)));

    shown = shown + (target - shown) * 0.05;
    if (prompting == 0 && showbar == 1) {{
        bar_in = ease_out((frame - 60) / 50);
        track.sprite.SetOpacity(bar_in * 0.22);
        w = Math.Int(bar.w * shown);
        if (w < bar.h) w = bar.h;
        fill.sprite.SetImage(fill.image.Scale(w, bar.h));
        fill.sprite.SetOpacity(bar_in);
    }}
}}
Plymouth.SetRefreshFunction(refresh_callback);

fun progress_callback(duration, progress) {{
    if (progress > target) target = progress;
}}
Plymouth.SetBootProgressFunction(progress_callback);

// ---- password prompt (encrypted disks) ----
entry.image = Image("entry.png");
bullet.image = Image("bullet.png");
entry.sprite = Sprite(entry.image);
entry.x = cx - entry.image.GetWidth() / 2;
entry.y = bar.y - entry.image.GetHeight() / 2;
entry.sprite.SetPosition(entry.x, entry.y, 5);
entry.sprite.SetOpacity(0);
lock.image = Image("lock.png");
lock.sprite = Sprite(lock.image);
lock.sprite.SetPosition(entry.x + 16 * scale, entry.y + entry.image.GetHeight() / 2 - lock.image.GetHeight() / 2, 6);
lock.sprite.SetOpacity(0);
prompt.sprite = Sprite();
bullets = [];

fun display_normal_callback() {{
    prompting = 0;
    entry.sprite.SetOpacity(0);
    lock.sprite.SetOpacity(0);
    prompt.sprite.SetOpacity(0);
    for (i = 0; bullets[i]; i++) bullets[i].SetOpacity(0);
}}

fun display_password_callback(text, count) {{
    prompting = 1;
    track.sprite.SetOpacity(0);
    fill.sprite.SetOpacity(0);
    entry.sprite.SetOpacity(1);
    lock.sprite.SetOpacity(0.8);
    prompt.image = Image.Text(text, {f01(p['textSecondary'])}, 1, "{t['font']['ui']['family']} 11");
    prompt.sprite.SetImage(prompt.image);
    prompt.sprite.SetPosition(cx - prompt.image.GetWidth() / 2, entry.y + entry.image.GetHeight() + 14 * scale, 5);
    prompt.sprite.SetOpacity(1);
    for (i = 0; bullets[i]; i++) bullets[i].SetOpacity(0);
    gap = bullet.image.GetWidth() + 6 * scale;
    shown_bullets = count;
    if (shown_bullets > 20) shown_bullets = 20;
    start = cx - (shown_bullets * gap) / 2 + 8 * scale;
    for (i = 0; i < shown_bullets; i++) {{
        if (!bullets[i]) bullets[i] = Sprite(bullet.image);
        bullets[i].SetPosition(start + i * gap, entry.y + entry.image.GetHeight() / 2 - bullet.image.GetHeight() / 2, 6);
        bullets[i].SetOpacity(1);
    }}
}}
Plymouth.SetDisplayNormalFunction(display_normal_callback);
Plymouth.SetDisplayPasswordFunction(display_password_callback);

fun message_callback(text) {{ }}
Plymouth.SetMessageFunction(message_callback);
"""
    write(d / "cove.script", script)
    if "png" in skip:
        return
    d.mkdir(parents=True, exist_ok=True)
    aurora_png(t, 960, 540).save(d / "aurora.png", optimize=True)
    logo_png(t, 104).save(d / "logo.png")
    logo_png(t, 208).save(d / "logo@2x.png")
    glow_png(t, 320).save(d / "glow.png")
    glow_png(t, 640).save(d / "glow@2x.png")
    rounded_rect_png(180, 4, 2, "#FFFFFF").save(d / "track.png")
    rounded_rect_png(180, 4, 2, "#FFFFFF").save(d / "fill.png")
    rounded_rect_png(300, 44, 22, "#FFFFFF", 0.10).save(d / "entry.png")
    lock_png(18, "#FFFFFF").save(d / "lock.png")
    rounded_rect_png(8, 8, 4, "#FFFFFF").save(d / "bullet.png")


def lock_png(size: int, colour: str):
    """A small padlock for the disk-password box."""
    from PIL import Image, ImageDraw

    ss = 8
    S = size * ss
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = (*rgb(colour), 255)
    w = round(S * 0.1)
    d.arc([S * 0.28, S * 0.06, S * 0.72, S * 0.56], 180, 360, fill=c, width=w)
    d.line([S * 0.28 + w / 2, S * 0.31, S * 0.28 + w / 2, S * 0.46], fill=c, width=w)
    d.line([S * 0.72 - w / 2, S * 0.31, S * 0.72 - w / 2, S * 0.46], fill=c, width=w)
    d.rounded_rectangle([S * 0.16, S * 0.44, S * 0.84, S * 0.94], radius=S * 0.12, fill=c)
    return img.resize((size, size), Image.LANCZOS)


# --------------------------------------------------------------------------- GRUB
def gen_grub(t: dict, out: Path, skip: set) -> None:
    d = out / "grub" / "cove"
    p = t["color"]["dark"]
    theme = f"""# Generated by design/generate.py from design/tokens.json. Do not edit.
# Fonts (cove-*.pf2) are built from Inter by the cove-themes package with grub-mkfont.
title-text: ""
desktop-color: "{p['surface']}"
terminal-font: "Cove Mono Regular 14"
terminal-left: "10%"
terminal-top: "20%"
terminal-width: "80%"
terminal-height: "60%"
terminal-border: "0"

+ image {{
    left = 50%-32
    top = 18%
    width = 64
    height = 64
    file = "logo.png"
}}

+ boot_menu {{
    left = 50%-280
    top = 18%+96
    width = 560
    height = 50%
    item_font = "Cove UI Regular 16"
    item_color = "{p['textSecondary']}"
    selected_item_font = "Cove UI Regular 16"
    selected_item_color = "{p['onAccent']}"
    item_height = 40
    item_padding = 16
    item_spacing = 6
    icon_width = 0
    icon_height = 0
    selected_item_pixmap_style = "select_*.png"
    scrollbar = false
}}

+ label {{
    left = 0
    top = 100%-56
    width = 100%
    height = 20
    align = "center"
    font = "Cove UI Regular 12"
    color = "{p['textSecondary']}"
    text = "Enter to start   ·   E to edit   ·   C for a command line"
}}
"""
    write(d / "theme.txt", theme)
    if "png" in skip:
        return
    logo_png(t, 64).save(d / "logo.png")
    # 9-slice selection highlight, radius = control radius.
    r = t["radius"]["control"]
    full = rounded_rect_png(3 * r, 3 * r, r, p["accent"])
    names = {(0, 0): "nw", (1, 0): "n", (2, 0): "ne", (0, 1): "w", (1, 1): "c", (2, 1): "e", (0, 2): "sw", (1, 2): "s", (2, 2): "se"}
    for (cx, cy), n in names.items():
        full.crop((cx * r, cy * r, (cx + 1) * r, (cy + 1) * r)).save(d / f"select_{n}.png")


# --------------------------------------------------------------------------- wallpapers
# Each style is a smooth field computed with numpy at a working resolution, then upscaled to
# t["wallpaperSize"] (5K). Fine grain is added at full size so 8-bit gradients never band.
TAU = math.tau


def _grid(w: int, h: int):
    import numpy as np

    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    return xs / h, ys / h  # x in [0, aspect], y in [0, 1]


def _cols(pal):
    import numpy as np

    return np.array([rgb(c) for c in pal], dtype=np.float32) / 255.0


def _ramp(pal, v):
    """Map v (0..1) through the palette, stops evenly spaced, eased between stops."""
    import numpy as np

    cols = _cols(pal)
    v = np.clip(v, 0.0, 1.0) * (len(cols) - 1)
    i = np.minimum(v.astype(np.int32), len(cols) - 2)
    f = (v - i)[..., None]
    f = f * f * (3 - 2 * f)
    return cols[i] * (1 - f) + cols[i + 1] * f


def _warp(rng, x, y, amount: float, octaves: int = 3):
    """Domain warp: bends straight coordinates into slow organic flow."""
    import numpy as np

    for o in range(octaves):
        fr = rng.uniform(0.6, 1.4) * (2 ** o)
        p1, p2 = rng.uniform(0, TAU), rng.uniform(0, TAU)
        a = amount / (1.8 ** o)
        x, y = x + a * np.sin(fr * TAU * y + p1), y + a * np.sin(fr * TAU * x + p2)
    return x, y


def _shade(hgt, strength: float, light):
    """Lambert + Blinn specular for a height field (light: x, y (down), z)."""
    import numpy as np

    gy, gx = np.gradient(hgt)
    nx, ny, nz = -gx * strength, -gy * strength, np.ones_like(hgt)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz)
    nx, ny, nz = nx * inv, ny * inv, nz * inv
    lx, ly, lz = light
    ll = math.sqrt(lx * lx + ly * ly + lz * lz)
    lx, ly, lz = lx / ll, ly / ll, lz / ll
    diff = np.clip(nx * lx + ny * ly + nz * lz, 0, 1)
    hx, hy, hz = lx, ly, lz + 1.0
    hl = math.sqrt(hx * hx + hy * hy + hz * hz)
    spec = np.clip((nx * hx + ny * hy + nz * hz) / hl, 0, 1)
    return diff, spec


def _screen(a, b):
    return 1 - (1 - a) * (1 - b)


def _silk(rng, pal, w, h, mode):
    """Folded silk: long folds with soft shadows and a bright sheen on each crest."""
    import numpy as np

    x, y = _grid(w, h)
    wx, wy = _warp(rng, x, y, 0.06, 2)
    ang = rng.uniform(0.35, 0.6)
    u = wx * math.cos(ang) - wy * math.sin(ang)
    v = wx * math.sin(ang) + wy * math.cos(ang)
    hgt = np.zeros_like(x)
    for k in range(3):
        f = rng.uniform(1.5, 2.1) * (1 + k * 0.85)
        bend = rng.uniform(0.5, 0.9) * np.sin(TAU * v * rng.uniform(0.35, 0.7) + rng.uniform(0, TAU))
        hgt += np.sin(TAU * f * u + bend + rng.uniform(0, TAU)) / (1 + k * 1.3)
    hgt = np.tanh(1.4 * hgt)  # rounder crests, tighter creases (smooth, so no seams)
    hn = (hgt - hgt.min()) / (np.ptp(hgt) + 1e-6)
    diff, spec = _shade(hgt, w * 0.028, (-0.55, -0.75, 0.5))
    if mode == "light":
        base = _ramp(pal, 0.05 + 0.55 * y + 0.35 * hn)
        col = base * (0.58 + 0.52 * diff[..., None])
        col = _screen(col, (spec ** 28)[..., None] * 0.6)
    else:
        base = _ramp(pal, 0.02 + 0.38 * y + 0.42 * hn)
        col = base * (0.40 + 0.75 * diff[..., None])
        glint = _cols(pal[-1:])[0] * 0.7 + 0.3
        col = _screen(col, (spec ** 26)[..., None] * glint * 0.5)
    return col


def _mesh(rng, pal, w, h, mode):
    """Mesh gradient: soft pools of colour drifting into each other."""
    import numpy as np

    x, y = _grid(w, h)
    wx, wy = _warp(rng, x, y, 0.10, 3)
    aspect = w / h
    cols = _cols(pal)
    acc = np.zeros((h, w, 3), np.float32) + cols[0] * 0.45
    tot = np.full((h, w), 0.45, np.float32)
    for i in range(7):
        px, py = rng.uniform(-0.1, aspect + 0.1), rng.uniform(-0.1, 1.1)
        s = rng.uniform(0.28, 0.55)
        wgt = np.exp(-((wx - px) ** 2 + (wy - py) ** 2) / (s * s))
        acc += wgt[..., None] * cols[1 + i % (len(cols) - 1)]
        tot += wgt
    col = acc / tot[..., None]
    # a gentle sheen across the middle
    sheen = np.exp(-((wy - 0.45 - 0.15 * np.sin(TAU * wx * 0.35)) / 0.18) ** 2)
    return _screen(col, sheen[..., None] * (0.10 if mode == "light" else 0.05))


def _dunes(rng, pal, w, h, mode):
    """Wind-cut dunes: gentle windward slopes, sharp lit crests, long shadows."""
    import numpy as np

    x, y = _grid(w, h)
    wx, wy = _warp(rng, x, y, 0.045, 2)
    # perspective: ridges bunch up toward the top of the frame
    depth = 0.35 + 0.65 * wy
    u = (wy + 0.18 * wx + 0.05 * np.sin(TAU * wx * 0.7)) / depth * 3.2
    s = u - np.floor(u)
    prof = np.where(s < 0.78, s / 0.78, (1 - s) / 0.22)
    prof = prof ** 1.4
    ripples = 0.018 * np.sin(TAU * (wy * 70 + 3 * np.sin(TAU * wx * 1.3)))
    hgt = prof * 0.9 + ripples * depth
    diff, spec = _shade(hgt, w * 0.020 * 0.6, (-0.85, -0.25, 0.42))
    light_v = 0.15 + 0.80 * diff
    if mode == "light":
        col = _ramp(pal[::-1], light_v)
        sky = _ramp([pal[0], "#FFFFFF"], np.clip((0.12 - wy) / 0.12, 0, 1))
        col = np.where((wy < 0.06)[..., None], sky, col)
    else:
        col = _ramp(pal, light_v * 0.92)
    return col


def _aurora(rng, pal, w, h, mode):
    """Aurora curtains over a quiet line of hills."""
    import numpy as np

    x, y = _grid(w, h)
    wx, _ = _warp(rng, x, y, 0.03, 2)
    cols = _cols(pal)
    dark = mode == "dark"
    sky = _ramp([pal[0], pal[0], pal[1]], y) if dark else _ramp([pal[0], pal[1]], y)
    col = sky
    for c in range(3):
        base = rng.uniform(0.55, 0.72) - c * 0.05
        yc = base + 0.07 * np.sin(TAU * wx * rng.uniform(0.25, 0.45) + rng.uniform(0, TAU)) \
                  + 0.025 * np.sin(TAU * wx * rng.uniform(0.9, 1.4) + rng.uniform(0, TAU))
        d = yc - y
        height = rng.uniform(0.22, 0.36)
        inten = np.where(d > 0, np.exp(-d / height), np.exp(-(d / 0.016) ** 2))
        fq = rng.uniform(9, 15) * (1 + 0.25 * np.sin(TAU * wx * 0.6 + c))
        stri = 0.78 + 0.22 * np.sin(TAU * wx * fq + 2.0 * np.sin(TAU * wx * 1.3 + c)) ** 2
        env = np.clip(np.sin(math.pi * np.clip((x - rng.uniform(-0.4, 0.3)) / rng.uniform(1.4, 2.1), 0, 1)), 0, 1) ** 1.3
        t_ = np.clip(d / height, 0, 1)[..., None]
        tint = cols[3] * (1 - t_) + cols[2] * t_
        a = (inten * stri * env)[..., None]
        if dark:
            col = _screen(col, a * tint * 0.9)
        else:
            col = col * (1 - a * 0.55) + tint * (a * 0.55)
    if dark:  # a few faint stars, thinning toward the aurora
        srng = np.random.default_rng(zlib.crc32(b"cove-stars"))
        n = int(w * h / 900)
        sx, sy = srng.integers(0, w, n), srng.integers(0, int(h * 0.75), n)
        b_ = srng.uniform(0.15, 0.7, n) * (1 - sy / (h * 0.75))
        col[sy, sx] = np.maximum(col[sy, sx], b_[:, None])
    # hills on the horizon
    hill = 0.86 + 0.025 * np.sin(TAU * x * 0.45 + 1.0) + 0.012 * np.sin(TAU * x * 1.7 + 2.0)
    land = np.clip((y - hill) * h / 2.0, 0, 1)[..., None]
    ground = _cols([pal[0]])[0] * (0.5 if dark else 0.0) + (_cols([pal[1]])[0] * 0.55 if not dark else 0)
    if not dark:
        ground = _cols([pal[1]])[0] * 0.78 + _cols([pal[2]])[0] * 0.08
    return col * (1 - land) + ground * land


STYLES = {"silk": _silk, "mesh": _mesh, "dunes": _dunes, "aurora": _aurora}


def wallpaper(t: dict, spec: dict, mode: str, size: tuple[int, int] | None = None):
    """Render one wallpaper as a PIL image at `size` (default: the token size)."""
    import numpy as np
    from PIL import Image

    W, H = size or tuple(t["wallpaperSize"])
    style = spec["style"]
    if style not in STYLES:
        raise ValueError(f"unknown wallpaper style {style}")
    rng = random.Random(zlib.crc32(spec["id"].encode()))
    div = 2 if style in ("dunes", "silk") else 4
    w, h = max(W // div, 64), max(H // div, 36)
    arr = STYLES[style](rng, spec[mode], w, h, mode)
    # soft vignette keeps the eye in the middle and the bar and dock readable
    x, y = _grid(w, h)
    cx = (w / h) / 2
    vig = 1 - 0.10 * (((x - cx) / cx) ** 2 + ((y - 0.5) / 0.5) ** 2) / 2
    arr = np.clip(arr * vig[..., None], 0, 1)
    img = Image.fromarray((arr * 255 + 0.5).astype(np.uint8), "RGB").resize((W, H), Image.LANCZOS)
    grain = np.random.default_rng(zlib.crc32((spec["id"] + mode).encode())).normal(0, 1.4, (H, W, 1)).astype(np.float32)
    out = np.clip(np.asarray(img, dtype=np.float32) + grain, 0, 255).astype(np.uint8)
    return Image.fromarray(out, "RGB")


def gen_wallpapers(t: dict, out: Path, version: str) -> None:
    from PIL import Image

    for spec in t["wallpapers"]:
        d = out / "wallpapers" / spec["id"]
        meta = {
            "KPlugin": {
                "Id": spec["id"],
                "Name": spec["name"],
                "Authors": [{"Name": "Cove"}],
                "License": "CC-BY-SA-4.0",
                "Version": version,
            }
        }
        write(d / "metadata.json", json.dumps(meta, indent=2) + "\n")
        for mode, sub in (("light", "images"), ("dark", "images_dark")):
            img = wallpaper(t, spec, mode)
            p = d / "contents" / sub / "{}x{}.jpg".format(*t["wallpaperSize"])
            p.parent.mkdir(parents=True, exist_ok=True)
            img.save(p, quality=90, optimize=True, progressive=True, subsampling=0)
            if mode == "light":
                img.resize((640, 360), Image.LANCZOS).save(d / "contents" / "screenshot.jpg", quality=88)
        print(f"  wallpaper {spec['id']}")


# --------------------------------------------------------------------------- sounds
def gen_sounds(t: dict, out: Path) -> None:
    s = t["sound"]
    sr, gain = s["sampleRate"], s["gain"]
    d = out / "sounds" / "cove"
    write(
        d / "index.theme",
        ini(
            [
                ("Sound Theme", {"Name": "Cove", "Comment": "Cove's quiet sound theme", "Directories": "stereo"}),
                ("stereo", {"OutputProfile": "stereo"}),
            ]
        ),
    )
    (d / "stereo").mkdir(parents=True, exist_ok=True)
    for event, notes in s["events"].items():
        if notes == "noise":
            n = int(sr * 0.32)
            rng = random.Random(7)
            buf, y = [], 0.0
            for i in range(n):
                u = i / n
                a = 0.02 + 0.25 * (1 - u)  # low-pass that closes over time: a soft "whoosh"
                y += a * (rng.uniform(-1, 1) - y)
                env = min(1, i / (sr * 0.01)) * (1 - u) ** 2
                buf.append(y * env * 2.2)
        else:
            length = max(st + du for _, st, du in notes) / 1000 + 0.05
            n = int(sr * length)
            buf = [0.0] * n
            for freq, start, dur in notes:
                s0, ln = int(sr * start / 1000), int(sr * dur / 1000)
                for i in range(ln):
                    if s0 + i >= n:
                        break
                    tt = i / sr
                    env = min(1, tt / 0.008) * math.exp(-tt * 5.5 / (dur / 1000))
                    v = math.sin(math.tau * freq * tt) + 0.12 * math.sin(math.tau * 2 * freq * tt)
                    buf[s0 + i] += v * env
        peak = max(1e-9, max(abs(v) for v in buf))
        frames = b"".join(struct.pack("<hh", int(v / peak * gain * 32767), int(v / peak * gain * 32767)) for v in buf)
        with wave.open(str(d / "stereo" / f"{event}.wav"), "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(sr)
            w.writeframes(frames)


# --------------------------------------------------------------------------- shell values
def gen_env(t: dict, out: Path) -> None:
    lines = ["# Generated by design/generate.py from design/tokens.json. Do not edit."]
    for mode in MODES:
        for k, v in t["color"][mode].items():
            lines.append(f"COVE_{mode.upper()}_{k}='{v}'")
    for k, v in t["color"]["brand"].items():
        lines.append(f"COVE_BRAND_{k}='{v}'")
    r, g, b = rgb(t["color"]["light"]["accent"])
    lines.append(f"COVE_ANSI_ACCENT='38;2;{r};{g};{b}'")
    lines.append(f"COVE_DEFAULT_WALLPAPER='{t['defaultWallpaper']}'")
    lines.append(f"COVE_WALLPAPERS='{' '.join(w['id'] for w in t['wallpapers'])}'")
    write(out / "tokens.env", "\n".join(lines) + "\n")



# --------------------------------------------------------------------------- templates (Plasma, SDDM)
TEMPLATES = ROOT / "design" / "templates"


def fill(t: dict, text: str, extra: dict[str, str], where: str) -> str:
    """Fill %%KEY%% from extra, then @dotted.token@ from tokens."""
    import re

    for k, v in extra.items():
        text = text.replace(f"%%{k}%%", v)
    left = re.findall(r"%%[A-Z_]+%%", text)
    if left:
        raise SystemExit(f"{where}: unfilled {left}")
    return render_text(t, text, where)


def gen_lookandfeel(t: dict, out: Path, version: str, skip: set) -> None:
    src = TEMPLATES / "lookandfeel"
    d = t["color"]["dark"]
    for mode in MODES:
        pid = "org.cove.desktop" + ("" if mode == "light" else ".dark")
        base = out / "lookandfeel" / pid / "contents"
        extra = {
            "ID": pid,
            "NAME": SCHEME_TITLE[mode],
            "DESCRIPTION": f"Cove's {mode} appearance: top bar, floating dock, Cove window style",
            "VERSION": version,
            "SCHEME": SCHEME_NAME[mode],
            "WALLPAPER": t["defaultWallpaper"],
            "BACKGROUND": d["background"],
            "TRACK": d["border"],
            "ACCENT": d["accent"],
            "ICONS": t["theme"]["icons"][mode],
        }
        write(out / "lookandfeel" / pid / "metadata.json", fill(t, (src / "metadata.json").read_text(), extra, pid))
        write(base / "defaults", fill(t, (src / "defaults").read_text(), extra, pid))
        # Both variants carry the layout, so a first login in dark mode gets the same desktop.
        write(base / "layouts" / "org.kde.plasma.desktop-layout.js", fill(t, (src / "layout.js").read_text(), extra, pid))
        if mode == "light":  # the splash is shared: org.cove.desktop's (ksplashrc names it)
            write(base / "splash" / "Splash.qml", fill(t, (src / "splash" / "Splash.qml").read_text(), extra, pid))
            write(base / "splash" / "images" / "logo.svg", logo_svg(t))
        if "png" not in skip:
            lnf_preview(t, mode).save(_mkparent(base / "previews" / "preview.png"))


def _mkparent(p: Path) -> Path:
    p.parent.mkdir(parents=True, exist_ok=True)
    return p


def lnf_preview(t: dict, mode: str):
    """Small picture of the Cove desktop for the Global Theme settings page."""
    from PIL import Image, ImageDraw

    spec = next(w for w in t["wallpapers"] if w["id"] == t["defaultWallpaper"])
    W0, H0, k = 600, 375, 2
    img = wallpaper(t, spec, mode, (W0 * k, H0 * k)).convert("RGBA")
    c = t["color"][mode]
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    dr = ImageDraw.Draw(over)
    bar = round(t["space"]["topBarHeight"] * 0.6 * k)
    dr.rectangle((0, 0, img.width, bar), fill=rgb(c["chrome"]) + (215,))
    # window: one surface (the title bar is the window colour), controls in a capsule on the right
    wx, wy, ww, wh = 150 * k, 70 * k, 300 * k, 190 * k
    dr.rounded_rectangle((wx, wy, wx + ww, wy + wh), radius=11 * k, fill=rgb(c["background"]) + (255,), outline=rgb(c["border"]) + (255,))
    dr.rounded_rectangle((wx + 74 * k, wy + 24 * k, wx + ww - 8 * k, wy + wh - 8 * k), radius=7 * k, fill=rgb(c["surface"]) + (255,))
    px1, py1 = wx + ww - 52 * k, wy + 6 * k
    pill = c["surface"] if mode == "light" else hexc(mix(c["background"], c["text"], 0.09))
    dr.rounded_rectangle((px1, py1, px1 + 44 * k, py1 + 12 * k), radius=6 * k, fill=rgb(pill) + (255,), outline=rgb(c["border"]) + (255,))
    for i in range(3):
        cx = px1 + (9 + i * 13) * k
        dr.ellipse((cx - 2 * k, py1 + 4 * k, cx + 2 * k, py1 + 8 * k), fill=rgb(c["windowButton"]) + (200,))
    # dock: dark glass, bare icons, a bright pill under the focused one
    n, s, g = 6, 26 * k, 8 * k
    dw = n * s + (n + 1) * g + 14 * k
    dx, dy = (img.width - dw) // 2, img.height - 52 * k
    dr.rounded_rectangle((dx, dy, dx + dw, dy + s + 2 * g), radius=13 * k, fill=rgb(c["background"]) + (215,))
    for i in range(n):
        x = dx + g + i * (s + g) + (14 * k if i == n - 1 else 0)
        col = t["color"]["brand"]["deep"] if i == 0 else c["accent"] if i % 2 else c["textSecondary"]
        dr.rounded_rectangle((x, dy + g - 2 * k, x + s, dy + g + s - 2 * k), radius=7 * k, fill=rgb(col) + (235,))
    fx = dx + g + (s + g) + s // 2
    dr.rounded_rectangle((fx - 6 * k, dy + s + g + 2 * k, fx + 6 * k, dy + s + g + 4 * k), radius=1 * k, fill=rgb(c["text"]) + (230,))
    img = Image.alpha_composite(img, over)
    return img.resize((W0, H0), Image.LANCZOS).convert("RGB")


def gen_sddm(t: dict, out: Path, version: str) -> None:
    src = TEMPLATES / "sddm"
    d = out / "sddm" / "cove"
    extra = {"VERSION": version, "WALLPAPER": t["defaultWallpaper"], "WALLSIZE": "{}x{}".format(*t["wallpaperSize"])}
    for name in ("Main.qml", "metadata.desktop", "theme.conf"):
        write(d / name, fill(t, (src / name).read_text(), extra, f"sddm/{name}"))
    # The mark in the corner, drawn big enough for a 4K screen.
    logo_png(t, 128).save(d / "logo.png")


def gen_lockscreen(t: dict, out: Path) -> None:
    """The lock screen: one QML file that cove-apply-lockscreen puts in Plasma's shell package."""
    name = "LockScreen.qml"
    write(out / "lockscreen" / name, fill(t, (TEMPLATES / "lockscreen" / name).read_text(), {}, f"lockscreen/{name}"))


def gen_settings(t: dict, out: Path) -> None:
    """System defaults installed by cove-settings (/etc/xdg and /etc/sddm.conf.d)."""
    extra = {"WALLPAPER": t["defaultWallpaper"]}
    for src in sorted((TEMPLATES / "settings").iterdir()):
        write(out / "settings" / src.name, fill(t, src.read_text(), extra, f"settings/{src.name}"))


# --------------------------------------------------------------------------- --render
def render_text(t: dict, text: str, where: str) -> str:
    """Replace @dotted.token.path@ with the token's value (e.g. @color.light.accent@)."""
    import re

    def look(m):
        node = t
        for part in m.group(1).split("."):
            if not isinstance(node, dict) or part not in node:
                raise SystemExit(f"{where}: unknown token @{m.group(1)}@")
            node = node[part]
        return str(node)

    return re.sub(r"@([a-zA-Z][\w]*(?:\.[\w]+)+)@", look, text)


def render(t: dict, src: Path, dst: Path) -> None:
    write(dst, render_text(t, src.read_text(), str(src)))


# --------------------------------------------------------------------------- main
def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", type=Path, help="output directory (wiped first)")
    ap.add_argument("--check", action="store_true", help="only run the contrast check")
    ap.add_argument("--skip", default="", help="comma list: wallpapers,sounds,png")
    ap.add_argument("--tokens", type=Path, default=TOKENS_PATH)
    ap.add_argument("--render", nargs=2, type=Path, metavar=("IN", "OUT"), help="render one template and exit")
    a = ap.parse_args()

    t = json.loads(a.tokens.read_text())
    if a.render:
        render(t, *a.render)
        return 0
    errors = check_contrast(t)
    if errors:
        print("\nContrast check FAILED:\n  " + "\n  ".join(errors), file=sys.stderr)
        return 1
    if a.check:
        return 0
    if not a.out:
        ap.error("--out is required unless --check")

    version = "0"
    conf = ROOT / "cove.conf"
    if conf.exists():
        for line in conf.read_text().splitlines():
            if line.startswith("COVE_VERSION="):
                version = line.split("=", 1)[1].strip().strip('"')

    skip = {s for s in a.skip.split(",") if s}
    out: Path = a.out
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)

    gen_env(t, out)
    gen_branding(t, out, skip)
    gen_icons(t, out)
    gen_plasma(t, out)
    gen_aurorae(t, out, version)
    gen_plasmastyle(t, out, version)
    gen_kstyle(t, out)
    gen_konsole(t, out)
    gen_qml(t, out)
    gen_calamares(t, out)
    gen_plymouth(t, out, skip)
    gen_grub(t, out, skip)
    gen_lookandfeel(t, out, version, skip)
    gen_sddm(t, out, version)
    gen_lockscreen(t, out)
    gen_settings(t, out)
    if "sounds" not in skip:
        gen_sounds(t, out)
    if "wallpapers" not in skip:
        gen_wallpapers(t, out, version)
    print(f"Generated into {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
