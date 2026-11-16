# Changelogs — QGKI-HitCore kernel (vili)

## v41-ksu-susfs / v41-noroot - 13/11/2026
* Base: Hitomatito/vili-hitcore 5.4.302 QGKI (fork of xiaomi-lisa-devs sm8350)
* KernelSU-Next driver switched to `legacy-susfs-v2` (d999a2a, reports v3.4.0-legacy-susfs-v2 / 33225)
* UAPI bumped 4 -> 6 (LOOKUP_SYMBOLS ioctl + PREINIT flag ported) — fixes "Kernel update required" card
* SUSFS 2.3.0 fully ported to vendor 5.4 (fs hooks adapted: fsnotify API, selinux status_lock, namei state)
* Hook mode: syscall-table (kprobes/manual off — bootloop on this tree)
* Config: IP_NF_MATCH_RPFILTER, OVERLAY_FS_METACOPY, TMPFS_XATTR/POSIX_ACL, KSU_SUSFS x9
* WLAN/camera/rmnet/slimbus etc. built-in (=y); 34 TV tuners stay =m
* AnyKernel3 template replaced with splitboot variant (boot+dtbo+vendor_boot dtb, clean recovery log)
* verify script: dynamic version check; KSU_DEBUG=n in v41; separate v41-noroot build (KSU/SUSFS =n)
* A17 support: splitboot zip tested positive on Android 17 (WiFi/camera/root OK)

## v40susfs - 10/11/2026
* First SUSFS build (2.3.0 core in, hooks partial); UAPI was 4 (manager card bug, fixed in v41)

## v39ksu-splitboot - 10/11/2026
* KernelSU-Next legacy b933b1f7 (33318) + syscall-table hook, UAPI 6, verified on device (A15)
* splitboot AK3 zip (vendor_boot dtb-only patch) with clean recovery log

## v38 - 08/11/2026
* WLAN + camera + rmnet + misc moved into kernel (17 opts =y); vendor .ko still load (MODVERSIONS suffix)
* fbcon/console telemetry removed; first KSU build
