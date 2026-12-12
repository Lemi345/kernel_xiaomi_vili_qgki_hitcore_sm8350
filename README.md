# QGKI-HitCore — custom kernel for Xiaomi 11T Pro (vili, SM8350)

![banner](assets/banner.png)

QGKI-HitCore is a custom kernel based on Linux 5.4.302, built first and foremost for an everyday, universal and stable user experience. Two variants are offered: one with root support through the KernelSU-Next manager and the SUSFS module, and one without any root integration or SUSFS patches.

The kernel is structured around inlining all critical (and not so critical, but still important) drivers directly into the kernel — display, Wi-Fi, audio, camera and so on. This makes the system independent of any AOSP firmware modifications, because the few components that stay external are shipped as regular kernel modules in the `/vendor/lib/modules/` folder. Only genuinely optional components remain external — the TV/DVB tuners (35 modules, for optional USB DVB adapters) and `mmhardware_others.ko` (auxiliary multimedia hardware detection).

The kernel is fully (well, almost fully) synchronized with the latest upstream fixes and patches for vili.

Root integration with KernelSU-Next (in the root variant) is implemented through the newer **syscall-table hook** method: the kernel's syscall table entries are patched directly instead of relying on kprobes or manual hooks. Only four syscalls are involved (`execve`, `execveat`, `faccessat`, `newfstatat`), every patched entry is read back and rolled back if the table does not contain the expected handler, and the original handlers are restored on unload — so a failed patch is never counted as an installed hook.

Variants: `-ksu-susfs` (root on), `-noroot` (root off). See [BUILD.md](BUILD.md) to build, [changelogs_hitcore-kernel.md](changelogs_hitcore-kernel.md) for the full history of changes.

## Features
- KernelSU-Next legacy (syscall-table hook), UAPI 5, SUSFS 2.3.0 (sus_path/sus_mount/sus_kstat/sus_map/open_redirect/spoof_uname...)
- WLAN/camera/rmnet/etc built-in (vendor .ko compatible via MODVERSIONS suffix check)
- A15/A17 support (A14/16 untested); splitboot install log in recovery
- Variants: `-ksu-susfs` (root), `-noroot` (KSU/SUSFS disabled via config)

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

## Contributors
This project is the work of several people and projects. The table below lists who contributed what — the order reflects the size of the contribution, not any ranking.

| Contributor | Contribution |
|---|---|
| **@daniSng** (Dani, GitHub [Lemi345](https://github.com/Lemi345)) | Project owner and maintainer. Kernel configuration and the inlining of the 35 optional DVB/hardware modules, the AnyKernel3 installer and its A17 rework (fix01–fix04), release engineering, packaging and signing of the flashable archives, and the A17 bootloop investigation (recovery-ramdisk detection, byte-exact ramdisk handling, `vendor_boot`/DTB restore, verified writes with rollback). |
| [Hitomatito](https://github.com/Hitomatito) | Original base of this fork (`Hitomatito/vili-hitcore`) — the whole tree, the build scripts and the packaging layout originate from it. His repository was deleted / made private by its author, so the credit is kept here: his original work and his 21 commits are preserved verbatim in this history, and he is listed as a co-author of the project. |
| [swiitchOFF](https://xdaforums.com/t/custom-kernel-standalone-and-flashable-kernel-for-xiaomi-11t-pro-vili-aosp-only.4764598/) | QGKI/Titanic kernel line for vili and the reference packaging model for the QGKI AnyKernel3 archives. |
| [xiaomi-lisa-devs](https://github.com/xiaomi-lisa-devs/android_kernel_qcom_sm8350) | Upstream device kernel (5.4.302) — the tree this project is based on. |
| [LineageOS](https://github.com/LineageOS/android_kernel_qcom_sm8350) | Upstream kernel sources and the long-term maintenance of the SM8350 platform. |
| [Spanish-or-Vanish](https://github.com/Spanish-or-Vanish/kernel_xiaomi_sm8350) | Fork whose changes were analysed and partially adopted. |
| [Qualcomm Technologies](https://www.qualcomm.com/) | Original SM8350/Lahaina platform code, drivers and toolchains. |
| [KernelSU-Next](https://github.com/KernelSU-Next/KernelSU-Next) | Root solution (legacy-susfs-v2 branch), syscall-table hook implementation. |
| [sidex15](https://github.com/sidex15/susfs4ksu-module) | SUSFS kernel/userspace modules. |
| [osm0sis](https://github.com/osm0sis/AnyKernel3) | AnyKernel3 installer template (the base of the installer in `anykernel/`). |
| **MiniMax-M3.1-Flash** (AI) | Active help with the analysis, the code and the bug fixes — used openly, see the note in [Credits](#credits). |

Everyone listed above is thanked for the work they did; the credit in this file is the only thing we ask for.

## Credits
The base of this project was laid down with the repository [Hitomatito/vili-hitcore](https://github.com/Hitomatito/vili-hitcore) (the repository was deleted / made private by its author), followed by analysis of these repositories:
- [xiaomi-lisa-devs/android_kernel_qcom_sm8350](https://github.com/xiaomi-lisa-devs/android_kernel_qcom_sm8350) (a fork of LineageOS/android_kernel_qcom_sm8350)
- [LineageOS/android_kernel_qcom_sm8350](https://github.com/LineageOS/android_kernel_qcom_sm8350)
- [Spanish-or-Vanish/kernel_xiaomi_sm8350](https://github.com/Spanish-or-Vanish/kernel_xiaomi_sm8350)

A big thank you to the **MiniMax-M3.1-Flash** AI model for its help with the work, the analysis and the bug fixes in the kernel. I use artificial intelligence for this project openly and do not deny that the complex work was not done by me personally by hand — apart from writing the prompts, of course. I understand that this may raise different opinions among some people, and I am stating it openly rather than hiding it.

Thanks also to:
- [KernelSU-Next](https://github.com/KernelSU-Next/KernelSU-Next) — root solution (legacy-susfs-v2 branch)
- [sidex15/susfs4ksu-module](https://github.com/sidex15/susfs4ksu-module) — SUSFS userspace module
- [osm0sis/AnyKernel3](https://github.com/osm0sis/AnyKernel3) — the installer template
- [LineageOS](https://github.com/LineageOS) and [xiaomi-lisa-devs](https://github.com/xiaomi-lisa-devs) — the upstream kernel and its maintainers
- Hitomatito — the original base of this fork

License: GPL-2.0 (see LICENSE).

## About
QGKI-HitCore custom kernel for Xiaomi 11T Pro (vili). The repository has a single branch: `main` (current release).

Changelog: [changelogs_hitcore-kernel.md](changelogs_hitcore-kernel.md)
