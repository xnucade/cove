"""Cove's own full-colour icons: the dock's apps, Trash and the folders.

Drawn on a 64-unit grid as plain SVG that Qt's renderer (QtSvg) and librsvg both draw the same:
no filters, masks or clip paths. Every app is a rounded tile with a two-tone gradient from
tokens.json (appIcons), a faint wave from Cove's logo along its foot, and a white glyph.
The apps Cove installs but doesn't pin (Gwenview, Haruna, Spectacle, Ark, Info Center,
KWrite) get tiles too, so the app grid matches the dock. Folders are drawn in the accent colour through KDE's "current-color-scheme" stylesheet
(ColorScheme-Accent), so they follow the accent chosen in Appearance, as Breeze's folders do.

icon_files(t) returns {(directory, icon name): svg text}; generate.py writes them into both
Cove icon themes, and Cove's own apps (Settings, Appearance) also into hicolor so they keep
their icons under any icon theme.
"""
from __future__ import annotations

import math

HEAD = '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">\n'
ACCENT_STYLE = (
    '  <style type="text/css" id="current-color-scheme">.ColorScheme-Accent { color:#3d6be0; }</style>\n'
)
WHITE = 'fill="#ffffff"'

# Tile: 56 units square with a 14-unit corner, a hairline lip below for depth.
TX, TY, TS, TR = 4, 4, 56, 14


def _wave_foot() -> str:
    """The logo's wave as a band across the tile's foot, closed along the tile's rounded bottom."""
    bottom = TY + TS
    return (
        f"M{TX} 45 C13 39 20 39 27 45 C34 51 41 51 48 45 C52 41.5 56 41 {TX + TS} 42.5 "
        f"L{TX + TS} {bottom - TR} A{TR} {TR} 0 0 1 {TX + TS - TR} {bottom} "
        f"L{TX + TR} {bottom} A{TR} {TR} 0 0 1 {TX} {bottom - TR} Z"
    )


def tile(name: str, colours: list[str], glyph: str, diagonal: bool = False) -> str:
    top, bottom = colours
    x2, y2 = ("1", "1") if diagonal else ("0", "1")
    return (
        HEAD
        + "  <defs>\n"
        f'    <linearGradient id="{name}-bg" x1="0" y1="0" x2="{x2}" y2="{y2}">\n'
        f'      <stop offset="0" stop-color="{top}"/>\n'
        f'      <stop offset="1" stop-color="{bottom}"/>\n'
        "    </linearGradient>\n"
        f'    <linearGradient id="{name}-sheen" x1="0" y1="0" x2="0" y2="1">\n'
        '      <stop offset="0" stop-color="#ffffff" stop-opacity="0.22"/>\n'
        '      <stop offset="1" stop-color="#ffffff" stop-opacity="0"/>\n'
        "    </linearGradient>\n"
        "  </defs>\n"
        f'  <rect x="{TX}" y="{TY + 1.5}" width="{TS}" height="{TS}" rx="{TR}" fill="#000000" fill-opacity="0.22"/>\n'
        f'  <rect x="{TX}" y="{TY}" width="{TS}" height="{TS}" rx="{TR}" fill="url(#{name}-bg)"/>\n'
        f'  <rect x="{TX}" y="{TY}" width="{TS}" height="{TS / 2}" rx="{TR}" fill="url(#{name}-sheen)"/>\n'
        f'  <path d="{_wave_foot()}" fill="#ffffff" fill-opacity="0.08"/>\n'
        f'  <rect x="{TX + 0.5}" y="{TY + 0.5}" width="{TS - 1}" height="{TS - 1}" rx="{TR - 0.5}" '
        'fill="none" stroke="#ffffff" stroke-opacity="0.18"/>\n'
        + glyph
        + "</svg>\n"
    )


def _stroke(d: str, width: float = 4, colour: str = "#ffffff", opacity: float = 1) -> str:
    op = f' stroke-opacity="{opacity}"' if opacity != 1 else ""
    return (
        f'  <path d="{d}" fill="none" stroke="{colour}"{op} stroke-width="{width}" '
        'stroke-linecap="round" stroke-linejoin="round"/>\n'
    )


def _fill(d: str, opacity: float = 1, extra: str = "") -> str:
    op = f' fill-opacity="{opacity}"' if opacity != 1 else ""
    return f'  <path d="{d}" {WHITE}{op}{extra}/>\n'


def gear(cx: float, cy: float, outer: float, inner: float, hole: float, teeth: int = 8) -> str:
    """A gear outline (teeth as flat-topped trapezoids) with a round hole, even-odd filled."""
    pts = []
    step = 2 * math.pi / teeth
    for i in range(teeth):
        a = i * step - math.pi / 2
        for da, r in ((-0.30, inner), (-0.17, outer), (0.17, outer), (0.30, inner)):
            pts.append((cx + r * math.cos(a + da * step * 1.6), cy + r * math.sin(a + da * step * 1.6)))
    d = "M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in pts) + " Z"
    d += f" M{cx + hole} {cy} A{hole} {hole} 0 1 0 {cx - hole} {cy} A{hole} {hole} 0 1 0 {cx + hole} {cy} Z"
    return d


