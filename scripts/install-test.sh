#!/usr/bin/env bash
# Install test: installs the ISO onto a disk image the way the installer does, then boots the
# installed system (UEFI, through its own GRUB) and checks it comes up.
#
# Calamares has no unattended mode, so the disk is built by this script, following the
# installer's own module order and configs (installer/settings.conf, installer/modules/) and
# running the same target scripts from the ISO. What it tests is everything after the screens:
# partitions and btrfs subvolumes, the unpacked squashfs, cove-target-prepare / -configure /
# -snapshot, initramfs, GRUB reading the kernel off btrfs, and the first boot to the login screen.
# Deliberate differences: mkinitcpio skips `autodetect` (it would size the initramfs for the
# build host, not the test VM), os-prober is off (it would scan the build host's disks), and
# a test-only unit reports on ttyS1.
#
#   scripts/install-test.sh                    build the disk (in the builder container), boot it
#   ISO=path TIMEOUT=900 scripts/install-test.sh
#   scripts/install-test.sh --build-disk       (inside the builder container: build the disk only)
# Artifacts: build/install/serial.log (boot), report.log (verdict), screen.ppm, disk-build.log
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/ovmf.sh"
DIR="$ROOT/build/install"
DISK="$DIR/disk.img"
log() { echo "==> $*"; }

