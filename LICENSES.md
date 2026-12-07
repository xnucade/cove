# Licenses

Every asset Cove ships is original or comes from an OSS project whose license allows
redistribution. Update this file whenever an asset is added.

## Cove's own work

| Asset | Path | License |
|---|---|---|
| Build scripts, PKGBUILDs | `scripts/`, `packages/` | MIT |
| archiso profile (derived from archiso `releng`) | `profile/` | GPL-3.0-or-later |
| Design tokens, generator, templates | `design/` | MIT (code), CC BY-SA 4.0 (design) |
| Cove logo (generated) | `design/generate.py` → `branding/` | CC BY-SA 4.0 (original) |
| Colour schemes, window decoration, Global Themes, login, boot splash, boot menu theme | `cove-themes` (generated) | CC BY-SA 4.0 (original) |
| Wallpapers Tide, Shoal, Lagoon, Dune, Aurora (procedural, 5120×2880) | `cove-wallpapers` (generated) | CC BY-SA 4.0 (original) |
| Sound theme (procedural tones) | `cove-themes` (generated) | CC BY-SA 4.0 (original) |
| Installer configuration, branding, scripts, live welcome | `installer/` | MIT (code), CC BY-SA 4.0 (artwork) |
| System defaults, About This Computer, snapshot restore, effects guard | `packages/cove-settings/` | MIT |
| Appearance app | `apps/cove-appearance/` | MIT |

The GRUB theme's bitmap fonts are converted at build time from Inter and JetBrains Mono
(SIL OFL 1.1, which allows modified versions; the converted fonts are named "Cove UI" /
"Cove Mono" so they can't be mistaken for the originals).

## Upstream assets shipped unmodified (from Arch packages)

| Asset | Package | License |
|---|---|---|
| Inter (UI font) | `inter-font` | SIL OFL 1.1 |
| JetBrains Mono | `ttf-jetbrains-mono` | SIL OFL 1.1 |
| Noto fonts, Noto Emoji | `noto-fonts`, `noto-fonts-emoji` | SIL OFL 1.1 |
| Breeze widget style (tuned, under Cove's colours), fallback icons | `breeze`, `breeze-icons` | LGPL / GPL |
| Aurorae (decoration engine) | `aurorae` | GPL-2.0-or-later |
| Papirus icon theme (light + dark) | `papirus-icon-theme` | GPL-3.0-only |
| Plymouth, SDDM, GRUB, snapper, grub-btrfs | Arch packages | GPL |

## Third-party software Cove builds from source

| Software | Source | License |
|---|---|---|
| Calamares (installer) | AUR PKGBUILD, vendored in `packages/calamares/` | GPL-3.0-or-later |
| ckbcomp (keyboard map compiler for Calamares) | AUR PKGBUILD, vendored in `packages/ckbcomp/` | GPL-2.0-or-later |
| Better Blur DX (KWin blur + refraction effect) | AUR PKGBUILD, vendored in `packages/kwin-effects-better-blur-dx/` | GPL-3.0-or-later |
| KDE Rounded Corners (KWin effect) | AUR PKGBUILD, vendored in `packages/kwin-effect-rounded-corners/` | GPL-3.0-only |
| Geometry Change (KWin animation effect) | AUR PKGBUILD, vendored in `packages/kwin-effects-geometry-change/` | GPL-3.0-or-later |
| Bibata Modern cursors (prebuilt release) | AUR PKGBUILD, vendored in `packages/bibata-cursor-theme-bin/` | GPL-3.0-or-later |

## Not shipped (by policy)

No Apple fonts (SF Pro/Mono/Rounded), icons, wallpapers, sounds, cursors or trademarks.
