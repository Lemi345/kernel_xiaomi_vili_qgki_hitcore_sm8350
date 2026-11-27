# Changelogs — QGKI-HitCore kernel (vili)

## v48-prep-ksu-susfs - 26/11/2026
* Fix A17 init.rc injection: on Android 17 libbase `ReadFdToString` reads exactly `st_size` bytes returned by `fstat()`, so the KernelSU init.rc fragment was never delivered — init did not run the injected `on post-fs-data` action, ksud did not start and module updates stayed in the pending directory after a reboot
* `fs/stat.c`: the manual `newfstat()`/`fstat64()` return hook is now called after the stat structure is copied to user space, so the size reported to init includes the appended fragment (manual hook stays disabled in kprobes mode, where the kretprobe already does the same)
* `ksud_integration.c`: the adjusted size is computed from the real file size instead of adding it to the value already present in the user buffer — repeated `fstat()` calls of the same file stay idempotent and the size is not corrected twice
* Fix arm64 syscall-table hooking, which did not work at all before (`sth: 0/4 syscalls hooked`, `failed to find phy addr for patch dst addr`): `phys_from_virt()` now handles `pmd_sect()`/`pud_sect()` (the syscall table lives in `.rodata`, which arm64 maps with `NO_CONT_MAPPINGS` as PMD section mappings) before the `pmd_bad()`/`pud_bad()` checks; the PTE path is unchanged
* `syscall_table_hook.c`: every patched entry is read back with `READ_ONCE()` and rolled back if the table does not contain the expected handler — a silently failed patch is no longer counted as an installed hook
* Live device test passed: the syscall-table hooks are confirmed working (`KernelSU: newfstatat su->sh!`, `KernelSU: faccessat su->sh!`, `KernelSU: sys_execve su found` in dmesg); the old `sth: 0/4` failure no longer reproduces
* Version prefix `-prep-`: the release name is now `5.4.302-QGKI-HitCore-v48-prep-ksu-susfs`. This is a preparation build (sent to the A17 user for live validation before a final v48 release), so the `-prep-` marker makes it unambiguous in `uname -r` which build is installed and prevents confusion with a final v48
* SUSFS and SELinux are not touched; KSU-Next UAPI 5 + SUSFS 2.3.0 + PRIORITY_UID_FILTER; pure DRM

## v47-ksu-susfs - 21/11/2026
* Fix frozen recovery frame and slow reboot: `reboot()` was swallowed since v41 because the duplicate `CONFIG_KSU_SUSFS` block in `kernel/reboot.c` returned early when `ret == 0` ("missing zero" check); the broken duplicate was removed and the normal reboot path restored
* Real panel power-off on reboot via `dsi_panel_post_unprepare()` -> `dsi_panel_power_off()`; late display hook performs power-off only
* Fixed ramoops/pstore overlap with XBL UEFI log: moved to `0xb0100000/8MB`; ramoops log is preserved and usable
* Device test passed: reboot from OFOX V6 works, the recovery frame is no longer stuck, and boot times are back to normal
* KSU-Next UAPI 5 + SUSFS 2.3.0 + PRIORITY_UID_FILTER; pure DRM

## v45-ksu-susfs - 19/11/2026
* Fix frozen last frame in recovery on reboot: reboot notifier in dsi_display.c calls dsi_display_disable (panel off) on SYS_RESTART/SYS_POWER_OFF/SYS_HALT; msm_pdev_shutdown fix from v44 kept for poweroff path
* Pure DRM (FB=n) from v43; KSU-Next UAPI 5 + SUSFS 2.3.0 + PRIORITY_UID_FILTER

## v44-ksu-susfs - 18/11/2026
* Fix frozen last frame in recovery on reboot: drm_atomic_helper_shutdown(ddev) added to msm_pdev_shutdown (panel now blanks on reboot/poweroff); pure DRM (FB=n) kept from v43
* KSU-Next UAPI 5 + SUSFS 2.3.0 + PRIORITY_UID_FILTER

## v43-ksu-susfs - 17/11/2026
* Pure DRM display: CONFIG_FB=n, FB_NOTIFY=n (like upstream custom kernels); VT already off; BACKLIGHT_QCOM_SPMI_WLED=y kept (panel backlight)
* Fixes frozen recovery frame on reboot (fbdev no longer holds the panel)


