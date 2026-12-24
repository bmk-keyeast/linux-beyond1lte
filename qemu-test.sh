#!/bin/bash
# Boots the released image, with the released Image, on QEMU's "virt" board:
#   sudo bash qemu-test.sh ubuntu.tar.md5.xz <de> <kernel>      (mods/: pci-host-generic, bochs)
# A 460 GB USB disk stands in for the UFS, with dummy vendor and recovery partitions.
set -u
DE=$2 KERNEL=$3; mkdir -p shots mnt; bad=0
pass() { echo "PASS  $1"; }; fail() { echo "FAIL  $1"; bad=1; }
xz -dc "$1" > t; rm "$1"; tar -xf t userdata.img 2>/dev/null; rm t
simg2img userdata.img raw; rm userdata.img
truncate -s 460G disk
sgdisk -n 1:2048:+64M -c 1:vendor -n 2:0:+64M -c 2:recovery -n 3:0:0 -c 3:userdata disk >/dev/null
start() { sgdisk -i "$1" disk | awk '/First sector/{print $3}'; }
mkdir -p v/firmware; for f in bcmdhd_sta.bin_b1 bcmdhd_clm.blob mfc_fw.bin nvram.txt_CS01_semco_b1 bcm4375B1_semco.hcd; do echo dummy > v/firmware/$f; done
mkfs.ext4 -q -d v ven.img 64M; dd if=ven.img of=disk bs=512 seek=$(start 1) conv=notrunc status=none
printf 'xx<FormatVersion=1>\n<Crc=1>\n<BlobLength=10>\n<AsicVersion=0x004775B0>\n<Blob=0123456789>\nyy' | dd of=disk bs=512 seek=$(start 2) conv=notrunc status=none
dd if=raw of=disk bs=1M iflag=fullblock oflag=seek_bytes seek=$(($(start 3) * 512)) conv=notrunc,sparse status=none; rm raw