# ---------------------------------------------------------------------------- build the disk
build_disk() {
    [[ $EUID -eq 0 ]] || { echo "--build-disk needs root (run it in the builder container)" >&2; exit 1; }
    # Globals, not locals: the EXIT trap runs after this function has returned.
    iso=$1 T=/mnt/target M=/mnt/iso loop_esp='' loop_root=''
    rm -f "$DISK"; mkdir -p "$DIR" "$T" "$M"
    cleanup_disk() {
        set +e
        umount -R "$T" 2>/dev/null; umount /mnt/sfs 2>/dev/null; umount "$M" 2>/dev/null
        [[ -n ${loop_esp:-} ]] && losetup -d "$loop_esp"; [[ -n ${loop_root:-} ]] && losetup -d "$loop_root"
    }
    trap cleanup_disk EXIT
    # Containers have no udev: make sure loop device nodes exist.
    for i in $(seq 0 31); do [[ -e /dev/loop$i ]] || mknod -m 660 /dev/loop$i b 7 "$i"; done

    log "ISO $(basename "$iso")"
    mount -o loop,ro "$iso" "$M"
    local sfs=/mnt/sfs; mkdir -p "$sfs"
    mount -o loop,ro "$M/cove/x86_64/airootfs.sfs" "$sfs"

    log "partition: GPT, 512 MiB ESP + btrfs"
    truncate -s 24G "$DISK"
    sfdisk -q "$DISK" <<'EOF'
label: gpt
start=2048, size=1048576, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name="EFI"
start=1050624, type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, name="cove"
EOF
    # Each loop device spans exactly its partition (read back from the table): a filesystem
    # that runs past its partition's end (over the backup GPT) will not mount at boot.
    part_loop() { local start sectors; read -r start sectors < <(partx -g -o START,SECTORS -n "$1" "$DISK")
                  losetup -f --show --offset $((start * 512)) --sizelimit $((sectors * 512)) "$DISK"; }
    loop_esp=$(part_loop 1)
    loop_root=$(part_loop 2)
    mkfs.fat -F 32 -n EFI "$loop_esp" >/dev/null
    mkfs.btrfs -q -f -L cove "$loop_root"

    log "mount: btrfs subvolumes (installer/modules/mount.conf)"
    mount "$loop_root" "$T"
    for sv in @ @home @cache @log @snapshots; do btrfs -q subvolume create "$T/$sv"; done
    umount "$T"
    local opts=noatime,compress=zstd:1
    mount -o "$opts,subvol=/@" "$loop_root" "$T"
    mkdir -p "$T/home" "$T/var/cache" "$T/var/log" "$T/.snapshots" "$T/boot/efi"
    mount -o "$opts,subvol=/@home" "$loop_root" "$T/home"
    mount -o "$opts,subvol=/@cache" "$loop_root" "$T/var/cache"
    mount -o "$opts,subvol=/@log" "$loop_root" "$T/var/log"
    mount -o "$opts,subvol=/@snapshots" "$loop_root" "$T/.snapshots"
    mount -o umask=0077 "$loop_esp" "$T/boot/efi"

    log "unpackfs: airootfs.sfs"
    cp -a "$sfs/." "$T/"

    log "machineid"
    rm -f "$T/etc/machine-id"
    systemd-machine-id-setup --root="$T" >/dev/null
    log "fstab"
    # Like the installer's own fstab: no subvolid=, so a restored snapshot can take @'s place.
    # genfstab -U asks udev for UUIDs, and a container has no udev: put them in from blkid.
    # It also lists the build host's own swap (/proc/swaps); Cove has none (zram).
    genfstab -U "$T" | grep -vE '^#|[[:space:]]swap[[:space:]]' | sed -E '/^$/d; s/,?subvolid=[0-9]+//' \
        | sed -E "s|^$loop_root([[:space:]])|UUID=$(blkid -s UUID -o value "$loop_root")\1|; s|^$loop_esp([[:space:]])|UUID=$(blkid -s UUID -o value "$loop_esp")\1|" \
        > "$T/etc/fstab"
    ! grep -q '^/dev/loop' "$T/etc/fstab" || { echo "fstab still names loop devices"; exit 1; }

    in_target() { arch-chroot "$T" "$@"; }
    log "shellprocess@prepare: cove-target-prepare"
    in_target /usr/lib/cove/installer/cove-target-prepare

    log "initcpiocfg + initcpio"
    sed -i -E 's/^(HOOKS=\(.*)\)/\1 grub-btrfs-overlayfs)/' "$T/etc/mkinitcpio.conf"
    grep '^HOOKS=' "$T/etc/mkinitcpio.conf"
    in_target mkinitcpio -P -S autodetect >/dev/null

    log "users: tester in wheel"
    in_target useradd -m -G wheel -s /bin/bash tester
    echo tester:tester | in_target chpasswd
    echo '%wheel ALL=(ALL:ALL) ALL' > "$T/etc/sudoers.d/10-installer"
    chmod 440 "$T/etc/sudoers.d/10-installer"

    log "services-systemd"
    local unit
    for unit in $(sed -n 's/^ *- name: *//p' "$ROOT/installer/modules/services-systemd.conf"); do
        in_target systemctl enable "$unit" >/dev/null 2>&1 || echo "    could not enable $unit"
    done

    log "shellprocess@configure: cove-target-configure"
    in_target /usr/lib/cove/installer/cove-target-configure

    log "packages: remove live-only packages"
    for p in cove-installer calamares ckbcomp mkinitcpio-archiso; do
        in_target pacman -Rns --noconfirm "$p" >/dev/null 2>&1 || true
    done

    log "grubcfg: /etc/default/grub from installer/modules/grubcfg.conf"
    local g="$T/etc/default/grub" key value params
    while IFS= read -r line; do
        key=${line%%:*}; value=${line#*: }; value=${value%%#*}; value=$(echo "$value" | sed 's/ *$//; s/^"//; s/"$//')
        sed -i "/^#\?$key=/d" "$g"
        echo "$key=\"$value\"" >> "$g"
    done < <(sed -n '/^defaults:/,/^[a-z]/{/^  [A-Z_]*:/s/^  //p}' "$ROOT/installer/modules/grubcfg.conf")
    params=$(sed -n 's/^kernel_params: *\[\(.*\)\]/\1/p' "$ROOT/installer/modules/grubcfg.conf" | tr -d '",')
    sed -i '/^#\?GRUB_CMDLINE_LINUX_DEFAULT=/d; /^#\?GRUB_DISABLE_OS_PROBER=/d' "$g"
    echo "GRUB_CMDLINE_LINUX_DEFAULT=\"$params console=tty0 console=ttyS0,115200 loglevel=6\"" >> "$g"   # loglevel: kernel errors reach the serial log
    echo 'GRUB_DISABLE_OS_PROBER="true"' >> "$g"
    # GRUB on the serial port too, so a GRUB error ends the test instead of timing it out.
    sed -i '/^GRUB_TERMINAL/d' "$g"
    printf '%s\n' 'GRUB_TERMINAL_INPUT="console serial"' 'GRUB_TERMINAL_OUTPUT="gfxterm serial"' \
        'GRUB_SERIAL_COMMAND="serial --unit=0 --speed=115200"' >> "$g"

    log "bootloader: grub-install (removable path) + grub-mkconfig"
    # The test's loop devices are bare partitions, so grub-install sees no partition table and
    # would leave part_gpt out of the core image (a real install on /dev/sdX2 gets it on its own).
    in_target grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=cove --removable --no-nvram \
        --modules="part_gpt btrfs"
    # No udev in a container, and arch-chroot mounts devtmpfs on the target's /dev: make the
    # /dev/disk/by-uuid links grub-btrfs mounts by (a real install has them) from inside the
    # chroot. devtmpfs is one instance, so they last until removed after the snapshot step.
    links="mkdir -p /dev/disk/by-uuid"
    for dev in "$loop_esp" "$loop_root"; do
        links+="; ln -sf ../../${dev#/dev/} /dev/disk/by-uuid/$(blkid -s UUID -o value "$dev")"
    done
    in_target sh -c "$links"
    in_target grub-mkconfig -o /boot/grub/grub.cfg 2>&1 | tail -3
    grep -m1 -E '^\s*linux\s' "$T/boot/grub/grub.cfg" | sed 's/^\s*/    grub.cfg: /' || true
    sed 's/^/    fstab: /' "$T/etc/fstab"

    log "test-only: report unit on ttyS1"
    cat > "$T/usr/local/bin/cove-install-report" <<'EOF'
#!/bin/bash
# Test image only (scripts/install-test.sh): reports on the second serial port.
exec >/dev/ttyS1 2>&1
sleep 15
ok=1
check() { if "$@"; then echo "ok   $*"; else echo "FAIL $*"; ok=0; fi; }
echo "== kernel $(uname -r), root $(findmnt -no SOURCE,FSROOT /)"
echo "== failed units"; systemctl --failed --no-legend --plain
echo "== snapshots"; snapper --no-dbus -c root list --disable-used-space
echo "== boot files"; ls -l /boot; lsattr -d /boot
check systemctl is-active -q sddm.service
check test "$(findmnt -no FSROOT /)" = /@
for m in /home /.snapshots /var/log /var/cache /boot/efi; do check findmnt -n "$m"; done
check systemctl is-enabled -q cove-update-download.timer
check test "$(systemctl is-enabled sshd.service 2>&1)" = disabled
fresh() { snapper --no-dbus -c root list --disable-used-space --columns description | grep -q "Fresh install"; }
check fresh
check test ! -e /usr/lib/cove/installer
check test -s /usr/lib/udev/rules.d/60-cove-ioschedulers.rules
if ((ok)); then echo "COVE-INSTALL: PASS"; else echo "COVE-INSTALL: FAIL"; fi
EOF
    chmod 755 "$T/usr/local/bin/cove-install-report"
    cat > "$T/etc/systemd/system/cove-install-report.service" <<'EOF'
[Unit]
Description=Cove install test report (test image only)
After=graphical.target
[Service]
Type=oneshot
ExecStart=/usr/local/bin/cove-install-report
[Install]
WantedBy=graphical.target
EOF
    in_target systemctl enable cove-install-report.service >/dev/null 2>&1

    log "shellprocess@snapshot: cove-target-snapshot"
    # (on the live side, as in the installer; the copy in the target left with cove-installer)
    "$ROOT/installer/scripts/cove-target-snapshot" "$T"
    in_target find /dev/disk/by-uuid -lname '../../loop*' -delete

    log "kernel files on /boot"
    ls -l "$T/boot"; lsattr -d "$T/boot" || true
    sync
    cleanup_disk; trap - EXIT
    log "disk ready: $DISK"
}

if [[ ${1:-} == --build-disk ]]; then
    build_disk "${2:?iso}"
    exit 0
fi

# ---------------------------------------------------------------------------- host side
ISO="${ISO:-$(latest_iso "$ROOT")}"
ENGINE="${ENGINE:-$(command -v podman || command -v docker)}"
source "$ROOT/cove.conf"
IMAGE="${IMAGE:-cove-builder:${ARCH_SNAPSHOT//\//}}"
mkdir -p "$DIR"
rm -f "$DIR"/{serial,report}.log "$DIR/screen.ppm"

log "building the installed disk in $IMAGE (log: $DIR/disk-build.log)"
if ! "$ENGINE" run --rm --privileged --security-opt label=disable -v "$ROOT:/cove" \
        --entrypoint /cove/scripts/install-test.sh "$IMAGE" --build-disk "/cove/${ISO#"$ROOT"/}" 2>&1 |
        tee "$DIR/disk-build.log"; then
    log "INSTALL TEST FAILED while building the disk"
    exit 1
fi
[[ -O $DISK ]] || sudo chown "$(id -u):$(id -g)" "$DISK" 2>/dev/null || true

find_ovmf
cp "$OVMF_VARS_TEMPLATE" "$DIR/vars.fd"
KVM="$(kvm_args)"
if [[ $KVM == *enable-kvm* ]]; then TIMEOUT="${TIMEOUT:-600}"; else TIMEOUT="${TIMEOUT:-2400}"; fi
LOG="$DIR/serial.log"; REPORT="$DIR/report.log"; MON="$DIR/monitor.sock"

log "booting the installed system (timeout ${TIMEOUT}s)"
# shellcheck disable=SC2086
qemu-system-x86_64 \
    -machine q35 $KVM -smp 4 -m 6G \
    -drive if=pflash,format=raw,readonly=on,file="$OVMF_CODE" \
    -drive if=pflash,format=raw,file="$DIR/vars.fd" \
    -drive file="$DISK",format=raw,if=virtio \
    -nic user,model=virtio-net-pci -device virtio-vga \
    -display none -serial file:"$LOG" -serial file:"$REPORT" -monitor unix:"$MON",server,nowait \
    -daemonize -pidfile "$DIR/qemu.pid"
cleanup() { [[ -f $DIR/qemu.pid ]] && kill "$(cat "$DIR/qemu.pid")" 2>/dev/null || true; }
trap cleanup EXIT

result=TIMEOUT
for ((t = 0; t < TIMEOUT; t += 5)); do
    sleep 5
    if grep -q "COVE-INSTALL: PASS" "$REPORT" 2>/dev/null; then result=PASS; break; fi
    if grep -q "COVE-INSTALL: FAIL" "$REPORT" 2>/dev/null; then result=FAIL; break; fi
    if grep -qE "Kernel panic|emergency mode|premature end of file|you need to load the kernel first" "$LOG" 2>/dev/null; then result=FAIL; break; fi
done

python3 - "$MON" "screendump $DIR/screen.ppm" <<'PY' || true
import socket, sys, time
s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); time.sleep(0.3)
s.recv(4096); s.sendall((sys.argv[2] + "\n").encode()); time.sleep(1.5); s.close()
PY
cat "$REPORT" 2>/dev/null || true
if [[ $result == PASS ]]; then
    log "INSTALL TEST PASSED after ~${t}s"
    exit 0
fi
log "INSTALL TEST $result — last 60 serial lines:"
tail -n 60 "$LOG"
exit 1
