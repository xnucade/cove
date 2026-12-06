#!/usr/bin/env bash
# shellcheck disable=SC2034
# Cove archiso profile. COVE_* come from cove.conf (exported by scripts/build.sh).

iso_name="cove"
iso_label="COVE_${COVE_VERSION//./}"
iso_publisher="Cove <${COVE_HOME_URL}>"
iso_application="Cove Live/Install Medium"
iso_version="${COVE_VERSION}"
install_dir="cove"
buildmodes=('iso')
bootmodes=('uefi.grub')   # UEFI only for v1
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'xz' '-Xbcj' 'x86' '-b' '1M' '-Xdict-size' '1M')
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/etc/sudoers.d"]="0:0:750"
  ["/etc/sudoers.d/10-cove-live"]="0:0:440"
  ["/usr/local/bin/cove-smoke-report"]="0:0:755"
)
