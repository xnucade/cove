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
    pacman -Syyuu --noconfirm --needed archiso grub base-devel python python-pillow python-numpy >/dev/null
    # No -debug split packages: they doubled the [cove] repo and nobody installs them.
    mkdir -p /etc/makepkg.conf.d && echo 'OPTIONS+=(!debug)' > /etc/makepkg.conf.d/cove.conf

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

# ---- 1. Design system -> generated theme sources ----------------------------
log "Generating themes from design/tokens.json"
python3 "$ROOT/design/generate.py" --out "$BUILD/generated"

# ---- 2. Our packages -> local repo -------------------------------------------
log "Building Cove packages"
id builder &>/dev/null || useradd -m builder
[[ -f /etc/sudoers.d/builder ]] || echo 'builder ALL=(ALL:ALL) NOPASSWD: ALL' > /etc/sudoers.d/builder
rm -rf "$BUILD/pkgsrc" "$REPO"
mkdir -p "$BUILD/pkgsrc" "$REPO"
# BUILD_ORDER first (dependencies of later packages), then everything else alphabetically.
mapfile -t order < <(grep -vE '^\s*(#|$)' "$ROOT/packages/BUILD_ORDER")
for dir in "$ROOT"/packages/*/; do
    name="$(basename "$dir")"
    [[ " ${order[*]} " == *" $name "* ]] || order+=("$name")
done
# Every build gets its own pkgrel (CI passes its run number), so packages that changed are newer
# than the published ones; scripts/repo-prepare.sh only publishes the ones whose contents changed.
COVE_PKGREL="${COVE_PKGREL:-1}"
[[ $COVE_PKGREL =~ ^[1-9][0-9]*$ ]] || die "COVE_PKGREL must be a positive whole number"
for name in "${order[@]}"; do
    cp -a "$ROOT/packages/$name" "$BUILD/pkgsrc/$name"
    sed -i "s/^pkgrel=.*/pkgrel=${COVE_PKGREL}/" "$BUILD/pkgsrc/$name/PKGBUILD"
done
# A package may list download locations for a source file in a "mirrors" file ("<file> <url>"
# per line, tried in order, upstream first). The first that answers is saved next to the
# PKGBUILD, where makepkg uses it instead of downloading and still checks its sha256. This keeps
# one host being down (e.g. codeberg.org for Calamares) from failing the whole build.
for name in "${order[@]}"; do
    mirrors="$BUILD/pkgsrc/$name/mirrors"
    [[ -f $mirrors ]] || continue
    while read -r file url; do
        [[ -z $file || $file == \#* ]] && continue
        dest="$BUILD/pkgsrc/$name/$file"
        [[ -s $dest ]] && continue
        if curl -fsSL --retry 2 --connect-timeout 20 -o "$dest.part" "$url"; then
            mv "$dest.part" "$dest"
            log "  $name: $file from $url"
        else
            rm -f "$dest.part"
            log "  $name: $file not available from $url"
        fi
    done < "$mirrors"
done
chown -R builder: "$BUILD/pkgsrc" "$REPO"
export COVE_GENERATED="$BUILD/generated"
for name in "${order[@]}"; do
    log "  makepkg $name"
    (cd "$BUILD/pkgsrc/$name" && sudo -u builder env COVE_CONF="$COVE_CONF" COVE_GENERATED="$COVE_GENERATED" \
        COVE_ROOT="$ROOT" PKGDEST="$REPO" SOURCE_DATE_EPOCH="$SOURCE_DATE_EPOCH" \
        makepkg --force --syncdeps --noconfirm --needed 2>&1 | tail -n 40)
    # Make it resolvable for packages later in the order.
    built=$(ls -t "$REPO"/"$name"-[0-9]*.pkg.tar.zst 2>/dev/null | head -1)
    [[ -n $built ]] || die "makepkg produced no package for $name"
    pacman -U --noconfirm --needed "$built" >/dev/null
done
repo-add --quiet "$REPO/cove.db.tar.gz" "$REPO"/*.pkg.tar.zst

# ---- 2b. Update channel: sign what changed against the published [cove] repo ---------------
# Only with the signing key (CI, on the branch Cove is released from). Unchanged packages are
# swapped for the published files, so the ISO ships exactly what installed systems get.
if [[ -n ${COVE_SIGN_KEY:-} ]]; then
    log "Preparing the update channel"
    "$ROOT/scripts/repo-prepare.sh" "$REPO" "$BUILD/publish"
fi

# ---- 3. Render the archiso profile ----------------------------------------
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

# ---- 4. ISO ----------------------------------------------------------------
log "Running mkarchiso"
mkdir -p "$OUT"
rm -f "$OUT"/cove-"${COVE_VERSION}"-x86_64.iso
# The snapshot archive has a single host and its downloads sometimes stall.
# pacstrap keeps finished packages in the host cache, so a retry only fetches
# what was missing.
for try in 1 2 3; do
    rm -rf "$BUILD/work"
    mkarchiso -v -r -w "$BUILD/work" -o "$OUT" "$P" && break
    [[ $try -lt 3 ]] || die "mkarchiso failed $try times"
    log "mkarchiso failed (try $try of 3), retrying in 30s"
    sleep 30
done

ISO="$OUT/cove-${COVE_VERSION}-x86_64.iso"
[[ -f $ISO ]] || die "mkarchiso finished but $ISO is missing"
(cd "$OUT" && sha256sum "$(basename "$ISO")" > SHA256SUMS)
log "Done: $ISO ($(du -h "$ISO" | cut -f1))"
