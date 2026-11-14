#!/bin/bash
# pkg-kernel.sh  - turn $OUT/kernel into the local package linux-agu
# (kernel + modules for the ISO) and modules-extra tarball (the rest).
# linux-agu PROVIDEs linux-lts, so no stock kernel module package is pulled.
. "$(dirname "$0")/common.sh"
prepare_work
K=$OUT/kernel
P=$WORK/pkg/linux-agu
rm -rf "$P" "$WORK/modextra"
mkdir -p "$P/fs/boot" "$OUT/pkgs" "$OUT/reports"

log "Unpacking modules built from our tree"
tar -C "$P/fs" -xf "$K/modules-$KREL.tar"
[ "$(ls "$P/fs/lib/modules")" = "$KREL" ] || die "unexpected module dirs: $(ls "$P/fs/lib/modules")"
cp "$K/vmlinuz-$KREL" "$P/fs/boot/vmlinuz-$KREL"

log "Selecting the ISO module set"
[ -s "$WORK/files.list" ] || curl -fsSL "$MIRROR/packages/files.list.lzma" | xz -dc --format=lzma > "$WORK/files.list"
python3 -I "$REPO/scripts/host/select-modules.py" "$P/fs/lib/modules/$KREL" "$WORK/files.list" \
	"$WORK/modextra/lib/modules/$KREL" "$OUT/reports/kernel-modules.txt"
depmod -b "$P/fs" -a "$KREL"
tar -C "$WORK/modextra" -cJf "$OUT/modules-extra-$KREL.tar.xz" lib
echo "modules-extra: $(du -h "$OUT/modules-extra-$KREL.tar.xz" | cut -f1) (install: tar -C / -xJf ...; depmod -a $KREL)"

cat > "$P/receipt" <<EOF
# SliTaz package receipt v2.

PACKAGE="linux-agu"
VERSION="$KVER"
CATEGORY="base-system"
SHORT_DESC="Linux $KREL for the Samsung Chromebook 3 (CELES): Cherryview pinctrl, eMMC, I2C built in."
MAINTAINER="agu"
LICENSE="GPL2"
WEB_SITE="https://github.com/gregkh/linux/tree/$KTAG"
DEPENDS="kmod"
PROVIDE="linux-lts linux"

post_install()
{
	chroot "\$1/" depmod -a $KREL
}
EOF
"$REPO/scripts/mk-tazpkg.sh" "$P" "$OUT/pkgs"
