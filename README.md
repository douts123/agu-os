# agu — SliTaz cooking x86_64 for the Samsung Chromebook 3 (CELES)

A live and installable ISO based on SliTaz cooking x86_64 with the stock
SliTaz look (LXTaz session: Openbox, the LXPanel top bar, the SliTaz-Dark
theme and icons, the slitaz-dark wallpaper and the lxtaz-dm login manager).
The applications are Sakura (xterm as fallback), PCManFM, LibreWolf (latest official x86_64 tarball, in `/opt/librewolf`), and SliTaz's own text editor (L3afpad) and image viewer (GPicView).
Everything else on the image is there to make those usable on this
Chromebook.

| | |
|---|---|
| Hostname | `agu` |
| User | `agu`, password `1313`, logged in automatically. The password is only asked for root actions (`doas`, `lxtaz-su`; `agu` is in group `wheel`). `root` password is `1313` too. |
| Keyboard | `us` (console and X) |
| Timezone | `Asia/Beirut` |
| Kernel | `6.12.115-cv-slitaz`, built from github.com/gregkh/linux `v6.12.115` with SliTaz's own config plus `config/kernel-required.config` |

## Files in `E:\OS\custom-os`

| File | What |
|---|---|
| `agu-x86_64.iso`, `.sha256` | the image (162.4 MiB), hybrid GPT/MBR, x86_64 UEFI (also BIOS) |
| `agu-x86_64.pkgs` | the SliTaz packages on it (`name version`) |
| `kernel-update/` | kernel-only update for an installed agu (see below) |
| `kernel/config.diffconfig`, `kernel/config.diff` | SliTaz's config → agu's config, short and full form |
| `kernel/config-6.12.115-slitaz`, `config-6.12.115-cv-slitaz` | both full configs; `required-options.check` is the build's check |
| `kernel/modules-extra-6.12.115-cv-slitaz.tar.xz` | modules built but not put on the ISO |
| `evidence/` | QEMU boot logs and screenshots (see "Evidence") |
| `reports/` | size report, module selection, metier build logs |
| `agu-build/` | the build repository (github.com/douts123/agu-os, private) |

## Size

| Part | Cost on the ISO |
|---|---|
| LibreWolf 160.0-1 (`/opt/librewolf`, plus a 2.6 MiB private C++ runtime) | ~101 MiB |
| kernel modules (1329 modules, same families as stock core) | 20.5 MiB (lzma) |
| kernel bzImage | 5.3 MiB |
| locales (glibc locale archive and sources, needed by `trame locale`) | 2.3 MiB |
| icons and themes (SliTaz-Dark look) | 1.1 MiB |
| Wi-Fi + SST firmware | 0.8 MiB |
| GRUB x86_64-efi modules (installer) + EFI loader | 0.6 + 1.1 MiB |
| everything else: X, GTK3, LXTaz desktop, Sakura, PCManFM, L3afpad, GPicView, tools | ~30 MiB |
| **ISO** | **162.4 MiB** (61.3 MiB without LibreWolf; stock core ISO: 73.6 MiB) |

The live system unpacks to 636 MiB in RAM, fine on 4 GB.

**LibreWolf's C++ runtime.** LibreWolf needs libstdc++ `GLIBCXX_3.4.29` (GCC 11+); SliTaz cooking's newest is GCC 8.3.
So `/opt/librewolf/compat` holds a GCC 14 `libstdc++.so.6` and `libgcc_s.so.1`:
- source: conda-forge, built against glibc 2.17 (SliTaz has 2.20), pinned by sha256;
- loaded for LibreWolf only, by the `/usr/bin/librewolf` launcher;
- the system libstdc++ is untouched.

## Evidence (CI run 43611034039)

