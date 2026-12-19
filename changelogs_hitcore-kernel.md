# Changelogs — QGKI-HitCore kernel (vili)

Полный список изменений по всем версиям ядра. Формат: **одна строка — один фикс**.

Версии идут **от новых к старым**. Опубликованные релизы: `v51` → `v50` → `v48-prep` → `v47` → `v45` → `v44` → `v43` → `v42` → `v41-ksu-susfs` / `v41-noroot`.
Локальные сборки (v52 → v53 → v54 → v55 → v56) без тега, push или GitHub-релиза — отмечены отдельно.

---

## v56-ksu-susfs - 18/12/2026 — ЛОКАЛЬНАЯ СБОРКА, БЕЗ ПУБЛИКАЦИИ

* Keep the v55 targeted `newuname=5.10.404` compatibility override unchanged — Android 17 `netd1shot-fail` boot fix is preserved
* WLAN: try `wlan/qca_cld/qca6390/WCNSS_qcom_cfg.ini`, then `qca6490`, then the legacy `wlan/qca_cld/WCNSS_qcom_cfg.ini` path; fixes the `-EPERM` probe failure on crDroid 13.2/EvoX 12.5 while keeping compatibility with older Android layouts — no silent configuration defaults
* Restore KernelSU-Next and SUSFS with the exact v53 configuration, including syscall-table hooks; v53 KSU and v54-noroot both failed before the uname fix, so root integration was not the bootloop cause
* Keep device ramdisk, ramoops DTB, ICNSS2, HZ=300, governors and fix07 behavior unchanged; no dtbo/vbmeta writes, `.ko` files or `wifi-modules.sh/.rc`
* dtbo.img returned to the ZIP for A15/A16 compatibility; A17 unaffected (`anykernel.sh` uses `flash_boot`, not `write_boot`, so dtbo is not touched on A17)
* Build process: no external timeout and no `mem_governor` pause; existing swap is allowed so LTO can finish without being killed or stopped
* Device test: Android 17 boots, Wi-Fi and hotspot work simultaneously, KSU root active, no panics/oops in dmesg

## v55-fake-uname - 18/12/2026 — ЛОКАЛЬНАЯ A/B-СБОРКА, БЕЗ ПУБЛИКАЦИИ

* Android 17: add the same targeted `newuname` compatibility override used by the working stock and ApexCore kernels — root `bpfloader`, `netbpfload` and `netd` now see `5.10.404`, while all other processes still see the real `5.4.302-QGKI-HitCore-v55` release
* Fix the Android 17 `netd1shot-fail` reboot: v54-noroot failed after `NetBpfLoad`, while v55 with only this kernel change booted successfully on the device, experimentally confirming the missing BPF/uname compatibility override as the boot failure cause
* Keep KSU/SUSFS disabled and leave ICNSS2, HZ=300, governors, BPF code, NetBpfLoad userspace, clang r614150 and fix07 packaging behavior unchanged; the only config difference from v54 is `LOCALVERSION`
* Package: custom kernel + device ramdisk + custom DTB with ramoops; no dtbo/vbmeta writes, `.ko` files or `wifi-modules.sh/.rc`; ZIP SHA-256 `4883aef4311c1a88fa30628787c0808aba37d90b0f8ff9049dc89f9ed9719a18`
* Local commit `2b3ff36e5795b7204cea07954a9401dd32db7d83`; no tag, push or publication
* Validation status: Android boots and `netd1shot-fail` is resolved, but the user reports Wi-Fi and hotspot not working; BPF/WLAN/tethering logs are being collected before any further changes

## v54-noroot - 18/12/2026 — ЛОКАЛЬНАЯ A/B-СБОРКА, БЕЗ ПУБЛИКАЦИИ

* KernelSU-Next and SUSFS fully disabled (`CONFIG_KSU=n`) to isolate the Android 17 boot failure — root integration confirmed not to be the cause (v53-with-KSU and v54-noroot both failed identically)
* fix07 packaging retained: custom kernel + device ramdisk + our DTB (ramoops); no dtbo/vbmeta writes, `.ko` files or `wifi-modules.sh/.rc`
* Init scripts (`wifi-modules.sh/.rc`) excluded from ZIP — they are not kernel modules and caused confusion

## v53 - 15/12/2026 — ЛОКАЛЬНЫЕ СБОРКИ, БЕЗ ПУБЛИКАЦИИ