# ---------------------------------------------------------------------------------- app glyphs
def glyph_files(c) -> str:
    back = "M17 20.5 a3 3 0 0 1 3 -3 h8 a3 3 0 0 1 2.1 .9 l2.6 2.6 h11.3 a3 3 0 0 1 3 3 V30 H17 Z"
    front = "M15.5 28 a3 3 0 0 1 3 -3 h27 a3 3 0 0 1 3 3 v15 a3.5 3.5 0 0 1 -3.5 3.5 h-26 a3.5 3.5 0 0 1 -3.5 -3.5 Z"
    return _fill(back, 0.6) + _fill(front)


def glyph_terminal(c) -> str:
    return _stroke("M19 24 L27.5 32 L19 40", 4.5) + _stroke("M31 41 H44", 4.5, opacity=0.65)


def glyph_software(c) -> str:
    body = "M18.5 26 h27 l-1.8 18.6 a3.5 3.5 0 0 1 -3.5 3.2 h-16.4 a3.5 3.5 0 0 1 -3.5 -3.2 Z"
    handle = "M25.5 27 v-3.5 a6.5 6.5 0 0 1 13 0 V27"
    return _fill(body) + _stroke(handle, 3.5) + _stroke("M32 31.5 v9 M27.8 36.6 L32 40.8 L36.2 36.6", 3.4, c[1])


def glyph_editor(c) -> str:
    lines = _stroke("M18.5 21 H43 M18.5 29 H38 M18.5 37 H29", 4)
    pencil = "M32.5 47.5 l1.4 -6.2 l11.6 -11.6 a3.1 3.1 0 0 1 4.4 4.4 l-11.6 11.6 Z"
    return lines + _fill(pencil)


def glyph_music(c) -> str:
    stem = "M36.5 18 h4 v24 h-4 Z"
    flag = "M40.5 18 c5.5 1.2 8.5 4.8 7.6 10.5 c-1.6 -2.6 -4.3 -4 -7.6 -4.2 Z"
    head = '  <ellipse cx="32.5" cy="42.5" rx="7" ry="5.6" transform="rotate(-22 32.5 42.5)" fill="#ffffff"/>\n'
    return _fill(stem) + _fill(flag) + head


def glyph_appearance(c) -> str:
    ring = '  <circle cx="32" cy="31.5" r="13" fill="none" stroke="#ffffff" stroke-width="4"/>\n'
    half = _fill("M32 18.5 A13 13 0 0 1 32 44.5 Z")
    return ring + half


def glyph_settings(c) -> str:
    return f'  <path d="{gear(32, 31.5, 16.5, 12, 5.2)}" {WHITE} fill-rule="evenodd"/>\n'


def glyph_images(c) -> str:
    frame = _stroke("M21 19 h22 a4 4 0 0 1 4 4 v18 a4 4 0 0 1 -4 4 h-22 a4 4 0 0 1 -4 -4 v-18 a4 4 0 0 1 4 -4 Z", 3.6)
    hills = _fill("M20.5 41.5 L28 32 L33 37.6 L36.2 34.4 L43.5 41.5 Z")
    sun = '  <circle cx="37.5" cy="26.5" r="3.2" fill="#ffffff"/>\n'
    return frame + hills + sun


def glyph_video(c) -> str:
    return (
        f'  <path d="M26 20.5 L45 32 L26 43.5 Z" {WHITE} stroke="#ffffff" stroke-width="4.5" '
        'stroke-linejoin="round"/>\n'
    )


def glyph_screenshot(c) -> str:
    corners = _stroke(
        "M17.5 26 V22 a4 4 0 0 1 4 -4 H26 M38 18 h4.5 a4 4 0 0 1 4 4 V26 "
        "M46.5 38 v4 a4 4 0 0 1 -4 4 H38 M26 46 h-4.5 a4 4 0 0 1 -4 -4 V38",
        4,
    )
    return corners + '  <circle cx="32" cy="32" r="5.5" fill="#ffffff"/>\n'


def glyph_archive(c) -> str:
    lid = _fill("M17 21 a3 3 0 0 1 3 -3 h24 a3 3 0 0 1 3 3 v4 a2 2 0 0 1 -2 2 h-26 a2 2 0 0 1 -2 -2 Z")
    body = _fill("M19.5 29.5 h25 v13 a4 4 0 0 1 -4 4 h-17 a4 4 0 0 1 -4 -4 Z")
    return lid + body + _stroke("M28.5 35 H35.5", 3.6, c[1])


