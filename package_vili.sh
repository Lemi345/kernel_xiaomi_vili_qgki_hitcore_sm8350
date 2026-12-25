#!/bin/bash
# package_vili.sh — Empaquetado AnyKernel3 para vili-hitcore
# Estructura fiel al kernel de referencia (qgki por swiitchOFF):
#   Image, dtb, dtbo.img, anykernel.sh, META-INF/, tools/,
#   modules/vendor/lib/modules/*.ko + modules.{load,dep,softdep,alias}
# Uso: bash package_vili.sh [version]
# Ejemplo: bash package_vili.sh v20

set -euo pipefail

# ─── Configuración ──────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KERNEL_DIR="$SCRIPT_DIR"
VERSION="${1:-custom}"
ZIP_NAME="vili-QGKI-HitCore-${VERSION}.zip"

OUT_DIR="${KERNEL_DIR}/out"
IMAGE_SRC="${OUT_DIR}/arch/arm64/boot/Image"
DTB_SRC="${OUT_DIR}/arch/arm64/boot/dts/vendor/qcom/lahaina-v2.1.dtb"
DTBO_SRC="${OUT_DIR}/arch/arm64/boot/dts/vendor/qcom/vili-sm8350-overlay.dtbo"
MODULES_ORDER="${OUT_DIR}/modules.order"

AK3_DIR="${KERNEL_DIR}/anykernel"

STAGING="${KERNEL_DIR}/out/anykernel-staging"
MODS_DIR="${STAGING}/modules/vendor/lib/modules"
ZIP_OUTPUT="${KERNEL_DIR}/out/${ZIP_NAME}"

export PATH="/opt/kernel-tools/clang-r522817/bin:$PATH"

# ─── Verificar prerequisitos ────────────────────────────────────
echo "=== Verificar prerequisitos ==="

for f in "$IMAGE_SRC" "$DTB_SRC" "$DTBO_SRC" "$MODULES_ORDER"; do
    if [ ! -f "$f" ]; then
        echo "❌ Falta: $f"
        echo "   Ejecuta primero: bash build_vili.sh all"
        exit 1
    fi
done
echo "  ✓ Image:        $(du -h "$IMAGE_SRC" | cut -f1)"
echo "  ✓ dtb:          $(du -h "$DTB_SRC" | cut -f1)"
echo "  ✓ dtbo:         $(du -h "$DTBO_SRC" | cut -f1)"

# ─── Crear staging ──────────────────────────────────────────────
echo ""
echo "=== Preparar empaquetado ==="
rm -rf "$STAGING"
mkdir -p "$MODS_DIR"
mkdir -p "${STAGING}/modules/system/lib/modules"

# ─── Copiar Image / dtb / anykernel framework ───────────────────
cp "$IMAGE_SRC" "${STAGING}/Image"
cp "$DTB_SRC" "${STAGING}/dtb"
echo "  ✓ Image y dtb copiados"

# ─── Generar dtbo.img (formato dt_table, 1 overlay) ─────────────
# dtbo.img всегда кладётся в ZIP. На A17 anykernel.sh его НЕ трогает
# (ветка использует flash_boot, не write_boot). На A15/A16 write_boot
# прошивает dtbo.img — старый рабочий способ, как в v50-ksu-susfs.
echo ""
echo "=== Generar dtbo.img ==="
python3 - "$DTBO_SRC" "${STAGING}/dtbo.img" <<'EOF'
import struct, sys

src, dst = sys.argv[1], sys.argv[2]
data = open(src, "rb").read()
size = len(data)
total = 32 + 32 + size
# header dt_table (big-endian, igual que mkdtimg)
hdr = struct.pack(">IIIIIIII",
    0xD7B7AB1E, total, 32, 32, 1, 32, 4096, 0)
# entry[0]
entry = struct.pack(">IIIIIIII", size, 64, 0, 0, 0, 0, 0, 0)
with open(dst, "wb") as f:
    f.write(hdr + entry + data)
print(f"  ✓ dtbo.img generado ({total} bytes, payload {size} bytes)")
EOF

# ─── Copiar módulos (todos los .ko del build) ───────────────────
echo ""
echo "=== Copiar módulos (order = modules.order) ==="

# Módulos que NO deben empaquetarse — causan problemas si se reemplazan
# por versiones compiladas desde nuestro fuente:
# - hwid.ko, msm_drm.ko: built-in (=y), circular dependency si se copian
# - TODOS los de techpack/audio/: el firmware ADSP stock espera módulos
#   audio con CRC y拓扑 exactas. Mezclar módulos compilados + stock causa
#   "unknown pin WSA_SPK1 OUT", ACDB -19/-100, y audio silencioso.
#   Todos se excluyen; las deps se agregan a modules.dep para auto-carga
#   de los .ko stock que permanecen en /vendor/lib/modules/.
# [NS 2026-10-28] Базовый реестр исключений ТИТАНИК-фильтра отменён:
# на нашем устройстве /vendor содержит Титаник-модули (чужой CRC) => любые
# "оставленные стоковыми" модули = мёртвый груз. Грузим ВСЁ, что собрано.
# В ядре вкомпилено (не генерируют .ko): hwid (MI_HARDWARE_ID=y), msm_drm
# (DISPLAY_BUILD=y), fts_touch + xiaomi_touch.
EXCLUDE_MODULES=(
    hwid.ko
    msm_drm.ko
)


