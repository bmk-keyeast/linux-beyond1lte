#!/bin/sh
# Build a minimal-init EL2 takeover test kernel for the Galaxy S10+.
# This is intentionally separate from build-kernel.sh / the s10plus release job.
set -eu

TOP=$(cd "$(dirname "$0")" && pwd)
. "$TOP/versions"
OUT=${OUT:-$TOP/out}
SRC=${SRC:-$OUT/linux}
LLVM=${LLVM:--17}
mkdir -p "$OUT"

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
	 DRM_FBDEV_EMULATION VIRTUALIZATION KVM KEXEC KEXEC_FILE; do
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

A=$OUT/artifact
rm -rf "$A"
mkdir -p "$A/boot/s10"
cp arch/arm64/boot/Image "$A/boot/s10/Image.prev"
cp arch/arm64/boot/dts/exynos/exynos9820-beyond2lte.dtb "$A/boot/s10/prev.dtb"
cp .config "$A/el2test.config"
cp "$TOP/el2test/README.md" "$A/EL2TEST-README.md"
cp "$TOP/el2test/install-el2test.sh" "$A/install-el2test.sh"
cp "$TOP/el2test/restore-el2test.sh" "$A/restore-el2test.sh"
chmod +x "$A/install-el2test.sh" "$A/restore-el2test.sh"
(
	cd "$A"
	sha256sum boot/s10/Image.prev boot/s10/prev.dtb > SHA256SUMS
)
ls -l "$A/boot/s10/Image.prev" "$A/boot/s10/prev.dtb"
