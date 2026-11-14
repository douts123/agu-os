#!/bin/sh
# agu ACPI handler (acpid): lid closed -> suspend to RAM.
set $*
case "$1" in
	button/lid)
		/usr/sbin/agu-suspend lid "$*" ;;
	*)
		logger "acpid: $* (no action)" ;;
esac
