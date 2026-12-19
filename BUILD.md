# Build QGKI-HitCore

## Requirements
- Ubuntu 22.04+, ~30 GB free, ccache; AOSP clang-r614150 (clang 23.0.1) at /opt/kernel-tools/clang-r614150 (or any clang 17+);
- aarch64-linux-gnu- binutils.

## Steps
```bash
git clone <this-repo> && cd kernel_xiaomi_vili_qgki_hitcore_sm8350
cp arch/arm64/configs/vendor/vili_QGKI.config out/.config   # or use your saved .config
make O=out ARCH=arm64 CC="ccache clang" CROSS_COMPILE=aarch64-linux-gnu- \
     LLVM=1 LLVM_IAS=1 HOSTCC=clang HOSTLD=ld.lld HOSTAR=llvm-ar TARGET_PRODUCT=vili -j$(nproc) Image modules dtbs
bash package_vili.sh <version>     # packs AnyKernel3 zip into out/
```
Variants: set LOCALVERSION / disable CONFIG_KSU* for `-noroot` (see NOTES in repo history / changelogs).

## Output
- `out/arch/arm64/boot/Image`, `out/vili-QGKI-HitCore-<version>.zip`
