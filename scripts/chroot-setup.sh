#!/bin/bash
# chroot-setup.sh <slitaz.iso>
# A SliTaz cooking x86_64 chroot made from the ISO's own rootfs, with the
# tools metier needs installed by tazpkg from SliTaz's mirror.
. "$(dirname "$0")/common.sh"
iso=$(readlink -f "$1")
prepare_work
CH=$WORK/chroot
mkdir -p "$OUT/logs"

"$REPO/scripts/chroot-umount.sh" || true
sudo rm -rf "$CH"
mkdir -p "$CH"
log "Extracting the SliTaz rootfs from $iso"
xorriso -osirrox on -indev "$iso" -extract /boot/rootfs.gz "$WORK/rootfs.gz" 2>/dev/null
python3 -I "$REPO/scripts/host/unlzma-multi.py" "$WORK/rootfs.gz" | \
	( cd "$CH" && sudo cpio -idm --quiet --no-absolute-filenames )
rm -f "$WORK/rootfs.gz"
[ -x "$CH/bin/busybox" ] && [ -x "$CH/usr/bin/tazpkg" ] || die "rootfs incomplete"
cat "$CH/etc/slitaz-release"; ls "$CH/lib/modules"

log "Mounting /dev /proc /sys, DNS"
sudo mount --rbind /dev "$CH/dev"; sudo mount --make-rslave "$CH/dev"
sudo mount -t proc proc "$CH/proc"
sudo mount -t sysfs sysfs "$CH/sys"
sudo mount -t tmpfs tmpfs "$CH/tmp"
resolv=/etc/resolv.conf
[ -s /run/systemd/resolve/resolv.conf ] && resolv=/run/systemd/resolve/resolv.conf
sudo rm -f "$CH/etc/resolv.conf"
sudo cp "$resolv" "$CH/etc/resolv.conf"

log "Installing metier (SliTaz's live ISO builder) and its tools with tazpkg"
sudo chroot "$CH" /bin/sh -c '
	export PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root LANG=C LC_ALL=C
	echo "https://mirror.slitaz.org/x86_64/cooking/packages/" > /var/lib/tazpkg/mirror
	tazpkg recharge || {
		echo "https recharge failed, trying http"
		echo "http://mirror.slitaz.org/x86_64/cooking/packages/" > /var/lib/tazpkg/mirror
		tazpkg recharge
	} || exit 1
	for p in metier libisoburn mtools xz cpio curl util-linux-getopt; do
		if [ -d /var/lib/tazpkg/installed/$p ]; then echo "$p: installed"; continue; fi
		tazpkg get-install $p </dev/null || exit 1
	done
	echo; metier version; xorriso -version 2>&1 | head -n1; mformat --version | head -n1
	xz --version | head -n1; cpio --version | head -n1; curl --version | head -n1
' 2>&1 | tee "$OUT/logs/chroot-setup.log"
[ "${PIPESTATUS[0]}" = 0 ] || die "chroot tool installation failed"