`evidence/live-selftest.log` comes from the ISO booted under OVMF (UEFI) with KVM.
Its 26 checks all pass:
- kernel `6.12.115-cv-slitaz`;
- only its modules present;
- all required options `=y` in `/proc/config.gz`;
- the MMC/SDHCI/I2C/pinctrl drivers listed in `modules.builtin`, none loaded as modules;
- maXTouch and chromeos_laptop built in, an SD card on QEMU's sdhci-pci seen as `mmcblk0`;
- `agu-install` refusing that SD card as an eMMC;
- Xorg, Openbox and LXPanel running as `agu`;
- acpid, Sakura and PCManFM running, L3afpad and GPicView installed;
- `librewolf --version` = LibreWolf 160.0-1, no unresolved libraries, and its window open;
- the test install.

`evidence/installed-selftest.log` comes from the virtual disk booted alone, with no ISO attached.
It shows `root=PARTUUID=…` with no initrd, root on ext4, and the same desktop checks.

Screenshots: `*-desktop.png`, `*-apps.png` and `*-librewolf.png`.

## Flash the ISO with Rufus

1. Check the download: in PowerShell, `Get-FileHash agu-x86_64.iso -Algorithm SHA256`
   must print the value in `agu-x86_64.iso.sha256`.
2. In Rufus, select the USB key and `agu-x86_64.iso`, then click **START**.
3. When Rufus asks "ISOHybrid image detected", choose **Write in DD Image mode**.
   (ISO mode would rewrite the boot setup. The image is a hybrid GPT/MBR disk with its own EFI partition.)
4. The key is erased.

## Boot it on the Chromebook

The Chromebook runs MrChromebox UEFI with Secure Boot off.
Plug the key in, power on, press **Esc** for the boot menu and pick the USB key.
GRUB starts "agu (SliTaz cooking x86_64 ...)" after 8 seconds and the
desktop comes up logged in as `agu`. The "Language and keyboard" entry
offers other layouts.

## Install on the eMMC

**The internal eMMC is erased completely.**

- Menu → System → **Install agu on the eMMC**, or in a terminal:
  `doas agu-install` (password `1313`).
- It finds the eMMC (the non-removable MMC-type `mmcblk` disk, never the
  SD card), asks you to type `yes`, writes a GPT (256 MiB EFI partition
  plus an ext4 root), then runs SliTaz's installer `tazinst`
  (hostname agu, user agu/1313, GRUB2 x86_64-efi).
