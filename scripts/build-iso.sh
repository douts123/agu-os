#!/bin/bash
# build-iso.sh - inside the SliTaz chroot (chroot-setup.sh): metier builds
# the agu flavor from SliTaz cooking packages + the local packages in
# $OUT/pkgs (linux-agu, librewolf, firmware-intel-sst). Output:
# $OUT/agu-x86_64.iso (+ .sha256, .pkgs).
. "$(dirname "$0")/common.sh"
CH=$WORK/chroot
B=$CH/home/slitaz
[ -x "$CH/usr/bin/metier" ] || die "run chroot-setup.sh first"
mkdir -p "$OUT/logs" "$OUT/reports"

log "Workspace /home/slitaz in the chroot"
sudo rm -rf "$B/repos/flavors/agu" "$B/x86_64/packages" "$B/x86_64/distro"
sudo mkdir -p "$B/repos/flavors" "$B/x86_64/packages" "$B/iso"
sudo cp "$OUT"/pkgs/*.tazpkg "$B/x86_64/packages/"
ls -la "$B/x86_64/packages"
sudo cp -r "$REPO/flavor/agu" "$B/repos/flavors/agu"
# git on Windows loses exec bits: set them on the flavor scripts
sudo chmod 755 "$B/repos/flavors/agu/distro.sh" \
	"$B"/repos/flavors/agu/addfiles/usr/sbin/* \
	"$B"/repos/flavors/agu/addfiles/etc/init.d/* \
	"$B"/repos/flavors/agu/addfiles/etc/acpi/*.sh
sudo sh "$REPO/scripts/patch-metier.sh" "$CH" | tee "$OUT/logs/metier-grub.patch"

run() { sudo chroot "$CH" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root \
	LANG=C LC_ALL=C SLITAZ=/home/slitaz /bin/sh -c "$*"; }

log "metier check agu (package set, DEPENDS closure)"
run "metier check agu --arch x86_64" 2>&1 | tee "$OUT/logs/metier-check.log"
[ "${PIPESTATUS[0]}" = 0 ] || die "metier check failed"

log "metier build agu"
run "metier build agu --arch x86_64" 2>&1 | tee "$OUT/logs/metier-build.log"
[ "${PIPESTATUS[0]}" = 0 ] || die "metier build failed"

iso=$B/iso/slitaz-agu-x86_64-cooking.iso
[ -s "$iso" ] || die "no ISO produced"
sudo cp "$iso" "$OUT/agu-x86_64.iso"
sudo cp "${iso%.iso}.pkgs" "$OUT/agu-x86_64.pkgs"
sudo chown "$(id -u):$(id -g)" "$OUT/agu-x86_64.iso" "$OUT/agu-x86_64.pkgs"
( cd "$OUT" && sha256sum agu-x86_64.iso > agu-x86_64.iso.sha256 )
cat "$OUT/agu-x86_64.iso.sha256"
ls -la "$OUT/agu-x86_64.iso"

log "Size report"
sudo "$REPO/scripts/size-report.sh" "$B/x86_64/distro/agu" "$OUT/agu-x86_64.iso" | tee "$OUT/reports/size-report.txt"
