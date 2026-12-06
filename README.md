# Cove

A calm, modern, macOS-inspired Linux distribution: **Arch Linux + KDE Plasma 6 (Wayland)**,
built with `archiso`. x86_64, UEFI only.

> **Status: milestone 1 (skeleton).** The ISO boots to a stock Plasma live session.
> Installer (Calamares), the Cove theme set, the Setup Assistant and hardware polish arrive
> in milestones 2–5. The earlier Fedora Atomic prototype lives on the `fedora-atomic` branch.

## Repo layout

```
cove.conf                 snapshot date, version, codename (single source of truth)
profile/                  archiso profile: packages, airootfs, GRUB menus
packages/                 PKGBUILDs for everything Cove owns -> local pacman repo
  cove-branding/          os-release, lsb-release, logo (+ pacman hook that re-applies them)
scripts/build.sh          packages -> repo -> ISO (runs inside the builder container)
scripts/run-vm.sh         QEMU/KVM + OVMF test VM
scripts/smoke-test.sh     headless boot test over the serial console
Containerfile, Makefile   `make iso` on any Linux host with podman or docker
design/ installer/ setup-assistant/   (milestones 3, 2, 4)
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

It boots the ISO headless and passes when the serial console shows `graphical.target`
**and** `plasmashell` running for the live user. Logs and a screenshot are written to `build/smoke/`.
CI runs it on every push.

### VirtualBox (Windows host)

| Setting | Value |
|---|---|
| Type | Linux / Arch Linux (64-bit) |
| System → Enable EFI | **on** (required: Cove is UEFI-only) |
| Memory / CPUs | ≥ 4096 MB (6144 recommended) / 4 |
| Display → Graphics Controller | **VMSVGA**, Video Memory **128 MB**, 3D Acceleration **on** |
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

## Known issues (milestone 1)

- Stock Breeze look, no installer yet, plain GRUB menu (5 s timeout).
- The live session's pacman points at the pinned snapshot (by design, so the installer
  installs exactly what was tested).
- Cove's own repo is local to the build. A hosted, signed `[cove]` repo for installed
  systems comes with milestone 2.
