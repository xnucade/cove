# Cove

A calm, modern, macOS-inspired Linux distribution: **Arch Linux + KDE Plasma 6 (Wayland)**,
built with `archiso`. x86_64, UEFI only.

> **Status: milestones 2–3 (installer + look), ready for VM testing.** The ISO boots to a
> themed Plasma live session with **Try Cove / Install Cove**; the installer sets up Btrfs with
> snapshots and boot-menu rollback. The desktop has frosted "liquid" glass, rounded windows,
> geometry animations and an **Appearance** app for accent, wallpaper, dock, glass and motion.
> Boot, the live welcome and the first login open with an animated intro, and the installer
> is Cove's own set of pages. The rest of the Setup Assistant (M4) and hardware polish (M5) come next.
> The earlier Fedora Atomic prototype lives on the `fedora-atomic` branch.

## Repo layout

```
cove.conf                 snapshot date, version, codename (single source of truth)
profile/                  archiso profile: packages, airootfs, GRUB menus
packages/                 PKGBUILDs for everything Cove owns -> local pacman repo
  cove-branding/          os-release, lsb-release, logo (+ pacman hook that re-applies them)
  cove-themes/            colours, window style, Global Themes, login, boot splash, boot menu
  cove-wallpapers/        five 5K wallpapers, light + dark
  cove-photo-wallpapers/  ten 5K photos from Wikimedia Commons (pinned, credited)
  cove-settings/          /etc/xdg defaults, effects guard, zram, snapshot restore
  cove-control/           builds apps/cove-control: Settings (Appearance and everyday pages)
  cove-installer/         Calamares config + QML pages, live welcome (live only)
  cove-hello/             builds apps/cove-hello: first-login intro, look picker, tips
  calamares/ ckbcomp/     vendored from the AUR (BUILD_ORDER builds them first)
  kwin-effect*/ bibata-*  vendored AUR add-ons: blur, corners, geometry animation, cursors
apps/cove-control/        Settings app with Appearance, plus the desktop's right-click menu (Qt 6 / Kirigami)
apps/cove-hello/          first-login welcome + the shared intro (aurora, mark, greetings)
design/tokens.json        every colour, font, size, timing (single source of truth)
design/generate.py        tokens -> every themed asset (see docs/DESIGN.md)
design/templates/         QML/JS/ini templates with @token@ placeholders
installer/                Calamares settings, modules, branding, target scripts, welcome
scripts/build.sh          generate -> packages -> repo -> ISO (runs inside the builder container)
scripts/run-vm.sh         QEMU/KVM + OVMF test VM
scripts/smoke-test.sh     headless boot test over the serial console
scripts/install-test.sh   installs the ISO to a disk image and boots it (CI)
Containerfile, Makefile   `make iso` on any Linux host with podman or docker
docs/                     DESIGN.md (the look), DECISIONS.md (why things are the way they are)
```

## Building

Needs a Linux x86_64 host with podman or docker (~15 GB free).

```bash
make iso
```

This builds the `cove-builder` image (Arch pinned to `ARCH_SNAPSHOT` from `cove.conf`),
builds Cove's packages into a local repo, then runs `mkarchiso`. Output:
`out/cove-<version>-x86_64.iso` and `out/SHA256SUMS`.

- **Rootless podman works.** `build.sh` detects it and has `pacstrap` bind-mount `/dev`
  instead of mounting `devtmpfs`. A rootful build (docker, `sudo`, CI) uses archiso unmodified.
- **Reproducibility:** every package comes from the Arch Linux Archive snapshot, and
  `SOURCE_DATE_EPOCH` is the snapshot date. Bump `ARCH_SNAPSHOT` to take Arch updates.
- **Fedora/SELinux hosts:** the Makefile already passes `--security-opt label=disable`.

## Testing

### QEMU/KVM (primary)

```bash
scripts/run-vm.sh
```

Options: `--fresh` (wipe disk + UEFI vars), `--disk` (boot the installed system, no ISO),
`--no-gl` (hosts without virgl). Needs `qemu` and OVMF (`edk2-ovmf` on Arch/Fedora, `ovmf` on Debian/Ubuntu).

### Smoke test

```bash
scripts/smoke-test.sh
```

It boots the ISO headless and passes when `plasmashell` is running for the live user. The boot
log goes to `build/smoke/serial.log`, the verdict and diagnostics (from a second serial port) to
`build/smoke/report.log`, plus a screenshot. Locally you can also preview the look without an
ISO: `python3 design/generate.py --out build/generated`.
CI runs it on every push.

### Install test

```bash
make install-test
```

Installs the newest ISO onto a disk image the way the installer does (partitions, btrfs
subvolumes, the target scripts from the ISO, GRUB), then boots it and passes when the login
screen is up, `/` is the `@` subvolume and the "Fresh install" snapshot exists. Calamares has
no unattended mode, so `scripts/install-test.sh` follows its module order and configs instead
of driving its screens. Needs podman or docker, QEMU, OVMF and KVM. CI runs it after the smoke
test; packages are only published when both pass. Logs in `build/install/`.

### UTM (Apple silicon or Intel Mac)

