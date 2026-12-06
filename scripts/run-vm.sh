#!/usr/bin/env bash
# Boot Cove in QEMU/KVM with UEFI (OVMF): 4 vCPUs, 6 GB RAM, 40 GB virtio disk,
# virtio-gpu with OpenGL, user-mode networking.
#
#   scripts/run-vm.sh             boot the newest ISO in out/ (the disk is kept between runs)
#   scripts/run-vm.sh --fresh     wipe the VM disk + UEFI vars first (clean install test)
#   scripts/run-vm.sh --disk      boot the installed system only (no ISO attached)
#   scripts/run-vm.sh --no-gl     plain virtio-gpu (hosts without working virgl)
#   ISO=path/to.iso scripts/run-vm.sh
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/ovmf.sh"

FRESH=0; ATTACH_ISO=1; GL=1
for arg in "$@"; do
    case $arg in
        --fresh) FRESH=1 ;;
        --disk) ATTACH_ISO=0 ;;
        --no-gl) GL=0 ;;
        -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
        *) echo "unknown option: $arg" >&2; exit 2 ;;
    esac
done

VM="$ROOT/build/vm"
DISK="$VM/disk.qcow2"
VARS="$VM/OVMF_VARS.fd"
mkdir -p "$VM"
find_ovmf

if (( FRESH )); then
    echo "==> --fresh: wiping VM disk and UEFI variables"
    rm -f "$DISK" "$VARS"
fi
[[ -f $DISK ]] || qemu-img create -q -f qcow2 "$DISK" 40G
[[ -f $VARS ]] || cp "$OVMF_VARS_TEMPLATE" "$VARS"

args=(
    -name "Cove" -machine q35 $(kvm_args) -smp 4 -m 6G
    -drive if=pflash,format=raw,readonly=on,file="$OVMF_CODE"
    -drive if=pflash,format=raw,file="$VARS"
    -drive if=none,id=hd,file="$DISK",format=qcow2,discard=unmap
    -device virtio-blk-pci,drive=hd,bootindex=2
    -nic user,model=virtio-net-pci
    -device qemu-xhci -device usb-tablet
    -device virtio-rng-pci
    -device intel-hda -device hda-duplex
)
if (( ATTACH_ISO )); then
    ISO="${ISO:-$(latest_iso "$ROOT")}"
    echo "==> ISO: $ISO"
    args+=(-drive if=none,id=cd,media=cdrom,readonly=on,file="$ISO" -device ide-cd,drive=cd,bootindex=1)
fi
if (( GL )); then
    args+=(-device virtio-vga-gl -display gtk,gl=on)
else
    args+=(-device virtio-vga -display gtk)
fi

exec qemu-system-x86_64 "${args[@]}"
