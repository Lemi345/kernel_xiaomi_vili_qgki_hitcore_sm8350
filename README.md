# QGKI-HitCore — custom kernel for Xiaomi 11T Pro (vili, SM8350)

![banner](assets/banner.png)

Linux 5.4.302 QGKI custom kernel for daily use — behaves like a stock-stable kernel (all critical drivers built-in: WLAN, camera, audio, rmnet, slimbus), with optional root via built-in **KernelSU-Next** (legacy, syscall-table hook) and **SUSFS 2.3.0**. Packaged as AnyKernel3 splitboot zip (boot + dtbo + vendor_boot dtb-only).

Variants: `-ksu-susfs` (root on), `-noroot` (root off). See [BUILD.md](BUILD.md) to build, [changelogs](changelogs_hitcore-kernel.md) for history.

## Features
- KernelSU-Next legacy (syscall-table hook), UAPI 6, susfs 2.3.0 (sus_path/sus_mount/sus_kstat/sus_map/open_redirect/spoof_uname...)
- WLAN/camera/rmnet/etc built-in (vendor .ko compatible via MODVERSIONS suffix check)
- A15/A17 support (A14/16 untested); splitboot install log in recovery
- Variants: `-ksu-susfs` (root), `-noroot` (KSU/SUSFS disabled via config)

## Compatibility
- KernelSU-Next driver: `legacy-susfs-v2` (d999a2a), reports **v3.4.0-legacy-susfs-v2 (33225)**, UAPI **6**;
- Manager: KernelSU-Next with UAPI 6 (e.g. v3.4.2-131 / 33486+) — no "Kernel update required" card.
  Download (verified): [KernelSU_Next_v3.4.2_33355-release.apk](https://github.com/KernelSU-Next/KernelSU-Next/releases/download/v3.4.2/KernelSU_Next_v3.4.2_33355-release.apk) (stable) или nightly **v3.4.2-131 (33486, UAPI 6, без плашки «Kernel update required»)** — apk внутри [manager.zip](https://nightly.link/KernelSU-Next/KernelSU-Next/workflows/build-manager-ci/dev/manager.zip) (CI run 42457616563);
- SUSFS: kernel side **v2.3.0**; userspace module susfs4ksu (sidex15) R28+.
  Download: [ksu_module_susfs_1.5.2+_R28.zip](https://github.com/sidex15/susfs4ksu-module/releases/download/v1.5.2%2B_R28/ksu_module_susfs_1.5.2%2B.zip)

## Build
- Toolchain: AOSP clang-r522817; `bash build.sh` style scripts in repo notes; out/ via `make O=out ARCH=arm64 ...`
- Package: AnyKernel3 template in `anykernel/`

## Flash (simple steps)
1. Reboot to custom recovery (OrangeFox/TWRP).
2. In recovery, make a backup of **boot, dtbo, vendor_boot** (Backup menu).
3. Install the kernel zip: **Install** → pick `vili-QGKI-HitCore-*.zip` → swipe to confirm.
4. Watch the log until `Done!`.
5. **Wipe** → **Cache** and **Dalvik/ART Cache**.
6. **Reboot system**.
7. If the phone doesn't boot: go back to recovery and restore your backup.
## Credits
Base: [Hitomatito/vili-hitcore](https://github.com/Hitomatito/vili-hitcore) (fork of [xiaomi-lisa-devs/android_kernel_qcom_sm8350](https://github.com/xiaomi-lisa-devs/android_kernel_qcom_sm8350), Linux 5.4.302).
KernelSU-Next (`legacy-susfs-v2`), sidex15 susfs, osm0sis AnyKernel3.
License: GPL-2.0 (see LICENSE). See CHANGELOG.md.

## About
QGKI-HitCore custom kernel for Xiaomi 11T Pro (vili). Branches: `main` (current release), `release/v50-ksu-susfs` (release snapshot).


Credits: xiaomi-lisa-devs base, KernelSU-Next, sidex15 SUSFS, osm0sis AnyKernel3.

Changelog: [changelogs_hitcore-kernel.md](changelogs_hitcore-kernel.md)
