#!/usr/bin/env bash
# Upload what scripts/repo-prepare.sh staged to the "repo" release, which pacman on installed
# systems reads as the [cove] repo. Runs in CI after the smoke test passes; needs gh + GH_TOKEN.
#
# Order keeps the repo usable if a run stops halfway: packages first, then the databases that
# list them, then the fingerprints; superseded packages are deleted last.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PUB="${1:-$ROOT/build/publish}"
TAG=repo

if [[ ! -d $PUB/upload ]]; then
    echo "No package changes to publish."
    exit 0
fi

if ! gh release view "$TAG" >/dev/null 2>&1; then
    gh release create "$TAG" --latest=false --title "Cove packages" \
        --notes "Cove's package repo, read by pacman on installed Cove systems. Not a download: get Cove from a versioned release."
fi

cd "$PUB/upload"
shopt -s nullglob
pkgs=(*.pkg.tar.zst *.pkg.tar.zst.sig)
(( ${#pkgs[@]} )) && gh release upload "$TAG" "${pkgs[@]}" --clobber
gh release upload "$TAG" cove.db cove.db.sig cove.files cove.files.sig --clobber
gh release upload "$TAG" fingerprints.txt --clobber
echo "Published: ${pkgs[*]:-(database only)}"

while read -r asset; do
    [[ -n $asset ]] || continue
    gh release delete-asset "$TAG" "$asset" --yes 2>/dev/null && echo "Removed $asset" || true
done < "$PUB/delete"
