#!/bin/bash
# qemu-test.sh <agu.iso>
# Boots the ISO exactly as built, headless, x86_64 UEFI (OVMF, no Secure
# Boot). The guest's own agu-selftest reports through a virtio-serial port
# and asks for screenshots; a SD card on QEMU's sdhci-pci stands in for the
# eMMC path (built-in mmc_block/sdhci-pci, no initramfs).
#  run 1 "live":      ISO + empty 8 GiB AHCI disk + SD card; checks, then a
#                     test install on the disk (agu-install -> tazinst).
#  run 2 "installed": the disk alone (no ISO) must boot by itself to X.
# Evidence in $OUT/evidence; exits non-zero if any check failed.
. "$(dirname "$0")/common.sh"
iso=$(readlink -f "$1")
EV=$OUT/evidence
prepare_work
mkdir -p "$EV"
T=$WORK/qemu; rm -rf "$T"; mkdir -p "$T"

CODE=/usr/share/OVMF/OVMF_CODE_4M.fd; VARS=/usr/share/OVMF/OVMF_VARS_4M.fd
[ -f "$CODE" ] || { CODE=/usr/share/OVMF/OVMF_CODE.fd; VARS=/usr/share/OVMF/OVMF_VARS.fd; }
cp "$VARS" "$T/vars.fd"
qemu-img create -q -f qcow2 "$T/disk.qcow2" 8G
truncate -s 1G "$T/sd.img"
if [ -w /dev/kvm ]; then ACC=(-accel kvm -cpu host); echo "KVM: yes"; else ACC=(-accel tcg -cpu max); echo "KVM: no (TCG, slow)"; fi
qemu-system-x86_64 --version | head -n1 | tee "$EV/qemu-version.txt"

run_vm() { # name timeout-seconds extra-qemu-args...
	local name=$1 tmo=$2; shift 2
	local log=$EV/$name-selftest.log mon=$T/$name.mon
	: > "$log"
	qemu-system-x86_64 -machine q35 "${ACC[@]}" -m 3072 -smp "${QEMU_SMP:-2}" \
		-drive if=pflash,format=raw,unit=0,readonly=on,file="$CODE" \
		-drive if=pflash,format=raw,unit=1,file="$T/vars.fd" \
		-vga std -display none -monitor unix:"$mon",server,nowait \
		-serial file:"$EV/$name-serial.log" \
		-device sdhci-pci -drive if=none,id=agusd,file="$T/sd.img",format=raw -device sd-card,drive=agusd \
		-drive if=none,id=hd0,file="$T/disk.qcow2",format=qcow2 \
		-device virtio-serial-pci,id=vs0 \
		-chardev file,id=agutest,path="$log" \
		-device virtserialport,bus=vs0.0,chardev=agutest,name=org.agu.test \
		-chardev null,id=agupo -device virtserialport,bus=vs0.0,chardev=agupo,name=org.agu.poweroff \
		"$@" &
	local pid=$! start=$(date +%s) shots="" s
	local boot_shot=0
	while kill -0 $pid 2>/dev/null; do
		sleep 3
		local el=$(( $(date +%s) - start ))
		# an early screenshot of the boot (GRUB menu / kernel / X)
		if [ $boot_shot = 0 ] && [ $el -ge 25 ]; then
			python3 -I "$REPO/scripts/host/qmp-shot.py" "$mon" "$EV/$name-boot.png" || true; boot_shot=1
		fi
		for s in $(sed -n 's/^@@SHOT \([a-z0-9_-]*\).*/\1/p' "$log" 2>/dev/null); do
			case " $shots " in *" $s "*) continue ;; esac
			python3 -I "$REPO/scripts/host/qmp-shot.py" "$mon" "$EV/$name-$s.png" || true
			shots="$shots $s"
		done
		if [ $el -ge "$tmo" ]; then
			echo "$name: TIMEOUT after ${tmo}s"
			python3 -I "$REPO/scripts/host/qmp-shot.py" "$mon" "$EV/$name-timeout.png" || true
			kill $pid; sleep 2; kill -9 $pid 2>/dev/null || true
			break
		fi
	done
	wait $pid 2>/dev/null || true
	echo "$name: finished after $(( $(date +%s) - start ))s"
}

log "Run 1: live ISO (UEFI), self test, test install on the AHCI disk"
run_vm live 3000 \
	-drive if=none,id=cd0,file="$iso",media=cdrom,readonly=on -device ide-cd,drive=cd0,bus=ide.2,bootindex=0 \
	-device ide-hd,drive=hd0,bus=ide.0,bootindex=1 \
	-chardev null,id=aguinst -device virtserialport,bus=vs0.0,chardev=aguinst,name=org.agu.install

log "Run 2: installed system alone (no ISO attached)"
run_vm installed 2400 \
	-device ide-hd,drive=hd0,bus=ide.0,bootindex=0

log "Results"
{
	for n in live installed; do
		echo "== $n"
		grep -E '^(@@BEGIN|uname -a|cmdline|root  |librewolf --version)' "$EV/$n-selftest.log" || echo "(no self-test output)"
		grep '^@@CHECK' "$EV/$n-selftest.log" || true
		grep -q '^@@DONE' "$EV/$n-selftest.log" && echo "@@DONE seen" || echo "@@DONE MISSING"
	done
} | tee "$EV/summary.txt"

fail=0
for n in live installed; do
	grep -q '^@@DONE' "$EV/$n-selftest.log" || { echo "FAIL: $n self test did not finish"; fail=1; }
	if grep -q '^@@CHECK .*=FAIL' "$EV/$n-selftest.log"; then
		echo "FAIL: $n: $(grep '^@@CHECK .*=FAIL' "$EV/$n-selftest.log" | tr '\n' ' ')"; fail=1
	fi
done
grep -q '^@@BEGIN agu-selftest mode=installed' "$EV/installed-selftest.log" || { echo "FAIL: the disk did not boot the installed system"; fail=1; }
grep -q '^@@INSTALL rc=0' "$EV/live-selftest.log" || { echo "FAIL: test install"; fail=1; }
ls -la "$EV"
[ $fail = 0 ] && echo "ALL QEMU CHECKS PASSED" | tee -a "$EV/summary.txt"
exit $fail
