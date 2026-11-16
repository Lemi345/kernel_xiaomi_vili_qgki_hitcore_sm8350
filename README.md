# QGKI-HitCore — custom kernel for Xiaomi 11T Pro (vili, SM8350)

![banner](assets/banner.png)

Linux 5.4.302 QGKI custom kernel with built-in **KernelSU-Next** (legacy, syscall-table hook) and **SUSFS**, packaged as AnyKernel3 splitboot zip (boot + dtbo + vendor_boot dtb).

## Features
- KernelSU-Next legacy (syscall-table hook), UAPI 6, susfs 2.3.0 (sus_path/sus_mount/sus_kstat/sus_map/open_redirect/spoof_uname...)
- WLAN/camera/rmnet/etc built-in (vendor .ko compatible via MODVERSIONS suffix check)
- A15/A17 support (A14/16 untested); splitboot install log in recovery
- Variants: `-ksu-susfs` (root), `-noroot` (KSU/SUSFS disabled via config)


## Compatibility
- KernelSU-Next driver: `legacy-susfs-v2` (d999a2a), reports **v3.4.0-legacy-susfs-v2 (33225)**, UAPI **6**;
- Manager: KernelSU-Next with UAPI 6 (e.g. v3.4.2-131 / 33486+) — no "Kernel update required" card.
  Download (verified): [KernelSU_Next_v3.4.2-131-gd9b862bb_33486-release.apk](https://nightly.link/KernelSU-Next/KernelSU-Next/workflows/build-manager-ci/dev/manager.zip) (nightly CI, run 42457616563);
- SUSFS: kernel side **v2.3.0**; userspace module susfs4ksu (sidex15) R28+.
  Download: [ksu_module_susfs_1.5.2+_R28.zip](https://github.com/sidex15/susfs4ksu-module/releases/download/v1.5.2%2B_R28/ksu_module_susfs_1.5.2%2B.zip)

## Build
- Toolchain: AOSP clang-r522817; `bash build.sh` style scripts in repo notes; out/ via `make O=out ARCH=arm64 ...`
- Package: AnyKernel3 template in `anykernel/`

## Flash (step by step)
1. **Backup first**: in fastboot `fastboot fetch boot boot_backup.img` (and `vendor_boot`, `dtbo` if you have them) — or dump them from recovery. Keep on PC.
2. Reboot into custom recovery: `adb reboot recovery` (OrangeFox/TWRP).
3. In recovery: **Install** → choose the AK3 zip (`vili-QGKI-HitCore-*.zip`) → swipe to confirm.
4. Watch the log: `Installing...` → `boot`/`dtbo`/`vendor_boot (dtb only)` → `Pushing modules...` → `Done!`.
5. **Reboot system**. First boot may take longer.
6. If it doesn't boot: restore backup — `fastboot flash boot boot_backup.img` (or flash backup in recovery).
- Device-specific fastboot image available on request.

## Credits
xiaomi-lisa-devs kernel base, KernelSU-Next, sidex15 susfs, osm0sis AnyKernel3.
License: GPL-2.0 (see LICENSE). See CHANGELOG.md.

## About
QGKI-HitCore custom kernel for Xiaomi 11T Pro (vili). Branches: `main` (stable v41), `greenfox` (battery/perf branch).


Credits: xiaomi-lisa-devs base, KernelSU-Next, sidex15 SUSFS, osm0sis AnyKernel3.
