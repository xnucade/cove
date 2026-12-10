#!/usr/bin/env bash
# Prepare an update of the published [cove] repo (the "repo" release on GitHub) from a build.
#
#   scripts/repo-prepare.sh <built repo dir> <publish dir>
#
# Runs inside the builder container (needs repo-add, gpg, bsdtar, curl), from scripts/build.sh,
# with the armoured private signing key in COVE_SIGN_KEY. For every built package it compares a
# fingerprint of its contents (files and metadata, without version or build date) with the
# published one:
#   - unchanged: the published package replaces the fresh build in <built repo dir>, so the ISO
#     carries exactly the file installed systems already have;
#   - changed or new: it is signed and staged for upload.
# Published packages that are no longer built are dropped. The result, for
# scripts/repo-publish.sh to upload after the smoke test passes:
#   <publish dir>/upload/   files to upload (packages + .sig, cove.db/.files + .sig, fingerprints.txt)
#   <publish dir>/delete    asset names to delete afterwards (superseded packages)
# Nothing is staged when nothing changed.
set -euo pipefail
shopt -s nullglob

REPO="$1"
PUB="$2"
: "${COVE_SIGN_KEY:?armoured private key}"
: "${COVE_HOME_URL:?from cove.conf}"
URL="${COVE_HOME_URL}/releases/download/repo"

log() { printf '    %s\n' "$*"; }

rm -rf "$PUB"
mkdir -p "$PUB/upload" "$PUB/old"
: > "$PUB/delete"

GNUPGHOME="$(mktemp -d)"
export GNUPGHOME
trap 'rm -rf "$GNUPGHOME"' EXIT
gpg --batch --quiet --import <<<"$COVE_SIGN_KEY"
KEY="$(gpg --batch --list-secret-keys --with-colons | awk -F: '/^fpr/ { print $10; exit }')"
[[ -n $KEY ]] || { echo "repo-prepare: COVE_SIGN_KEY holds no secret key" >&2; exit 1; }

# A package's contents without its version, build date and packager.
fingerprint() {
    {
        bsdtar -xOf "$1" .PKGINFO | grep -vE '^(#|pkgver = |builddate = |packager = )'
        bsdtar -xOf "$1" .MTREE | gzip -dc | grep -vE '^\./\.(PKGINFO|BUILDINFO) ' | sed -E 's/ time=[0-9.]+//'
    } | sha256sum | cut -d' ' -f1
}
pkgname() { bsdtar -xOf "$1" .PKGINFO | sed -n 's/^pkgname = //p'; }

# The published repo, if there is one yet.
declare -A old_fp=() old_file=()
if curl -fsL --retry 3 -o "$PUB/old/cove.db.tar.gz" "$URL/cove.db"; then
    curl -fsL --retry 3 -o "$PUB/old/cove.files.tar.gz" "$URL/cove.files" || rm -f "$PUB/old/cove.files.tar.gz"
    curl -fsL --retry 3 -o "$PUB/old/fingerprints.txt" "$URL/fingerprints.txt" || : > "$PUB/old/fingerprints.txt"
    while read -r name fp; do old_fp[$name]=$fp; done < "$PUB/old/fingerprints.txt"
    mkdir "$PUB/old/db"
    bsdtar -xf "$PUB/old/cove.db.tar.gz" -C "$PUB/old/db"
    for desc in "$PUB"/old/db/*/desc; do
        name="$(awk '/^%NAME%$/ { getline; print; exit }' "$desc")"
        old_file[$name]="$(awk '/^%FILENAME%$/ { getline; print; exit }' "$desc")"
    done
    log "published repo: ${#old_file[@]} packages"
else
    rm -f "$PUB/old/cove.db.tar.gz"
    log "no published repo yet: publishing everything"
fi

db="$PUB/repo/cove.db.tar.gz"
mkdir -p "$PUB/repo"
[[ -f $PUB/old/cove.db.tar.gz ]] && cp "$PUB/old/cove.db.tar.gz" "$db"
[[ -f $PUB/old/cove.files.tar.gz ]] && cp "$PUB/old/cove.files.tar.gz" "$PUB/repo/cove.files.tar.gz"

declare -A built=()
changed=()
: > "$PUB/fingerprints.txt"
for pkg in "$REPO"/*.pkg.tar.zst; do
    name="$(pkgname "$pkg")"
    fp="$(fingerprint "$pkg")"
    built[$name]=1
    echo "$name $fp" >> "$PUB/fingerprints.txt"
    published="${old_file[$name]:-}"
    if [[ -n $published && ${old_fp[$name]:-} == "$fp" ]]; then
        # Same contents: ship the published file in the ISO too (falls back to publishing the new
        # build if it can't be fetched).
        if curl -fsSL --retry 3 -o "$PUB/old/$published" "$URL/$published"; then
            rm -f "$pkg"
            mv "$PUB/old/$published" "$REPO/"
            continue
        fi
        log "$name: could not fetch $published, publishing the new build"
    fi
    log "$name: ${published:+$published -> }$(basename "$pkg")"
    # The signature sits beside the staged copy, where repo-add picks it up for the database. (The
    # ISO's local repo stays unsigned: the build's keyring doesn't have Cove's key.)
    staged="$PUB/upload/$(basename "$pkg")"
    cp "$pkg" "$staged"
    gpg --batch --yes --quiet -u "$KEY" --detach-sign --no-armor -o "$staged.sig" "$staged"
    changed+=("$staged")
    [[ -n $published && $published != "$(basename "$pkg")" ]] && printf '%s\n%s.sig\n' "$published" "$published" >> "$PUB/delete"
done

removed=()
for name in "${!old_file[@]}"; do
    [[ -n ${built[$name]:-} ]] && continue
    removed+=("$name")
    printf '%s\n%s.sig\n' "${old_file[$name]}" "${old_file[$name]}" >> "$PUB/delete"
    log "$name: no longer built, removing"
done

# The ISO's local repo now holds the published files for unchanged packages.
rm -f "$REPO"/cove.{db,files}*
repo-add --quiet "$REPO/cove.db.tar.gz" "$REPO"/*.pkg.tar.zst

if (( ${#changed[@]} == 0 && ${#removed[@]} == 0 )); then
    log "nothing changed since the published repo"
    rm -rf "$PUB/upload" "$PUB/delete"
    exit 0
fi

(( ${#removed[@]} )) && [[ -f $db ]] && repo-remove --quiet --sign --key "$KEY" "$db" "${removed[@]}"
(( ${#changed[@]} )) && repo-add --quiet --sign --key "$KEY" "$db" "${changed[@]}"
for f in db files; do
    cp "$PUB/repo/cove.$f.tar.gz" "$PUB/upload/cove.$f"
    cp "$PUB/repo/cove.$f.tar.gz.sig" "$PUB/upload/cove.$f.sig"
done
cp "$PUB/fingerprints.txt" "$PUB/upload/"
log "staged ${#changed[@]} changed and ${#removed[@]} removed packages"
