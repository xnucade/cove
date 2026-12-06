# shellcheck shell=bash
# Locate OVMF (UEFI firmware for QEMU) across distros. Sets OVMF_CODE / OVMF_VARS_TEMPLATE.
find_ovmf() {
    local code vars
    for pair in \
        /usr/share/edk2/x64/OVMF_CODE.4m.fd:/usr/share/edk2/x64/OVMF_VARS.4m.fd \
        /usr/share/edk2/ovmf/OVMF_CODE.fd:/usr/share/edk2/ovmf/OVMF_VARS.fd \
        /usr/share/OVMF/OVMF_CODE_4M.fd:/usr/share/OVMF/OVMF_VARS_4M.fd \
        /usr/share/OVMF/OVMF_CODE.fd:/usr/share/OVMF/OVMF_VARS.fd \
        /usr/share/qemu/edk2-x86_64-code.fd:/usr/share/qemu/edk2-i386-vars.fd; do
        code=${pair%%:*}; vars=${pair#*:}
        if [[ -f $code && -f $vars ]]; then
            OVMF_CODE=$code; OVMF_VARS_TEMPLATE=$vars; return 0
        fi
    done
    echo "OVMF not found. Install it: Arch 'edk2-ovmf', Fedora 'edk2-ovmf', Debian/Ubuntu 'ovmf'." >&2
    return 1
}

latest_iso() {
    local root=$1 iso
    iso=$(ls -t "$root"/out/cove-*-x86_64.iso 2>/dev/null | head -1)
    [[ -n $iso ]] || { echo "No ISO in $root/out — run 'make iso' first (or set ISO=path)." >&2; return 1; }
    echo "$iso"
}

kvm_args() {
    if [[ -r /dev/kvm && -w /dev/kvm ]]; then
        echo "-enable-kvm -cpu host"
    else
        echo "WARNING: /dev/kvm not usable — falling back to TCG emulation (very slow)." >&2
        echo "-cpu max"
    fi
}
