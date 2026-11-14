# Shared settings for the agu build scripts (sourced, bash).
set -euo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
KVER=6.12.115
KTAG=v$KVER
KREL=$KVER-cv-slitaz          # uname -r of the new kernel
STOCK_KREL=$KVER-slitaz
MIRROR=${MIRROR:-https://mirror.slitaz.org/x86_64/cooking}
# All build work happens here: a Linux (ext4, case-sensitive) filesystem
# of the runner, never an NTFS path.
WORK=${WORK:-/var/tmp/agu}
OUT=${OUT:-$REPO/out}

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

# Refuse to build on a case-insensitive filesystem.
check_case_sensitive() {
	local d=$1 t
	mkdir -p "$d"
	t=$(mktemp -d "$d/.casetest.XXXXXX")
	touch "$t/a" "$t/A"
	[ "$(ls "$t" | wc -l)" = 2 ] || die "$d is not case-sensitive: refusing to build there"
	rm -rf "$t"
}

prepare_work() {
	sudo mkdir -p "$WORK"
	sudo chown "$(id -u):$(id -g)" "$WORK"
	check_case_sensitive "$WORK"
	mkdir -p "$OUT"
}
