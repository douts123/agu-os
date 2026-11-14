#!/bin/sh
# patch-metier.sh <chroot>  - boot defaults of the agu ISO, in metier's
# GRUB writer (lib/metier/grub.sh), applied inside the build chroot:
#  - kernel args: US keyboard, Asia/Beirut, en_US.UTF-8, agu autologin
#  - no language menu forced at every boot (still one entry away)
#  - menu entry named agu
set -e
g=$1/usr/lib/metier/grub.sh
[ -f "$g" ] || { echo "no $g" >&2; exit 1; }
cp "$g" "$g.orig"
sed -i "s|^\([[:space:]]*\)_cmdline='rw root=/dev/null autologin loglevel=7'|\1_cmdline='rw root=/dev/null autologin loglevel=7 lang=en_US.UTF-8 kmap=us tz=Asia/Beirut'|" "$g"
# drop: if [ -z "$i18n_args" ]; then configfile /boot/grub/i18n.cfg; fi
awk '
	/^if \[  -z "\\\$i18n_args" \]; then$/ { skip = 3 }
	skip > 0 { skip--; next }
	{ print }' "$g" > "$g.new" && mv "$g.new" "$g"
sed -i 's|^menuentry "SliTaz GNU/Linux (\$FLAVOR / \$ARCH)" {|menuentry "agu (SliTaz cooking \$ARCH, kernel 6.12.115-cv)" {|' "$g"
sed -i 's|^en_US\tus\t\tAmerica/New_York\tUS QWERTY (default)|en_US\tus\t\tAsia/Beirut\tUS QWERTY, Asia/Beirut (agu default)|' "$g"
grep -q "kmap=us tz=Asia/Beirut'" "$g" || { echo "cmdline patch failed" >&2; exit 1; }
grep -q '^menuentry "agu (' "$g" || { echo "menuentry patch failed" >&2; exit 1; }
if grep -q 'configfile /boot/grub/i18n.cfg$' "$g" && \
   grep -B1 'configfile /boot/grub/i18n.cfg$' "$g" | grep -q 'i18n_args" \]; then'; then
	echo "i18n auto-menu patch failed" >&2; exit 1
fi
diff -u "$g.orig" "$g" || true