Cove is x86_64, so on Apple silicon UTM **emulates** it (slow, but fine for checking the look
and the installer). New VM → **Emulate** → Linux → boot ISO = the Cove ISO. Then:

| Setting | Value |
|---|---|
| System → Architecture | x86_64, machine `q35`, **UEFI boot on** |
| Memory / CPU cores | 6144 MB / 4 |
| Display | `virtio-gpu-pci` (or `virtio-vga`); GPU acceleration optional |
| Drives | add a 40 GB+ VirtIO or NVMe disk |
| Network | Shared |

Boot → **Try Cove** to look around, or **Install Cove**. After installing, remove the ISO
(CD/DVD → Clear) and restart. Holding **Shift** (or Esc) during boot shows the boot menu with
the snapshot list.

### VirtualBox (Windows host)

| Setting | Value |
|---|---|
| Type | Linux / Arch Linux (64-bit) |
| System → Enable EFI | **on** (required: Cove is UEFI-only) |
| Memory / CPUs | ≥ 4096 MB (6144 recommended) / 4 |
| Display → Graphics Controller | **VMSVGA**, Video Memory **128 MB**, 3D Acceleration **off** (on can freeze the boot) |
| Storage | ≥ 40 GB VDI on the SATA controller; ISO on an optical drive |
| Network | NAT |

### VMware Workstation (Windows host)

Guest OS "Other Linux 6.x kernel 64-bit". VM Settings → Options → Advanced → Firmware type
**UEFI** (leave Secure Boot unticked). Display → **Accelerate 3D graphics** on, graphics memory
128 MB+. Memory ≥ 4 GB, 4 cores, 40 GB NVMe or SATA disk.

### Real hardware

UEFI only, **Secure Boot off** (v1 isn't signed). In your firmware setup: Boot or Security →
Secure Boot → Disabled. On some firmware you have to clear the platform keys or set
"Other OS" first. Turn off CSM/legacy boot too.

## Flashing a USB stick

- **Ventoy:** copy the ISO onto the stick.
- **Etcher / Rufus:** write it in DD/ISO-image mode.
- **dd (Linux):** `sudo dd if=out/cove-*.iso of=/dev/sdX bs=4M oflag=sync status=progress`
  (check `/dev/sdX` with `lsblk` first; this overwrites the whole device).

Always verify first: `sha256sum -c SHA256SUMS`.

## Releases

Versions are `YYYY.MM.patch` plus a codename (`cove.conf`). Tag `vYYYY.MM.patch` and CI
builds, smoke-tests and attaches the ISO and `SHA256SUMS` to a GitHub release. Release assets
are capped at 2 GiB; CI fails clearly if the ISO grows past that.

## Updates

Installed systems update through Discover, like any app. Two sources:

- **Cove's own packages** come from the signed `[cove]` repo: the `repo` release on GitHub.
  Every build of the `arch` branch (later `main`) that passes the smoke test publishes the
  packages whose contents changed, signed with Cove's key. Shipping a change means merging it.
- **Arch packages** come from the Arch Linux Archive snapshot Cove has tested
  (`ARCH_SNAPSHOT` in `cove.conf`). To move everyone forward: bump the date, let CI build and
  smoke-test it, and the new snapshot reaches installed systems as an update of `cove-updates`.

The installer points pacman at both (`/etc/pacman.d/cove-mirrorlist` and `cove-repo.conf`,
from `cove-updates`). The live ISO keeps Arch's stock pacman.conf.

Installed systems also download updates in the background (`cove-update-download.timer`, every
6 hours, only on AC power, at idle priority) into pacman's cache, using a private copy of the
sync databases so nothing is half-updated; installing stays the user's choice. **Settings ›
Updates & Recovery** shows what's ready, turns the downloads off, and lists snapshots.
Device firmware (fwupd, from the LVFS) shows up in Discover's updates too.

**Signing key.** CI reads the private key from the `COVE_REPO_KEY` secret; the public half is
in `packages/cove-updates/cove.gpg`. Keep a backup of the private key outside the repo: without
it, new packages can't be signed with a key installed systems trust.

## Rolling back

Every pacman transaction takes a snapshot before and after (snap-pac); the first one is
"Fresh install". To undo a bad update: restart, hold **Shift**, choose **Cove snapshots**, pick
one. Cove starts from it and asks whether to **Restore This Snapshot**. Or, while the system
still runs, pick a snapshot in **Settings › Updates & Recovery** and restart. Your Home folder
is never rolled back. Details in [docs/DECISIONS.md](docs/DECISIONS.md).

## Known issues (milestones 2–3)

- When a snapshot bump and rebuilt Cove packages arrive in the same update, the packages land
  one sync before the new Arch snapshot; the next check (Discover does this daily) brings the
  rest. `cove-effects-guard` covers the window effects in between.
- Encrypted installs use LUKS1 (GRUB unlocks the disk).
- NVIDIA drivers are installed only when the installer has internet access.
- Bottom window corners are square (Aurorae limit).
- The installer shows progress but no time estimate.
- The first-login welcome covers the look and a few tips; accounts, privacy and the rest of the
  Setup Assistant (M4) aren't there yet.