* OverlayFS: disable `metacopy` and `redirect_dir` (match ApexCore/stock behavior on this device)
* One kernel packaged in four install modes for A17 testing (one variable isolated per test):
  - **fix07** — boot = active slot, only kernel replaced, device ramdisk kept as-is; vendor_boot repacked with our DTB (ramoops); dtbo/vbmeta not touched
  - **fix08** — boot = ROM payload base (generic GKI hdr v4, gzip ramdisk); vendor_boot with our DTB; dtbo/vbmeta not touched
  - **fix09** — ApexCore-pure control: boot = active slot, kernel only; vendor_boot untouched (stock DTB, no ramoops); dtbo/vbmeta not touched
  - **fix10** — diagnostic twin of fix08: payload GKI base + our kernel but vendor_boot untouched (stock DTB) — separates "our DTB" from "kernel" as the boot failure cause
* dtbo.img removed from all v53 ZIPs — impossible to flash accidentally (owner decision, 15.12)
* Banner/log text unified to match the released v52 format (no fix-prefix in kernel.string, same recovery log layout)

## v52-NSFK - 10/12/2026 — ЛОКАЛЬНЫЕ СБОРКИ, БЕЗ ПУБЛИКАЦИИ

* All 35 external drivers (`techpack/audio`, camera, touch, sensors, rmnet, cnss2, wlan, etc.) compiled directly into the kernel — zero `.ko` files shipped; `modules/` in ZIP is empty
* `anykernel.sh` reworked with explicit install modes for A17:
  - **fix02** — base fix: only boot written, dtbo/vbmeta untouched; if active boot has a recovery ramdisk, falls back to the other slot or bundled generic GKI
  - **fix03** — ApexCore-literal control package (same mechanics, no our DTB in vendor_boot)
  - **fix04** — vendor_boot restored to the device's stock image (no ramoops DTB)
  - **fix05** — ApexCore-style install + our DTB (ramoops) in vendor_boot; vendor ramdisks untouched
  - **fix06** — base = ROM payload boot (hdr v4, generic GKI) + our kernel; vendor_boot with our DTB
* APR lockup fix: release `registered_app_list_lock` before leaving the refcount-overflow path (audio `ipc/apr.c`)
* ICNSS2: reacquire the event lock before continuing after `RESTART_LEVEL_NOTIF`
* Installer banner/frame: rectangular `+==+` box with kernel name, device, supported versions — measured against OrangeFox console width (FRAME_W=45)
* `write_verified_partition()`: sha256 verification with automatic rollback on mismatch (replaces raw `dd` writes)
* README restructured: features, compatibility, credits sections updated; `.mailmap` for unified identity

## v51-ksu-susfs - 03/12/2026

* Twenty upstream fixes ported on top of v50, each as its own commit with the original upstream authorship preserved (`git am`).
* POSIX CPU timers: clean up the timers of the de-threaded task before freeing them during `exec()` (use-after-free)
* POSIX CPU timers: fix the pid refcount leak on the `do_cpu_nanosleep()` error path
* QSEEcom: release `registered_app_list_lock` before leaving on the refcount-overflow path — the lock was left held with interrupts disabled
* HID: Logitech-HIDPP — keep the device usable when the force-feedback init fails instead of failing the probe (use-after-free in userspace)
* Crypto: DRBG CTR — return the real error instead of success (CVE-2026-64306); the CTR variant is disabled in our config, so the fix is forward-looking
* SELinux: enable per-file labeling for functionfs (staged from v50 — per-endpoint labels for ADB, used by Android 16 QPR0)
* FUSE-BPF: fix the verifier bypass in `fuse_prog_is_valid_access()` — the size check let the program read/write past the buffer
* FUSE-BPF: fix a crash when the BPF iterator is not a `kvec`
* FUSE-BPF: fix `readdir` for `getdents`
* KGSL/Adreno: check the ioctl data size correctly — the misplaced parenthesis made the check pass unconditionally
* Camera req-mgr: do not unlock the handle table before it has been locked (unlock of an unheld spinlock)
* Camera ISP: fix the memory leak caused by `mem_kdup` on 10 paths
* ASoC `msm-lsm-client`: fix the LSM session leak in `msm_lsm_close()`
* ASoC `msm-pcm-host-voice-v2`: release the DSP lock on playback overflow
* ASoC `wsa883x`: do not free the `devm` allocations on teardown
* `datarmnet`: free the control skb with `kfree_skb()` — a different file from the v50 header-skb fix
* 16K app compatibility (`pgsize_migration`, active on 4K kernels): improve the VMA padding logic — clear `VM_PAD_MASK` in `copy_vma()`, validate the padding count, match the dynamic linker by absolute path, restrict padding to `MAP_PRIVATE`
* 16K app compatibility: allow VMAs that consist entirely of padding pages
* 16K app compatibility: fix the padding calculation during a VMA split
* 16K app compatibility: skip fault-around in the ELF segment padding holes

## v50-ksu-susfs - 30/11/2026

