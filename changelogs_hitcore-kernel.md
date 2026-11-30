# Changelogs — QGKI-HitCore kernel (vili)

## v50-ksu-susfs - 30/11/2026
* **Release type:** full feature + stability release. 38 upstream CAF / stable fixes ported from `Spanish-or-Vanish/kernel_xiaomi_sm8350` (`lineage-24.0`), each as a separate commit with the original upstream authorship preserved (`git am`).
* **Build:** `5.4.302-QGKI-HitCore-v50-ksu-susfs`, 0 compile errors, LTO link clean, no Oops/BUG/Call Trace/panic in the build log.
* **Verified on device (A17, Android 17):** boots, root works, all critical subsystems clean — see the full read-only report below.

### POSIX CPU timers — 4-commit series (UAF fix requires the whole series)
* `243e8d6c6` UPSTREAM: posix-cpu-timers: Remove unnecessary locking around cpu_clock_sample_group (Eric W. Biederman)
* `a5d660eba` BACKPORT: UPSTREAM: posix-cpu-timers: Store a reference to a pid not a task (Eric W. Biederman) — **prerequisite**, CAF-5.4 still uses `struct cpu_timer.task`
* `6d9c0ea47` UPSTREAM: posix-cpu-timers: Fix rearm racing against process tick (Frederic Weisbecker)
* `c4da2a9f9` BACKPORT: posix-cpu-timers: Prevent UAF caused by non-leader exec() race (Thomas Gleixner)
* Touches `include/linux/posix-timers.h` (`cpu_timer.task` → `cpu_timer.pid`), `kernel/time/posix-cpu-timers.c`, `kernel/exit.c` (`smp_store_release(&tsk->sighand, NULL)`), `kernel/signal.c` (`smp_acquire__after_ctrl_dep()`). The `it.cpu.task` field is gone from the tree.

### Display — 3 of 8 candidate commits ported, the rest verified as already applied or inapplicable
* `362f92248` disp: msm: sde: dsi: only configure dsc in crtc_commit thread (Chen Zhao) — DSC is now configured only in the commit thread
* `c60dd2cde` disp: msm: dp: fix double freeing of bridge memory (Harini Manikumar) — DP bridge memory double-free
* `b6177de83` disp: msm: sde: set possible clones for all encoders (Harini Manikumar) — adapted to CAF: the tree has no `catalog->max_cwb`, the guard uses the boolean `catalog->has_cwb_support` instead
* Dropped as already present in the base: ESD div-by-zero (`sde_crtc.h`), VBIF shift UB (`sde_rotator_r3.c`), `display->modes = NULL` after `kfree` (`dsi_display.c`). Dropped as inapplicable: FOD-HBM request (no `panel_initialized` guard in our `dsi_panel_request_fod_hbm`), eDP `panel_init` (our `panel->init` is on the power-on path).
* **Not touched:** `dsi_panel.c` / `dsi_panel.h`, `sde_crtc.c`, `sde_mdp.c`, `msm_drv.c`, all DTS and display configs. The custom blank-on-reboot path is intact (`QGKI-HitCore` markers and `qgki_display_force_blank()` in the built Image).

### Network / security — 29 CAF fixes
* IPv4: validate `checksum_start` before completing the checksum (Michael S. Tsirkin); free `inet_opt`/`ireq_opt` after an RCU grace period (Eric Dumazet); strip GSO state from fragments before reassembly (Xinyang Ge)
* Netfilter: `nf_conntrack_h323` zero-length check (Jenny Guanni Qu); `nfnetlink_queue` checksum handling kept on the CAF path with an added `checksum_start` validation (our own commit — the upstream SCTP variant needs `skb_csum_is_sctp()`, which does not exist in CAF-5.4)
* XFRM/ESP: avoid in-place decrypt on shared skb fragments (Kuan-Ting Chen)
* TIPC: double-free in `tipc_buf_append()` (Lee Jones); `bc_ackers` underflow on duplicate `GRP_ACK_MSG` (Oleh Konko)
* TLS: race in `tls_sw_cancel_work_tx()` (Hyunwoo Kim)
* Tun: bound receive headroom (Asim Viladi Oglu Manizada)
* Bluetooth: RFCOMM listener socket held during `rfcomm_connect_ind()` (Zhang Cen); NFC LLCP UAF in `nfc_llcp_recv_cc()` and `nfc_llcp_sock_release()` (Lee Jones)
* UNIX: UAF read of `tail->len` in `unix_stream_data_wait()` (Jann Horn)
* Crypto: ECC carry overflow in VLI multiplication (Anastasia Tishchenko)
* QSEEcom: list head dereference on listener lookup miss (Tashfin Shakeer Rhythm)
* FUSE-BPF: check the inode before `fuse_file_put` (Paul Lawrence)

