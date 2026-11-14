#!/bin/sh
#
# /etc/init.d/local.sh: Local startup commands
#
# All commands here will be executed at boot time.
#
# agu: Chromebook sound setup (UCM profile, default card), in background.
/usr/sbin/agu-hwsetup >/dev/null 2>&1 &
# agu: CI self test. Does nothing unless running under QEMU with the
# org.agu.test virtio-serial port the CI attaches.
/usr/sbin/agu-selftest >/dev/null 2>&1 &
