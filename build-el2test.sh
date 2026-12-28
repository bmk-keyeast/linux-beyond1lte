#!/bin/sh
# Build a minimal-init EL2 takeover test kernel + Odin-flashable test bundle
# for the Galaxy S10+.
#
# The Odin AP tar contains our test U-Boot (boot.img), a disabled-verification
# vbmeta (vbmeta.img) and an ext4 test payload in cache.img (preferred) or
# recovery.img (fallback). Normal Ubuntu boot files are not touched.
set -eu

TOP=$(cd "$(dirname "$0")" && pwd)
. "$TOP/versions"
OUT=${OUT:-$TOP/out}
SRC=${SRC:-$OUT/linux}
LLVM=${LLVM:--17}
mkdir -p "$OUT"

# ---------------------------------------------------------------------------
# 1. Kernel with the EL2 test module and minimal initramfs
# ---------------------------------------------------------------------------
if [ ! -d "$SRC/.git" ]; then
	git init -q "$SRC"
	git -C "$SRC" remote add origin "$KERNEL_REPO"
	git -C "$SRC" fetch -q --depth 1 origin "$KERNEL_REV"
fi
cd "$SRC"
git checkout -q -f "$KERNEL_REV"
git clean -qfdx

# Add the test module to a directory that is always linked into vmlinux.
cp "$TOP/el2test/el2test.c" drivers/misc/el2test.c
printf '\nobj-y += el2test.o\n' >> drivers/misc/Makefile

# Build the tiny static PID 1 and wrap it in a newc cpio archive.
gcc -static -Os -Wall -Wextra -o "$OUT/init" "$TOP/el2test/init.c"
python3 "$TOP/el2test/mkcpio.py" "$OUT/init" "$OUT/initramfs.cpio"

M="make -j$(nproc) ARCH=arm64 LLVM=$LLVM LOCALVERSION="
$M beyond2lte_defconfig

# Enable the features we need for the next step (KVM/kexec) as well as the
# test kernel's built-in initramfs and screen console.
scripts/config \
	--set-str LOCALVERSION "-s10plus-el2test" \
	--disable LOCALVERSION_AUTO \
	--disable DEBUG_INFO_BTF \
	--enable DEBUG_INFO_NONE \
	--disable DEBUG_INFO_DWARF5 \
	--enable BLK_DEV_INITRD \
	--set-str INITRAMFS_SOURCE "$OUT/initramfs.cpio" \
	--enable INITRAMFS_COMPRESSION_NONE \
	--enable FRAMEBUFFER_CONSOLE \
	--enable VT_CONSOLE \
	--enable DRM_FBDEV_EMULATION \
	--enable VIRTUALIZATION \
	--enable KVM \
	--enable KEXEC \
	--enable KEXEC_FILE \
	--disable KEXEC_SIG \
	--disable KEXEC_SIG_FORCE

$M olddefconfig

for o in BLK_DEV_INITRD INITRAMFS_COMPRESSION_NONE FRAMEBUFFER_CONSOLE \
	 DRM_FBDEV_EMULATION DRM_SIMPLEDRM VIRTUALIZATION KVM KEXEC KEXEC_FILE; do
	grep -q "^CONFIG_$o=y" .config || {
		echo "missing CONFIG_$o=y in .config" >&2
		exit 1
	}
done
grep -q "^CONFIG_INITRAMFS_SOURCE=\"$OUT/initramfs.cpio\"" .config || {
	echo "missing initramfs source in .config" >&2
	exit 1
}

$M Image exynos/exynos9820-beyond2lte.dtb

# Sanity checks: the test code must be linked, and its strings must be in Image.
nm vmlinux | grep -q ' el2_test_init$'
grep -a -q 'EL2TEST: start on CPU' arch/arm64/boot/Image
grep -a -q 'EL2TEST: display: PASS' arch/arm64/boot/Image

# ---------------------------------------------------------------------------
# 2. Artifact: kernel files + docs (also usable with the old manual method)
# ---------------------------------------------------------------------------
A=$OUT/artifact
rm -rf "$A"
mkdir -p "$A/boot/s10" "$A/odin"
cp arch/arm64/boot/Image "$A/boot/s10/Image.prev"
cp arch/arm64/boot/dts/exynos/exynos9820-beyond2lte.dtb "$A/boot/s10/prev.dtb"
cp .config "$A/el2test.config"
cp "$TOP/el2test/README.md" "$A/EL2TEST-README.md"
cp "$TOP/el2test/install-el2test.sh" "$A/install-el2test.sh"
cp "$TOP/el2test/restore-el2test.sh" "$A/restore-el2test.sh"
chmod +x "$A/install-el2test.sh" "$A/restore-el2test.sh"

# ---------------------------------------------------------------------------
# 3. U-Boot with the "EL2 test (Odin image)" bootmenu entry
# ---------------------------------------------------------------------------
UB=$OUT/u-boot
if [ ! -d "$UB/.git" ]; then
	git init -q "$UB"
	git -C "$UB" remote add origin "$UBOOT_REPO"
	git -C "$UB" fetch -q --depth 1 origin "$UBOOT_REV"
