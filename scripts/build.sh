#!/usr/bin/env bash
# Build Cove end to end: our packages -> local pacman repo -> archiso ISO.
#
# Normally run via `make iso`, inside the privileged builder container (see Containerfile).
# It can also run directly as root on an Arch host that has archiso + grub + base-devel.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export COVE_CONF="$ROOT/cove.conf"
# shellcheck source=../cove.conf
source "$COVE_CONF"
export COVE_VERSION COVE_CODENAME COVE_HOME_URL COVE_BUG_URL ARCH_SNAPSHOT

BUILD="$ROOT/build"
OUT="$ROOT/out"
REPO="$BUILD/repo"
MIRROR="https://archive.archlinux.org/repos/${ARCH_SNAPSHOT}/\$repo/os/\$arch"

log() { printf '\033[1;34m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "run as root (or via 'make iso')"
in_container() { [[ -e /run/.containerenv || -e /.dockerenv ]]; }

# Reproducible timestamps: everything is stamped with the snapshot date.
SOURCE_DATE_EPOCH="$(date -u -d "${ARCH_SNAPSHOT//\//-}" +%s)"
export SOURCE_DATE_EPOCH

# ---- 0. Builder environment ----------------------------------------------
if in_container; then
    log "Pinning builder to Arch snapshot ${ARCH_SNAPSHOT}"
    echo "Server = ${MIRROR}" > /etc/pacman.d/mirrorlist
    pacman -Syyuu --noconfirm --needed archiso grub base-devel >/dev/null

    # Rootless containers can't mount devtmpfs, which pacstrap uses for the chroot's /dev.
    # Bind-mount the container's /dev instead (what pacstrap's own unshare mode does).
    probe="$(mktemp -d)"
    if mount -t devtmpfs devtmpfs "$probe" 2>/dev/null; then
        umount "$probe"
    else
        log "Rootless container detected: pacstrap will bind-mount /dev"
        sed -i 's|chroot_add_mount udev "$1/dev" -t devtmpfs -o mode=0755,nosuid|chroot_add_mount /dev "$1/dev" --rbind|' /usr/bin/pacstrap
        grep -q 'chroot_add_mount /dev "$1/dev" --rbind' /usr/bin/pacstrap || die "pacstrap patch did not apply (arch-install-scripts changed?)"
    fi
    rmdir "$probe"
fi
command -v mkarchiso >/dev/null || die "mkarchiso not found (install archiso)"

# ---- 1. Our packages -> local repo -----------------------------------------
log "Building Cove packages"
id builder &>/dev/null || useradd -m builder
rm -rf "$BUILD/pkgsrc" "$REPO"
mkdir -p "$BUILD/pkgsrc" "$REPO"
for pkgbuild in "$ROOT"/packages/*/PKGBUILD; do
    name="$(basename "$(dirname "$pkgbuild")")"
    cp -a "$(dirname "$pkgbuild")" "$BUILD/pkgsrc/$name"
done
chown -R builder: "$BUILD/pkgsrc" "$REPO"
for dir in "$BUILD"/pkgsrc/*/; do
    log "  makepkg $(basename "$dir")"
    (cd "$dir" && sudo -u builder env COVE_CONF="$COVE_CONF" PKGDEST="$REPO" \
        SOURCE_DATE_EPOCH="$SOURCE_DATE_EPOCH" makepkg --force --nodeps --noconfirm >/dev/null)
done
repo-add --quiet "$REPO/cove.db.tar.gz" "$REPO"/*.pkg.tar.zst

# ---- 2. Render the archiso profile ----------------------------------------
log "Rendering profile (snapshot ${ARCH_SNAPSHOT}, Cove ${COVE_VERSION} ${COVE_CODENAME})"
rm -rf "$BUILD/profile"
cp -a "$ROOT/profile" "$BUILD/profile"
P="$BUILD/profile"
sed -i -e "s|@ARCH_SNAPSHOT@|${ARCH_SNAPSHOT}|g" -e "s|@COVE_REPO@|${REPO}|g" "$P/pacman.conf"
sed -i -e "s|@COVE_VERSION@|${COVE_VERSION}|g" -e "s|@COVE_CODENAME@|${COVE_CODENAME}|g" "$P"/grub/*.cfg
# The live system's own pacman also points at the snapshot, so the installer
# (milestone 2) installs exactly what was tested.
install -Dm644 /dev/stdin "$P/airootfs/etc/pacman.d/mirrorlist" <<<"# Cove ${COVE_VERSION}: Arch snapshot ${ARCH_SNAPSHOT}
Server = ${MIRROR}"

# ---- 3. ISO ----------------------------------------------------------------
log "Running mkarchiso"
rm -rf "$BUILD/work"
mkdir -p "$OUT"
rm -f "$OUT"/cove-"${COVE_VERSION}"-x86_64.iso
mkarchiso -v -r -w "$BUILD/work" -o "$OUT" "$P"

ISO="$OUT/cove-${COVE_VERSION}-x86_64.iso"
[[ -f $ISO ]] || die "mkarchiso finished but $ISO is missing"
(cd "$OUT" && sha256sum "$(basename "$ISO")" > SHA256SUMS)
log "Done: $ISO ($(du -h "$ISO" | cut -f1))"