MODULES_FOUND=()
while IFS= read -r rel; do
    [ -z "$rel" ] && continue
    name="${rel##*/}"
    # Skip excluded modules
    if printf '%s\n' "${EXCLUDE_MODULES[@]}" | grep -qx "$name"; then
        if [[ "$name" == *"_dlkm.ko" || "$name" == "us_prox_iio.ko" || "$name" == "mmhardware_sysfs_dlkm.ko" ]]; then
            echo "  ⏭️  $name — audio techpack (stock preserved), omitido"
        else
            echo "  ⏭️  $name — built-in (=y), omitido"
        fi
        continue
    fi
    mod="${OUT_DIR}/${rel}"
    if [ ! -f "$mod" ]; then
        # búsqueda de respaldo
        mod=$(find "$OUT_DIR" -name "$name" -not -path '*/anykernel-staging/*' 2>/dev/null | head -n1)
    fi
    if [ -z "${mod:-}" ] || [ ! -f "$mod" ]; then
        echo "  ⚠️  $name no encontrado — omitido"
        continue
    fi
    llvm-strip --strip-debug "$mod" -o "${MODS_DIR}/${name}"
    MODULES_FOUND+=("$name")
done < "$MODULES_ORDER"

echo "  ✓ ${#MODULES_FOUND[@]} módulos del kernel"

