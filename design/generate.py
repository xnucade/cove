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
    konsole/                        terminal colour schemes
    qml/CoveTokens.js               tokens for every QML surface (SDDM, installer, launcher, splash)
    calamares/stylesheet.qss        installer widget styling
    plymouth/cove/                  boot splash
    grub/cove/                      boot menu theme (fonts are made by the package with grub-mkfont)
    wallpapers/<Id>/                Plasma wallpaper packages with light + dark variants
    sounds/cove/                    freedesktop sound theme
    lookandfeel/org.cove.desktop[.dark]/   Global Themes: defaults, desktop layout, splash
    sddm/cove/                      login screen (Qt 6)
    about/About.qml                 "About This Computer"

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
                "ChangeSelectionColor": "true",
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
        ("Colors:Header", group(p["chrome"], p["chromeInactive"], p["chromeText"], p["textSecondary"])),
        ("Colors:Header][Inactive", group(p["chromeInactive"], p["chrome"], p["chromeText"], p["chromeTextInactive"])),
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
                "activeBackground": kde(p["chrome"]),
                "activeBlend": kde(p["chromeText"]),
                "activeForeground": kde(p["chromeText"]),
                "inactiveBackground": kde(p["chromeInactive"]),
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
                "widgetStyle": "Breeze",
                "contrast": "4",
                "SingleClick": "false",
            },
        ),
        ("WM", {"activeFont": qt_font(f["title"])}),
        ("Icons", {"Theme": "breeze"}),
        ("Sounds", {"Theme": "cove", "Enable": "true"}),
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
    base_alpha = t["shadow"]["window"][mode]
    o_alpha = t["shadow"]["outline"][mode]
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
    frame("decoration", p["chrome"], base_alpha, o_alpha, 0)
    frame("decoration-inactive", p["chromeInactive"], base_alpha * fac, o_alpha, 400)
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="600" height="700">\n<defs>'
        + "".join(defs)
        + "</defs>\n"
        + "\n".join(parts)
        + "\n</svg>\n"
    )


GLYPHS = {
    "close": '<path d="M9.2 9.2 L14.8 14.8 M14.8 9.2 L9.2 14.8" fill="none" stroke="{c}" stroke-opacity="{a}" stroke-width="1.6" stroke-linecap="round"/>',
    "minimize": '<path d="M8.6 12 L15.4 12" fill="none" stroke="{c}" stroke-opacity="{a}" stroke-width="1.6" stroke-linecap="round"/>',
    "maximize": '<rect x="8.8" y="8.8" width="6.4" height="6.4" rx="1.4" fill="none" stroke="{c}" stroke-opacity="{a}" stroke-width="1.5"/>',
    "restore": '<rect x="8.4" y="10.4" width="5.2" height="5.2" rx="1.2" fill="none" stroke="{c}" stroke-opacity="{a}" stroke-width="1.4"/>'
    '<path d="M10.6 8.6 L14.2 8.6 Q15.4 8.6 15.4 9.8 L15.4 13.4" fill="none" stroke="{c}" stroke-opacity="{a}" stroke-width="1.4" stroke-linecap="round"/>',
}


def aurorae_button(t: dict, mode: str, kind: str) -> str:
    """'Pebble' buttons: rounded squares with an always-visible glyph (recognisable without colour).
    Close turns coral on hover, the others take the accent."""
    p = t["color"][mode]
    hit = t["space"]["windowButtonHit"]
    size = t["space"]["windowButton"]
    rad = t["radius"]["button"]
    off = (hit - size) / 2
    hot = p["windowClose"] if kind == "close" else p["accent"]
    hot_fg = p["onWindowButton"] if kind == "close" else p["onAccent"]
    pressed = hexc(mix(hot, p["shadow"], 0.18))
    neutral = p["windowButton"]
    states = {
        "active": (neutral, 0.10, neutral, 0.78),
        "hover": (hot, 1.0, hot_fg, 1.0),
        "pressed": (pressed, 1.0, hot_fg, 1.0),
        "inactive": (neutral, 0.05, neutral, 0.38),
        "hover-inactive": (hot, 1.0, hot_fg, 1.0),
        "pressed-inactive": (pressed, 1.0, hot_fg, 1.0),
        "deactivated": (neutral, 0.0, neutral, 0.25),
        "deactivated-inactive": (neutral, 0.0, neutral, 0.2),
    }
    parts = []
    for i, (state, (bg, bga, fg, fga)) in enumerate(states.items()):
        x = i * (hit + 8)
        glyph = GLYPHS[kind].format(c=fg, a=fga)
        parts.append(
            f'<g id="{state}-center" transform="translate({x} 0)">'
            f'<rect width="{hit}" height="{hit}" fill="#000" fill-opacity="0"/>'
            f'<rect x="{off}" y="{off}" width="{size}" height="{size}" rx="{rad}" fill="{bg}" fill-opacity="{bga}"/>'
            f"{glyph}</g>"
        )
    w = len(states) * (hit + 8)
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{hit}">\n' + "\n".join(parts) + "\n</svg>\n"


