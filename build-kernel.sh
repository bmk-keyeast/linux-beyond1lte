#!/bin/sh
# Kernel for the Galaxy S10+ (beyond2lte): omnipha's Exynos 9820 tree, developed and measured
# on the S10+, plus patches/ and the drivers a NAS / USB KVM needs.
# Output: $OUT/kernel.tar.zst with boot/s10, lib/modules and upstream's sound and Wi-Fi settings.
set -eu
TOP=$(cd "$(dirname "$0")" && pwd); . "$TOP/versions"
OUT=${OUT:-$TOP/out}; SRC=${SRC:-$OUT/linux}; LLVM=${LLVM:--17}
mkdir -p "$OUT"
if [ ! -d "$SRC/.git" ]; then
	git init -q "$SRC"; git -C "$SRC" remote add origin "$KERNEL_REPO"
	git -C "$SRC" fetch -q --depth 1 origin "$KERNEL_REV"
fi
cd "$SRC"; git checkout -q -f "$KERNEL_REV"
for p in "$TOP"/patches/*.patch; do git apply --verbose "$p"; done

M="make -j$(nproc) ARCH=arm64 LLVM=$LLVM LOCALVERSION="
$M beyond2lte_defconfig
scripts/config --set-str LOCALVERSION -s10plus --disable LOCALVERSION_AUTO \
	--disable DEBUG_INFO_BTF --enable DEBUG_INFO_NONE --disable DEBUG_INFO_DWARF5 \
	--module USB_SERIAL_CH341 --module USB_SERIAL_CP210X --module USB_SERIAL_FTDI_SIO --enable USB_ACM \
	--module USB_VIDEO_CLASS --enable USB_UAS \
	--module USB_NET_AX88179_178A --module USB_NET_CDCETHER --module USB_NET_CDC_NCM \
	--module NFSD --enable NFSD_V4 --module CIFS --module BTRFS_FS --module MD_RAID1 --module DM_CRYPT
$M olddefconfig
# root is mounted without an initramfs: these must be built in
for o in SCSI_UFS_EXYNOS PHY_SAMSUNG_UFS EXT4_FS EFI_PARTITION DEVTMPFS_MOUNT PSTORE_RAM USB_CONFIGFS_ACM; do
	grep -q "^CONFIG_$o=y" .config || { echo "CONFIG_$o is not built in" >&2; exit 1; }
done
for o in USB_SERIAL_CH341 USB_SERIAL_CP210X USB_VIDEO_CLASS USB_RTL8152 USB_NET_AX88179_178A NFSD DRM_PANFROST; do
	grep -q "^CONFIG_$o=[ym]" .config || { echo "CONFIG_$o is off" >&2; exit 1; }
done
$M Image modules exynos/exynos9820-beyond2lte.dtb

S=$OUT/stage; rm -rf "$S"; mkdir -p "$S/boot/s10"
cp arch/arm64/boot/Image "$S/boot/s10/Image"
cp arch/arm64/boot/dts/exynos/exynos9820-beyond2lte.dtb "$S/boot/s10/"
cp .config "$S/boot/s10/config"
$M INSTALL_MOD_PATH="$S" INSTALL_MOD_STRIP=1 modules_install >/dev/null
rm -f "$S"/lib/modules/*/build "$S"/lib/modules/*/source
make -C tools/s10-audio/alsa-ucm2 DESTDIR="$S" install
install -D -m 755 tools/s10-audio/beyond2lte-audio-route "$S/usr/local/sbin/beyond2lte-audio-route"
install -D -m 644 tools/s10-audio/beyond2lte-audio-route.service "$S/etc/systemd/system/beyond2lte-audio-route.service"
install -D -m 644 tools/s10-wifi/90-beyond2lte-wifi.conf "$S/etc/NetworkManager/conf.d/90-beyond2lte-wifi.conf"
tar -C "$S" --zstd -cf "$OUT/kernel.tar.zst" .
ls -l "$OUT/kernel.tar.zst" "$S/boot/s10"
