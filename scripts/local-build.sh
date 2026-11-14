#!/bin/bash
# local-build.sh <linux-agu-*.tazpkg>  - the iso + test stages on a local
# Linux (e.g. WSL Ubuntu 24.04), run as root, with an already built kernel
# package (the kernel-update artifact of a CI run). Same scripts as CI.
. "$(dirname "$0")/common.sh"
kpkg=$(readlink -f "$1")
[ "$(id -u)" = 0 ] || die "run as root (wsl -u root)"
case "$REPO" in /mnt/*) die "clone the repo inside the Linux filesystem, not under $REPO" ;; esac
start=$(date +%s)
t() { echo "[$(( ($(date +%s) - start) / 60 )) min] $*"; }

t "host tools"
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq cpio xz-utils xorriso python3 kmod curl unzip zstd \
	binutils file qemu-system-x86 qemu-utils ovmf ca-certificates >/dev/null

iso=$WORK/slitaz.iso
prepare_work
"$REPO/scripts/fetch-iso.sh" "$iso"
mkdir -p "$OUT/pkgs"
cp "$kpkg" "$OUT/pkgs/"
t "local packages"
"$REPO/scripts/pkg-sst-firmware.sh"
"$REPO/scripts/pkg-librewolf.sh"
t "SliTaz chroot"
"$REPO/scripts/chroot-setup.sh" "$iso"
t "metier build"
"$REPO/scripts/build-iso.sh" || { "$REPO/scripts/chroot-umount.sh"; exit 1; }
"$REPO/scripts/chroot-umount.sh"
"$REPO/scripts/kernel-update.sh"
t "QEMU tests"
"$REPO/scripts/qemu-test.sh" "$OUT/agu-x86_64.iso"
t "done"
