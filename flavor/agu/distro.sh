#!/bin/sh
# agu post-assembly hook: metier runs it on the finished rootfs ($ROOTFS),
# after post_install and addfiles. busybox sh (SliTaz chroot).
set -e
R=$ROOTFS
[ -n "$R" ] && [ -d "$R/etc" ] || { echo "distro.sh: no ROOTFS" >&2; exit 1; }
say() { echo "  distro.sh: $*"; }

# en_US.UTF-8 locale archive, built by the target glibc (as stock does).
chroot "$R" /usr/bin/localedef -i en_US -c -f UTF-8 en_US.UTF-8 2>/dev/null || true

# --- My choices: hostname, keyboard, timezone, user ----------------------
echo agu > "$R/etc/hostname"
printf '127.0.0.1\tlocalhost agu tazpanel\n' > "$R/etc/hosts"
echo us > "$R/etc/keymap.conf"
echo Asia/Beirut > "$R/etc/TZ"
[ -f "$R/usr/share/zoneinfo/Asia/Beirut" ] && ln -sf /usr/share/zoneinfo/Asia/Beirut "$R/etc/localtime"

# root and agu, password 1313. agu logs in by itself (lxtaz-dm autologin);
# the password is asked only for root actions (doas/lxtaz-su, group wheel).
chroot "$R" /bin/sh -c '
	grep -q "^agu:" /etc/passwd || adduser -D -s /bin/sh -g "agu" -G users -h /home/agu agu
	for g in audio cdrom video tty plugdev disk wheel; do
		grep -q "^$g:" /etc/group && addgroup agu $g 2>/dev/null || true
	done
	printf "root:1313\n" | chpasswd -m
	printf "agu:1313\n" | chpasswd -m
'
grep -q '^agu:x:1000:100:' "$R/etc/passwd" || { echo "agu is not uid 1000 gid 100" >&2; exit 1; }
# Live boot: bootopts.sh defaults to user tux; make it agu (it then sees
# uid 1000 and keeps this account and its password).
sed -i 's/USER=tux/USER=agu/g' "$R/etc/init.d/bootopts.sh"
grep -q 'USER=agu' "$R/etc/init.d/bootopts.sh"
# The live system and the installed one log agu in without a greeter.
sed -i 's/^autologin-user=.*/autologin-user=agu/' "$R/etc/lxtaz/dm.conf"

# Default applications.
cat > "$R/etc/slitaz/applications.conf" <<'EOF'
# agu default applications (wrappers: browser, editor, terminal, file-manager).
FILE_MANAGER="pcmanfm"
BROWSER="librewolf"
EDITOR="nano"
TERMINAL="sakura"
which $TERMINAL >/dev/null 2>&1 || TERMINAL=xterm
WINDOW_MANAGER="lxtaz-session"
which $WINDOW_MANAGER >/dev/null 2>&1 || WINDOW_MANAGER=lxde-session
EOF

# --- LXPanel (slitaz profile): Wi-Fi tool runs as root, battery indicator.
for panel in "$R/etc/skel/.config/lxpanel/slitaz/panels/panel"; do
	[ -f "$panel" ] || { echo "no $panel" >&2; exit 1; }
	sed -i 's|^\([[:space:]]*configtool=\).*|\1lxtaz-su trame-gui wifi|' "$panel"
	grep -q 'type=batt' "$panel" || awk '
		NR > 1 {
			if ($0 ~ /^[ \t]*type=dclock/ && prev ~ /^Plugin \{/ && !done) {
				print "Plugin {"; print "  type=batt"; print "  Config {"
				print "    HideIfNoBattery=1"; print "    ShowExtendedInformation=1"
				print "    AlarmTime=5"; print "  }"; print "}"
				print "Plugin {"; print "  type=space"; print "  Config {"
				print "    Size=8"; print "  }"; print "}"
				done = 1
			}
			print prev
		}
		{ prev = $0 }
		END { print prev }' "$panel" > "$panel.new" && mv "$panel.new" "$panel"
	grep -q 'type=batt' "$panel" || { echo "battery plugin not added" >&2; exit 1; }
done

# --- Openbox: Chromebook top row sends F6..F10 for brightness/volume.
rc=$R/etc/xdg/openbox/rc.xml
if ! grep -q 'agu: Chromebook top row' "$rc"; then
	awk '
		/<\/keyboard>/ && !done {
			print "    <!-- agu: Chromebook top row (F6/F7 brightness, F8 mute, F9/F10 volume) -->"
			n = split("F6:tazbacklight -|F7:tazbacklight +|F8:tazvolume toggle|F9:tazvolume -|F10:tazvolume +", k, "|")
			for (i = 1; i <= n; i++) {
				split(k[i], kv, ":")
				printf "    <keybind key=\"%s\">\n      <action name=\"Execute\">\n        <command>%s</command>\n      </action>\n    </keybind>\n", kv[1], kv[2]
			}
			done = 1
		}
		{ print }' "$rc" > "$rc.new" && mv "$rc.new" "$rc"
fi

# --- Boot services: acpid (lid), rcS message.
sed -i 's/^RUN_DAEMONS=.*/RUN_DAEMONS="firewall acpid"/' "$R/etc/rcS.conf"
sed -i 's/^LOGIN_MANAGER=.*/LOGIN_MANAGER="lxtaz-dm"/' "$R/etc/rcS.conf"
sed -i 's/^MESSAGE=.*/MESSAGE="agu (SliTaz cooking) - desktop ready"/' "$R/etc/rcS.conf"

# --- tazinst: installed system named agu, defaults from My choices.
sed -i 's/title="SliTaz \$title (Kernel/title="agu (Kernel/' "$R/usr/sbin/tazinst"
grep -q 'title="agu (Kernel' "$R/usr/sbin/tazinst" || { echo "tazinst title patch failed" >&2; exit 1; }

# --- Home of agu, from the final skel and configs.
rm -rf "$R/home/agu"
cp -a "$R/etc/skel" "$R/home/agu"
mkdir -p "$R/home/agu/.config/slitaz"
cp "$R/etc/slitaz/applications.conf" "$R/home/agu/.config/slitaz/"
chroot "$R" chown -R agu:users /home/agu

# --- Size: the Chromebook boots UEFI only; drop BIOS GRUB modules, docs,
# man pages and translations other than English.
rm -rf "$R/usr/lib/grub/i386-pc" "$R/usr/share/doc" "$R/usr/share/man" \
	"$R/usr/share/info" "$R/usr/share/gtk-doc" "$R/usr/include"
for d in "$R/usr/share/locale"/*; do
	case "${d##*/}" in en|en_*|locale.alias) ;; *) rm -rf "$d" ;; esac
done
# LibreWolf UI languages are in its own omni.ja; nothing to prune there.

# Only the new kernel's modules.
[ "$(ls "$R/lib/modules")" = "6.12.115-cv-slitaz" ] || {
	echo "unexpected /lib/modules: $(ls "$R/lib/modules")" >&2; exit 1; }
say "done"
