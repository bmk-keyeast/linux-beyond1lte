#!/bin/sh
# Kernel for the Galaxy S10+ (beyond2lte): omnipha's Exynos 9820 tree, developed and measured
# on the S10+, plus patches/ and the drivers a NAS / USB KVM needs.
# PREV=1 builds the fallback of U-Boot's "previous kernel" entry: the same tree and options with
# patches/0001 only, before USB 3, DisplayPort and the sensors were ported.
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
PREV=${PREV:-}; NEW="DRM_EXYNOS9820_DP DRM_DISPLAY_DP_AUX_CEC IIO_BCM4775_SHUB"; [ -z "$PREV" ] || NEW=
for p in "$TOP"/patches/${PREV:+0001}*.patch; do git apply --verbose "$p"; done

M="make -j$(nproc) ARCH=arm64 LLVM=$LLVM LOCALVERSION="
$M beyond2lte_defconfig
scripts/config --set-str LOCALVERSION "-s10plus${PREV:+-prev}" --disable LOCALVERSION_AUTO \
	--disable DEBUG_INFO_BTF --enable DEBUG_INFO_NONE --disable DEBUG_INFO_DWARF5 \
	--module USB_SERIAL_CH341 --module USB_SERIAL_CP210X --module USB_SERIAL_FTDI_SIO --enable USB_ACM \
	--enable MEDIA_USB_SUPPORT --module USB_VIDEO_CLASS --enable USB_UAS \
	--module USB_NET_AX88179_178A --module USB_NET_CDCETHER --module USB_NET_CDC_NCM \
	--enable DRM_EXYNOS9820_DP --enable MEDIA_CEC_SUPPORT --enable DRM_DISPLAY_DP_AUX_CEC \
	--disable IIO_SSP_BCM477X --module IIO_BCM4775_SHUB \
	--enable BLK_CGROUP --enable SECCOMP --enable SECCOMP_FILTER --module BRIDGE_NETFILTER --module MACVLAN --module IPVLAN \
	--module NETFILTER_XT_MATCH_ADDRTYPE --module NETFILTER_XT_MARK --module NFT_FIB_INET --module NFT_FIB_IPV4 --module NFT_FIB_IPV6 \
	--module NFSD --enable NFSD_V4 --module CIFS --module BTRFS_FS --enable BLK_DEV_MD --module MD_RAID1 --module DM_CRYPT
$M olddefconfig
# olddefconfig drops what lacks a dependency: name all of it at once
miss=
# root is mounted without an initramfs: these must be built in
for o in SCSI_UFS_EXYNOS PHY_SAMSUNG_UFS EXT4_FS EFI_PARTITION DEVTMPFS_MOUNT PSTORE_RAM USB_CONFIGFS_ACM \
	DRM_EXYNOS9820_DECON PHY_EXYNOS5_USBDRD TYPEC_MAX77705; do
	grep -q "^CONFIG_$o=y" .config || miss="$miss $o=y"
done
for o in USB_SERIAL_CH341 USB_SERIAL_CP210X USB_SERIAL_FTDI_SIO USB_ACM USB_VIDEO_CLASS USB_UAS USB_RTL8152 \
	USB_NET_AX88179_178A USB_NET_CDCETHER USB_NET_CDC_NCM NFSD CIFS BTRFS_FS MD_RAID1 DM_CRYPT DRM_PANFROST \
	BRCMFMAC BT_HCIUART VIDEO_SAMSUNG_S5P_MFC CHARGER_MAX77705 BATTERY_MAX17042 \
	$NEW BLK_CGROUP SECCOMP_FILTER BRIDGE_NETFILTER MACVLAN OVERLAY_FS VETH NFT_COMPAT NFT_MASQ \
	NETFILTER_XT_MATCH_ADDRTYPE NETFILTER_XT_MATCH_CONNTRACK NETFILTER_XT_TARGET_MASQUERADE NETFILTER_XT_MARK; do
	grep -q "^CONFIG_$o=[ym]" .config || miss="$miss $o"
done
[ -z "$miss" ] || { echo "missing from .config:$miss" >&2; exit 1; }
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
if [ -n "$PREV" ]; then
	mv "$S/boot/s10/Image" "$S/boot/s10/Image.prev"; mv "$S/boot/s10/exynos9820-beyond2lte.dtb" "$S/boot/s10/prev.dtb"
	rm -rf "$S/boot/s10/config" "$S/usr" "$S/etc"
fi
tar -C "$S" --zstd -cf "$OUT/kernel.tar.zst" .
ls -l "$OUT/kernel.tar.zst" "$S/boot/s10"
