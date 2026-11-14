#!/bin/bash
# chroot-umount.sh - unmount everything under the SliTaz chroot.
. "$(dirname "$0")/common.sh"
CH=$WORK/chroot
for m in $(awk -v c="$CH" 'index($2, c) == 1 {print $2}' /proc/mounts | sort -r); do
	sudo umount -l "$m" 2>/dev/null || true
done
