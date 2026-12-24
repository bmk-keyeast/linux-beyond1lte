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
	-display none -serial none -monitor unix:mon,server,nowait -qmp unix:qmp,server,nowait &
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

T=400 S 'systemctl is-system-running --wait' ; f=$(S 'systemctl --failed --no-legend --plain' | awk '{print $1}' | grep -v '^s10-bt-addr.service$')	# no Bluetooth controller here
[ -z "$f" ] && pass "all units but the Bluetooth address (no controller in the VM)" || fail "failed units: $f"
S 'uname -r' | grep -q -- "-$KERNEL\$" && pass "$KERNEL kernel" || fail "kernel"
[ "$(S 'df --output=size -BG / | tail -1 | tr -dc 0-9')" -gt 400 ] && pass "root grown" || fail "root size"
S 'ls /dev/ttyUSB0' >/dev/null && pass "USB serial" || fail "USB serial"
T=1200 S 'export DEBIAN_FRONTEND=noninteractive; apt-get -qq update && apt-get -qq install -y --no-install-recommends docker.io iptables samba nfs-kernel-server >/dev/null 2>&1; docker run --rm -p 8080:80 alpine sh -c "id; wget -qO- http://example.com | head -c 60"' > x; cat x; echo
grep -q 'uid=0' x && grep -qi doctype x && pass "Docker container with network" || fail "Docker container"
[ "$(S 'systemctl is-active docker smbd nfs-kernel-server' | grep -c '^active')" = 3 ] && pass "docker, smbd, nfs" || fail "services"
S 'journalctl -k -p 3 -b --no-pager | tail -n 15'
if [ "$DE" = server ]; then S poweroff; for i in $(seq 40); do kill -0 $Q 2>/dev/null || break; sleep 3; done; kill -0 $Q 2>/dev/null && fail "power off" || pass "power off"; exit $bad; fi
S 'systemctl is-active gdm; pgrep -a gnome-shell; free -m | sed -n 2p'
for i in $(seq 20); do S 'pgrep -u gdm gnome-shell' >/dev/null && break; sleep 6; done
sleep 40; shot greeter
key() { for k in "$@"; do mon "sendkey $k"; sleep 0.8; done; }
click() { python3 - "$1" "$2" <<'PY'
import socket,json,sys,time
s=socket.socket(socket.AF_UNIX); s.connect('qmp'); f=s.makefile('rw')
def c(e,**a):
    f.write(json.dumps({'execute':e,'arguments':a})+'\n'); f.flush()
    while 'return' not in (r:=json.loads(f.readline())) and 'error' not in r: pass
f.readline(); c('qmp_capabilities')
x,y=int(sys.argv[1]),int(sys.argv[2])
c('input-send-event',events=[{'type':'abs','data':{'axis':'x','value':x*32767//1280}},{'type':'abs','data':{'axis':'y','value':y*32767//720}}]); time.sleep(1)
for d in (True,False): c('input-send-event',events=[{'type':'btn','data':{'button':'left','down':d}}]); time.sleep(.2)
PY
}
P="k v m minus s 1 0 p l u s x"
if [ "$HOW" = click ]; then click 640 310; else key shift; sleep 5; key ret; fi
sleep 25; shot prompt
key u b u n t u; sleep 8; shot typed; key ret; sleep 30; shot expired
key u b u n t u ret; sleep 25; shot newpw
key $P; sleep 5; key ret; sleep 25; shot again
key $P; sleep 5; key ret; sleep 45; shot login
for i in $(seq 12); do S 'pgrep -u ubuntu gnome-shell' >/dev/null && break; sleep 8; done
S 'pgrep -u ubuntu gnome-shell' >/dev/null && pass "desktop session after the forced password change (t=${SECONDS}s)" || fail "desktop session"
sleep 60; shot desktop; sleep 45; shot desktop2
S 'journalctl -b --no-pager | grep pam_gnome_keyring.so' && fail 'keyring module' || pass 'keyring module loads'
S 'pgrep -af check-new-release\|release-upgrader; grep ^Prompt /etc/update-manager/release-upgrades; pgrep -a gnome-keyring'
S 'loginctl; chage -l ubuntu | head -2; top -bn1 | head -14; systemctl --failed --no-legend --plain'
echo "--- gdm"; S 'journalctl -b -u gdm -t gdm-password] -t gdm-launch-environment] -t passwd -o short --no-pager | tail -n 25'
echo "--- shell"; S 'journalctl -b -t gnome-shell -t gnome-session-binary -t org.gnome.Shell.desktop -p 5 -o short --no-pager | tail -n 30'
S poweroff; sleep 15; kill $Q 2>/dev/null
exit $bad
