#!/bin/bash
# size-report.sh <metier distro dir> <iso>  - what each big part costs.
set -eu   # no pipefail: head may close pipes early, this is only a report
D=$1; ISO=$2
R=$D/rootfs; C=$D/rootcd
mib() { awk -v b="$1" 'BEGIN { printf "%7.1f MiB", b / 1048576 }'; }
echo "ISO: $(mib "$(stat -c %s "$ISO")")  $(basename "$ISO")"
echo
echo "== On the ISO (rootcd)"
( cd "$C" && find . -type f -printf '%s %P\n' | sort -rn | head -n 12 ) | \
	while read -r s f; do printf '  %s  %s\n' "$(mib "$s")" "$f"; done
echo
echo "== Inside rootfs.gz: lzma -9 cost of each big part (compressed separately)"
total_un=$(du -sb "$R" | cut -f1)
part() { # name, paths relative to rootfs
	local name=$1; shift
	local un c p have=()
	for p in "$@"; do [ -e "$R/$p" ] && have+=("$p"); done
	if [ ${#have[@]} = 0 ]; then printf '  %-34s (absent)\n' "$name"; return; fi
	un=$(cd "$R" && du -scb "${have[@]}" | tail -n1 | cut -f1)
	c=$(cd "$R" && tar -cf - "${have[@]}" | xz --format=lzma -9 -T1 -c | wc -c)
	printf '  %-34s %s unpacked  %s lzma\n' "$name" "$(mib "$un")" "$(mib "$c")"
}
part "LibreWolf (/opt/librewolf)" opt/librewolf
part "kernel modules (/lib/modules)" lib/modules
part "firmware (/lib/firmware)" lib/firmware
part "locales (/usr/lib/locale, i18n)" usr/lib/locale usr/share/i18n
part "icons + themes" usr/share/icons usr/share/themes
part "fonts" usr/share/fonts
part "GRUB modules (/usr/lib/grub)" usr/lib/grub
echo "  rootfs total unpacked            $(mib "$total_un")"
echo
echo "== Biggest packages (unpacked, from the tazpkg DB)"
for p in "$R"/var/lib/tazpkg/installed/*; do
	n=${p##*/}; s=0
	if [ -f "$p/files.list" ]; then
		s=$(cd "$R" && sed 's|^/||' "$p/files.list" | tr '\n' '\0' | \
			xargs -0 -r stat -c %s 2>/dev/null | awk '{ t += $1 } END { print t + 0 }') || true
	fi
	echo "$s $n"
done | sort -rn | head -n 30 | while read -r s n; do printf '  %s  %s\n' "$(mib "$s")" "$n"; done
echo
echo "packages installed: $(ls "$R/var/lib/tazpkg/installed" | wc -l)"