* Full stability release: **38 upstream CAF / stable fixes** ported into the 5.4.302 CAF base, each as its own commit with the original upstream authorship preserved (`git am`).
* Kernel release: `5.4.302-QGKI-HitCore-v50-ksu-susfs` — 0 compile errors, LTO link clean, no Oops/BUG/Call Trace/panic in the build log.
* **Not included on purpose:** SELinux per-file labeling for functionfs (`7ae75b215`) — ADB is proven working on this device and the feature is only used by Android 16 QPR0 frameworks; staged for a later release.
* POSIX CPU timers: remove unnecessary locking around `cpu_clock_sample_group`
* POSIX CPU timers: store a reference to a pid, not a task — prerequisite for CAF-5.4
* POSIX CPU timers: fix rearm racing against process tick
* POSIX CPU timers: prevent UAF caused by non-leader `exec()` race
* Display: configure DSC only in the `crtc_commit` thread
* Display: fix double freeing of DP bridge memory
* Display: set `possible_clones` for all encoders (adapted to CAF: `has_cwb_support` instead of the missing `max_cwb`)
* IPv4: validate `checksum_start`
* IPv4: free `inet_opt`/`ireq_opt` after an RCU grace period
* IPv4: strip GSO state from fragments
* Netfilter: `nf_conntrack_h323` zero-length check
* Netfilter: `nfnetlink_queue` checksum handling kept on the CAF path with `checksum_start` validation
* XFRM/ESP: no in-place decrypt on shared skb fragments
* TIPC: fix double-free in `tipc_buf_append()`
* TIPC: fix `bc_ackers` underflow
* TLS: fix cancel-work race
* Tun: bound receive headroom
* Bluetooth: hold RFCOMM listener socket
* Bluetooth: fix NFC LLCP UAF
* UNIX: fix UAF read of `tail->len`
* Crypto: fix ECC carry overflow in VLI multiplication
* QSEEcom: fix list-head dereference on lookup miss
* FUSE-BPF: check the inode before `fuse_file_put`
* F2FS: fix UAF of `f2fs_inode_info`
* Audio: copy the AAC config from its allocation
* Audio: fix `mmhardware_sysfs` CFI error
* Audio: fix `wcd_cpe` enum cast
* GPU: use the addrs type for the `adreno_a6xx_rpmh` allocation
* SCSI: release the UFS-QCOM host lock on an invalid testbus config
* `rmnet`: free the header skb with `kfree_skb`
* ICNSS2: free the cooling device on registration failure
* HID: fix OOB read in `hid_get_report`
* HID: Logitech-DJ `REPORT_ID_DJ_SHORT` fixes
* HID: `hid_report_enum` naming
* HID: rate-limit `hid_warn()`

## v49-ksu-susfs - 29/11/2026 — НЕ СОБИРАЛСЯ (черновик, вошёл в состав v50)

* Версия была заведена сразу после v48, но **сборка была остановлена до первой полной сборки**: сразу же нашлись недочёты, потребовавшие большого числа правок.
* Все правки, сделанные в рамках v49, вошли в состав **v50** — именно поэтому v50 и стал первой собранной и опубликованной версией из этой серии.
* **Тега, релиза и ZIP у v49 нет.** Версия никогда не выходила на устройство, в списке релизов её нет. Её коммиты живут в истории `main` в составе v50; отдельной ветки в репозитории не осталось.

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

## v46 - 20/11/2026 — НЕ ПУБЛИКОВАЛОСЬ (тестовая сборка без релиза)

* Тестовая сборка, дошедшая до устройства, но без тега, без GitHub-релиза и без публичного ZIP. Дефекты, найденные на ней, исправлены непосредственно в v47 — отдельной опубликованной версии v46 не существует.
* Найдена причина «застывшего кадра» в рекавери: дублирующий блок `CONFIG_KSU_SUSFS` в `kernel/reboot.c` (добавлен ещё в v41) делал `return ret;` при `ret == 0`, а `ksu_handle_sys_reboot()` возвращает 0 для ЛЮБОГО обычного ребута — syscall `reboot()` не делал ничего. Исправлено в v47.
* Найдено, что `dsi_panel_unprepare()` в нашем дереве не снимает питание панели (только шлёт POST_OFF) — реальное обесточивание делает `dsi_panel_post_unprepare()` -> `dsi_panel_power_off()`. Исправлено в v47.
* Найдено перекрытие буферов логов: наша нода `ramoops@0x80880000` перекрывала `res_xbl_uefi_log_region@0x80880000` (`0x14000`), из-за чего ramoops не probe'ился и pstore был пуст. Перенесено на `0xb0100000/8MB` (эталон CAF SM8350, выше WLAN CNSS IOVA `0xb0000000+0x10000`), no-map, record `0x20000`/console `0x40000`/ftrace `0x10000`/pmsg `0x10000`. Исправлено в v47.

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

## v38.1 / v38 - 08/11/2026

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