def glyph_info(c) -> str:
    ring = '  <circle cx="32" cy="32" r="14" fill="none" stroke="#ffffff" stroke-width="4"/>\n'
    dot = '  <circle cx="32" cy="25.2" r="2.7" fill="#ffffff"/>\n'
    return ring + dot + _stroke("M32 31 V39.5", 4.4)


def glyph_page(c) -> str:
    page = _fill("M21 20 a3 3 0 0 1 3 -3 h11 l8 8 v19 a3 3 0 0 1 -3 3 h-16 a3 3 0 0 1 -3 -3 Z")
    fold = f'  <path d="M35 17 v5 a3 3 0 0 0 3 3 h5" fill="none" stroke="{c[1]}" stroke-opacity="0.45" stroke-width="2"/>\n'
    return page + fold + _stroke("M26 31 H38 M26 36.5 H38 M26 42 H33", 2.6, c[1])


def glyph_trash(c, full: bool = False) -> str:
    body = "M21.5 27 h21 l-1.6 17.8 a3.5 3.5 0 0 1 -3.5 3.2 h-10.8 a3.5 3.5 0 0 1 -3.5 -3.2 Z"
    ribs = _stroke("M28.5 31.5 V43 M35.5 31.5 V43", 2.6, c[1])
    lid = _stroke("M19 22.5 H45", 4) + _stroke("M27.5 22 v-2 a2 2 0 0 1 2 -2 h5 a2 2 0 0 1 2 2 v2", 3)
    if not full:
        return _fill(body) + ribs + lid
    paper = _fill("M24 27.5 L24.6 19.5 L30.5 17.4 L33.2 20 L39.6 18.6 L41 27.5 Z", 0.7)
    tilted = f'  <g transform="translate(1 -7) rotate(-20 45 22.5)">\n{lid}  </g>\n'
    return paper + _fill(body) + ribs + tilted


# ------------------------------------------------------------------------------------- folders
def folder(glyph: str = "", open_: bool = False) -> str:
    back = "M5 15 a4 4 0 0 1 4 -4 h14.5 a4 4 0 0 1 2.8 1.2 l3.6 3.6 H55 a4 4 0 0 1 4 4 V30 H5 Z"
    front_y = 29 if open_ else 23
    front = f"M5 {front_y + 4} a4 4 0 0 1 4 -4 h46 a4 4 0 0 1 4 4 V51 a4 4 0 0 1 -4 4 H9 a4 4 0 0 1 -4 -4 Z"
    return (
        HEAD
        + ACCENT_STYLE
        + "  <defs>\n"
        '    <linearGradient id="sheen" x1="0" y1="0" x2="0" y2="1">\n'
        '      <stop offset="0" stop-color="#ffffff" stop-opacity="0.2"/>\n'
        '      <stop offset="0.55" stop-color="#ffffff" stop-opacity="0"/>\n'
        '      <stop offset="1" stop-color="#000000" stop-opacity="0.1"/>\n'
        "    </linearGradient>\n"
        "  </defs>\n"
        f'  <path class="ColorScheme-Accent" d="{back}" fill="currentColor"/>\n'
        f'  <path d="{back}" fill="#000000" fill-opacity="0.3"/>\n'
        f'  <rect x="9" y="{front_y - 5}" width="46" height="14" rx="2" fill="#ffffff" fill-opacity="0.92"/>\n'
        f'  <path class="ColorScheme-Accent" d="{front}" fill="currentColor"/>\n'
        f'  <path d="{front}" fill="url(#sheen)"/>\n'
        f'  <path d="M9 {front_y + 0.5} H55" stroke="#ffffff" stroke-opacity="0.35" stroke-linecap="round"/>\n'
        + glyph
        + "</svg>\n"
    )


def _fg(d: str, width: float = 3.4) -> str:
    return _stroke(d, width, opacity=0.92)


