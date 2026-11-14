#!/bin/bash
# pkg-sst-firmware.sh - Braswell/Cherry Trail SST DSP firmware for the
# chtrt5650 sound card (intel/fw_sst_22a8.bin). No SliTaz cooking package
# ships it, so it is taken from upstream linux-firmware (kernel.org, or its
# official GitLab copy) and packed as the local package "firmware-intel-sst".
# The file is pinned by sha256.
. "$(dirname "$0")/common.sh"
prepare_work
P=$WORK/pkg/firmware-intel-sst
FW_SHA=5f79292e95e16f3cd708dbab0317951d17728cdeadaf3317f05003bd115213ee
SOURCES="https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain
https://gitlab.com/kernel-firmware/linux-firmware/-/raw/main"
rm -rf "$P"; mkdir -p "$P/fs/lib/firmware/intel" "$P/fs/usr/share/licenses" "$OUT/pkgs" "$OUT/reports"

fetch() { # relative path, destination
	local base
	for base in $SOURCES; do
		curl -fsSL --connect-timeout 20 --max-time 120 --retry 2 -o "$2" "$base/$1" && { echo "$1 <- $base"; return 0; }
		echo "  $base unreachable for $1, next source"
	done
	return 1
}
fw=$P/fs/lib/firmware/intel/fw_sst_22a8.bin
fetch intel/fw_sst_22a8.bin "$fw" || die "fw_sst_22a8.bin: no source reachable"
fetch LICENSES/LICENCE.fw_sst_0f28 "$P/fs/usr/share/licenses/LICENCE.fw_sst_0f28" || die "licence: no source reachable"
sha=$(sha256sum "$fw" | cut -d' ' -f1)
[ "$sha" = "$FW_SHA" ] || die "fw_sst_22a8.bin sha256 $sha, expected $FW_SHA"
echo "fw_sst_22a8.bin $(stat -c %s "$fw") bytes sha256=$sha (pinned)" | tee "$OUT/reports/sst-firmware.txt"
cat > "$P/receipt" <<EOF
# SliTaz package receipt v2.

PACKAGE="firmware-intel-sst"
VERSION="20261114"
CATEGORY="non-free"
SHORT_DESC="Intel SST firmware for Baytrail/Braswell audio (fw_sst_22a8.bin), from linux-firmware."
MAINTAINER="agu"
LICENSE="other"
WEB_SITE="https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git"
DEPENDS=""
EOF
"$REPO/scripts/mk-tazpkg.sh" "$P" "$OUT/pkgs"
