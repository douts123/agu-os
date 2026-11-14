#!/bin/bash
# build-kernel.sh <slitaz.iso>
# Builds Linux 6.12.115 (github.com/gregkh/linux, tag v6.12.115) from
# SliTaz's exact config + config/kernel-required.config, and all of its
# modules. Output in $OUT/kernel:
#   vmlinuz-6.12.115-cv-slitaz, System.map, modules-6.12.115-cv-slitaz.tar
#   config-6.12.115-slitaz (stock, from the ISO), config-6.12.115-cv-slitaz,
#   config.diffconfig + config.diff (stock -> new), build logs.
. "$(dirname "$0")/common.sh"
iso=$(readlink -f "$1")
prepare_work
K=$OUT/kernel
mkdir -p "$K"
cd "$WORK"

log "Stock bzImage from $iso"
xorriso -osirrox on -indev "$iso" -extract /boot/bzImage "$WORK/bzImage.stock" 2>/dev/null
chmod u+w "$WORK/bzImage.stock"

log "Kernel source: gregkh/linux $KTAG"
rm -rf "$WORK/linux"
git clone --quiet --depth 1 --branch "$KTAG" https://github.com/gregkh/linux.git "$WORK/linux"
cd "$WORK/linux"
git describe --exact-match --tags HEAD | grep -qx "$KTAG" || die "HEAD is not $KTAG"
git rev-parse HEAD > "$K/kernel-source-commit.txt"
echo "$KTAG $(cat "$K/kernel-source-commit.txt")"
# The release string must be exactly $KREL: no "+" from setlocalversion.
rm -rf .git

log "SliTaz config from the ISO kernel (scripts/extract-ikconfig)"
scripts/extract-ikconfig "$WORK/bzImage.stock" > "$K/config-$STOCK_KREL"
grep -q "^CONFIG_LOCALVERSION=\"-slitaz\"" "$K/config-$STOCK_KREL" || die "unexpected stock config"
cp "$K/config-$STOCK_KREL" .config

log "Applying config/kernel-required.config"
while IFS= read -r line; do
	case "$line" in
		"# CONFIG_"*" is not set") opt=${line#\# CONFIG_}; opt=${opt%% *}
			scripts/config --file .config --disable "$opt" ;;
		CONFIG_*=y) opt=${line%%=*}; scripts/config --file .config --enable "${opt#CONFIG_}" ;;
		CONFIG_*=m) opt=${line%%=*}; scripts/config --file .config --module "${opt#CONFIG_}" ;;
		CONFIG_*=\"*\") opt=${line%%=*}; val=${line#*=\"}; val=${val%\"}
			scripts/config --file .config --set-str "${opt#CONFIG_}" "$val" ;;
		CONFIG_*=*) opt=${line%%=*}; scripts/config --file .config --set-val "${opt#CONFIG_}" "${line#*=}" ;;
	esac
done < "$REPO/config/kernel-required.config"
make olddefconfig > "$K/olddefconfig.log" 2>&1
cp .config "$K/config-$KREL"
"$REPO/scripts/check-kconfig.sh" .config | tee "$K/required-options.check"
scripts/diffconfig "$K/config-$STOCK_KREL" .config > "$K/config.diffconfig" || true
diff -u "$K/config-$STOCK_KREL" .config > "$K/config.diff" || true
echo "--- diffconfig (stock -> new) ---"; cat "$K/config.diffconfig"

rel=$(make -s kernelrelease)
[ "$rel" = "$KREL" ] || die "kernelrelease is '$rel', expected '$KREL'"

log "Building bzImage and modules with $(nproc) jobs ($(gcc --version | head -n1))"
start=$(date +%s)
make -j"$(nproc)" bzImage modules > "$K/build.log" 2>&1 || { tail -n 80 "$K/build.log"; die "kernel build failed"; }
echo "build time: $(( ($(date +%s) - start) / 60 )) min" | tee -a "$K/build.log"
grep -iE '^(.*: )?warning:' "$K/build.log" | sort | uniq -c | sort -rn | head -n 20 > "$K/build-warnings.txt" || true

log "Installing modules (stripped, xz like SliTaz's .ko.xz)"
MODROOT=$WORK/modroot
rm -rf "$MODROOT"
make -s modules_install INSTALL_MOD_PATH="$MODROOT" INSTALL_MOD_STRIP=1 DEPMOD=/bin/true
rm -f "$MODROOT/lib/modules/$KREL/build" "$MODROOT/lib/modules/$KREL/source"
find "$MODROOT" -name '*.ko' -print0 | xargs -0 -r -P"$(nproc)" -n 32 xz --check=crc32 --lzma2=dict=1MiB
depmod -b "$MODROOT" -a "$KREL"
nmod=$(find "$MODROOT" -name '*.ko.xz' | wc -l)
echo "modules: $nmod ($(du -sh "$MODROOT/lib/modules/$KREL" | cut -f1))"
[ "$nmod" -gt 1000 ] || die "suspiciously few modules: $nmod"

cp arch/x86/boot/bzImage "$K/vmlinuz-$KREL"
cp System.map "$K/System.map-$KREL"
tar -C "$MODROOT" -cf "$K/modules-$KREL.tar" lib
cp scripts/extract-ikconfig "$K/extract-ikconfig"

log "Re-checking the config embedded in the built bzImage"
scripts/extract-ikconfig "$K/vmlinuz-$KREL" > "$WORK/config.from-bzImage"
"$REPO/scripts/check-kconfig.sh" "$WORK/config.from-bzImage"
file "$K/vmlinuz-$KREL" | tee "$K/vmlinuz.file"
ls -la "$K"
