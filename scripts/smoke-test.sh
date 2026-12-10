#!/usr/bin/env bash
# Headless boot test for the live ISO. Passes when the serial console shows the live
# session reached graphical.target AND plasmashell is running for the autologin user.
#
# The kernel is booted directly from the ISO (same kernel, initramfs and squashfs as a
# normal boot) so we can add console=ttyS0 and pull in cove-smoke-report.service without
# changing the user-facing boot menu.
#
#   scripts/smoke-test.sh                 newest ISO in out/
#   ISO=path TIMEOUT=900 scripts/smoke-test.sh
# Artifacts: build/smoke/serial.log (boot), report.log (verdict), screen.ppm
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/ovmf.sh"

ISO="${ISO:-$(latest_iso "$ROOT")}"
SMOKE="$ROOT/build/smoke"
LOG="$SMOKE/serial.log"       # ttyS0: kernel + systemd boot log
REPORT="$SMOKE/report.log"    # ttyS1: cove-smoke-report verdict + diagnostics
MON="$SMOKE/monitor.sock"
rm -rf "$SMOKE"; mkdir -p "$SMOKE"
find_ovmf
cp "$OVMF_VARS_TEMPLATE" "$SMOKE/vars.fd"

KVM="$(kvm_args)"
if [[ $KVM == *enable-kvm* ]]; then TIMEOUT="${TIMEOUT:-600}"; else TIMEOUT="${TIMEOUT:-2400}"; fi

echo "==> Extracting kernel + initramfs from $(basename "$ISO")"
extract() {  # extract <path-in-iso> <dest>
    if command -v xorriso >/dev/null; then
        xorriso -osirrox on -indev "$ISO" -extract "$1" "$2" >/dev/null 2>&1
    elif command -v bsdtar >/dev/null; then
        bsdtar -xOf "$ISO" "${1#/}" > "$2"
    else
        echo "need xorriso or bsdtar" >&2; exit 2
    fi
}
extract /cove/boot/x86_64/vmlinuz-linux "$SMOKE/vmlinuz"
extract /cove/boot/x86_64/initramfs-linux.img "$SMOKE/initramfs.img"

echo "==> Booting (timeout ${TIMEOUT}s), serial log: $LOG"
# shellcheck disable=SC2086
qemu-system-x86_64 \
    -machine q35 $KVM -smp 4 -m 6G \
    -drive if=pflash,format=raw,readonly=on,file="$OVMF_CODE" \
    -drive if=pflash,format=raw,file="$SMOKE/vars.fd" \
    -drive if=none,id=cd,media=cdrom,readonly=on,file="$ISO" -device ide-cd,drive=cd \
    -kernel "$SMOKE/vmlinuz" -initrd "$SMOKE/initramfs.img" \
    -append "archisobasedir=cove archisodevice=/dev/sr0 console=tty0 console=ttyS0,115200 systemd.show_status=1 systemd.wants=cove-smoke-report.service" \
    -nic user,model=virtio-net-pci -device virtio-vga \
    -display none -serial file:"$LOG" -serial file:"$REPORT" -monitor unix:"$MON",server,nowait \
    -daemonize -pidfile "$SMOKE/qemu.pid"

cleanup() { [[ -f $SMOKE/qemu.pid ]] && kill "$(cat "$SMOKE/qemu.pid")" 2>/dev/null || true; }
trap cleanup EXIT

monitor() {  # send a command to the QEMU monitor
    python3 - "$MON" "$1" <<'PY'
import socket, sys, time
s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); time.sleep(0.3)
s.recv(4096); s.sendall((sys.argv[2] + "\n").encode()); time.sleep(1.5); s.close()
PY
}

result=TIMEOUT
for ((t = 0; t < TIMEOUT; t += 5)); do
    sleep 5
    if grep -q "COVE-SMOKE: PASS" "$REPORT" 2>/dev/null; then result=PASS; break; fi
    if grep -q "COVE-SMOKE: FAIL" "$REPORT" 2>/dev/null; then result=FAIL; break; fi
    if grep -qE "Kernel panic|emergency mode|Failed to start .*Switch Root" "$LOG" 2>/dev/null; then result=FAIL; break; fi
done

monitor "sendkey shift" || true; sleep 3; monitor "screendump $SMOKE/screen.ppm" || true
echo "==> graphical.target: $(grep -c 'Reached target.*Graphical Interface' "$LOG" || true) hit(s)"
cat "$REPORT" 2>/dev/null || true
if [[ $result == PASS ]]; then
    echo "==> SMOKE TEST PASSED after ~${t}s"
    exit 0
fi
echo "==> SMOKE TEST $result — last 60 serial lines:"
tail -n 60 "$LOG"
exit 1
