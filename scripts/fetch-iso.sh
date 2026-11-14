#!/bin/bash
# fetch-iso.sh <dest.iso>
# The SliTaz cooking x86_64 core ISO everything starts from: the user's copy,
# uploaded as a release asset of this repo (tag "slitaz-base"), else the
# official mirror. Its sha256 is pinned in config/slitaz-iso.sha256.
. "$(dirname "$0")/common.sh"
dest=$1
name=slitaz-core-x86_64-cooking.iso
want=$(awk '{print $1}' "$REPO/config/slitaz-iso.sha256")

if [ -s "$dest" ] && [ "$(sha256sum "$dest" | cut -d' ' -f1)" = "$want" ]; then
	log "ISO already present: $dest"; exit 0
fi
mkdir -p "$(dirname "$dest")"
if [ -n "${GH_TOKEN:-}" ] && gh release download slitaz-base --pattern "$name" \
		--output "$dest" --clobber 2>/dev/null; then
	log "ISO from release asset slitaz-base/$name"
else
	log "ISO from $MIRROR/iso/$name"
	curl -fL --retry 3 -o "$dest" "$MIRROR/iso/$name"
fi
got=$(sha256sum "$dest" | cut -d' ' -f1)
echo "sha256 $got"
if [ "$got" != "$want" ]; then
	if [ "${ALLOW_NEW_ISO:-0}" = 1 ]; then
		echo "WARNING: ISO differs from the pinned one ($want), ALLOW_NEW_ISO=1"
	else
		die "ISO sha256 $got does not match the pinned $want"
	fi
fi