### Filesystem / GPU / audio / misc
* F2FS: UAF of `f2fs_inode_info` in `f2fs_free_dic` (Zhiguo Niu)
* ADSP audio: copy the AAC config from its allocation (Tashfin Shakeer Rhythm); `mmhardware_sysfs` module init/exit CFI error (Giovanni Ricca); `wcd_cpe` implicit enum-enum cast (Michael Bestas)
* GPU: `adreno_a6xx_rpmh` use the addrs type for the addrs allocation (Tashfin Shakeer Rhythm)
* SCSI: UFS-QCOM release the host lock on an invalid testbus config (Tashfin Shakeer Rhythm)
* `rmnet`: free the header skb with `kfree_skb` (Tashfin Shakeer Rhythm)
* ICNSS2: free the cooling device on registration failure (Tashfin Shakeer Rhythm)
* HID: OOB read in `hid_get_report` for numbered reports (Lee Jones); Logitech-DJ REPORT_ID_DJ_SHORT user-initiated OOB write and wrong bad-DJ_SHORT detection (Lee Jones); `hid_report_enum` naming (Lee Jones); `printk_ratelimited` variants for `hid_warn()` (Vicki Pfau)

### Invariants kept intact
* Verified by `git diff e24b41c14..HEAD`: regulator/OPP, DTS, `drivers/staging/qcacld-3.0` (Wi-Fi), `mm/zram`, `drivers/cpufreq`, `kernel/power`, `drivers/thermal`, `kernel/sched`, KGSL and the KernelSU/SUSFS sources are **untouched**. Total diff: 45 files, +487/−234.
* `CONFIG_HZ=300`, `CONFIG_KSU=y`, `CONFIG_KSU_SUSFS=y`, `CONFIG_MODVERSIONS=y`, `CONFIG_IKCONFIG=y`; CASS and NTsync are absent.

### Device verification (A17 / Android 17)
* Boots normally, root works.
* **KernelSU syscall-table hook counters = 1/1/1/0** (`newfstatat`/`faccessat`/`execve`/`execveat`) — exactly the v48 baseline, so the v48-prep execve fix did not regress after the `kernel/exit.c` / `kernel/signal.c` changes.
* pstore/ramoops early-boot markers confirm the v48-prep init.rc injection still works on v50: `second_stage executed`, `read init.rc, rc_count: 355`, `read_iter_proxy: append 355 / append done`, `stop init_rc_hook`.
* Blank-on-reboot hook registers (`QGKI-HitCore: reboot blank notifier + late hook registered`); the reboot path from recovery works (`Received sys.powerctl` → `Reboot start` → `reboot: Restarting system`), so the v47 `kernel/reboot.c` fix still holds.
* Live dmesg and pstore: zero Oops / BUG / Call Trace / use-after-free / WARNING / soft lockup / rcu stall / panic; display, network, HID, f2fs and GPU subsystems clean.
* ZIP: `vili-QGKI-HitCore-v50-ksu-susfs.zip`, SHA256 `465c31bfd184eb647372b735098e6de1b4af474d0fc4486a358535cf4c38ba21`.
* **Not included on purpose:** SELinux per-file labeling for functionfs (`7ae75b215`) — ADB is proven working on this device and the feature is only used by Android 16 QPR0 frameworks; staged for a later release.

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
