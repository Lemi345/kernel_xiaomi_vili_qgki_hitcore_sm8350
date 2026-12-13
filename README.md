# QGKI-HitCore — custom kernel for Xiaomi 11T Pro (vili, SM8350)

![banner](assets/banner.png)

QGKI-HitCore is a custom kernel based on Linux 5.4.302, built first and foremost for an everyday, universal and stable user experience. Two variants are offered: one with root support through the KernelSU-Next manager and the SUSFS module, and one without any root integration or SUSFS patches.

**Drivers.**  
Display, Wi-Fi, audio, camera and the rest of the drivers are compiled directly into the kernel, so the system does not depend on any external module in `/vendor/lib/modules` — the build ships no `.ko` files at all, not even the optional TV/DVB tuners (35 modules) and `mmhardware_others` (built-in since v52).

**Upstream sync.**  
The kernel is fully (well, almost fully) synchronized with the latest fixes and patches for vili.

**Root integration.**  
Root with KernelSU-Next (in the root variant) is implemented through the newer [**syscall-table hook**](https://github.com/KernelSU-Next/KernelSU-Next/pull/1462) method: the kernel's syscall table entries are patched directly instead of relying on kprobes or manual hooks. Only four syscalls are involved (`execve`, `execveat`, `faccessat`, `newfstatat`); every patched entry is read back and rolled back if the table does not contain the expected handler, and the original handlers are restored on unload — so a failed patch is never counted as an installed hook.

Variants: `-ksu-susfs` (root on), `-noroot` (root off). See [BUILD.md](BUILD.md) to build, [changelogs_hitcore-kernel.md](changelogs_hitcore-kernel.md) for the full history of changes.

## Features
- Android 15/16/17 support (Android 14 untested), AOSP-based ROMs only; splitboot install log in recovery
- KernelSU-Next legacy (syscall-table hook), UAPI 5, SUSFS 2.3.0 (sus_path/sus_mount/sus_kstat/sus_map/open_redirect/spoof_uname...)
- WLAN/camera/rmnet/etc built-in (vendor .ko compatible via MODVERSIONS suffix check)
- Linux 5.4.302 CAF base; AOSP clang, LTO + CFI (Clang) enabled
- Upstream CAF/stable fixes are ported one by one, with the original upstream authorship preserved

## Compatibility
- KernelSU-Next driver: `legacy-susfs-v2` (d999a2a), reports **v3.4.0-legacy-susfs-v2 (33225)**, UAPI **5**;
- Manager: KernelSU-Next **v3.4.2 (33355)** — UAPI 5.
  Download: [KernelSU_Next_v3.4.2_33355-release.apk](https://github.com/KernelSU-Next/KernelSU-Next/releases/download/v3.4.2/KernelSU_Next_v3.4.2_33355-release.apk)
  The kernel accepts only this exact manager build: its signature is pinned by size and SHA256 in `drivers/kernelsu/Kbuild` (`KSU_NEXT_MANAGER_SIZE` / `KSU_NEXT_MANAGER_HASH`), so any other APK (for example a UAPI-6 nightly) is rejected as an incompatible manager;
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
The base of this project was laid down with the repository [Hitomatito/vili-hitcore](https://github.com/Hitomatito/vili-hitcore) (the repository was deleted / made private by its author), followed by analysis of these repositories:
- [xiaomi-lisa-devs/android_kernel_qcom_sm8350](https://github.com/xiaomi-lisa-devs/android_kernel_qcom_sm8350) (a fork of LineageOS/android_kernel_qcom_sm8350)
- [LineageOS/android_kernel_qcom_sm8350](https://github.com/LineageOS/android_kernel_qcom_sm8350)
- [Spanish-or-Vanish/kernel_xiaomi_sm8350](https://github.com/Spanish-or-Vanish/kernel_xiaomi_sm8350)
- [AOSP-for-vili/android_kernel_xiaomi_sm8350](https://github.com/AOSP-for-vili/android_kernel_xiaomi_sm8350) (0mar99) — the same kernel tree with an extended patch set; thanks to their APR `need_reset` SSR fix (upstream commit `f78f86f06`), which we backported to this kernel

A big thank you to the **[MiniMax-M3.1-Flash](https://www.minimax.io/blog/minimax-m31f)** AI model for its help with the work, the analysis and the bug fixes in the kernel. I use artificial intelligence for this project openly and do not deny that the complex work was not done by me personally by hand — apart from writing the prompts, of course. I understand that this may raise different opinions among some people, and I am stating it openly rather than hiding it.

Thanks also to:
- [KernelSU-Next](https://github.com/KernelSU-Next/KernelSU-Next) — root solution (legacy-susfs-v2 branch)
- [sidex15/susfs4ksu-module](https://github.com/sidex15/susfs4ksu-module) — SUSFS userspace module
- [osm0sis/AnyKernel3](https://github.com/osm0sis/AnyKernel3) — the installer template
- [LineageOS](https://github.com/LineageOS) and [xiaomi-lisa-devs](https://github.com/xiaomi-lisa-devs) — the upstream kernel and its maintainers
- [Hitomatito](https://github.com/Hitomatito) — the original base of this fork
- [0mar99 / AOSP-for-vili](https://github.com/AOSP-for-vili) — for finding and fixing the APR `need_reset` SSR lockup in our kernel

License: GPL-2.0 (see LICENSE).

## About
QGKI-HitCore custom kernel for Xiaomi 11T Pro (vili). The repository has a single branch: `main` (current release).

Changelog: [changelogs_hitcore-kernel.md](changelogs_hitcore-kernel.md)
