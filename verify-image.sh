#!/bin/bash
# Checks a released userdata image from the inside, without a phone:
#   sudo bash verify-image.sh s10plus-ubuntu-<de>-<kernel>.tar.md5.xz <de> <kernel>
# Prints PASS/FAIL per check, exits 1 if any failed. The image is only mounted read-only.
set -u
F=$1; DE=$2; KERNEL=$3; W=$(mktemp -d); M=$W/mnt; bad=0
ok()  { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; else echo "FAIL  $1"; bad=1; fi; }
xz -dc "$F" > "$W/t" || exit 1
line=$(tail -c 200 "$W/t" | tail -n 1); len=$((${#line} + 1)); size=$(stat -c %s "$W/t")
sum=$(head -c $((size - len)) "$W/t" | md5sum | cut -d' ' -f1)
ok "Odin md5 trailer" "[ '${line%% *}' = '$sum' ]"
tar -C "$W" -xf "$W/t" userdata.img 2>/dev/null; rm "$W/t"
ok "userdata.img is sparse" "[ \$(od -An -tx4 -N4 $W/userdata.img | tr -d ' ') = ed26ff3a ]"
simg2img "$W/userdata.img" "$W/raw" && rm "$W/userdata.img"
ok "ext4 is clean" "e2fsck -fn $W/raw"
dumpe2fs -h "$W/raw" 2>/dev/null | grep -E '^(Filesystem volume name|Filesystem features|Block count|Reserved block count|Reserved GDT)'
mkdir "$M"; mount -o loop,ro,noload "$W/raw" "$M" || exit 1

ok "kernel Image"            "[ -s $M/boot/s10/Image ]"
K=$(ls "$M/lib/modules" | grep -- "-$KERNEL\$"); echo "      modules: $(ls "$M/lib/modules" | xargs)"
ok "Image is the $KERNEL kernel" "strings -n 20 $M/boot/s10/Image | grep -q 'Linux version $K '"
ok "/lib is still a link"    "[ -L $M/lib ]"
ok "modules.dep"             "[ -s $M/lib/modules/$K/modules.dep ]"
ok "S10+ device tree" "grep -aq SM-G975 $M/boot/s10/exynos9820-beyond2lte.dtb"
if [ "$KERNEL" = modified ]; then
	ok "DisplayPort and USB 3 in the device tree" "grep -aq displayport@130b0000 $M/boot/s10/exynos9820-beyond2lte.dtb && grep -aq snps,elastic-buf-mode-quirk $M/boot/s10/exynos9820-beyond2lte.dtb"
	ok "module bcm4775-shub" "modinfo -b $M -k $K bcm4775-shub"
	ok "previous kernel is the verified one" "strings -n 20 $M/boot/s10/Image.prev | grep -q 'Linux version .*-verified ' && [ -s $M/boot/s10/prev.dtb ] && modinfo -b $M -k ${K%-modified}-verified brcmfmac"
else
	ok "no ported device tree nodes" "! grep -aq displayport@130b0000 $M/boot/s10/exynos9820-beyond2lte.dtb"
fi
for m in panfrost brcmfmac hci_uart r8152 ax88179_178a ch341 cp210x ftdi_sio uvcvideo s5p-mfc nfsd br_netfilter; do
	ok "module $m" "modinfo -b $M -k $K $m"
done
for s in "$M"/usr/local/sbin/s10-*; do ok "executable $(basename $s)" "[ -x $s ]"; done
for u in s10-firstboot s10-bt-addr s10-charge-limit beyond2lte-audio-route beyond2lte-wifi-watchdog ssh NetworkManager bluetooth; do
	ok "enabled $u" "systemctl --root=$M is-enabled $u"
done
ok "no shared SSH host keys" "! ls $M/etc/ssh/ssh_host_*_key"
ok "machine-id is per phone" "[ ! -s $M/etc/machine-id ] || grep -q uninitialized $M/etc/machine-id"
ok "sshd makes its own keys" "grep -q 'ssh-keygen -A' $M/etc/systemd/system/ssh.service.d/10-host-keys.conf"
ok "journal is persistent"   "[ -d $M/var/log/journal ]"
ok "systemd-pstore enabled"  "systemctl --root=$M is-enabled systemd-pstore"
ok "user ubuntu, password expired" "grep -Eq '^ubuntu:[^:]+:0:' $M/etc/shadow"
ok "fstab grows root"        "grep -q x-systemd.growfs $M/etc/fstab"
if [ "$DE" = desktop ]; then
	ok "gdm installed" "[ -x $M/usr/sbin/gdm3 ]"
	ok "keyboard on the login screen" "grep -q '^screen-keyboard-enabled=true' $M/etc/gdm3/greeter.dconf-defaults"
	ok "no release upgrade offer" "grep -qx Prompt=never $M/etc/update-manager/release-upgrades"
	ok "login opens the keyring" "ls $M/usr/lib/*/security/pam_gnome_keyring.so"
fi

# boot the user space in a container (host kernel, writes go to a tmpfs)
systemd-nspawn -q -D "$M" --volatile=overlay --private-network -b -M s10v > "$W/boot.log" 2>&1 &
st=; for i in $(seq 1 60); do
	st=$(systemctl -M s10v is-system-running 2>/dev/null); case $st in running|degraded) break;; esac; sleep 2
done
ok "user space boots ($st)" "[ '$st' = running -o '$st' = degraded ]"
# a container has no vendor partition, no LABEL=s10root to remount and no Bluetooth sockets: those three fail here only
fail=$(systemctl -M s10v --failed --no-legend --plain 2>/dev/null | awk '{print $1}' | grep -vE '^(s10-firstboot|s10-bt-addr|systemd-remount-fs)\.service$')
ok "no unexpected failed units" "[ -z '$fail' ]"
ok "sshd answers with fresh keys" "systemd-run -q -M s10v --pipe --wait sh -c 'systemctl start ssh; ssh-keyscan -T 5 127.0.0.1 | grep -q ed25519'"
echo "--- failed units"; systemctl -M s10v --failed --no-legend --plain 2>&1 | head -20
echo "--- s10 units"; journalctl -M s10v -b --no-pager -o cat -u 's10-*' -u 'beyond2lte-*' 2>&1 | head -40
machinectl terminate s10v 2>/dev/null; sleep 2; umount "$M" 2>/dev/null
exit $bad