- When it prints "agu is installed", power off, remove the USB key and power on.
- `agu-install --detect` only shows which disk it would use.
- `tazinst-gtk` (SliTaz's own GUI installer) is also included, for manual partitioning.

How the installed system finds its root without an initramfs:
- GRUB finds `/boot` by filesystem UUID (`search --fs-uuid`).
- The kernel gets `root=PARTUUID=<partition uuid> rootwait`.
- No `/dev/mmcblkX` name appears anywhere, so it doesn't matter which
  number the eMMC and the SD card get on a given boot.
- `root=UUID=` (filesystem UUID) only works with an initramfs; the kernel
  resolves only `PARTUUID`. tazinst already writes `PARTUUID`, so it is
  not patched (apart from naming the entry "agu").
- The kernel file is `/boot/vmlinuz-6.12.115-cv-slitaz`, the name tazinst
  derives from `/lib/modules`.

## Checklist on the real Chromebook

QEMU cannot test this hardware, so check these on the Chromebook itself.
On the live USB:

- [ ] **Internal keyboard** types in the terminal. `dmesg | grep i8042` shows no `irq -51` / `error -22`.
- [ ] **Touchpad** (Atmel maXTouch, `ATML0000:00`) moves the pointer, tap-clicks and clicks. `dmesg | grep -i -E 'atmel|mxt'` shows the device, and `cat /proc/bus/input/devices` lists it.
- [ ] **Wi-Fi**: click the network icon on the panel (or quick settings → Wi-Fi), enter `1313` when asked, choose the network and connect. Then check with `ping -c3 mirror.slitaz.org` in the terminal.
      If it fails: `dmesg | grep iwlwifi` (the firmware for the 7260/7265/3160/3165 families is included).
- [ ] **Sound**: `speaker-test -c2 -t wav -l1` plays from the speakers. F8/F9/F10 (mute/down/up) change the volume.
      If it is silent: `cat /proc/asound/cards` should list `chtrt5650`; `logread | grep agu-hwsetup` shows the UCM setup.
- [ ] **Brightness**: F6/F7.
- [ ] **Battery** indicator on the panel; unplug the charger and watch it change.
- [ ] **Lid**: close it, and the machine suspends; open it, and it resumes.
- [ ] **Install**: run `agu-install`, then power off and remove the USB key.
      The machine must boot agu from the eMMC alone, with an SD card inserted and without one.
      `cat /proc/cmdline` shows `root=PARTUUID=...`.

## Kernel-only update (existing agu install)

`kernel-update/` holds `linux-agu-6.12.115-x86_64.tazpkg` (the kernel and its modules, nothing else), `agu-kernel-update`, `SHA256SUMS` and a short README.
Copy the folder to the installed agu (for example on a USB stick) and run:

```sh
doas sh ./agu-kernel-update
reboot
```

The script:
- checks the hashes;
- refuses to run on the live system;
- keeps the current kernel as `/boot/vmlinuz-6.12.115-cv-slitaz.prev`;
- installs the package with `tazpkg install --forced` and runs `depmod`.

The release name stays `6.12.115-cv-slitaz`, so the GRUB entry tazinst wrote stays valid.

## Rebuilding

The build runs on GitHub Actions (`.github/workflows/build.yml`); every step is a script in `scripts/`:

| Job | Scripts | What it does |
|---|---|---|
| kernel | `fetch-iso.sh`, `build-kernel.sh`, `check-kconfig.sh` | Extracts SliTaz's config from the ISO kernel (`scripts/extract-ikconfig`), applies `config/kernel-required.config`, runs `olddefconfig`, fails if any option did not stick (in `.config` and again in the built bzImage), then builds bzImage and all modules. Cached by input hash. |
| iso | `pkg-kernel.sh`, `pkg-sst-firmware.sh`, `chroot-setup.sh`, `build-iso.sh` | Packs the kernel and the SST firmware as local `.tazpkg`s. Unpacks the ISO's rootfs as a SliTaz chroot, installs `metier` with `tazpkg`, and builds `flavor/agu` with metier inside the chroot. |
| test | `qemu-test.sh` | Boots the ISO under OVMF (UEFI), runs a test install to a virtual disk, then boots that disk alone. |

Start it with `gh workflow run build-agu --repo douts123/agu-os`, or by pushing to `main`.
Download the results with `gh run download <run-id> --repo douts123/agu-os`.

**tazlito vs metier.** SliTaz cooking x86_64 no longer builds ISOs with tazlito:
- tazlito 546 makes isolinux ISOs, and x86_64 cooking has no syslinux package.
- The official `slitaz-core-x86_64-cooking.iso` says "Generated by metier 1.5" in its `grub.cfg`.
- metier is SliTaz's own successor to tazlito ("KISS successor of tazlito"), packaged in cooking.
- It uses the same flavor idea (`receipt`, `packages.list`, `addfiles/`, `distro.sh`), and it produces the hybrid GRUB BIOS+UEFI image.

So the agu flavor is a metier flavor. Everything SliTaz-side still runs inside a SliTaz chroot, using SliTaz's own packages and mirror.

**Sound firmware.** No SliTaz package ships the Braswell SST firmware
`intel/fw_sst_22a8.bin`, so `pkg-sst-firmware.sh` takes it from upstream linux-firmware.

**Kernel modules.** Every module comes from the new tree. The ISO carries the same module families as the stock core ISO (base, fs, gpu, hw, input, net, sound, storage, wireless).
The rest (TV/webcam media, the "extra" modules, virtualisation) is in `modules-extra-6.12.115-cv-slitaz.tar.xz`. To install them: `tar -C / -xJf modules-extra-*.tar.xz && depmod -a`.
