#!/bin/bash
# kernel-update.sh - kernel-only update for an existing agu install:
# $OUT/kernel-update/{linux-agu-*.tazpkg, agu-kernel-update, SHA256SUMS, README.txt}
. "$(dirname "$0")/common.sh"
U=$OUT/kernel-update
rm -rf "$U"; mkdir -p "$U"
pkg=$(ls "$OUT"/pkgs/linux-agu-*.tazpkg)
cp "$pkg" "$U/"
cat > "$U/agu-kernel-update" <<'EOF'
#!/bin/sh
# agu-kernel-update [linux-agu-*.tazpkg]: replace the kernel and its modules
# of an installed agu with the ones in the package (same release name
# 6.12.115-cv-slitaz, so GRUB's entry stays valid). Run as root.
set -e
cd "$(dirname "$0")"
pkg=${1:-$(ls linux-agu-*.tazpkg | head -n1)}
[ "$(id -u)" = 0 ] || exec doas "$0" "$@"
[ -f "$pkg" ] || { echo "no linux-agu package here"; exit 1; }
if [ -f SHA256SUMS ]; then
	grep " ${pkg##*/}\$" SHA256SUMS | sha256sum -c - || { echo "checksum mismatch"; exit 1; }
fi
grep -q 'root=/dev/null' /proc/cmdline && { echo "this is the live system: update an installed agu"; exit 1; }
K=6.12.115-cv-slitaz
cp -f /boot/vmlinuz-$K /boot/vmlinuz-$K.prev
echo "previous kernel kept as /boot/vmlinuz-$K.prev"
if ! tazpkg install "$pkg" --forced; then
	echo "tazpkg failed, unpacking directly"
	t=$(mktemp -d)
	( cd "$t" && cpio -idm < "$OLDPWD/$pkg" && unlzma < fs.cpio.lzma | cpio -idm )
	cp -a "$t"/fs/. /
	rm -rf "$t"
fi
depmod -a $K
sync
cmp -s /boot/vmlinuz-$K /boot/vmlinuz-$K.prev && echo "note: kernel image unchanged"
grep -q "vmlinuz-$K " /boot/grub/grub.cfg && echo "GRUB entry: vmlinuz-$K (unchanged)"
echo "done: reboot to use the new kernel"
EOF
chmod 755 "$U/agu-kernel-update"
( cd "$U" && sha256sum "$(basename "$pkg")" agu-kernel-update > SHA256SUMS )
cat > "$U/README.txt" <<EOF
agu kernel-only update: Linux $KREL (kernel + its modules, nothing else).
Required options: $(grep -c '^CONFIG_' "$REPO/config/kernel-required.config") (see config/kernel-required.config).

On the installed agu (copy this folder to it, e.g. on a USB stick):
  doas sh ./agu-kernel-update
  reboot
The old kernel image stays as /boot/vmlinuz-$KREL.prev. If the new one does
not boot, start the agu USB key, mount the eMMC root partition and copy it back.
EOF
cat "$U/SHA256SUMS"; du -sh "$U"
