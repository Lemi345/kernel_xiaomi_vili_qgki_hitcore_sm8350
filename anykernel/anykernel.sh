### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-devices

### AnyKernel setup
# global properties
properties() { '
kernel.string=QGKI-HitCore Kernel for Xiaomi 11T Pro (vili)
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
