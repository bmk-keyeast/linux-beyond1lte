#!/bin/sh
# U-Boot for the S10+, as an Odin file (AP): boot.img -> boot, vbmeta.img -> vbmeta.
# chiffathefox's U-Boot at the commit omnipha's S10+ boots with, plus our environment and the
# pstore command. Header values are the SM-G975N stock boot.img's; the stock vbmeta checks boot
# by hash, so an empty one with verification off goes along.
set -eu
TOP=$(cd "$(dirname "$0")" && pwd); . "$TOP/versions"
OUT=${OUT:-$TOP/out}; UB=$OUT/u-boot; mkdir -p "$OUT"
if [ ! -d "$UB/.git" ]; then
	git init -q "$UB"; git -C "$UB" remote add origin "$UBOOT_REPO"
	git -C "$UB" fetch -q --depth 1 origin "$UBOOT_REV"
fi
cd "$UB"; git checkout -q -f "$UBOOT_REV"; git clean -qfdx
cp "$TOP/uboot/exynos-mobile.env" board/samsung/exynos-mobile/exynos-mobile.env
C=configs/exynos9820_defconfig
sed -i 's|^CONFIG_DEFAULT_DEVICE_TREE=.*|CONFIG_DEFAULT_DEVICE_TREE="exynos/exynos9820-beyond2lte"|' $C
# room for an uncompressed Image over 32 MiB
sed -i 's/^CONFIG_SYS_BOOTM_LEN=.*/CONFIG_SYS_BOOTM_LEN=0x8000000/' $C
printf 'CONFIG_CMD_PSTORE=y\nCONFIG_CMD_PSTORE_MEM_ADDR=0xfd910000\n' >> $C
make O=.output exynos9820_defconfig
grep -q '^CONFIG_CMD_PSTORE=y' .output/.config
make O=.output -j"$(nproc)"
cd "$OUT"; cp "$UB/.output/u-boot.bin" .
python3 "$TOP/mkbootimg-v1.py" u-boot.bin boot.img --base 0x10000000 --pagesize 2048 \
	--board SRPRI28E007KU --os-version 12.0.0 --os-patch-level 2023-04
printf SEANDROIDENFORCE >> boot.img
python3 "$TOP/make-vbmeta-disabled.py" vbmeta.img
T=s10plus-uboot.tar; rm -f $T $T.md5
tar --format=ustar -cf $T boot.img vbmeta.img; md5sum -t $T >> $T; mv $T $T.md5
ls -l u-boot.bin boot.img vbmeta.img $T.md5