mount -o loop,offset=$(($(start 3) * 512)) disk mnt
cp mnt/boot/s10/Image Image
ssh-keygen -q -t ed25519 -N '' -f key; mkdir -p mnt/root/.ssh; cp key.pub mnt/root/.ssh/authorized_keys; chmod 700 mnt/root/.ssh
# the fixes under test, as build-rootfs.sh and build-kernel.sh install them
cp -r rootfs/usr rootfs/etc mnt/; chmod 755 mnt/usr/local/sbin/*
DESTDIR=$PWD/mnt sh wifi/install-beyond2lte-wifi-watchdog
ln -sf /etc/systemd/system/beyond2lte-wifi-watchdog.service mnt/etc/systemd/system/multi-user.target.wants/
umount mnt
mkdir -p ird/bin ird/dev ird/proc ird/new; cp "$(command -v busybox)" ird/bin/busybox
for m in mods/*; do case $m in *.zst) zstd -qd $m -o ird/$(basename $m .zst);; *.xz) xz -dc $m > ird/$(basename $m .xz);; *.gz) gzip -dc $m > ird/$(basename $m .gz);; *) cp $m ird/;; esac; done
cat > ird/init <<'I'
#!/bin/busybox sh
/bin/busybox mount -t devtmpfs d /dev
for m in /*.ko; do /bin/busybox insmod $m; done
until [ -b /dev/sda3 ]; do /bin/busybox sleep 0.2; done
/bin/busybox mount -t ext4 -o rw /dev/sda3 /new && /bin/busybox umount /dev
exec /bin/busybox switch_root /new /sbin/init
I
chmod +x ird/init; (cd ird; find . | cpio -o -H newc --quiet) > ird.cpio

qemu-system-aarch64 -M virt,gic-version=3 -cpu cortex-a76 -accel tcg,thread=multi,tb-size=1024 -smp 4 -m 6G \
	-kernel Image -initrd ird.cpio -append "console=tty0 loglevel=4 usbcore.autosuspend=-1 pstore.compress=none panic=10" \
	-device bochs-display,romfile=,xres=1280,yres=720 -device qemu-xhci,id=x,p2=8,p3=8 \
	-drive if=none,id=d,file=disk,format=raw,cache=unsafe -device usb-storage,drive=d,bus=x.0 \
	-netdev user,id=n,hostfwd=tcp:127.0.0.1:2222-:22 -device usb-net,netdev=n,bus=x.0 \
	-device usb-kbd,bus=x.0 -device usb-tablet,bus=x.0 -chardev null,id=c -device usb-serial,chardev=c,always-plugged=on,bus=x.0 \
	-display none -serial none -monitor unix:mon,server,nowait &
Q=$!
mon() { echo "$1" | socat - unix-connect:mon >/dev/null 2>&1; }
n=0; shot() { n=$((n + 1)); mon "screendump s.ppm"; sleep 2; pnmtopng s.ppm > "shots/$(printf %02d $n)-$1.png" 2>/dev/null; echo "      screenshot $n $1 (t=${SECONDS}s)"; }
S() { timeout "${T:-120}" ssh -i key -p 2222 -o BatchMode=yes -o ConnectTimeout=20 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR root@127.0.0.1 "$@"; }
SECONDS=0; ready=
sleep 45; shot early
while [ $SECONDS -lt 1500 ]; do
	kill -0 $Q 2>/dev/null || break
	if [ "$(S 'journalctl --list-boots -q | wc -l' 2>/dev/null)" -ge 2 ] 2>/dev/null; then ready=1; break; fi
	sleep 15; [ $((SECONDS / 15 % 8)) = 0 ] && shot booting
done
if [ -z "$ready" ]; then
	shot stuck; fail "no ssh after the first boot's restart"; kill $Q; sleep 2
	mount -o loop,ro,noload,offset=$(($(start 3) * 512)) disk mnt; journalctl -D mnt/var/log/journal --no-pager | tail -n 300; umount mnt; exit 1
fi
pass "first boot copied the firmware and restarted, ssh over a USB LAN adapter (t=${SECONDS}s)"
st=$(T=400 S 'systemctl is-system-running --wait'); [ "$st" = running ] && pass "system running (t=${SECONDS}s)" || fail "system state: $st"
echo "--- failed units"; S 'systemctl --failed --no-legend --plain; for u in $(systemctl --failed --no-legend --plain | cut -d" " -f1); do journalctl -b -u $u --no-pager | tail -n 8; done'
S 'uname -r' | grep -- "-$KERNEL\$" && pass "released $KERNEL kernel" || fail "kernel"
S 'df -h / | tail -1; df -B1G --output=size / | tail -1' | tee x; [ "$(tail -1 x)" -gt 440 ] && pass "root grown to the whole partition" || fail "root size"
S 'ls -l /usr/lib/firmware/brcm/ /usr/lib/firmware/mfc_fw.bin; cat /usr/lib/firmware/brcm/bcm4775-shub.patch' | tee x; grep -q '^<Blob=0123456789>' x && pass "firmware from vendor and recovery" || fail "firmware"
S 'journalctl -b -1 -u s10-firstboot -o cat --no-pager; swapon; free -m; ls /dev/ttyUSB* ; findmnt / ; lsblk; nmcli -t dev'
S 'test -c /dev/ttyUSB0' && pass "USB serial port" || fail "USB serial port"
echo "--- kernel errors"; S 'journalctl -b -k -p 3 --no-pager -o cat | sort | uniq -c | head -40'
echo "--- errors"; S 'journalctl -b -p 3 --no-pager | head -60'
echo "--- s10 units"; S "journalctl -b -u 's10-*' -u 'beyond2lte-*' --no-pager -o short | tail -n 30"
S 'lsusb; systemctl status --no-pager -n 5 beyond2lte-wifi-watchdog s10-bt-addr; systemctl list-jobs'
if [ "$DE" = desktop ]; then
	for i in $(seq 40); do S 'pgrep -u gdm gnome-shell' >/dev/null && break; sleep 15; done
	S 'pgrep -u gdm gnome-shell' >/dev/null && pass "login screen (t=${SECONDS}s)" || fail "login screen"
	sleep 60; shot greeter
	key() { for k in "$@"; do mon "sendkey $k"; sleep 0.6; done; }
	key ret; sleep 20; shot user
	key u b u n t u ret; sleep 25; shot expired
	key u b u n t u ret; sleep 20; shot newpw
	P="k v m minus s 1 0 p l u s x"
	key $P ret; sleep 20; shot again; key $P ret; sleep 30; shot login
	for i in $(seq 30); do S 'pgrep -u ubuntu gnome-shell' >/dev/null && break; sleep 10; done
	S 'pgrep -u ubuntu gnome-shell' >/dev/null && pass "desktop session after the forced password change (t=${SECONDS}s)" || fail "desktop session"
	sleep 120; shot desktop; sleep 60; shot desktop2
	S 'loginctl; coredumpctl --no-pager 2>/dev/null | tail; ls /var/crash'
fi
echo "--- docker"
T=1200 S 'export DEBIAN_FRONTEND=noninteractive; apt-get -qq update && apt-get -qq install -y --no-install-recommends docker.io iptables samba nfs-kernel-server >/dev/null 2>&1; docker run --rm -p 8080:80 alpine sh -c "id; wget -qO- http://example.com | head -c 60"' | tee x
grep -q 'uid=0' x && pass "Docker container" || fail "Docker container"
grep -qi 'doctype' x && pass "network in the container" || fail "network in the container"
S 'systemctl is-active docker smbd nfs-kernel-server; dmesg | grep -iE "oops|BUG|WARNING|call trace" | head' 
S 'poweroff'; for i in $(seq 60); do kill -0 $Q 2>/dev/null || break; sleep 3; done
kill -0 $Q 2>/dev/null && { fail "power off"; kill $Q; } || pass "power off"
sleep 1; L=$(losetup -f --show -o $(($(start 3) * 512)) disk); e2fsck -fn $L >/dev/null 2>&1 && pass "file system clean after power off" || fail "file system after power off"; losetup -d $L
exit $bad
