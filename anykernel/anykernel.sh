### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-devices

### AnyKernel setup
# global properties
properties() { '
kernel.string=QGKI-HitCore-v52-NSFK Kernel for Xiaomi 11T Pro (vili)
do.devicecheck=1
do.modules=1
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
device.name1=vili
device.name2=milahaina
device.name3=Xiaomi 11T Pro
supported.versions=11.0-17.0
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties

### v52-NSFK helpers
# android_sdk — версия Android SDK из /system/build.prop (в recovery getprop нет)
android_sdk() {
  local v;
  v=$(grep -m1 '^ro.build.version.sdk=' /system/build.prop 2>/dev/null | cut -d= -f2 | tr -d '\r[:space:]');
  echo "$v";
}

# is_recovery_ramdisk — 1, если распакованный рамдиск принадлежит recovery
# (TWRP / OrangeFox), а не Android-системе
is_recovery_ramdisk() {
  local d="$1";
  [ -f "$d/twrp_ramdisk-timestamp" ] && return 0;
  ls "$d"/init.recovery.*.rc >/dev/null 2>&1 && return 0;
  [ -f "$d/system/bin/recovery" ] && return 0;
  [ -f "$d/sbin/recovery" ] && return 0;
  [ -d "$d/res/images" ] && ls "$d"/res/images/loop*.png >/dev/null 2>&1 && return 0;
  [ -f "$d/default.prop" ] && [ -f "$d/sbin/resetprop" ] && return 0;
  [ -d "$d/FFiles" ] && return 0;
  [ -d "$d/twres" ] && return 0;
  return 1;
}

# replace_ramdisk_with_gki — подменить рамдиск на generic GKI из ZIP
# (используется только на A17, где структура boot известна и одинакова)
replace_ramdisk_with_gki() {
  local bb="$AKHOME/tools/busybox";
  [ -x "$bb" ] || bb=busybox;
  rm -rf "$RAMDISK"/* "$RAMDISK"/.[!.]* 2>/dev/null;
  "$bb" gunzip -dc "$AKHOME/ramdisk-a17.cpio.gz" > "$AKHOME/ramdisk-a17.cpio" \
    || abort "Failed to decompress bundled ramdisk. Aborting...";
  (cd "$RAMDISK" && "$bb" cpio -d -F "$AKHOME/ramdisk-a17.cpio" -i) \
    || abort "Failed to unpack bundled ramdisk. Aborting...";
  # маркер сжатия -> gzip (стоковый A17 boot несёт gzip), чтобы repack_ramdisk
  # упаковал рамдиск тем же способом, что и сток
  rm -f "$SPLITIMG"/ramdisk.cpio.*;
  cp -f "$AKHOME/ramdisk-a17.cpio.gz" "$SPLITIMG/ramdisk.cpio.gz";
}

### AnyKernel install
## boot shell variables
BLOCK=boot;
IS_SLOT_DEVICE=1;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;

# Наш ak3-core новее: setup_ak (при подключении файла) и reset_ak сами печатают
# /dev/block/... и пустую строку - глушим (NO_BLOCK_DISPLAY=1), чтобы не было
# дублей, и печатаем блок-строки сами в нужном порядке.
# print_block печатает "ui_print " " "$p"" = пустая строка + путь (один раз).
NO_BLOCK_DISPLAY=1;
# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh;

print_block() {
  local path file p;
  for path in /dev/block/mapper /dev/block/by-name /dev/block/bootdevice/by-name; do
    for file in $1 $1$SLOT; do
      if [ -e $path/$file ]; then p=$path/$file; break 2; fi
    done;
  done;
  [ -n "$p" ] && ui_print " " "$p";
}

ui_print " ";
ui_print "Remounting /system as rw...";
$AKHOME/tools/busybox mount -o rw,remount /system 2>/dev/null;

print_block boot;
dump_boot;

# --- v52-NSFK: защита от recovery-рамдиска в разделе boot -----------------
# Установщик берёт рамдиск С УСТРОЙСТВА (в ZIP его раньше не было). Если в
# разделе boot лежит TWRP/OrangeFox-образ, то в наш boot попадёт
# recovery-рамдиск => бутлуп любого кастомного ядра (стоковое ядро с
# TWRP-рамдиском стартует, наше — нет).
# На A17 (SDK >= 37) структура boot известна: generic GKI-рамдиск, он же
# приложен к этому ZIP => подставляем его.
# На старых билдах (A15/A16) поведение НЕ МЕНЯЕМ: там boot-рамдиск полный
# (48.7 МБ) и отличается, подменять его нечем, а старые ROM у владельца
# работают как раньше => только предупреждение и продолжение установки.
if is_recovery_ramdisk "$RAMDISK"; then
  SDK_V=$(android_sdk);
  ui_print " " "WARNING: boot contains a recovery ramdisk (TWRP/OrangeFox)";
  if [ -n "$SDK_V" ] && [ "$SDK_V" -ge 37 ] 2>/dev/null && [ -f "$AKHOME/ramdisk-a17.cpio.gz" ]; then
    ui_print " " "Android SDK $SDK_V: substituting bundled generic GKI ramdisk";
    replace_ramdisk_with_gki;
  else
    ui_print " " "No bundled ramdisk for this Android version — keeping the device ramdisk";
    ui_print " " "(if the device does not boot, flash the stock boot image first)";
  fi;
fi;

write_boot;

print_block dtbo;

## vendor_boot files attributes
vendor_boot_attributes() {
set_perm_recursive 0 0 755 644 $RAMDISK/*;
set_perm_recursive 0 0 750 750 $RAMDISK/init* $RAMDISK/sbin;
}
# end attributes

## vendor_boot shell variables
BLOCK=vendor_boot;
IS_SLOT_DEVICE=1;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;

# reset for vendor_boot patching (с NO_BLOCK_DISPLAY он ничего не печатает,
# поэтому пустую строку-разделитель делаем сами)
reset_ak;
ui_print " ";

ui_print "Patching vendor_boot (dtb only, vendor ramdisk untouched)...";
print_block vendor_boot;
split_boot;
flash_boot;

ui_print " ";
ui_print "Done!";
## end install