def gen_aurorae(t: dict, out: Path, version: str) -> None:
    sp = t["space"]
    S, R = t["shadow"]["window"]["size"], t["radius"]["window"]
    title_h = sp["windowButtonHit"]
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
                            "TitleEdgeLeft": 10,
                            "TitleEdgeRight": 10,
                            "TitleEdgeTopMaximized": edge,
                            "TitleEdgeBottomMaximized": sp["titlebarHeight"] - title_h - edge,
                            "TitleEdgeLeftMaximized": 10,
                            "TitleEdgeRightMaximized": 10,
                            "TitleBorderLeft": 12,
                            "TitleBorderRight": 12,
                            "TitleHeight": title_h,
                            "ButtonWidth": sp["windowButtonHit"],
                            "ButtonHeight": sp["windowButtonHit"],
                            "ButtonSpacing": sp["windowButtonGap"] - (sp["windowButtonHit"] - sp["windowButton"]),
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
        groups.append(("General", {"Anchor": "0.5,0.5", "Blur": "false", "ColorRandomization": "false", "Description": SCHEME_TITLE[mode], "FillStyle": "Tile", "Opacity": "1", "Wallpaper": "", "WallpaperFlipType": "NoFlip", "WallpaperOpacity": "1"}))
        write(out / "konsole" / f"{SCHEME_NAME[mode]}.colorscheme", ini(groups))
    write(
        out / "konsole" / "Cove.profile",
        ini(
            [
                ("Appearance", {"ColorScheme": SCHEME_NAME["light"], "Font": qt_font(t["font"]["mono"])}),
                ("General", {"Name": "Cove", "Parent": "FALLBACK/"}),
                ("Scrolling", {"HistoryMode": "2"}),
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
    p = t["color"]["light"]
    r = t["radius"]
    f = t["font"]["ui"]
    qss = f"""/* Generated by design/generate.py from design/tokens.json. Do not edit. */
QWidget {{
    font-family: "{f['family']}";
    font-size: {f['size'] + 1}pt;
    color: {p['text']};
}}
#mainApp, #mainApp > QWidget, QStackedWidget {{
    background: {p['surface']};
}}
QLabel {{ background: transparent; }}
QLabel#welcomeLabel, QLabel#pageTitle {{ font-size: 20pt; font-weight: 300; }}
QPushButton {{
    background: {p['surface']};
    border: 1px solid {p['border']};
    border-radius: {r['control']}px;
    padding: 7px 16px;
    min-height: 20px;
}}
QPushButton:hover {{ border-color: {p['accent']}; }}
QPushButton:focus {{ border: 2px solid {p['accent']}; }}
QPushButton:pressed {{ background: {p['chrome']}; }}
QPushButton:disabled {{ color: {p['textDisabled']}; }}
QLineEdit, QComboBox, QSpinBox, QPlainTextEdit, QTextEdit {{
    background: {p['surface']};
    border: 1px solid {p['border']};
    border-radius: {r['control']}px;
    padding: 6px 8px;
    selection-background-color: {p['accent']};
    selection-color: {p['onAccent']};
}}
QLineEdit:focus, QComboBox:focus, QSpinBox:focus {{ border: 2px solid {p['accent']}; }}
QListView, QTreeView, QTableView {{
    background: {p['surface']};
    alternate-background-color: {p['surfaceAlt']};
    border: 1px solid {p['border']};
    border-radius: {r['control']}px;
    selection-background-color: {p['accent']};
    selection-color: {p['onAccent']};
}}
QProgressBar {{
    background: {p['chrome']};
    border: none;
    border-radius: 4px;
    max-height: 8px;
    text-align: center;
    color: transparent;
}}
QProgressBar::chunk {{ background: {p['accent']}; border-radius: 4px; }}
QRadioButton, QCheckBox {{ spacing: 8px; }}
QToolTip {{ background: {p['tooltip']}; color: {p['tooltipText']}; border: 1px solid {p['border']}; }}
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


def gen_plymouth(t: dict, out: Path, skip: set) -> None:
    d = out / "plymouth" / "cove"
    p = t["color"]["dark"]
    bg = p["surface"]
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
// Logo centred, a thin progress line under it, a password box when the disk asks for one.

Window.SetBackgroundTopColor({f01(bg)});
Window.SetBackgroundBottomColor({f01(bg)});

scale = 1;
if (Window.GetHeight() > 1400) scale = 2;

logo.image = Image("logo.png");
if (scale == 2) logo.image = Image("logo@2x.png");
logo.sprite = Sprite(logo.image);
logo.x = Window.GetX() + Window.GetWidth() / 2 - logo.image.GetWidth() / 2;
logo.y = Window.GetY() + Window.GetHeight() / 2 - logo.image.GetHeight() / 2;
logo.sprite.SetPosition(logo.x, logo.y, 1);
logo.sprite.SetOpacity(0);

track.image = Image("track.png");
fill.image = Image("fill.png");
bar.w = 160 * scale;
bar.h = 3 * scale;
bar.x = Window.GetX() + Window.GetWidth() / 2 - bar.w / 2;
bar.y = logo.y + logo.image.GetHeight() + 48 * scale;
track.sprite = Sprite(track.image.Scale(bar.w, bar.h));
track.sprite.SetPosition(bar.x, bar.y, 1);
track.sprite.SetOpacity(0);
fill.sprite = Sprite();
fill.sprite.SetPosition(bar.x, bar.y, 2);

fade = 0;
fun refresh_callback() {{
    if (fade < 1) {{
        fade = fade + 0.04;
        if (fade > 1) fade = 1;
        logo.sprite.SetOpacity(fade);
        track.sprite.SetOpacity(fade * 0.6);
    }}
}}
Plymouth.SetRefreshFunction(refresh_callback);

fun progress_callback(duration, progress) {{
    w = Math.Int(bar.w * progress);
    if (w < 1) w = 1;
    fill.sprite.SetImage(fill.image.Scale(w, bar.h));
    fill.sprite.SetOpacity(fade);
}}
Plymouth.SetBootProgressFunction(progress_callback);

// ---- password prompt (encrypted disks) ----
entry.image = Image("entry.png");
bullet.image = Image("bullet.png");
entry.sprite = Sprite(entry.image);
entry.x = Window.GetX() + Window.GetWidth() / 2 - entry.image.GetWidth() / 2;
entry.y = bar.y - 8;
entry.sprite.SetPosition(entry.x, entry.y, 3);
entry.sprite.SetOpacity(0);
prompt.sprite = Sprite();
bullets = [];

fun display_normal_callback() {{
    entry.sprite.SetOpacity(0);
    prompt.sprite.SetOpacity(0);
    for (i = 0; bullets[i]; i++) bullets[i].SetOpacity(0);
    track.sprite.SetOpacity(fade * 0.6);
    fill.sprite.SetOpacity(fade);
}}

fun display_password_callback(text, count) {{
    track.sprite.SetOpacity(0);
    fill.sprite.SetOpacity(0);
    entry.sprite.SetOpacity(1);
    prompt.image = Image.Text(text, {f01(p['textSecondary'])}, 1, "{t['font']['ui']['family']} 11");
    prompt.sprite.SetImage(prompt.image);
    prompt.sprite.SetPosition(Window.GetX() + Window.GetWidth() / 2 - prompt.image.GetWidth() / 2, entry.y + entry.image.GetHeight() + 12, 3);
    prompt.sprite.SetOpacity(1);
    for (i = 0; bullets[i]; i++) bullets[i].SetOpacity(0);
    gap = bullet.image.GetWidth() + 6;
    shown = count;
    if (shown > 20) shown = 20;
    start = entry.x + entry.image.GetWidth() / 2 - (shown * gap) / 2;
    for (i = 0; i < shown; i++) {{
        if (!bullets[i]) bullets[i] = Sprite(bullet.image);
        bullets[i].SetPosition(start + i * gap, entry.y + entry.image.GetHeight() / 2 - bullet.image.GetHeight() / 2, 4);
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
    logo_png(t, 112).save(d / "logo.png")
    logo_png(t, 224).save(d / "logo@2x.png")
    rounded_rect_png(160, 3, 1, p["textSecondary"]).save(d / "track.png")
    rounded_rect_png(160, 3, 1, t["color"]["brand"]["shallow"]).save(d / "fill.png")
    rounded_rect_png(280, 40, t["radius"]["control"], p["chrome"], 1.0, p["border"]).save(d / "entry.png")
    rounded_rect_png(8, 8, 4, p["text"]).save(d / "bullet.png")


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
W, H = 3840, 2160
DW, DH = 1920, 1080  # drawing resolution; upscaled after softening


def _vgrad(c_top, c_bottom, w=DW, h=DH):
    from PIL import Image

    col = Image.new("RGB", (1, 256))
    for y in range(256):
        col.putpixel((0, y), mix(c_top, c_bottom, y / 255))
    return col.resize((w, h), Image.BICUBIC)


def _wave_layer(rng, base_y, amp, phase_count=3):
    comps = [(rng.uniform(0.6, 2.2), rng.uniform(0, math.tau), rng.uniform(0.4, 1.0)) for _ in range(phase_count)]
    norm = sum(c[2] for c in comps)
    pts = []
    for i in range(0, DW + 1, 8):
        x = i / DW
        y = sum(a * math.sin(math.tau * f * x + ph) for f, ph, a in comps) / norm
        pts.append((i, base_y + amp * y))
    return pts


def _paint_waves(rng, pal, crest=False):
    from PIL import Image, ImageDraw, ImageFilter

    img = _vgrad(pal[0], mix(pal[0], pal[1], 0.5))
    layers = len(pal) - 1
    for i in range(layers):
        base = DH * (0.42 + 0.17 * i)
        amp = DH * (0.06 if not crest else 0.09) * (1 - i * 0.15)
        pts = _wave_layer(rng, base, amp)
        mask = Image.new("L", (DW, DH), 0)
        ImageDraw.Draw(mask).polygon(pts + [(DW, DH), (0, DH)], fill=255)
        # Soft occlusion shadow cast upward onto the layer behind: gives the stack depth.
        shade = mask.transform(mask.size, Image.AFFINE, (1, 0, 0, 0, 1, DH * 0.012)).filter(ImageFilter.GaussianBlur(DH * 0.03))
        shade = shade.point(lambda v: int(v * 0.22))
        img.paste(Image.new("RGB", (DW, DH), mix(pal[i], "#000000", 0.55)), (0, 0), shade)
        mask = mask.filter(ImageFilter.GaussianBlur(2 if crest else 3))
        top, bottom = pal[i + 1], mix(pal[i + 1], pal[min(i + 2, layers)], 0.6)
        img.paste(_vgrad(top, bottom), (0, 0), mask)
        if crest:
            # a lit edge along the crest
            edge = Image.new("L", (DW, DH), 0)
            ImageDraw.Draw(edge).line(pts, fill=90, width=3)
            edge = edge.filter(ImageFilter.GaussianBlur(6))
            img.paste(Image.new("RGB", (DW, DH), mix(pal[0], "#FFFFFF", 0.5)), (0, 0), edge)
    return img


def _paint_glow(rng, pal):
    from PIL import Image, ImageDraw, ImageFilter

    img = Image.new("RGB", (DW, DH), rgb(pal[0]))
    d = ImageDraw.Draw(img)
    for i in range(7):
        c = pal[1 + i % (len(pal) - 1)]
        cx, cy = rng.uniform(-0.1, 1.1) * DW, rng.uniform(0.2, 1.2) * DH
        rx, ry = rng.uniform(0.25, 0.5) * DW, rng.uniform(0.25, 0.5) * DH
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=rgb(c))
    return img.filter(ImageFilter.GaussianBlur(220)).filter(ImageFilter.GaussianBlur(120))


def _paint_bands(rng, pal):
    from PIL import Image, ImageDraw, ImageFilter

    img = _vgrad(pal[0], pal[1])
    for i in range(len(pal) - 1):
        mask = Image.new("L", (DW, DH), 0)
        md = ImageDraw.Draw(mask)
        y0 = DH * (0.25 + 0.2 * i)
        tilt = DH * rng.uniform(0.25, 0.45)
        bow = DH * rng.uniform(-0.12, 0.12)
        top = [(x, y0 + tilt * (x / DW) - bow * math.sin(math.pi * x / DW)) for x in range(0, DW + 1, 16)]
        md.polygon(top + [(DW, DH), (0, DH)], fill=200 - 25 * i)
        mask = mask.filter(ImageFilter.GaussianBlur(28))
        img.paste(Image.new("RGB", (DW, DH), rgb(pal[i + 1])), (0, 0), mask)
    return img


def wallpaper(t: dict, spec: dict, mode: str):
    from PIL import Image

    rng = random.Random(zlib.crc32(f"{spec['id']}".encode()))
    pal = spec[mode]
    style = spec["style"]
    if style == "waves":
        img = _paint_waves(rng, pal)
    elif style == "dunes":
        img = _paint_waves(rng, pal, crest=True)
    elif style == "glow":
        img = _paint_glow(rng, pal)
    elif style == "bands":
        img = _paint_bands(rng, pal)
    else:
        raise ValueError(f"unknown wallpaper style {style}")
    # Broad light falloff from the upper left, the same for every style.
    light = Image.radial_gradient("L").resize((DW * 2, DH * 2)).crop((DW // 2 + DW // 3, DH // 2 + DH // 3, DW // 2 + DW // 3 + DW, DH // 2 + DH // 3 + DH))
    light = light.point(lambda v: int((255 - v) * (0.16 if mode == "light" else 0.10)))
    img.paste(Image.new("RGB", img.size, rgb("#FFFFFF") if mode == "light" else mix(pal[-1], "#FFFFFF", 0.2)), (0, 0), light)
    img = img.resize((W, H), Image.LANCZOS)
    # Fine grain hides 8-bit banding in the gradients.
    noise = Image.effect_noise((W, H), 10).convert("RGB")
    return Image.blend(img, noise, 0.018)


def gen_wallpapers(t: dict, out: Path, version: str) -> None:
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
            p = d / "contents" / sub / f"{W}x{H}.jpg"
            p.parent.mkdir(parents=True, exist_ok=True)
            img.save(p, quality=90, optimize=True, progressive=True, subsampling=0)
            if mode == "light":
                img.resize((400, 225)).save(d / "contents" / "screenshot.jpg", quality=88)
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
    img = wallpaper(t, spec, mode).resize((W0 * k, H0 * k), Image.LANCZOS).convert("RGBA")
    c = t["color"][mode]
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    dr = ImageDraw.Draw(over)
    bar = round(t["space"]["topBarHeight"] * 0.6 * k)
    dr.rectangle((0, 0, img.width, bar), fill=rgb(c["chrome"]) + (215,))
    # window
    wx, wy, ww, wh = 150 * k, 70 * k, 300 * k, 190 * k
    dr.rounded_rectangle((wx, wy, wx + ww, wy + wh), radius=8 * k, fill=rgb(c["surface"]) + (255,), outline=rgb(c["border"]) + (255,))
    dr.rounded_rectangle((wx, wy, wx + ww, wy + 20 * k), radius=8 * k, fill=rgb(c["chrome"]) + (255,))
    dr.rectangle((wx, wy + 12 * k, wx + ww, wy + 20 * k), fill=rgb(c["chrome"]) + (255,))
    for i, col in enumerate((c["windowClose"], c["windowButton"], c["windowButton"])):
        cx = wx + (12 + i * 14) * k
        dr.rounded_rectangle((cx - 4 * k, wy + 6 * k, cx + 4 * k, wy + 14 * k), radius=2 * k,
                             fill=rgb(col) + (255 if i == 0 else 90,))
    # dock
    n, s, g = 6, 26 * k, 8 * k
    dw = n * s + (n + 1) * g + 14 * k
    dx, dy = (img.width - dw) // 2, img.height - 52 * k
    dr.rounded_rectangle((dx, dy, dx + dw, dy + s + 2 * g), radius=12 * k, fill=rgb(c["chrome"]) + (200,))
    for i in range(n):
        x = dx + g + i * (s + g) + (14 * k if i == n - 1 else 0)
        col = t["color"]["brand"]["deep"] if i == 0 else c["accent"] if i % 2 else c["textSecondary"]
        dr.rounded_rectangle((x, dy + g, x + s, dy + g + s), radius=7 * k, fill=rgb(col) + (235,))
    img = Image.alpha_composite(img, over)
    return img.resize((W0, H0), Image.LANCZOS).convert("RGB")


def gen_sddm(t: dict, out: Path, version: str) -> None:
    src = TEMPLATES / "sddm"
    d = out / "sddm" / "cove"
    extra = {"VERSION": version, "WALLPAPER": t["defaultWallpaper"]}
    for name in ("Main.qml", "metadata.desktop", "theme.conf"):
        write(d / name, fill(t, (src / name).read_text(), extra, f"sddm/{name}"))


def gen_about(t: dict, out: Path) -> None:
    write(out / "about" / "About.qml", fill(t, (TEMPLATES / "about" / "About.qml").read_text(), {}, "about"))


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
    gen_plasma(t, out)
    gen_aurorae(t, out, version)
    gen_konsole(t, out)
    gen_qml(t, out)
    gen_calamares(t, out)
    gen_plymouth(t, out, skip)
    gen_grub(t, out, skip)
    gen_lookandfeel(t, out, version, skip)
    gen_sddm(t, out, version)
    gen_about(t, out)
    if "sounds" not in skip:
        gen_sounds(t, out)
    if "wallpapers" not in skip:
        gen_wallpapers(t, out, version)
    print(f"Generated into {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
