# Cove builder: Arch + archiso pinned to the snapshot in cove.conf.
#   make iso          (podman or docker; needs --privileged for the chroot mounts)
FROM docker.io/library/archlinux:latest

ARG ARCH_SNAPSHOT
RUN test -n "$ARCH_SNAPSHOT" \
 && echo "Server = https://archive.archlinux.org/repos/${ARCH_SNAPSHOT}/\$repo/os/\$arch" > /etc/pacman.d/mirrorlist \
 && pacman -Syyuu --noconfirm --needed archiso grub base-devel python python-pillow python-numpy btrfs-progs \
 && pacman -Scc --noconfirm \
 && useradd -m builder \
 && echo 'builder ALL=(ALL:ALL) NOPASSWD: ALL' > /etc/sudoers.d/builder

WORKDIR /cove
ENTRYPOINT ["/cove/scripts/build.sh"]