fi
cd "$UB"
git checkout -q -f "$UBOOT_REV"
git clean -qfdx
cp "$TOP/el2test/exynos-mobile.env" board/samsung/exynos-mobile/exynos-mobile.env
C=configs/exynos9820_defconfig
sed -i 's|^CONFIG_DEFAULT_DEVICE_TREE=.*|CONFIG_DEFAULT_DEVICE_TREE="exynos/exynos9820-beyond2lte"|' $C
sed -i 's/^CONFIG_SYS_BOOTM_LEN=.*/CONFIG_SYS_BOOTM_LEN=0x8000000/' $C
printf 'CONFIG_CMD_PSTORE=y\nCONFIG_CMD_PSTORE_MEM_ADDR=0xfd910000\n' >> $C
make O=.output exynos9820_defconfig
grep -q '^CONFIG_CMD_PSTORE=y' .output/.config
make O=.output -j"$(nproc)"
make -s O=.output u-boot-initial-env
grep -q '^s10_el2_boot=' .output/u-boot-initial-env
grep -q '^s10_el2_args=.*maxcpus=1' .output/u-boot-initial-env
grep -q '^bootmenu_1=EL2 test' .output/u-boot-initial-env
cp .output/u-boot.bin "$OUT/u-boot-el2test.bin"
cp .output/u-boot-initial-env "$A/el2test-uboot-initial-env"

cd "$OUT"
python3 "$TOP/mkbootimg-v1.py" u-boot-el2test.bin el2test-boot.img \
	--base 0x10000000 --pagesize 2048 \
	--board SRPRI28E007KU --os-version 12.0.0 --os-patch-level 2023-04
printf SEANDROIDENFORCE >> el2test-boot.img
python3 "$TOP/make-vbmeta-disabled.py" el2test-vbmeta.img

# ---------------------------------------------------------------------------
# 4. ext4 test payload for cache/recovery (sparse image, as Odin expects)
# ---------------------------------------------------------------------------
PD=$OUT/el2-payload
rm -rf "$PD"
mkdir -p "$PD"
cp "$A/boot/s10/Image.prev" "$PD/Image"
cp "$A/boot/s10/prev.dtb" "$PD/prev.dtb"

RAW=$OUT/el2test-payload.ext4
SPARSE=$OUT/el2test-payload.img
rm -f "$RAW" "$SPARSE"
truncate -s 64M "$RAW"
mke2fs -q -t ext4 -L s10el2 -m 0 -O ^orphan_file,^metadata_csum_seed \
	-d "$PD" "$RAW"
debugfs -R 'stat /Image' "$RAW" 2>/dev/null | grep -q 'Type: regular'
debugfs -R 'stat /prev.dtb' "$RAW" 2>/dev/null | grep -q 'Type: regular'
img2simg "$RAW" "$SPARSE" 4096

# ---------------------------------------------------------------------------
# 5. Odin AP tars: boot.img + vbmeta.img + cache.img (or recovery.img)
# ---------------------------------------------------------------------------
make_tar() {
	dir=$1
	name=$2
	rm -rf "$dir"
	mkdir -p "$dir"
	cp "$OUT/el2test-boot.img" "$dir/boot.img"
	cp "$OUT/el2test-vbmeta.img" "$dir/vbmeta.img"
	cp "$SPARSE" "$dir/$name.img"
	(
		cd "$dir"
		T="$OUT/s10plus-el2test-$name.tar"
		rm -f "$T" "$T.md5"
		tar --format=ustar -cf "$T" boot.img vbmeta.img "$name.img"
		md5sum -t "$T" >> "$T"
		mv "$T" "$T.md5"
	)
}

make_tar "$OUT/odin-cache" cache
make_tar "$OUT/odin-recovery" recovery
cp "$OUT/s10plus-el2test-cache.tar.md5" "$A/odin/"
cp "$OUT/s10plus-el2test-recovery.tar.md5" "$A/odin/"

# Odin tar listing checks (tar ignores the MD5 text trailer with a warning).
tar -tf "$A/odin/s10plus-el2test-cache.tar.md5" 2>/dev/null | grep -q '^cache.img$'
tar -tf "$A/odin/s10plus-el2test-recovery.tar.md5" 2>/dev/null | grep -q '^recovery.img$'

(
	cd "$A"
	sha256sum boot/s10/Image.prev boot/s10/prev.dtb odin/*.tar.md5 \
		el2test.config el2test-uboot-initial-env EL2TEST-README.md \
		install-el2test.sh restore-el2test.sh > SHA256SUMS
)
ls -l "$A/boot/s10/Image.prev" "$A/boot/s10/prev.dtb" \
	"$A/odin/s10plus-el2test-cache.tar.md5" \
	"$A/odin/s10plus-el2test-recovery.tar.md5"
cat "$A/SHA256SUMS"