FOLDER_GLYPHS = {
    "home": _fg("M24 40.5 L32 33.5 L40 40.5 M26.8 38.4 V47 H37.2 V38.4"),
    "desktop": _fg("M23.5 33.5 h17 v11 h-17 Z M28.5 48.5 H35.5"),
    "documents": _fill("M26 33 a1.5 1.5 0 0 1 1.5 -1.5 h6.8 l5.2 5.2 V47 a1.5 1.5 0 0 1 -1.5 1.5 h-10.5 a1.5 1.5 0 0 1 -1.5 -1.5 Z", 0.92),
    "download": _fg("M32 32.5 V43 M27.2 38.4 L32 43.2 L36.8 38.4 M25 47.5 H39"),
    "music": _fill("M33.2 31.5 h3 v13.5 h-3 Z M36.2 31.5 c3.6 .8 5.6 3.2 5 7 c-1 -1.7 -2.8 -2.7 -5 -2.8 Z", 0.92)
    + '  <ellipse cx="30.8" cy="45" rx="4.6" ry="3.7" transform="rotate(-22 30.8 45)" fill="#ffffff" fill-opacity="0.92"/>\n',
    "pictures": _fill("M23.5 47.5 L29.8 39 L33.8 43.6 L36.4 40.8 L41 47.5 Z", 0.92)
    + '  <circle cx="37" cy="34.8" r="2.6" fill="#ffffff" fill-opacity="0.92"/>\n',
    "videos": f'  <path d="M28.5 33.5 L39.5 40.5 L28.5 47.5 Z" {WHITE} fill-opacity="0.92" stroke="#ffffff" '
    'stroke-opacity="0.92" stroke-width="2" stroke-linejoin="round"/>\n',
    "templates": _stroke("M24.5 33 h15 v15 h-15 Z", 2.8, opacity=0.92).replace("/>", ' stroke-dasharray="3.2 2.6"/>'),
    "publicshare": '  <circle cx="32" cy="36" r="3.8" fill="#ffffff" fill-opacity="0.92"/>\n'
    + _fill("M24.5 48 a7.5 7.5 0 0 1 15 0 Z", 0.92),
    "recent": _fg("M39.5 40.5 A7.5 7.5 0 1 1 24.5 40.5 A7.5 7.5 0 1 1 39.5 40.5 Z M32 36.5 V40.5 L34.8 42.2", 3),
    "favorites": _fill(
        "M32 32 L34.4 37.2 L40 37.8 L35.8 41.6 L37 47.2 L32 44.4 L27 47.2 L28.2 41.6 L24 37.8 L29.6 37.2 Z", 0.92
    ),
}

# Icon names KDE and freedesktop apps ask for, per drawing.
FOLDER_NAMES = {
    "": ["folder", "inode-directory"],
    "home": ["user-home", "folder-home"],
    "desktop": ["user-desktop", "folder-desktop"],
    "documents": ["folder-documents", "folder-document"],
    "download": ["folder-download", "folder-downloads"],
    "music": ["folder-music", "folder-sound"],
    "pictures": ["folder-pictures", "folder-images", "folder-image"],
    "videos": ["folder-videos", "folder-video"],
    "templates": ["folder-templates"],
    "publicshare": ["folder-publicshare", "folder-public"],
    "recent": ["folder-recent"],
    "favorites": ["folder-favorites"],
}

APPS = {
    # key in tokens appIcons: (glyph, icon names)
    "files": (glyph_files, ["org.kde.dolphin", "system-file-manager", "dolphin"]),
    "terminal": (glyph_terminal, ["utilities-terminal", "org.kde.konsole", "konsole"]),
    "software": (glyph_software, ["plasmadiscover", "org.kde.discover"]),
    "editor": (glyph_editor, ["kate", "org.kde.kate"]),
    "music": (glyph_music, ["elisa", "org.kde.elisa"]),
    "appearance": (glyph_appearance, ["org.cove.appearance"]),
    "settings": (glyph_settings, ["org.cove.settings"]),
    # Apps Cove installs that aren't pinned, so the app grid matches the dock.
    "images": (glyph_images, ["gwenview", "org.kde.gwenview"]),
    "video": (glyph_video, ["haruna", "org.kde.haruna"]),
    "screenshot": (glyph_screenshot, ["spectacle", "org.kde.spectacle"]),
    "archive": (glyph_archive, ["ark", "org.kde.ark"]),
    "info": (glyph_info, ["hwinfo", "org.kde.kinfocenter"]),
    "notes": (glyph_page, ["kwrite", "org.kde.kwrite"]),
}

# Cove's own apps also go into hicolor, so they keep their icons under any icon theme.
OWN_APPS = ["org.cove.appearance", "org.cove.settings"]


def icon_files(t: dict) -> dict[tuple[str, str], str]:
    colours = t["appIcons"]
    files: dict[tuple[str, str], str] = {}
    for key, (glyph, names) in APPS.items():
        c = colours[key]
        svg = tile(key, c, glyph(c), diagonal=(key == "appearance"))
        for n in names:
            files[("scalable/apps", n)] = svg
    c = colours["trash"]
    files[("scalable/places", "user-trash")] = tile("trash", c, glyph_trash(c))
    files[("scalable/places", "user-trash-full")] = tile("trash", c, glyph_trash(c, full=True))
    for key, names in FOLDER_NAMES.items():
        svg = folder(FOLDER_GLYPHS.get(key, ""))
        for n in names:
            context = "scalable/mimetypes" if n == "inode-directory" else "scalable/places"
            files[(context, n)] = svg
    files[("scalable/places", "folder-open")] = folder(open_=True)
    return files
