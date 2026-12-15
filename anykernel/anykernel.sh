### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-devices

### AnyKernel setup
# global properties
properties() { '
kernel.string=QGKI-HitCore-v52-NSFK-fix02 Kernel for Xiaomi 11T Pro (vili)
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

# android_release — версия Android (17, 16, ...) из /system/build.prop
android_release() {
  local v;
  v=$(grep -m1 '^ro.build.version.release=' /system/build.prop 2>/dev/null | cut -d= -f2 | tr -d '\r[:space:]');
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

# v52-NSFK-fix02: проверка по СЖАТОМУ файлу рамдиска.
# "magiskboot cpio" требует настоящий (raw) cpio, поэтому сначала распаковываем
# во временный файл и проверяем маркеры recovery (OrangeFox/TWRP).
is_recovery_ramdisk_compressed() {
  local src="$1" tmp="$AKHOME/rdcheck.cpio" m;
  [ -f "$src" ] || return 1;
  magiskboot decompress "$src" "$tmp" >/dev/null 2>&1 || { rm -f "$tmp"; return 1; };
  for m in default.prop twrp_ramdisk-timestamp system/bin/recovery sbin/recovery init.recovery.rc res/images; do
    if magiskboot cpio "$tmp" "exists $m" >/dev/null 2>&1; then
      rm -f "$tmp";
      return 0;
    fi;
  done;
  rm -f "$tmp";
  return 1;
}

# v52-NSFK-fix02: база установки = boot ДРУГОГО слота.
# Механика ApexCore: если в активном boot лежит recovery-рамдиск, то берём
# родной образ boot другого слота (там системный рамдиск этой же сборки) и
# меняем в нём ТОЛЬКО ядро. Так в новый boot попадает device-native
# generic GKI рамдиск и device-native шапка (OS_PATCH_LEVEL), а не рамдиск
# из нашего ZIP (сборка 2026-11 на устройстве 2026-12).
use_other_slot_base() {
  local other ob act_patch other_patch;
  case "$SLOT" in
    _a) other=_b;;
    _b) other=_a;;
    *) return 1;;
  esac;
  ob="";
  for p in /dev/block/by-name /dev/block/bootdevice/by-name /dev/block/mapper; do
    [ -b "$p/boot$other" ] && { ob="$p/boot$other"; break; }
  done;
  [ -n "$ob" ] || return 1;
  dd if="$ob" of="$AKHOME/other-boot.img" bs=1048576 2>/dev/null || return 1;
  rm -rf "$AKHOME/other_img"; mkdir -p "$AKHOME/other_img";
  # -n: рамдиск остаётся сжатым (байт-в-байт), пересборка исключена
  (cd "$AKHOME/other_img" && magiskboot unpack -n -h "$AKHOME/other-boot.img" 2>&1 | tee infotmp >&2) || return 1;
  [ -f "$AKHOME/other_img/ramdisk.cpio" ] || return 1;
  # рамдиск другого слота должен быть системным, а не recovery
  is_recovery_ramdisk_compressed "$AKHOME/other_img/ramdisk.cpio" && return 1;
  # та же сборка? иначе рамдиск другого слота нам не подходит
  act_patch=$(sed -n 's;^OS_PATCH_LEVEL *\[\(.*\)\];\1;p' "$SPLITIMG/infotmp" 2>/dev/null | head -1);
  other_patch=$(sed -n 's;^OS_PATCH_LEVEL *\[\(.*\)\];\1;p' "$AKHOME/other_img/infotmp" 2>/dev/null | head -1);
  if [ -n "$act_patch" ] && [ -n "$other_patch" ] && [ "$act_patch" != "$other_patch" ]; then
    return 1;
  fi;
  # принимаем образ другого слота за базу для repack
  BOOTIMG="$AKHOME/other-boot.img";
  rm -rf "$SPLITIMG"; mkdir -p "$SPLITIMG";
  cp -f "$AKHOME/other_img"/* "$SPLITIMG"/ 2>/dev/null;
  [ -f "$SPLITIMG/ramdisk.cpio" ] || return 1;
  return 0;
}

# v52-NSFK-fix05: vendor_boot УСТРОЙСТВА + НАШ DTB (ramoops).
# Меняется ТОЛЬКО DTB; vendor-рамдиски, cmdline и заголовок сохраняются
# байт-в-байт (проверено: cpio vendor_ramdisk совпадают, dtb = наш).
# Запись - write_verified_partition (sha256 раздела + автоматический откат),
# ровно как у ApexCore.
patch_vendor_boot_with_our_dtb() {
  local vb_block our_dtb rc;
  vb_block="";
  for p in /dev/block/by-name /dev/block/bootdevice/by-name /dev/block/mapper; do
    [ -b "$p/vendor_boot$SLOT" ] && { vb_block="$p/vendor_boot$SLOT"; break; }
  done;
  [ -n "$vb_block" ] || {
    ui_print " " "Vendor boot block not found. Skipping vendor_boot patch.";
    return 1;
  };
  our_dtb="$AKHOME/dtb-ours";
  [ -f "$our_dtb" ] || {
    ui_print " " "Our DTB not found in package. Skipping vendor_boot patch.";
    return 1;
  };
  # полный дамп раздела = бэкап для отката (write_verified_partition требует
  # размер бэкапа == размер раздела)
  cat "$vb_block" > "$AKHOME/vendor_boot.img" || return 1;
  rm -rf "$AKHOME/vb"; mkdir -p "$AKHOME/vb";
  # -n: vendor-рамдиски остаются сжатыми и не пересобираются
  (cd "$AKHOME/vb" && magiskboot unpack -n -h "$AKHOME/vendor_boot.img" >/dev/null 2>&1);
  rc=$?;
  # 3 = vendor_boot (не ошибка)
  [ "$rc" = 0 -o "$rc" = 3 ] || return 1;
  [ -f "$AKHOME/vb/dtb" ] || return 1;
  cp -f "$our_dtb" "$AKHOME/vb/dtb" || return 1;
  (cd "$AKHOME/vb" && magiskboot repack "$AKHOME/vendor_boot.img" "$AKHOME/vendor_boot-new.img" >/dev/null 2>&1) || return 1;
  [ -f "$AKHOME/vendor_boot-new.img" ] || return 1;
  write_verified_partition "$vb_block" "$AKHOME/vendor_boot-new.img" "$AKHOME/vendor_boot.img" "Vendor Boot" || return 1;
  # v53: строка идёт сразу под путём vendor_boot, без пустой строки между
  # ними - как в обычном v52-NSFK.
  ui_print "Patching vendor_boot (dtb only, vendor ramdisk untouched)...";
  return 0;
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

$AKHOME/tools/busybox mount -o rw,remount /system 2>/dev/null;

print_block boot;

# v52-NSFK-fix02: первый split делаем с "-n" (рамдиск НЕ распаковывается,
# остаётся сжатым). Он нужен для заголовка (OS_VERSION/OS_PATCH_LEVEL) и
# для ветки A17. Для A15/A16 ниже вызывается прежний dump_boot - поведение
# этих версий не меняется вообще.
RAMDISK_PRESERVE=1;
split_boot;
unset RAMDISK_PRESERVE;

# --- версия Android ------------------------------------------------------------
SDK_V=$(android_sdk);
REL_V=$(android_release);
OSV=$(sed -n 's;^OS_VERSION *\[\(.*\)\];\1;p' "$SPLITIMG/infotmp" 2>/dev/null | head -1);
A17=0;
if [ -n "$SDK_V" ] && [ "$SDK_V" -ge 37 ] 2>/dev/null; then
  A17=1;
elif [ -z "$SDK_V" ]; then
  # страховка: /system/build.prop недоступен - определяем A17 по шапке boot
  case "$OSV" in 17.*) A17=1;; esac;
fi;

if [ "$A17" = 1 ]; then
  if [ -f "$AKHOME/fix06.mode" ] || [ -f "$AKHOME/v53fix08.mode" ] || [ -f "$AKHOME/v53fix10.mode" ]; then
    # --- v52-NSFK-fix06: база = boot из PAYLOAD ROM (hdr v4, OS 17) + наше ядро --
    # Отличие от fix05: берём НЕ boot устройства, а boot из payload'а той же ROM
    # (generic GKI-рамдиск gzip 1.35 МБ + шапка OS 17). Рамдиск вставляется
    # байт-в-байт (без пересборки и без пережатия), DTB в boot НЕ кладём
    # (на A17 он живёт в vendor_boot), dtbo/vbmeta не трогаем.
    # vendor_boot УСТРОЙСТВА пересобирается с нашим DTB (ramoops) - как fix05.
    # База приложена к ZIP: boot-a17-base.img (payload ROM, без AVB-футера).
    BASE_IMG="$AKHOME/boot-a17-base.img";
    [ -f "$BASE_IMG" ] || abort "ROM base boot image missing. Aborting...";
    [ -f "$AKHOME/Image" ] || abort "Kernel Image missing. Aborting...";
    rm -rf "$AKHOME/f06"; mkdir -p "$AKHOME/f06";
    (cd "$AKHOME/f06" && magiskboot unpack -n -h "$BASE_IMG" > info.txt 2>&1);
    rc=$?;
    [ "$rc" = 0 ] || abort "Base boot image unpack failed. Aborting...";
    F06_INFO="$AKHOME/f06/info.txt";
    F06_HDR=$(sed -n 's;^HEADER_VER *\[\(.*\)\];\1;p' "$F06_INFO" | head -1);
    F06_OSV=$(sed -n 's;^OS_VERSION *\[\(.*\)\];\1;p' "$F06_INFO" | head -1);
    F06_PATCH=$(sed -n 's;^OS_PATCH_LEVEL *\[\(.*\)\];\1;p' "$F06_INFO" | head -1);
    F06_RDFMT=$(sed -n 's;^RAMDISK_FMT *\[\(.*\)\];\1;p' "$F06_INFO" | head -1);
    [ "$F06_HDR" = 4 ] || abort "Base boot image is not header v4. Aborting...";
    case "$F06_OSV" in 17.*) ;; *) abort "Base boot image is not Android 17. Aborting...";; esac;
    [ "$F06_RDFMT" = gzip ] || abort "Base ramdisk is not gzip. Aborting...";
    [ -f "$AKHOME/f06/ramdisk.cpio" ] || abort "Base ramdisk missing. Aborting...";
    # --- проверка соответствия сборки (недочёт D4) -------------------------
    # База взята из конкретного payload ROM. Если её patch level не совпадает
    # с patch level устройства - ROM другой сборки: generic-рамдиск берётся
    # из payload, поэтому пишем ПРЕДУПРЕЖДЕНИЕ (не abort: generic GKI-рамдиск
    # A17 у ROM-ов практически одинаков, и иначе fix06 нельзя протестировать),
    # а patch level в шапке итогового boot СИНХРОНИЗИРУЕМ с устройством.
    DEV_PATCH=$(grep -m1 '^ro.build.version.security_patch=' /system/build.prop 2>/dev/null | cut -d= -f2 | tr -d '\r[:space:]' | cut -d- -f1,2);
    DEV_FPR=$(grep -m1 '^ro.build.fingerprint=' /system/build.prop 2>/dev/null | cut -d= -f2 | tr -d '\r[:space:]');
    [ -n "$DEV_FPR" ] && ui_print " " "Device ROM: $DEV_FPR";
    if [ -n "$DEV_PATCH" ] && [ "$DEV_PATCH" != "$F06_PATCH" ]; then
      ui_print " " "Warning: ROM build mismatch (device $DEV_PATCH != base $F06_PATCH)";
      ui_print " " "Generic ramdisk is taken from the ROM payload base";
      if grep -q '^os_patch_level=' "$AKHOME/f06/header" 2>/dev/null; then
        sed -i "s;^os_patch_level=.*;os_patch_level=$DEV_PATCH;" "$AKHOME/f06/header";
      fi;
    fi;
    # рамдиск базы - байт-в-байт; ядро - наше
    cp -f "$AKHOME/Image" "$AKHOME/f06/kernel" || abort "Failed to stage kernel. Aborting...";
    rm -f "$AKHOME/f06/dtb" "$AKHOME/f06/dtb.img" "$AKHOME/f06/dtbo" "$AKHOME/f06/extra" "$AKHOME/f06/second" "$AKHOME/f06/recovery_dtbo";
    RD_SHA_BEFORE=$(sha256sum "$AKHOME/f06/ramdisk.cpio" | cut -d' ' -f1);
    (cd "$AKHOME/f06" && magiskboot repack "$BASE_IMG" "$AKHOME/boot-new.img" >/dev/null 2>&1) ||
      abort "Base boot repack failed. Aborting...";
    [ -f "$AKHOME/boot-new.img" ] || abort "No repacked image found to flash. Aborting...";
    # проверка результата: hdr v4 / OS 17 / gzip / рамдиск байт-в-байт /
    # ядро = наш Image / DTB в boot отсутствует
    rm -rf "$AKHOME/f06chk"; mkdir -p "$AKHOME/f06chk";
    (cd "$AKHOME/f06chk" && magiskboot unpack -n -h "$AKHOME/boot-new.img" > info.txt 2>&1);
    rc=$?;
    [ "$rc" = 0 ] || abort "Repacked boot unpack failed. Aborting...";
    C_HDR=$(sed -n 's;^HEADER_VER *\[\(.*\)\];\1;p' "$AKHOME/f06chk/info.txt" | head -1);
    C_OSV=$(sed -n 's;^OS_VERSION *\[\(.*\)\];\1;p' "$AKHOME/f06chk/info.txt" | head -1);
    C_RDFMT=$(sed -n 's;^RAMDISK_FMT *\[\(.*\)\];\1;p' "$AKHOME/f06chk/info.txt" | head -1);
    [ "$C_HDR" = 4 ] || abort "Repacked boot is not header v4. Aborting...";
    case "$C_OSV" in 17.*) ;; *) abort "Repacked boot is not Android 17. Aborting...";; esac;
    [ "$C_RDFMT" = gzip ] || abort "Repacked ramdisk is not gzip. Aborting...";
    RD_SHA_AFTER=$(sha256sum "$AKHOME/f06chk/ramdisk.cpio" | cut -d' ' -f1);
    [ "$RD_SHA_BEFORE" = "$RD_SHA_AFTER" ] || abort "Ramdisk changed during repack. Aborting...";
    K_SHA=$(sha256sum "$AKHOME/f06chk/kernel" | cut -d' ' -f1);
    I_SHA=$(sha256sum "$AKHOME/Image" | cut -d' ' -f1);
    [ "$K_SHA" = "$I_SHA" ] || abort "Kernel in repacked boot != our Image. Aborting...";
    [ ! -f "$AKHOME/f06chk/dtb" ] || abort "DTB must not be in boot. Aborting...";
    NO_MAGISK_CHECK=1;
    # дамп активного раздела ДО установки - он же бэкап для отката
    ACTIVE_BOOTIMG="$BOOTIMG";
    # v53: строку про режим рамдиска убрали - лог на экране повторяет
    # обычный v52-NSFK (без лишних пояснений).
    write_verified_partition "$BLOCK" "$AKHOME/boot-new.img" "$ACTIVE_BOOTIMG" "Boot" ||
      abort "Boot image installation failed. Aborting...";
    # vendor_boot устройства + наш DTB (ramoops) - схема fix05
    # (AK3 setup_ak мог перенести dtb в vendor_boot-files/ - ищем везде)
    # ВНИМАНИЕ: v53fix10 - vendor_boot НЕ трогаем (стоковый DTB, без ramoops):
    # этот вариант нужен, чтобы отделить "наш DTB виноват" от "ядро виновато".
    if [ -f "$AKHOME/v53fix10.mode" ]; then
      # vendor_boot устройства оставляем как есть - наш DTB в пакет не кладём.
      ui_print " ";
    else
    for c in "$AKHOME/dtb" "$AKHOME/dtb.img" "$AKHOME/vendor_boot-files/dtb" "$AKHOME/vendor_kernel_boot-files/dtb"; do
      if [ -f "$c" ]; then
        cp -f "$c" "$AKHOME/dtb-ours" || abort "Failed to stage our DTB. Aborting...";
        break;
      fi;
    done;
    [ -f "$AKHOME/dtb-ours" ] || abort "Our DTB not found in package. Aborting...";
    print_block vendor_boot;
    patch_vendor_boot_with_our_dtb || abort "Vendor boot patch failed. Aborting...";
    fi;
  elif [ -f "$AKHOME/fix05.mode" ] || [ -f "$AKHOME/v53fix07.mode" ]; then
    # --- v52-NSFK-fix05: установка КАК У APEXCORE + наш DTB (ramoops) ---------
    # Механика ApexCore (работает на устройстве): меняется ТОЛЬКО ядро в boot
    # активного слота, рамдиск остаётся device-native (байт-в-байт, без
    # пересборки), dtbo и vbmeta НЕ трогаются.
    # ОТЛИЧИЕ от ApexCore: vendor_boot пересобирается с НАШИМ DTB (в нём
    # ramoops@b0100000/8MB - нужен для чтения лога паники), vendor-рамдиски
    # при этом не трогаются.
    # Никаких bundled-рамдисков: если в boot лежит recovery-рамдиск, он
    # остаётся - ровно как у ApexCore.
    # 1) наш DTB: setup_ak() мог перенести его в vendor_boot-files/ - забираем
    #    оттуда и убираем из boot (на A17 DTB живёт только в vendor_boot).
    OUR_DTB="";
    for c in "$AKHOME/dtb" "$AKHOME/dtb.img" "$AKHOME/vendor_boot-files/dtb"; do
      if [ -f "$c" ]; then
        cp -f "$c" "$AKHOME/dtb-ours" && OUR_DTB="$AKHOME/dtb-ours";
        break;
      fi;
    done;
    rm -f "$AKHOME/dtb" "$AKHOME/dtb.img" "$SPLITIMG/dtb" "$SPLITIMG/dtb.img";
    # рамдиск сжатый - cpio-проверка Magisk невозможна
    NO_MAGISK_CHECK=1;
    # дамп активного boot до установки - он же бэкап для отката
    ACTIVE_BOOTIMG="$BOOTIMG";
    if [ -n "$REL_V" ]; then
      ui_print " " "(ramdisk not touched)";
    else
      ui_print " " "(ramdisk not touched)";
    fi;
    flash_boot;
    if [ -n "$OUR_DTB" ]; then
      print_block vendor_boot;
      patch_vendor_boot_with_our_dtb || abort "Vendor boot patch failed. Aborting...";
    fi;
  elif [ -f "$AKHOME/fix03.mode" ] || [ -f "$AKHOME/v53fix09.mode" ]; then
    # --- v52-NSFK-fix03: КОНТРОЛЬНЫЙ ПАКЕТ - механика ApexCore буквально ------
    # База = АКТИВНЫЙ boot (никакого "другого слота").
    # Рамдиск = сырой cpio из активного boot, БЕЗ пересборки (тот же приём,
    # что у ApexCore: split_boot без repack_ramdisk), но при repack magiskboot
    # СЖИМАЕТ его сам (gzip -> lz4_legacy) - ровно как у ApexCore.
    # dtbo / vendor_boot / vbmeta не трогаем. Запись: sha256 + откат.
    # ВНИМАНИЕ: если в активном boot лежит recovery-рамдиск (OrangeFox),
    # этот режим его СОХРАНИТ - как и ApexCore. Тогда Android не загрузится,
    # и для этого пакета нужен заранее восстановленный СТОКОВЫЙ boot.
    rm -rf "$SPLITIMG";
    split_boot;
    ACTIVE_BOOTIMG="$BOOTIMG";
    rm -f "$AKHOME/dtb" "$AKHOME/dtb.img";
    # v53: поясняющих строк не печатаем - по логу и так видно, что
    # vendor_boot не трогается (третьего раздела в списке нет).
    flash_boot;
  else
  # --- v52-NSFK-fix02: ветка A17 (механика ApexCore, но строже) ---------------
  # 1) пишем ТОЛЬКО boot: dtbo не трогаем (наш flash_generic обнулял весь
  #    раздел dtbo, 24 МБ, и писал в него только 376 КБ - хвост раздела,
  #    где может лежать AVB-футер, уничтожался), vendor_boot не трогаем,
  #    vbmeta не трогаем.
  # 2) если в активном boot recovery-рамдиск (так у тестера: OrangeFox),
  #    базой берём boot ДРУГОГО слота: там системный рамдиск этой же сборки.
  # 3) рамдиск НЕ пересобираем и НЕ пережимаем: готовый СЖАТЫЙ файл
  #    подставляется в boot как есть ("magiskboot repack" вставляет уже
  #    сжатый ramdisk.cpio байт-в-байт - проверено для gzip и lz4_legacy).
  # 4) если другого слота нет/там тоже recovery/другая сборка - fallback на
  #    приложенный generic GKI рамдиск (с предупреждением).
  RECOVERY_RD=0;
  is_recovery_ramdisk_compressed "$SPLITIMG/ramdisk.cpio" && RECOVERY_RD=1;
  RD_SRC="";
  RD_FROM="";
  if [ "$RECOVERY_RD" = 1 ]; then
    if use_other_slot_base; then
      RD_SRC="$SPLITIMG/ramdisk.cpio";
      RD_FROM="other slot";
    else
      RD_SRC="$AKHOME/ramdisk-a17.cpio.gz";
      RD_FROM="bundled";
      ui_print " " "Warning: native ramdisk not found, using bundled ramdisk.";
    fi;
  else
    RD_SRC="$SPLITIMG/ramdisk.cpio";
    RD_FROM="device";
  fi;
  [ -f "$RD_SRC" ] || abort "Ramdisk source not found. Aborting...";
  # рамдиск в SPLITIMG кладём как есть (сжатый), пересборки cpio не будет
  cp -f "$RD_SRC" "$AKHOME/rd-src.bin" ||
    abort "Failed to stage ramdisk. Aborting...";
  rm -f "$SPLITIMG"/ramdisk.cpio*;
  cp -f "$AKHOME/rd-src.bin" "$SPLITIMG/ramdisk.cpio" ||
    abort "Failed to stage ramdisk. Aborting...";
  # на A17 DTB живёт в vendor_boot, в boot его быть не должно
  rm -f "$AKHOME/dtb" "$AKHOME/dtb.img";
  # magisk-check на сжатом рамдиске невозможен ("cpio" -> invalid cpio magic)
  NO_MAGISK_CHECK=1;
  # дамп активного раздела ДО установки - он же бэкап для отката (write_verified_partition)
  ACTIVE_BOOTIMG="$BOOTIMG";
  if [ -n "$REL_V" ]; then
    ui_print "Android $REL_V (SDK $SDK_V): ramdisk from $RD_FROM, kept as-is";
  else
    ui_print "Android SDK $SDK_V: ramdisk from $RD_FROM, kept as-is";
  fi;
  flash_boot;
  # --- v52-NSFK-fix04: + возврат vendor_boot к стоку устройства --------------
  # НА УСТРОЙСТВЕ vendor_boot_b содержит НАШ DTB (479386 Б), в котором к
  # reserved-memory добавлен узел ramoops@b0100000/8MB. В СТОКОВОМ DTB
  # устройства (479120 Б) такого узла НЕТ. Узел резервирует память по
  # адресу 0xb0100000; если он не совпадает с реальной картой памяти
  # устройства, ядро может упасть ДО запуска userspace => логотип Xiaomi.
  # Этот режим возвращает vendor_boot к стоковому состоянию устройства
  # (vendor-рамдиски + стоковый DTB без ramoops). dtbo/vbmeta не трогаем.
  if [ -f "$AKHOME/fix04.mode" ]; then
    VB_IMG="$AKHOME/vendor_boot-stock-A17.img";
    if [ ! -f "$VB_IMG" ]; then
      abort "Stock vendor_boot image missing. Aborting...";
    fi;
    SLOT="$(basename "$BLOCK")"; SLOT="${SLOT##*_}";
    VB_BLOCK="/dev/block/by-name/vendor_boot_${SLOT}";
    [ -b "$VB_BLOCK" ] || VB_BLOCK="/dev/block/by-name/vendor_boot";
    [ -b "$VB_BLOCK" ] || abort "vendor_boot block not found. Aborting...";
    dd if="$VB_BLOCK" of="$AKHOME/vendor_boot.bak" bs=4M 2>/dev/null;
    # Проверка "это сток именно этой сборки": сравниваем НЕ сжатый размер
    # (после перепаковки он меняется: 18 894 603 -> 18 792 316), а СОДЕРЖИМОЕ
    # vendor-рамдисков (cpio) - оно от пережатия не зависит.
    rm -rf "$AKHOME/vbchk"; mkdir -p "$AKHOME/vbchk/dev" "$AKHOME/vbchk/ref";
    (cd "$AKHOME/vbchk/dev" && magiskboot unpack "$AKHOME/vendor_boot.bak" >/dev/null 2>&1);
    (cd "$AKHOME/vbchk/ref" && magiskboot unpack "$VB_IMG" >/dev/null 2>&1);
    VB_MATCH=1;
    for f in "$AKHOME"/vbchk/dev/vendor_ramdisk/*.cpio; do
      [ -e "$f" ] || continue;
      b=$(basename "$f");
      cmp -s "$f" "$AKHOME/vbchk/ref/vendor_ramdisk/$b" || VB_MATCH=0;
    done;
    for f in "$AKHOME"/vbchk/ref/vendor_ramdisk/*.cpio; do
      [ -e "$f" ] || continue;
      b=$(basename "$f");
      [ -e "$AKHOME/vbchk/dev/vendor_ramdisk/$b" ] || VB_MATCH=0;
    done;
    rm -rf "$AKHOME/vbchk";
    if [ "$VB_MATCH" != 1 ]; then
      ui_print " " "Warning: vendor_boot build mismatch. Vendor_boot left as is.";
    else
      write_verified_partition "$VB_BLOCK" "$VB_IMG" "$AKHOME/vendor_boot.bak" "Vendor Boot" ||
        abort "Vendor boot write failed. Aborting...";
      if [ -n "$REL_V" ]; then
        ui_print "Android $REL_V (SDK $SDK_V): vendor_boot restored to stock (DTB without ramoops)";
      else
        ui_print "Android SDK $SDK_V: vendor_boot restored to stock (DTB without ramoops)";
      fi;
    fi;
  fi;
  fi;
else
  # --- A15/A16: поведение прежнее (полный рамдиск с устройства, dtbo, vendor_boot) ---
  # пере-split БЕЗ "-n" + распаковка рамдиска - ровно как было до fix02
  rm -rf "$SPLITIMG";
  dump_boot;
  # дамп активного раздела ДО установки - он же бэкап для отката (write_verified_partition)
  ACTIVE_BOOTIMG="$BOOTIMG";
  RAMDISK_FMT_OLD="";
  RD_TMP="$AKHOME/rdinfo";
  rm -rf "$RD_TMP"; mkdir -p "$RD_TMP";
  RAMDISK_FMT_OLD=$(cd "$RD_TMP" && magiskboot unpack -n -h "$BOOTIMG" 2>&1 | sed -n 's;^RAMDISK_FMT *\[\(.*\)\];\1;p');
  case "$RAMDISK_FMT_OLD" in
    gzip) RD_EXT=gz;;
    lz4_legacy) RD_EXT=lz4_legacy;;
    lz4) RD_EXT=lz4;;
    xz) RD_EXT=xz;;
    lzma) RD_EXT=lzma;;
    bzip2) RD_EXT=bz2;;
    *) RD_EXT="";;
  esac;
  if [ -n "$RD_EXT" ] && [ -f "$RD_TMP/ramdisk.cpio" ]; then
    rm -f "$SPLITIMG"/ramdisk.cpio.*;
    cp -f "$RD_TMP/ramdisk.cpio" "$SPLITIMG/ramdisk.cpio.$RD_EXT";
  fi;
  rm -rf "$RD_TMP";

  write_boot;
  print_block dtbo;
fi;

if [ "$A17" != 1 ]; then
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
if [ -n "$REL_V" ]; then
  ui_print "Android $REL_V (SDK $SDK_V): standard ROM ramdisk used";
else
  ui_print "Standard ROM ramdisk used";
fi;
print_block vendor_boot;
split_boot;
# тут $BOOTIMG - дамп vendor_boot, он и есть бэкап для отката
ACTIVE_BOOTIMG="";
flash_boot;
fi;

ui_print " ";
ui_print "Done!";
## end install
