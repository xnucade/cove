# Licenses

Every asset Cove ships is original or comes from an OSS project whose license allows
redistribution. Update this file whenever an asset is added.

## Cove's own work

| Asset | Path | License |
|---|---|---|
| Build scripts, PKGBUILDs | `scripts/`, `packages/` | MIT |
| archiso profile (derived from archiso `releng`) | `profile/` | GPL-3.0-or-later |
| Design tokens, generator, templates | `design/` | MIT (code), CC BY-SA 4.0 (design) |
| Icon layer Cove / Cove-Dark (app, Trash and folder icons, line chevrons; over Papirus) | `cove-themes` (generated) | CC BY-SA 4.0 (original) |
| Cove logo (generated) | `design/generate.py` → `branding/` | CC BY-SA 4.0 (original) |
| Colour schemes, window decoration, Plasma Style, Global Themes, login, boot splash, boot menu theme | `cove-themes` (generated) | CC BY-SA 4.0 (original) |
| Lock screen (unlock logic follows Plasma's `LockScreenUi.qml`) | `design/templates/lockscreen/` → `cove-themes` | GPL-2.0-or-later |
| Wallpapers Tide, Shoal, Lagoon, Dune, Aurora (procedural, 5120×2880) | `cove-wallpapers` (generated) | CC BY-SA 4.0 (original) |
| Sound theme (procedural tones) | `cove-themes` (generated) | CC BY-SA 4.0 (original) |
| Installer configuration, branding, scripts, live welcome | `installer/` | MIT (code), CC BY-SA 4.0 (artwork) |
| System defaults, snapshot restore, effects guard, terminal theme sync | `packages/cove-settings/` | MIT |
| Settings app (with Appearance) and desktop menu | `apps/cove-control/` | MIT |
| Panel widgets: Now Playing capsule, dock divider, dock apps, app launcher, status menu | `apps/plasmoids/` (`cove-widgets`) | MIT |
| Cove application style (patch to Breeze's widget style; built from the KDE release tarball) | `packages/cove-style/` | GPL-2.0-or-later |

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

## Photo wallpapers (`cove-photo-wallpapers`)

From Wikimedia Commons, cropped to 16:9 and resized to 5120×2880 by Cove (no other changes).
Each adapted image is offered under its original's licence. Full credits ship in
`/usr/share/licenses/cove-photo-wallpapers/CREDITS`.

| Wallpaper | Photo by | License | Source |
|---|---|---|---|
| Sossusvlei (Dune 45 in Sossusvlei at sunrise, Namibia) | Giles Laurent | CC BY-SA 4.0 | [Commons](https://commons.wikimedia.org/wiki/File:006_Dune_45_in_Sossusvlei_at_sunrise_Photo_by_Giles_Laurent.jpg) |
| Algodones (Imperial Sand Dunes, southeastern California) | Carol M. Highsmith (Library of Congress) | Public domain | [Commons](https://commons.wikimedia.org/wiki/File:Imperial_Sand_Dunes2C_Southeastern_California_LCCN2013630449.jpg) |
| Lake Mystery (Lake Mystery, Canterbury, New Zealand) | Michal Klajban | CC BY-SA 4.0 | [Commons](https://commons.wikimedia.org/wiki/File:Lake_Mystery,_Canterbury,_New_Zealand_05.jpg) |
| Mývatn (Northern lights over Mývatn, Iceland) | Giles Laurent | CC BY-SA 4.0 | [Commons](https://commons.wikimedia.org/wiki/File:039_Northern_lights_over_M%C3%BDvatn_(Iceland)_Photo_by_Giles_Laurent.jpg) |
| Abisko (Aurora in Abisko near Torneträsk, Sweden) | Pavel.shyshkouski | CC BY-SA 4.0 | [Commons](https://commons.wikimedia.org/wiki/File:Aurora_in_Abisko_near_Tornetr%C3%A4sk.jpg) |
| Lofoten (Cirrus front over Austnesfjorden, Lofoten, Norway) | Ximonic (Simo Räsänen) | CC BY-SA 3.0 | [Commons](https://commons.wikimedia.org/wiki/File:Cirrus_front_over_Austnesfjorden,_Austv%C3%A5g%C3%B8ya,_Lofoten,_Norway,_2015_April.jpg) |
| Fjord (Tip of the fjord, from above) | Marius Valen | CC BY-SA 4.0 | [Commons](https://commons.wikimedia.org/wiki/File:Tip_of_the_fjord-Abstract.jpg) |
| Cosmic Cliffs (Cosmic Cliffs in the Carina Nebula, James Webb Space Telescope) | NASA, ESA, CSA, and STScI | Public domain | [Commons](https://commons.wikimedia.org/wiki/File:NASA%E2%80%99s_Webb_Reveals_Cosmic_Cliffs,_Glittering_Landscape_of_Star_Birth.jpg) |
| Baikal (Lake Baikal in winter, Russia) | Sergey Pesterev | CC BY-SA 4.0 | [Commons](https://commons.wikimedia.org/wiki/File:Lake_Baikal_in_winter.jpg) |
| Aresquiers (Sunset on the Aresquiers beach, France) | Christian Ferrer | CC BY 4.0 | [Commons](https://commons.wikimedia.org/wiki/File:Sunset_on_the_Aresquiers_beach.jpg) |

## Not shipped (by policy)

No Apple fonts (SF Pro/Mono/Rounded), icons, wallpapers, sounds, cursors or trademarks.
