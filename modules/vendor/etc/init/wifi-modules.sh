#!/vendor/bin/sh
# wifi-modules.sh — v38.1: WLAN, камера, rmnet, cnss2 встроены в ядро.
#
# Старт WLAN на этом ROM: HAL пишет "ON" в /dev/wlan ->
# wlan_hdd_state_ctrl_param_write -> hdd_driver_load() -> hdd_init -> wlan0.
# В v38.1 ядро создаёт /dev/wlan на initcall (встроенная ветка
# hdd_module_init), т.е. штатный путь v37 (модуль wlan.ko) восстановлен.
#
# Этот скрипт — резервный триггер и сбор диагностики:
#   (1) ждём wlan0 (HAL стартует драйвер сам, как в v37);
#   (2) если интерфейса нет — просим ядро стартовать драйвер записью
#       "1" в /sys/kernel/boot_wlan/boot_wlan (в ядре стоит защита от
#       повторной загрузки драйвера, поэтому это безопасно);
#   (3) если и это не помогло — диагностика в
#       /data/local/tmp/wlan-diag.txt (забирается через adb pull).
#
# insmod старых .ko НЕ делаем: их vermagic (5.4.300-qgki-...) не совпадает
# с нашим ядром, а WLAN/камера/rmnet/cnss2 в v38 собраны внутрь ядра.

LOG_TAG="wifi-modules"
DIAG="/data/local/tmp/wlan-diag.txt"
log_info() { /system/bin/log -t "$LOG_TAG" -p i "$1"; }
log_warn() { /system/bin/log -t "$LOG_TAG" -p w "$1"; }
log_err()  { /system/bin/log -t "$LOG_TAG" -p e "$1"; }

BOOT_WLAN="/sys/kernel/boot_wlan/boot_wlan"

has_wlan0() { [ -e /sys/class/net/wlan0 ]; }

trigger_builtin_wlan() {
    if [ ! -e "$BOOT_WLAN" ]; then
        log_warn "no $BOOT_WLAN - built-in WLAN did not create its trigger"
        return 1
    fi
    if echo 1 > "$BOOT_WLAN" 2>/dev/null; then
        log_info "wrote 1 to $BOOT_WLAN (built-in WLAN start requested)"
        return 0
    fi
    log_warn "write to $BOOT_WLAN failed (EALREADY = already started, EACCES = SELinux)"
    return 1
}

collect_diag() {
    {
        echo "=== wlan-diag $(date) ==="
        echo "--- kernel:"; uname -a 2>&1
        echo "--- /sys/kernel:"; ls /sys/kernel 2>&1
        echo "--- boot_wlan:"; ls -l /sys/kernel/boot_wlan 2>&1
        echo "--- /dev/wlan:"; ls -l /dev/wlan 2>&1
        echo "--- class/net:"; ls /sys/class/net 2>&1
        echo "--- proc/net/wireless:"; cat /proc/net/wireless 2>&1
        echo "--- lsmod:"; lsmod 2>&1
        echo "--- cnss dev:"; ls /sys/devices/platform/soc/b0000000.qcom,cnss-qca6490 2>&1
        echo "--- cnss driver link:"; readlink /sys/bus/platform/devices/b0000000.qcom,cnss-qca6490/driver 2>&1
        echo "--- icnss:"; ls /sys/kernel/icnss 2>&1
        echo "--- dmesg:"; dmesg 2>&1 | tail -200
        echo "--- logcat:"; logcat -b all -d 2>&1 | grep -iE "wlan|cnss|boot_wlan|wifi|dev/wlan" | tail -200
    } > "$DIAG" 2>&1
    log_warn "diagnostics saved to $DIAG"
}

sleep 8

if has_wlan0; then
    log_info "WLAN: built-in into kernel, wlan0 ready - nothing to load"
    [ -e /dev/video0 ] && log_info "Camera: built-in into kernel, video nodes present"
    exit 0
fi

log_warn "wlan0 not found - requesting built-in WLAN start"
trigger_builtin_wlan

i=0
while [ $i -lt 20 ]; do
    if has_wlan0; then
        log_info "wlan0 appeared after built-in trigger"
        [ -e /dev/video0 ] && log_info "Camera: built-in into kernel, video nodes present"
        exit 0
    fi
    i=$((i + 1))
    sleep 2
done

log_err "wlan0 not found - collecting diagnostics"
collect_diag