# ─── Copiar módulos vendor-only compatibles ─────────────────────
# Estos .ko no se construyen desde nuestro kernel pero son necesarios
# y son compatibles (CRC match). Se copian desde vendor_modules/
VENDOR_MODS_DIR="${KERNEL_DIR}/vendor_modules"
if [ -d "$VENDOR_MODS_DIR" ]; then
    echo ""
    echo "=== Copiar módulos vendor-only compatibles ==="
    for vko in "$VENDOR_MODS_DIR"/*.ko; do
        [ -f "$vko" ] || continue
        vname=$(basename "$vko")
        # skip si ya lo tenemos del build
        if printf '%s\n' "${MODULES_FOUND[@]}" | grep -qx "$vname"; then
            echo "  ⏭️  $vname — ya existe del build"
            continue
        fi
        llvm-strip --strip-debug "$vko" -o "${MODS_DIR}/${vname}"
        MODULES_FOUND+=("$vname")
        echo "  ✓ $vname (vendor-only)"
    done
fi

echo "  ✓ Total: ${#MODULES_FOUND[@]} módulos"

if [ "${#MODULES_FOUND[@]}" -eq 0 ]; then
    # v52-NSFK (esquema B completo): todos los controladores están integrados
    # en el kernel, no hay .ko externos. Esto NO es un error: el ZIP se arma
    # sin módulos y do.modules no despliega nada en el dispositivo
    # (guard por versión de Android en META-INF/.../update-binary).
    echo "  ℹ️  ningún módulo externo (esquema B: todo integrado en el kernel)"
fi

# ─── Metadata de módulos (modules.dep/softdep/alias) ──────────
echo ""
echo "=== Generar metadata de módulos ==="
# modules.load is intentionally NOT generated — the stock ROM ships with
# an empty modules.load and vendor_modprobe.sh reads it at boot.  Our .ko
# files are deployed to /vendor/lib/modules/ and loaded on demand by
# request_module() or by init.target.rc after fs_ready.
VENDOR_LOAD_ORDER=(
    # Audio (dependencia estricta APR → Q6 → ADSP → platform → machine → codec)
    apr_dlkm.ko
    q6_dlkm.ko
    q6_notifier_dlkm.ko
    q6_pdr_dlkm.ko
    adsp_loader_dlkm.ko
    native_dlkm.ko
    platform_dlkm.ko
    machine_dlkm.ko
    bolero_cdc_dlkm.ko
    pinctrl_lpi_dlkm.ko
    pinctrl_wcd_dlkm.ko
    wcd_core_dlkm.ko
    wcd9xxx_dlkm.ko
    wcd937x_dlkm.ko
    wcd937x_slave_dlkm.ko
    wcd938x_dlkm.ko
    wcd938x_slave_dlkm.ko
    mbhc_dlkm.ko
    swr_dlkm.ko
    swr_ctrl_dlkm.ko
    swr_dmic_dlkm.ko
    rx_macro_dlkm.ko
    tx_macro_dlkm.ko
    va_macro_dlkm.ko
    wsa_macro_dlkm.ko
    wsa883x_dlkm.ko
    snd_event_dlkm.ko
    hdmi_dlkm.ko
    stub_dlkm.ko
    cs35l41_dlkm.ko
    # Cámara (msm_drm es built-in, se omite por EXCLUDE_MODULES)
    camera.ko
    # Hardware (hwid es built-in, se omite por EXCLUDE_MODULES)
    qti_battery_charger_main.ko
    leds-qti-flash.ko
    xiaomi_touch.ko
    fts_touch_spi.ko
    fpc1020_tee.ko
    goodix_ta.ko
    goodix_tee.ko
    mi_thermal_interface.ko
    ir-spi.ko
    # Conectividad (cnss2 =m — stock .ko replaced by our compiled version)
    cnss2.ko
    icnss2.ko
    wlan.ko
    # Misc
    stmvl53l5.ko
    mmhardware_others.ko
    mmhardware_sysfs_dlkm.ko
    qcom_edac.ko
    rmnet_core.ko
    rmnet_ctl.ko
    rmnet_offload.ko
    rmnet_shs.ko
    btpower.ko
    bt_fm_slim.ko
    slimbus.ko
    slimbus-ngd.ko
    rdbg.ko
    radio-i2c-rtc6226-qca.ko
    llcc_perfmon.ko
)
# NOTE: modules.load is intentionally NOT generated — the stock ROM ships
# with an empty modules.load, and vendor_modprobe.sh (stock vendor_boot
# ramdisk) reads it at boot.  Overwriting it with our custom list causes
# vendor_modprobe.sh to attempt loading modules that conflict with
# built-in symbols → bootloop.  Our .ko files are deployed to
# /vendor/lib/modules/ and loaded on demand by request_module() or by
# init.target.rc after fs_ready.

# ─── Версия ядра: читаем ОДИН раз, и падаем если файла нет ─────────
#  (v32-катастрофа: модули имели vermagic ...-v31 при ядре ...-v32 =>
#   ядро отвергало ВСЕ 90 модулей => мёртвые HAL. Барьер от повтора —
#   guard vermagic ниже. Он обязан ВСЕГДА выполняться, поэтому если
#   kernel.release недоступен -> ABORT, а не молчаливый пропуск.)
KREL_FILE="${OUT_DIR}/include/config/kernel.release"
if [ ! -f "$KREL_FILE" ]; then
    echo "❌ ABORT: нет $KREL_FILE — невозможно проверить vermagic модулей"
    echo "   (защита от v32: модули со старым vermagic = мёртвые HAL)"
    exit 1
fi
KREL="$(cat "$KREL_FILE")"
if [ -z "$KREL" ]; then
    echo "❌ ABORT: $KREL_FILE пуст"
    exit 1
fi
echo "  ✓ kernel.release: $KREL"

# modules.dep/softdep/alias vía depmod en árbol temporal
# v52-NSFK: si no hay módulos (esquema B completo) no generamos metadata
# vacía — el dispositivo no recibirá ningún modules.dep nuestro.
if [ "${#MODULES_FOUND[@]}" -gt 0 ]; then
TMPMODS="${STAGING}/lib/modules/${KREL}"
mkdir -p "$TMPMODS"
for name in "${MODULES_FOUND[@]}"; do
    cp "${MODS_DIR}/${name}" "$TMPMODS/"
done

if command -v depmod &>/dev/null; then
    depmod -b "${STAGING}" "${KREL}" 2>/dev/null || true
    # transformar rutas del árbol temporal → estilo vendor
    if [ -f "$TMPMODS/modules.dep" ]; then
        # rutas relativas de depmod → estilo vendor (/vendor/lib/modules/)
        awk -v p="/vendor/lib/modules/" '{
            out=""
            for (i=1;i<=NF;i++) {
                f=$i
                if (f ~ /\.ko(\:|$)/) {
                    sub(/\.ko$/, "", f); sub(/\.ko:$/, "", f)
                    f = p f ".ko"
                    if ($i ~ /:$/) f = f ":"
                }
                out = (i == 1) ? f : out " " f
            }
            print out
        }' "$TMPMODS/modules.dep" > "${MODS_DIR}/modules.dep"
        echo "  ✓ modules.dep"
        # Safety net: remove msm_drm.ko from modules.dep if present
        # (excluded by EXCLUDE_MODULES but depmod may pick up stale copies)
        sed -i 's| /vendor/lib/modules/msm_drm\.ko||g' "${MODS_DIR}/modules.dep"
        # Fix: cnss2.ko has implicit dependencies on QMI service modules that
        # depmod doesn't detect. Add them manually so vendor_modprobe.sh loads
        # them before cnss2.
        sed -i 's|^/vendor/lib/modules/cnss2\.ko:|/vendor/lib/modules/cnss2.ko: /vendor/lib/modules/wlan_firmware_service_v01.ko /vendor/lib/modules/device_management_service_v01.ko|' "${MODS_DIR}/modules.dep"
        echo "  ✓ modules.dep (QMI deps patched for cnss2)"
    fi
    [ -f "$TMPMODS/modules.softdep" ] && cp "$TMPMODS/modules.softdep" "${MODS_DIR}/modules.softdep" && echo "  ✓ modules.softdep"
    [ -f "$TMPMODS/modules.alias" ] && cp "$TMPMODS/modules.alias" "${MODS_DIR}/modules.alias" && echo "  ✓ modules.alias"
else
    echo "  ⚠️  depmod no disponible — modules.dep vacío"
    : > "${MODS_DIR}/modules.dep"
fi
rm -rf "${STAGING}/lib"
else
    echo "  ℹ️  sin módulos externos — no se genera modules.dep/softdep/alias"
fi

# ─── Copiar AnyKernel3 framework ────────────────────────────────
echo ""
echo "=== Copiar AnyKernel3 framework ==="
cp "${AK3_DIR}/anykernel.sh" "${STAGING}/"
cp -r "${AK3_DIR}/META-INF" "${STAGING}/"
cp -r "${AK3_DIR}/tools" "${STAGING}/"
echo "  ✓ anykernel.sh, META-INF, tools"

# ─── Ramdisk genérico GKI (v52-NSFK) ─────────────────────────────
# En A17 el ramdisk de la partición boot es el "generic GKI" (1.35 MB: solo
# el binario init + directorios vacíos). Lo empaquetamos para que el
# instalador pueda SUSTITUIR un ramdisk de recovery (TWRP/OrangeFox) que
# encuentre en boot — esa es при causa del bootloop con cualquier kernel
# personalizado. En ROMs antiguos (A15/A16) el ramdisk de boot es completo
# (48.7 MB) y distinto, por eso allí el instalador solo avisa y conserva el
# ramdisk del dispositivo (comportamiento de siempre: no se rompen los ROMs
# viejos).
GKI_RAMDISK="${AK3_DIR}/ramdisk-a17.cpio.gz"
if [ -f "$GKI_RAMDISK" ]; then
    cp "$GKI_RAMDISK" "${STAGING}/ramdisk-a17.cpio.gz"
    echo "  ✓ ramdisk-a17.cpio.gz ($(du -h "$GKI_RAMDISK" | cut -f1))"
else
    echo "  ⚠️  falta ramdisk-a17.cpio.gz — el instalador abortará si boot contiene un recovery"
fi

# ─── Modo fix03 (control, compatible con ApexCore) ────────────────────────
# v52-NSFK-fix03: paquete de CONTROL - mecánica de ApexCore tal cual:
# base = boot del slot ACTIVO, ramdisk del propio boot (magiskboot lo
# recomprime), dtbo/vendor_boot/vbmeta intactos. El instalador activa este
# modo por la presencia del archivo "fix03.mode" dentro del ZIP.
if [[ "$VERSION" == *fix03* ]]; then
  echo "ApexCore-compatible control mode (v52-NSFK-fix03)" > "${STAGING}/fix03.mode"
  sed -i 's/-fix02 Kernel/-fix03 Kernel/' "${STAGING}/anykernel.sh"
  echo "  ✓ fix03.mode (modo ApexCore) + kernel.string -> fix03"
fi

# ─── Modo fix04 (restore de vendor_boot a stock del dispositivo) ───────────
# v52-NSFK-fix04: paquete de DIAGNÓSTICO. Además de la lógica de fix02
# (solo boot, ramdisk nativo tal cual), restaura vendor_boot al estado de
# fábrica del DISPOSITIVO: el stock DTB del dispositivo (479120 B) NO tiene
# el nodo reserved-memory/ramoops@b0100000/8MB que lleva nuestro DTB.
# El fichero stock vendor_boot vive fuera del repo del kernel (es específico
# del dispositivo y de su build 2026-12), por eso se copia al staging aquí.
if [[ "$VERSION" == *fix04* ]]; then
  echo "Vendor_boot restore mode (v52-NSFK-fix04)" > "${STAGING}/fix04.mode"
  sed -i 's/-fix02 Kernel/-fix04 Kernel/' "${STAGING}/anykernel.sh"
  VB_STOCK="${KERNEL_DIR}/../work/investigation/vendor_boot-stock-A17.img"
  if [[ ! -f "$VB_STOCK" ]]; then
    VB_STOCK="/kernel_skript_work/work/investigation/vendor_boot-stock-A17.img"
  fi
  if [[ -f "$VB_STOCK" ]]; then
    cp -f "$VB_STOCK" "${STAGING}/vendor_boot-stock-A17.img"
    echo "  ✓ fix04.mode + vendor_boot-stock-A17.img ($(stat -c%s "${STAGING}/vendor_boot-stock-A17.img") bytes)"
  else
    echo "  ✗ vendor_boot-stock-A17.img NO ENCONTRADO ($VB_STOCK) - fix04 no se puede empaquetar" >&2
    exit 1
  fi
fi

# ─── Modo fix05 (mecánica ApexCore + nuestro DTB con ramoops) ──────────────
# v52-NSFK-fix05: instalar EXACTAMENTE como ApexCore (que funciona en el
# dispositivo) y además conservar NUESTRO DTB en vendor_boot (ramoops).
#   - boot: slot ACTIVO, se cambia SÓLO el kernel; el ramdisk del dispositivo
#     se queda tal cual (byte a byte, sin recomprimir) - igual que ApexCore;
#   - vendor_boot: el del dispositivo + NUESTRO dtb; vendor ramdisks intactos;
#   - dtbo / vbmeta: NO se tocan;
#   - sin ramdisk-a17 incluido en el flujo (no hay fallback silencioso).
if [[ "$VERSION" == *fix05* ]]; then
  echo "ApexCore-style install + our DTB (v52-NSFK-fix05)" > "${STAGING}/fix05.mode"
  sed -i 's/-fix02 Kernel/-fix05 Kernel/' "${STAGING}/anykernel.sh"
  # en fix05 NO hay ramdisk genérico empaquetado: el ramdisk del dispositivo
  # se conserva tal cual (no hay fallback silencioso)
  rm -f "${STAGING}/ramdisk-a17.cpio.gz"
  echo "  ✓ fix05.mode (modo ApexCore + DTB propio) + kernel.string -> fix05"
fi

# ─── Modo fix06 (base = boot del payload ROM + nuestro kernel) ──────────────
# v52-NSFK-fix06: la base de instalación NO es el boot del dispositivo, sino el
# boot del PAYLOAD de la ROM (hdr v4, Android 17, ramdisk genérico GKI gzip de
# 1.35 MB). El instalador sustituye SOLO el kernel por el nuestro, inserta el
# ramdisk byte a byte (sin recomprimir) y parchea vendor_boot con NUESTRO dtb
# (ramoops) igual que fix05. dtbo / vbmeta NO se tocan.
# La base se recorta al final del contenido real: fuera hay ~143 MB de relleno
# y el pie AVB (hash del kernel de la ROM, inválido para nuestro Image), así
# que se elimina también el pie AVB (últimos 64 bytes con magic "AVBf").
A17_BASE_SRC="${A17_BASE_SRC:-/home/dani345/work/crdroid_20261205/boot-20261205.img}"
if [[ "$VERSION" == *fix06* ]]; then
  echo "ROM-payload base mode (v52-NSFK-fix06)" > "${STAGING}/fix06.mode"
  sed -i 's/-fix02 Kernel/-fix06 Kernel/' "${STAGING}/anykernel.sh"
  if [[ ! -f "$A17_BASE_SRC" ]]; then
    echo "  ✗ boot del payload ROM NO ENCONTRADO ($A17_BASE_SRC) - fix06 no se puede empaquetar" >&2
    exit 1
  fi
  python3 - "$A17_BASE_SRC" "${STAGING}/boot-a17-base.img" "${AK3_DIR}/ramdisk-a17.cpio.gz" <<'PYEOF'
import struct, sys, hashlib
src, dst, gki = sys.argv[1], sys.argv[2], sys.argv[3]
d = open(src, 'rb').read()
magic, ksz, rsz, osv, hsz, res4, hver = struct.unpack_from('<8sIIIIII', d, 0)
if magic != b'ANDROID!' or hsz <= 0 or ksz <= 0 or rsz <= 0:
    sys.exit('ABORT: el boot de origen no parece una imagen ANDROID! v4')
page = 4096
al = lambda x: (x + page - 1) // page * page
roff = al(hsz + ksz)
end = roff + al(rsz)
if end > len(d):
    sys.exit('ABORT: offsets del header fuera de rango')
rd = d[roff:roff + rsz]
if rd[:2] != b'\x1f\x8b':
    sys.exit('ABORT: el ramdisk del payload no es gzip')
rd_sha = hashlib.sha256(rd).hexdigest()
try:
    gki_sha = hashlib.sha256(open(gki, 'rb').read()).hexdigest()
    if gki_sha != rd_sha:
        sys.exit('ABORT: ramdisk-a17.cpio.gz del repo != ramdisk del payload (%s != %s)' % (gki_sha, rd_sha))
except FileNotFoundError:
    pass
open(dst, 'wb').write(d[:end])
print('  ✓ boot-a17-base.img: %d bytes (hdr v4, kernel %d, ramdisk %d gzip, sin pie AVB)' % (end, ksz, rsz))
print('    ramdisk sha256 = %s' % rd_sha)
PYEOF
  # en fix06 la base ya trae el ramdisk genérico: no hace falta el extra
  rm -f "${STAGING}/ramdisk-a17.cpio.gz"
  echo "  ✓ fix06.mode (base = payload ROM) + kernel.string -> fix06"
fi

# ─── Modos v53: tres variantes de instalación para A17 (15.12.2026) ────────
# El KERNEL es el mismo en las tres (v53: OVERLAY_FS_METACOPY=n +
# OVERLAY_FS_REDIRECT_DIR=n, clang 23.0.1 r614150 como el de ApexCore).
# Различаются ТОЛЬКО способ установки - так каждая переменная проверяется
# отдельно:
#
#   v53fix07 - "тактика эталона" (решение владельца 15.12):
#       boot  = kernel nuestro + ramdisk del DISPOSITIVO tal cual
#               (magiskboot lo recomprime, igual que ApexCore);
#       vendor_boot = el del dispositivo + NUESTRO dtb (ramoops);
#       dtbo / vbmeta NO se tocan; /vendor NO se toca.
#   v53fix08 - base 100% stock:
#       boot  = kernel nuestro + ramdisk genérico GKI del PAYLOAD de la ROM
#               (hdr v4, Android 17, gzip) - la base ya existe (fix06);
#       vendor_boot = el del dispositivo + NUESTRO dtb (ramoops);
#       dtbo / vbmeta NO se tocan.
#   v53fix09 - "referente puro" (ApexCore literal):
#       boot  = kernel nuestro + ramdisk del dispositivo tal cual;
#       vendor_boot NO se toca (DTB stock, sin ramoops => sin pstore);
#       dtbo / vbmeta NO se tocan.
#
# La mecánica de instalación ya está implementada y probada en los modos
# fix05 (fix07), fix06 (fix08) y fix03 (fix09) del anykernel.sh: aquí sólo
# se activan esos caminos con el kernel v53 y nombres propios.
if [[ "$VERSION" == *v53*fix07* || "$VERSION" == *v54*fix07* || "$VERSION" == *v55*fix07* || "$VERSION" == *v56*fix07* || "$VERSION" == *v57*fix07* || "$VERSION" == *v58*fix07* ]]; then
  if [[ "$VERSION" == *v58* ]]; then
    KERNEL_LABEL="QGKI-HitCore-v58-ksu-susfs Kernel"
  elif [[ "$VERSION" == *v57* ]]; then
    KERNEL_LABEL="QGKI-HitCore-v57-ksu-susfs Kernel"
  elif [[ "$VERSION" == *v56* ]]; then
    KERNEL_LABEL="QGKI-HitCore-v56-ksu-susfs Kernel"
  elif [[ "$VERSION" == *v55* ]]; then
    KERNEL_LABEL="QGKI-HitCore-v55-fake-uname Kernel"
  elif [[ "$VERSION" == *v54* ]]; then
    KERNEL_LABEL="QGKI-HitCore-v54-noroot Kernel"
  else
    KERNEL_LABEL="QGKI-HitCore-v53 Kernel"
  fi
  echo "ApexCore-style install + our DTB (${VERSION})" > "${STAGING}/v53fix07.mode"
  sed -i "s/QGKI-HitCore-v52-NSFK-fix02 Kernel/${KERNEL_LABEL}/" "${STAGING}/anykernel.sh"
  rm -f "${STAGING}/ramdisk-a17.cpio.gz"
  echo "  ✓ v53fix07.mode (kernel + ramdisk dispositivo + nuestro DTB/ramoops, ${VERSION})"
elif [[ "$VERSION" == *v53*fix08* || "$VERSION" == *v53*fix10* ]]; then
  if [[ "$VERSION" == *v53*fix10* ]]; then
    MODE_FILE="v53fix10.mode"
    MODE_DESC="ROM-payload base + stock DTB, vendor_boot untouched (v53-fix10)"
  else
    MODE_FILE="v53fix08.mode"
    MODE_DESC="ROM-payload base + our DTB (v53-fix08)"
  fi
  echo "$MODE_DESC" > "${STAGING}/${MODE_FILE}"
  sed -i 's/QGKI-HitCore-v52-NSFK-fix02 Kernel/QGKI-HitCore-v53 Kernel/' "${STAGING}/anykernel.sh"
  if [[ ! -f "$A17_BASE_SRC" ]]; then
    echo "  ✗ boot del payload ROM NO ENCONTRADO ($A17_BASE_SRC) - v53fix08 no se puede empaquetar" >&2
    exit 1
  fi
  python3 - "$A17_BASE_SRC" "${STAGING}/boot-a17-base.img" "${AK3_DIR}/ramdisk-a17.cpio.gz" <<'PYEOF'
import struct, sys, hashlib
src, dst, gki = sys.argv[1], sys.argv[2], sys.argv[3]
d = open(src, 'rb').read()
magic, ksz, rsz, osv, hsz, res4, hver = struct.unpack_from('<8sIIIIII', d, 0)
if magic != b'ANDROID!' or hsz <= 0 or ksz <= 0 or rsz <= 0:
    sys.exit('ABORT: el boot de origen no parece una imagen ANDROID! v4')
page = 4096
al = lambda x: (x + page - 1) // page * page
roff = al(hsz + ksz)
end = roff + al(rsz)
if end > len(d):
    sys.exit('ABORT: offsets del header fuera de rango')
rd = d[roff:roff + rsz]
if rd[:2] != b'\x1f\x8b':
    sys.exit('ABORT: el ramdisk del payload no es gzip')
rd_sha = hashlib.sha256(rd).hexdigest()
try:
    gki_sha = hashlib.sha256(open(gki, 'rb').read()).hexdigest()
    if gki_sha != rd_sha:
        sys.exit('ABORT: ramdisk-a17.cpio.gz del repo != ramdisk del payload (%s != %s)' % (gki_sha, rd_sha))
except FileNotFoundError:
    pass
open(dst, 'wb').write(d[:end])
print('  ✓ boot-a17-base.img: %d bytes (hdr v4, kernel %d, ramdisk %d gzip, sin pie AVB)' % (end, ksz, rsz))
print('    ramdisk sha256 = %s' % rd_sha)
PYEOF
  rm -f "${STAGING}/ramdisk-a17.cpio.gz"
  if [[ "$VERSION" == *v53*fix10* ]]; then
    # vendor_boot НЕ трогаем => наш DTB не нужен и не упаковывается
    rm -f "${STAGING}/dtb"
    echo "  ✓ ${MODE_FILE} (base = payload ROM + DTB de stock, vendor_boot intacto)"
  else
    echo "  ✓ ${MODE_FILE} (base = payload ROM + nuestro DTB/ramoops)"
  fi
elif [[ "$VERSION" == *v53*fix09* ]]; then
  echo "ApexCore-pure control (v53-fix09)" > "${STAGING}/v53fix09.mode"
  sed -i 's/QGKI-HitCore-v52-NSFK-fix02 Kernel/QGKI-HitCore-v53 Kernel/' "${STAGING}/anykernel.sh"
  rm -f "${STAGING}/ramdisk-a17.cpio.gz"
  # el dtb propio NO se usa en este modo: vendor_boot no se toca
  rm -f "${STAGING}/dtb"
  echo "  ✓ v53fix09.mode (sólo kernel; vendor_boot intacto, sin DTB propio)"
fi

# ─── Copiar wifi-modules.sh + .rc ────────────────────────────────
WIFI_SCRIPT="${KERNEL_DIR}/modules/vendor/etc/init/wifi-modules.sh"
WIFI_RC="${KERNEL_DIR}/modules/vendor/etc/init/wifi-modules.rc"
if [[ "$VERSION" != *v54* && "$VERSION" != *v55* && "$VERSION" != *v56* && "$VERSION" != *v57* && "$VERSION" != *v58* ]] && [ -f "$WIFI_SCRIPT" ]; then
    mkdir -p "${STAGING}/modules/vendor/etc/init"
    cp "$WIFI_SCRIPT" "${STAGING}/modules/vendor/etc/init/wifi-modules.sh"
    chmod 755 "${STAGING}/modules/vendor/etc/init/wifi-modules.sh"
    echo "  ✓ wifi-modules.sh"
fi
if [[ "$VERSION" != *v54* && "$VERSION" != *v55* && "$VERSION" != *v56* && "$VERSION" != *v57* && "$VERSION" != *v58* ]] && [ -f "$WIFI_RC" ]; then
    mkdir -p "${STAGING}/modules/vendor/etc/init"
    cp "$WIFI_RC" "${STAGING}/modules/vendor/etc/init/wifi-modules.rc"
    echo "  ✓ wifi-modules.rc"
fi

# ─── Guard: vermagic модулей == release ядра ──────────────────────
#  (история: в zip v32 модули имели vermagic ...-v31 при ядре ...-v32 =>
#   ядро отвергало ВСЕ 90 модулей => мёртвые HAL. Проверяем до zip.)
#  KREL уже прочитан выше (с ABORT при отсутствии файла) => guard
#  выполняется ВСЕГДА, а не "если файл нашёлся".
BADV=0
for ko in "${MODS_DIR}"/*.ko; do
    [ -f "$ko" ] || continue
    vm="$(strings "$ko" 2>/dev/null | grep -m1 -oE '[0-9]+\.[0-9]+\.[0-9]+[^ ]* SMP' || true)"
    if [ -n "$vm" ] && [ "$vm" != "$KREL SMP" ]; then
        echo "  ❌ VERMAGIC MISMATCH: $(basename "$ko") = '$vm' (kernel = '$KREL')"
        BADV=1
    fi
done
if [ "$BADV" -eq 1 ]; then
    echo "  ❌ ABORT: vermagic de módulos != kernel.release — rebuild modules (make modules)"
    exit 1
fi
echo "  ✓ vermagic OK ($KREL)"

# ─── Guard: DAI-link del altavoz cs35l41.1-0041 ───────────────────
#  (historia: en v34 faltaba TARGET_PRODUCT=vili en make => msm_dailink.h
#   compilaba la rama #else (msm-stub-codec) => el amplificador del
#   altavoz no estaba en la tarjeta de sonido => silencio total.
#   Sin TARGET_PRODUCT=vili el .ko NO contiene la cadena "cs35l41.1-0041".)
MACHINE_KO="${MODS_DIR}/machine_dlkm.ko"
# ВАЖНО: grep -c, а НЕ grep -q!
#  Под `set -o pipefail` пайп `strings BIG | grep -q PAT` даёт 141 (SIGPIPE:
#  grep выходит раньше, strings ловит EPIPE) => пайп считается "не нашёл" =>
#  ЛОЖНЫЙ ABORT. Воспроизведено на реальном Image 46 МБ: 25/25 прогонов.
#  grep -c читает ввод до конца => SIGPIPE невозможен.
if [ -f "$MACHINE_KO" ]; then
    HITS=$(strings "$MACHINE_KO" 2>/dev/null | grep -c "cs35l41.1-0041" || true)
    if [ "${HITS:-0}" -eq 0 ]; then
        echo "  ❌ machine_dlkm.ko NO contiene 'cs35l41.1-0041'"
        echo "     => falta TARGET_PRODUCT=vili en el make (rama VILI de msm_dailink.h)"
        echo "     => el amplificador del altavoz no estaría en la tarjeta de sonido"
        exit 1
    fi
    echo "  ✓ DAI altavoz cs35l41.1-0041 presente en machine_dlkm.ko"
else
    # v36+: machine_dlkm está BUILT-IN (schem B, capa 1) => el .ko no existe.
    # En ese caso el amplificador debe estar DENTRO del Image.
    IMG_SRC="${OUT_DIR}/arch/arm64/boot/Image"
    if [ ! -f "$IMG_SRC" ]; then
        echo "  ❌ ABORT: нет ни machine_dlkm.ko, ни Image — guard DAI не может проверить DAI-линк"
        echo "     (Image входит в prerequisites, значит дерево сборки повреждено)"
        exit 1
    fi
    HITS=$(strings "$IMG_SRC" 2>/dev/null | grep -c "cs35l41.1-0041" || true)
    if [ "${HITS:-0}" -eq 0 ]; then
        echo "  ❌ machine_dlkm.ko ausente (built-in) Y 'cs35l41.1-0041' NO está en Image"
        echo "     => falta TARGET_PRODUCT=vili en el make (rama VILI de msm_dailink.h)"
        echo "     => el amplificador del altavoz no estaría en la tarjeta de sonido"
        exit 1
    fi
    echo "  ✓ DAI altavoz cs35l41.1-0041 presente en Image (machine_dlkm built-in)"
fi

# ─── Guard: defines de compilación ─────────────────────────────────
#  El string "cs35l41.1-0041" aparece también como default sin define
#  (cs35l41.c:1386), por eso el .ko del codec no sirve como prueba.
#  La prueba real es que el objeto se compiló con CONFIG_TARGET_PRODUCT_VILI
#  (rama VILI de msm_dailink.h + SPK_DAI_NAME correcto en cs35l41.c).
for cmd_file in \
    "${OUT_DIR}/techpack/audio/asoc/.lahaina.o.cmd" \
    "${OUT_DIR}/techpack/audio/asoc/codecs/cs35l41/.cs35l41.o.cmd"
do
    if [ -f "$cmd_file" ]; then
        if ! grep -q "CONFIG_TARGET_PRODUCT_VILI" "$cmd_file"; then
            echo "  ❌ $(basename "$cmd_file") compilado SIN CONFIG_TARGET_PRODUCT_VILI"
            echo "     => falta TARGET_PRODUCT=vili en el make (build_vili.sh / resume_build.sh)"
            exit 1
        fi
        echo "  ✓ define VILI presente en $(basename "$cmd_file")"
    else
        # Не молча пропускаем: без .cmd нельзя подтвердить TARGET_PRODUCT_VILI.
        echo "  ⚠ $(basename "$cmd_file") отсутствует — проверка define VILI пропущена"
    fi
done

# ─── Crear zip ──────────────────────────────────────────────────
echo ""
echo "=== Crear zip ==="
mkdir -p "$(dirname "$ZIP_OUTPUT")"
rm -f "$ZIP_OUTPUT"
cd "$STAGING"
zip -r9 "$ZIP_OUTPUT" . -x '*.git*'
cd "$KERNEL_DIR"

# ─── Verificar zip ──────────────────────────────────────────────
echo ""
echo "=== Verificar zip ==="

if ! unzip -t "$ZIP_OUTPUT" &>/dev/null; then
    echo "❌ Error: zip corrupto"
    exit 1
fi

ZIP_CONTENTS=$(unzip -l "$ZIP_OUTPUT" 2>/dev/null)

# v53fix09 ("referente puro") y v53fix10 (GKI + DTB de stock) no incluyen
# nuestro dtb: el vendor_boot del dispositivo queda intacto y por tanto no hay
# DTB que exigir.
# v53 (A17): dtbo.img NO se empaqueta (dtbo no se toca) - no lo exigimos y
# comprobamos además que NO está dentro del ZIP.
REQUIRED_FILES=("Image" "anykernel.sh" "META-INF/com/google/android/update-binary")
if [[ "$VERSION" != *v53*fix09* ]] && [[ "$VERSION" != *v53*fix10* ]]; then
    REQUIRED_FILES=("Image" "dtb" "dtbo.img" "anykernel.sh" "META-INF/com/google/android/update-binary")
fi

for required in "${REQUIRED_FILES[@]}"; do
    if echo "$ZIP_CONTENTS" | grep -q "$required"; then
        echo "  ✓ $required"
    else
        echo "  ❌ FALTA: $required"
        exit 1
    fi
done

if [[ "$VERSION" == *v53* || "$VERSION" == *v54* || "$VERSION" == *v55* || "$VERSION" == *v56* || "$VERSION" == *v57* || "$VERSION" == *v58* ]]; then
    if echo "$ZIP_CONTENTS" | grep -q "dtbo.img"; then
        echo "  ✓ dtbo.img presente del ZIP (procesará A15/A16, ignorará A17)"
    else
        echo "  ⚠ dtbo.img no está en el ZIP - A15/A16 no recibirán dtbo"
    fi
fi

MODULE_COUNT=$(echo "$ZIP_CONTENTS" | grep -c '\.ko$' || true)
echo "  ✓ ${MODULE_COUNT} módulos .ko en el zip"

# ─── Verificar resultado ────────────────────────────────────────
echo ""
echo "=== Resultado ==="
SIZE=$(du -h "$ZIP_OUTPUT" | cut -f1)
echo "✅ Zip creado y verificado exitosamente"
echo "   Archivo: ${ZIP_OUTPUT}"
echo "   Tamaño:  ${SIZE}"
echo ""
echo "Para flashear:"
echo "   adb sideload ${ZIP_OUTPUT}"