## v42-ksu-susfs - 17/11/2026
* UAPI 6 -> 5 (совместимость со стабильным менеджером v3.4.2 / 33355, без плашки)
* + KSU_SUSFS_PRIORITY_UID_FILTER=y


## v41-ksu-susfs / v41-noroot - 13/11/2026
* Base: Hitomatito/vili-hitcore 5.4.302 QGKI (fork of xiaomi-lisa-devs sm8350)
* KernelSU-Next driver switched to `legacy-susfs-v2` (d999a2a, reports v3.4.0-legacy-susfs-v2 / 33225)
* UAPI bumped 4 -> 6 (LOOKUP_SYMBOLS ioctl + PREINIT flag ported) — fixes "Kernel update required" card
* SUSFS 2.3.0 fully ported to vendor 5.4 (fsnotify API, selinux status_lock, namei state adapted)
* Hook mode: syscall-table (kprobes/manual off — bootloop on this tree)
* Config: IP_NF_MATCH_RPFILTER, OVERLAY_FS_METACOPY, TMPFS_XATTR/POSIX_ACL, KSU_SUSFS x9
* WLAN/camera/rmnet/slimbus etc built-in (=y); 34 TV tuners stay =m; vendor .ko still load (MODVERSIONS suffix)
* AnyKernel3 template replaced with splitboot variant (boot+dtbo+vendor_boot dtb-only, clean recovery log)
* verify script: dynamic version check; KSU_DEBUG=n; separate v41-noroot build (KSU/SUSFS =n)
* A17: splitboot zip tested positive on Android 17 (WiFi/camera/root OK)

## v40susfs - 10/11/2026
* First SUSFS build (2.3.0 core in, hooks partially ported); UAPI was 4 → manager warning card (fixed in v41)

## v39ksu-splitboot - 10/11/2026
* KernelSU-Next legacy b933b1f7 (33318) + syscall-table hook + UAPI 6, verified on device (A15: boot/WiFi/root OK)
* splitboot AK3 zip (vendor_boot dtb-only patch) with clean recovery log

## v38 / v38.1 - 08/11/2026
* WLAN + camera + rmnet + slimbus + 17 modules moved built-in (=y); fixed duplicate symbols, wlan devwlan
* fbcon/console telemetry removed (owner rule); recovery install log fixed

## v37 - 04/11/2026
* Guards (audio/camera techpack) repaired after verify-script false alarms; plan: thermal/battery/slimbus/rmnet built-in next

## v36 - 03/11/2026
* Final name QGKI-HitCore adopted; audio techpack fully built-in (=y), .ko count 91 -> 67

## v35 - 02/11/2026
* Working release + checkpoint; variant v35-KSU (CONFIG_KSU=y, manual hook) for root testing

## v34 - 01/11/2026
* Fixed techpack/audio Kbuild -Werror; clean ROM-scheme base, 91 modules, speakers fixed

## v33 - 31/10-01/11/2026
* Author config attempt; hang root-caused: fastboot img had Titanic kernel + 32 audio modules missing from zip; test step 1 passed with correct package

## v32 - 30/10/2026
* KSU=n, FORCE_LOAD=n, all 148 modules in zip (KSU hooks broke linking); fbcon telemetry broke boot (rainbow garbage) — removed later

## v31 - 27/10/2026
* First fork build (build_vili.sh + package_vili.sh AK3); fastboot img; found ROM vendor-module CRC dependency (5.4.286 vs 5.4.302)
* WLAN + camera + rmnet + slimbus + 17 modules moved built-in (=y); fixed duplicate symbols, wlan devwlan
* fbcon/console telemetry removed (owner rule); recovery install log fixed

## v37 - 04/11/2026
* Guards (audio/camera techpack fixes) repaired; modules back to =m baseline

## v36 - 03/11/2026
* Renamed to QGKI-HitCore; scheme B layer 1: audio built-in (=y)

## v35 - 02/11/2026
* Working base + checkpoint; clean kernel, 91 modules, KSU=n

## v34 - 01/11/2026
* Fixed audio techpack Kbuild (-Werror) compile

## v33 - 31/10/2026
* Author's config attempt, KSU=n, fbcon removed after early-boot pixel garbage; stopped (v35 base taken instead)

## v32 - 30/10/2026
* KSU off + FORCE_LOAD off + all 148 modules in zip (KSU hooks broke link without ifdef guards)

## v31 - 27/10/2026
* First build of the fork (build_vili.sh pipeline, package_vili.sh AK3)
