#!/bin/bash
# mk-tazpkg.sh <pkgdir> <outdir>
# Packs <pkgdir>/{receipt,fs/,description.txt} into a SliTaz .tazpkg:
# an outer cpio (newc) of receipt, files.list, md5sum, fs.cpio.lzma, where
# fs.cpio.lzma is the lzma'd cpio of fs/. Files are owned by root.
# MKTAZPKG_XZ=1: fs.cpio.xz with xz -T0 (all cores) instead; .lzma cannot be
# compressed in parallel. metier unpacks both (extract_pkg).
. "$(dirname "$0")/common.sh"
pkgdir=$(readlink -f "$1"); outdir=$(readlink -f "$2")
cd "$pkgdir"
[ -f receipt ] && [ -d fs ] || die "$pkgdir needs receipt and fs/"
eval "$(grep -E '^(PACKAGE|VERSION)=' receipt)"
unpacked=$(du -sk fs | cut -f1)
( cd fs && find . -mindepth 1 ! -type d | sed 's|^\.||' | LC_ALL=C sort ) > files.list
( cd fs && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 -r md5sum | sed 's|  \./|  /|' ) > md5sum
rm -f fs.cpio.lzma fs.cpio.xz
if [ "${MKTAZPKG_XZ:-0}" = 1 ]; then
	inner=fs.cpio.xz
	find fs -print | LC_ALL=C sort | cpio -o -H newc --quiet -R 0:0 | xz -T0 -9 --check=crc32 -c > $inner
else
	inner=fs.cpio.lzma
	find fs -print | LC_ALL=C sort | cpio -o -H newc --quiet -R 0:0 | xz --format=lzma -9 -c > $inner
fi
packed=$(( $(stat -c %s $inner) / 1024 ))
sed -i '/^PACKED_SIZE=/d;/^UNPACKED_SIZE=/d' receipt
sed -i "1a UNPACKED_SIZE=\"${unpacked}K\"" receipt
sed -i "1a PACKED_SIZE=\"${packed}K\"" receipt
members="receipt files.list md5sum"
[ -f description.txt ] && members="$members description.txt"
mkdir -p "$outdir"
pkg=$outdir/$PACKAGE-$VERSION-x86_64.tazpkg
printf '%s\n' $members fs.cpio.lzma | cpio -o -H newc --quiet -R 0:0 > "$pkg"
rm -f fs.cpio.lzma
echo "$pkg: $(du -h "$pkg" | cut -f1) packed, ${unpacked}K unpacked, $(wc -l < files.list) files"
