# Cove

A calm, macOS-inspired Linux desktop: **Fedora Atomic + KDE Plasma 6**, built as a
bootable container image with [BlueBuild](https://blue-build.org).

The base (`ghcr.io/ublue-os/kinoite-main`) provides the kernel, drivers, codecs, and
atomic updates with rollback. Cove adds the look, the layout, and the defaults.

## What's different from stock Plasma

| | |
|---|---|
| **Top bar** | Logo menu (app launcher), global app menu, system tray, clock. Not floating. |
| **Dock** | Centred, floating, sized to fit, dodges windows. Pinned: Files, Browser, Terminal, Kate, Discover, Settings + Trash. |
| **Windows** | Close / minimise / maximise on the **left**, centred titles, Magic Lamp minimise. |
| **Spotlight** | KRunner opens centred, on `Meta+Space` (plus the stock `Alt+Space`). |
| **Type** | Inter for the UI, JetBrains Mono for code. Papirus icons. Blue accent. |
| **Wallpaper** | Soft colour fields, with automatic light/dark variants (`tools/make-wallpaper.py`). |
| **Apps** | Firefox, Gwenview, Okular, Elisa, Haruna, KCalc, Kate, Flatseal as Flatpaks on first boot. |
| **Branding** | `os-release` says Cove (`ID` stays `fedora`), hostname `cove`, logo in About. |

## Layout

```
recipes/recipe.yml          the image definition (base, packages, flatpaks, modules)
files/system/               copied to / in the image
  etc/xdg/                  system-wide KDE defaults (win over Fedora's; users can still override)
  usr/share/plasma/look-and-feel/org.cove.desktop/
    contents/layouts/…js    the first-login panel layout (top bar + dock)
    contents/defaults       what "apply global theme: Cove" sets
  usr/share/wallpapers/Cove/
  usr/share/pixmaps/cove-logo.svg
files/scripts/branding.sh   os-release + hostname
.github/workflows/build.yml builds + signs + pushes to ghcr.io daily and on every push
tools/make-wallpaper.py     regenerates the wallpaper
cosign.pub                  public signing key (cosign.key is gitignored — never commit it)
```

The panel layout only runs for a user's **first** Plasma login. To re-test it on an
existing account: System Settings → Colours & Themes → Global Theme → Cove, tick
"Use desktop layout from theme", Apply.

## Publishing (GitHub Actions → ghcr.io)

1. Create a GitHub repo (public is easiest: free Actions minutes, and the image can be pulled without auth).
2. Add the signing key as a secret and push:

   ```bash
   gh secret set SIGNING_SECRET < cosign.key
   ```

   ```bash
   git push -u origin main
   ```

3. After the first build, make the `cove` package public under the repo's
   **Packages** (GitHub creates new packages as private).

## Installing

**From an existing Fedora Atomic install** (Kinoite, Silverblue, Bazzite, Aurora…):

```bash
rpm-ostree rebase ostree-unverified-registry:ghcr.io/xnucade/cove:latest
```

Reboot, then switch to the signed image so future updates are verified:

```bash
rpm-ostree rebase ostree-image-signed:docker://ghcr.io/xnucade/cove:latest
```

**Fresh install ISO** (on any Linux box with podman, e.g. the OptiPlex):

```bash
sudo bluebuild generate-iso --iso-name cove.iso image ghcr.io/xnucade/cove
```

ISOs are a few GB, so host them somewhere other than GitHub (R2 works).

## Building locally

```bash
podman run --rm --user 0:0 --security-opt label=disable -v "$PWD":/bluebuild -w /bluebuild ghcr.io/blue-build/cli:latest bluebuild generate -o Containerfile recipes/recipe.yml
```

```bash
podman build --security-opt label=disable -t localhost/cove:test -f Containerfile .
```

`label=disable` is needed on SELinux hosts (Fedora): the build bind-mounts generated
scripts from the context, which SELinux otherwise blocks.

## Known gaps / roadmap

- **Login screen**: Fedora 45 uses the new Plasma Login Manager (not SDDM); not themed yet.
- **GTK apps in the global menu**: `appmenu-gtk3-module` isn't packaged for Fedora 45, so GTK/Electron apps keep their in-window menus.
- **Icons**: Papirus is a placeholder; a custom Cove icon set is the biggest remaining visual win.
- **Translucent top bar / blur**, Plymouth boot splash, a first-boot welcome app, touchpad natural scrolling by default.
- **Legal**: keep Apple fonts, icons, wallpapers and names out of the image. "Inspired by", never copied.
