#!/bin/bash
# s10-bt-addr against a virtual controller (hci_vhci + btvirt), as systemd runs it: old and new
set -u
modprobe hci_vhci && modprobe bluetooth || exit 1
btvirt -L -l1 > btvirt.log 2>&1 & sleep 3
mkdir -p e/bluetooth; echo 12:34:56:78:9A:BC > e/bluetooth/bt_addr; mkfs.ext4 -q -d e efs.img 16M
L=$(losetup -f --show efs.img); mkdir -p /dev/disk/by-partlabel; ln -sf $L /dev/disk/by-partlabel/efs
git show origin/s10plus:rootfs/usr/local/sbin/s10-bt-addr > old.sh; cp rootfs/usr/local/sbin/s10-bt-addr new.py; chmod +x old.sh new.py
sha256sum efs.img
for f in old.sh new.py; do
	echo "=== $f"; t=$SECONDS
	systemd-run -q --wait --pipe -p StandardInput=null -p RuntimeMaxSec=40 "$PWD/$f" < /dev/null; echo "exit $? after $((SECONDS - t))s"
done
sha256sum efs.img; cat btvirt.log | tail -5
