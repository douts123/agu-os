#!/bin/bash
# pkg-librewolf.sh - the latest official LibreWolf x86_64 tarball (release
# list of codeberg.org/librewolf/bsys6), sha256-checked, packed as the local
# package "librewolf": /opt/librewolf, /usr/bin/librewolf, menu entry, icons.
. "$(dirname "$0")/common.sh"
prepare_work
P=$WORK/pkg/librewolf
D=$WORK/dl/librewolf
rm -rf "$P"; mkdir -p "$P/fs/opt" "$D" "$OUT/pkgs" "$OUT/reports"

log "Latest LibreWolf release on Codeberg"
curl -fsSL 'https://codeberg.org/api/v1/repos/librewolf/bsys6/releases?limit=10' > "$D/releases.json"
read -r tag url < <(python3 -I - "$D/releases.json" <<'PY'
import json, sys
for r in json.load(open(sys.argv[1])):
    if r.get('prerelease') or r.get('draft'):
        continue
    for a in r['assets']:
        n = a['name']
        if n.endswith('-linux-x86_64-package.tar.xz'):
            print(r['tag_name'], a['browser_download_url']); sys.exit(0)
sys.exit("no x86_64 package tarball in the latest releases")
PY
)
echo "release $tag: $url"
tb=$D/${url##*/}
curl -fL --retry 3 -o "$tb" "$url"
curl -fsSL --retry 3 -o "$tb.sha256sum" "$url.sha256sum"
want=$(grep -oE '[0-9a-f]{64}' "$tb.sha256sum" | head -n1)
got=$(sha256sum "$tb" | cut -d' ' -f1)
[ -n "$want" ] && [ "$want" = "$got" ] || die "LibreWolf sha256 mismatch: want $want got $got"
echo "sha256 ok: $got"

tar -C "$P/fs/opt" -xJf "$tb"
[ -x "$P/fs/opt/librewolf/librewolf" ] || die "tarball layout changed: $(ls "$P/fs/opt")"
ver=${tag%%-*}
{
	echo "LibreWolf $tag: $(du -sh "$P/fs/opt/librewolf" | cut -f1) unpacked; largest files:"
	find "$P/fs/opt/librewolf" -type f -printf '%s %P\n' | sort -rn | head -n 12 | \
		awk '{ printf "  %8.1f MiB  %s\n", $1 / 1048576, $2 }'
	for f in $(find "$P/fs/opt/librewolf" -type f \( -name '*.so' -o -name librewolf -o -name librewolf-bin \)); do
		if file -b "$f" | grep -q 'with debug_info'; then echo "  has debug_info: ${f##*/}"; fi
	done
	true
} | tee "$OUT/reports/librewolf-files.txt"
# Distro packaging practice: drop debug symbols if the tarball carries any
# (code is unchanged; the size report shows before/after).
if grep -q 'has debug_info' "$OUT/reports/librewolf-files.txt"; then
	find "$P/fs/opt/librewolf" -type f -name '*.so' -exec strip --strip-debug {} +
	for b in librewolf librewolf-bin; do
		[ -f "$P/fs/opt/librewolf/$b" ] && file -b "$P/fs/opt/librewolf/$b" | grep -q ELF && \
			strip --strip-debug "$P/fs/opt/librewolf/$b"
	done
	echo "after strip --strip-debug: $(du -sh "$P/fs/opt/librewolf" | cut -f1)" | tee -a "$OUT/reports/librewolf-files.txt"
fi
mkdir -p "$P/fs/usr/bin" "$P/fs/usr/share/applications"

# LibreWolf needs libstdc++ GLIBCXX_3.4.29 (GCC 11+); SliTaz cooking's newest
# is GCC 8.3 (3.4.25). A private GCC 14 libstdc++/libgcc_s from conda-forge
# (built against glibc 2.17, SliTaz has 2.20), pinned by sha256, loaded for
# LibreWolf only through its launcher. The system libstdc++ is untouched.
C=$P/fs/opt/librewolf/compat
mkdir -p "$C" "$D/conda"
for spec in "libstdcxx-14.4.0-h934c35e_7 c8dce64507240af2f6132518400448080697a99c317989aff3e1ae8fc01cbdf1"             "libgcc-14.4.0-hecc6394_7 b8ae5d04510e014db4e4e04ada048479f89e507fac96e9b7572fc3520e943db6"; do
	set -- $spec
	f=$D/conda/$1.conda
	curl -fsSL --retry 3 -o "$f" "https://conda.anaconda.org/conda-forge/linux-64/$1.conda"
	[ "$(sha256sum "$f" | cut -d' ' -f1)" = "$2" ] || die "$1.conda sha256 mismatch"
	mkdir -p "$D/conda/$1"
	unzip -p "$f" 'pkg-*.tar.zst' | zstd -dc | tar -C "$D/conda/$1" -x lib
done
cp "$D/conda/libstdcxx-14.4.0-h934c35e_7/lib/libstdc++.so.6.0.33" "$C/libstdc++.so.6"
cp "$D/conda/libgcc-14.4.0-hecc6394_7/lib/libgcc_s.so.1" "$C/libgcc_s.so.1"
strip --strip-unneeded "$C/libstdc++.so.6" "$C/libgcc_s.so.1"
echo "compat runtime: $(du -sh "$C" | cut -f1) (libstdc++ 6.0.33 from GCC 14.4, conda-forge)" | tee -a "$OUT/reports/librewolf-files.txt"
cat > "$P/fs/usr/bin/librewolf" <<'EOS'
#!/bin/sh
# LibreWolf launcher (agu): its newer C++ runtime first, for LibreWolf only.
export LD_LIBRARY_PATH="/opt/librewolf/compat${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec /opt/librewolf/librewolf "$@"
EOS
chmod 755 "$P/fs/usr/bin/librewolf"
for s in 16 32 48 64 128; do
	i=$P/fs/opt/librewolf/browser/chrome/icons/default/default$s.png
	[ -f "$i" ] || continue
	mkdir -p "$P/fs/usr/share/icons/hicolor/${s}x${s}/apps"
	ln -s "/opt/librewolf/browser/chrome/icons/default/default$s.png" \
		"$P/fs/usr/share/icons/hicolor/${s}x${s}/apps/librewolf.png"
done
cat > "$P/fs/usr/share/applications/librewolf.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=LibreWolf
GenericName=Web Browser
Comment=Browse the Web
Exec=/usr/bin/librewolf %u
Icon=librewolf
Terminal=false
StartupNotify=true
StartupWMClass=librewolf
Categories=Network;WebBrowser;
MimeType=text/html;text/xml;application/xhtml+xml;application/pdf;x-scheme-handler/http;x-scheme-handler/https;
Actions=new-window;new-private-window;

[Desktop Action new-window]
Name=New Window
Exec=/usr/bin/librewolf --new-window %u

[Desktop Action new-private-window]
Name=New Private Window
Exec=/usr/bin/librewolf --private-window %u
EOF

# Runtime libraries the tarball does not carry: GTK3 and X11 stack, ALSA,
# fonts. Checked inside the built image by the QEMU self-test (ldd).
cat > "$P/receipt" <<EOF
# SliTaz package receipt v2.

PACKAGE="librewolf"
VERSION="$ver"
CATEGORY="network"
SHORT_DESC="LibreWolf $tag, official x86_64 build from codeberg.org/librewolf."
MAINTAINER="agu"
LICENSE="MPL2"
WEB_SITE="https://librewolf.net/"
DEPENDS="gtk+3 glib pango cairo gdk-pixbuf atk at-spi2-atk dbus dbus-glib \\
alsa-lib fontconfig freetype ttf-dejavu libffi zlib gcc83-lib-base \\
xorg-libX11 xorg-libXcomposite xorg-libXdamage xorg-libXext xorg-libXfixes \\
xorg-libXrandr xorg-libXrender xorg-libXtst xorg-libXcursor xorg-libXi libxcb \\
libxkbcommon"
EOF
echo "librewolf $tag $url sha256=$got" > "$OUT/reports/librewolf-source.txt"
MKTAZPKG_XZ=1 "$REPO/scripts/mk-tazpkg.sh" "$P" "$OUT/pkgs"
