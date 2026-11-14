#!/bin/bash
# pkg-sst-firmware.sh - Braswell/Cherry Trail SST DSP firmware for the
# chtrt5650 sound card (intel/fw_sst_22a8.bin). No SliTaz cooking package
# ships it, so it is taken from upstream linux-firmware (kernel.org) and
# packed as the local package "firmware-intel-sst".
. "$(dirname "$0")/common.sh"
prepare_work
P=$WORK/pkg/firmware-intel-sst
base=https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain
rm -rf "$P"; mkdir -p "$P/fs/lib/firmware/intel" "$P/fs/usr/share/licenses" "$OUT/pkgs" "$OUT/reports"
curl -fL --retry 3 -o "$P/fs/lib/firmware/intel/fw_sst_22a8.bin" "$base/intel/fw_sst_22a8.bin"
curl -fL --retry 3 -o "$P/fs/usr/share/licenses/LICENCE.fw_sst_0f28" "$base/LICENSES/LICENCE.fw_sst_0f28"
size=$(stat -c %s "$P/fs/lib/firmware/intel/fw_sst_22a8.bin")
[ "$size" -gt 100000 ] || die "fw_sst_22a8.bin looks wrong ($size bytes)"
sha=$(sha256sum "$P/fs/lib/firmware/intel/fw_sst_22a8.bin" | cut -d' ' -f1)
echo "fw_sst_22a8.bin $size bytes sha256=$sha" | tee "$OUT/reports/sst-firmware.txt"
cat > "$P/receipt" <<EOF
# SliTaz package receipt v2.

PACKAGE="firmware-intel-sst"
VERSION="$(date -u +%Y%m%d)"
CATEGORY="non-free"
SHORT_DESC="Intel SST firmware for Baytrail/Braswell audio (fw_sst_22a8.bin), from linux-firmware."
MAINTAINER="agu"
LICENSE="other"
WEB_SITE="https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git"
DEPENDS=""
EOF
"$REPO/scripts/mk-tazpkg.sh" "$P" "$OUT/pkgs"
