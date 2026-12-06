#!/usr/bin/env bash
# Brand the image as Cove while keeping ID=fedora so tooling (dnf, anaconda, bootc) still works.
set -euo pipefail

OS_RELEASE=/usr/lib/os-release
FEDORA_VERSION="$(. "$OS_RELEASE" && echo "$VERSION_ID")"

sed -i \
  -e 's/^NAME=.*/NAME="Cove"/' \
  -e "s/^PRETTY_NAME=.*/PRETTY_NAME=\"Cove (Fedora ${FEDORA_VERSION} base)\"/" \
  -e 's/^LOGO=.*/LOGO=cove-logo/' \
  "$OS_RELEASE"

grep -q '^DEFAULT_HOSTNAME=' "$OS_RELEASE" \
  && sed -i 's/^DEFAULT_HOSTNAME=.*/DEFAULT_HOSTNAME="cove"/' "$OS_RELEASE" \
  || echo 'DEFAULT_HOSTNAME="cove"' >> "$OS_RELEASE"

# Logo for os-release LOGO= lookups (icon theme name) and KDE's About page.
install -Dm644 /usr/share/pixmaps/cove-logo.svg /usr/share/icons/hicolor/scalable/apps/cove-logo.svg
