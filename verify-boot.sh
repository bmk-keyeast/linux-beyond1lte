#!/bin/bash
# Follows the boot chain of the finished Odin files without a phone:
#   sudo bash verify-boot.sh uboot.tar.md5 ubuntu.tar.md5.xz u-boot-initial-env u-boot-sandbox
# The userdata image goes on a GPT disk, and U-Boot (built for the host) runs the phone's own
# s10_load on it, with "scsi 0" replaced by that disk and addresses that fit the sandbox.
set -eu
trap 'echo "FAIL  line $LINENO: $BASH_COMMAND"' ERR
chmod +x "$4"; SB=$(realpath "$4")
say() { echo "PASS  $1"; }

# the md5 line follows the tar's zero padding directly, without a newline
line=$(tail -c 200 "$1" | tr -d '\0' | tail -n 1)
[ "$(head -c -$((${#line} + 1)) "$1" | md5sum | cut -d' ' -f1)" = "${line%% *}" ]; say "Odin md5 trailer"
tar -xf "$1" 2>/dev/null || true
python3 - <<'PY'
import struct
b=open('boot.img','rb').read(); v=open('vbmeta.img','rb').read()
assert b[:8]==b'ANDROID!'; ksz,kaddr,rsz,raddr,ssz,saddr,tags,page,ver=struct.unpack('<9I',b[8:44])
end=page+(ksz+page-1)//page*page
assert (page,ver,kaddr)==(2048,1,0x10008000) and b[48:64].rstrip(b'\0')==b'SRPRI28E007KU' and b[end:end+16]==b'SEANDROIDENFORCE'
assert v[:4]==b'AVB0' and struct.unpack('>I',v[120:124])[0]==2
PY
say "boot.img header as in the SM-G975N stock one, vbmeta with verification off"
strings -a boot.img | grep -q '^pstore display'; say "U-Boot has pstore"

xz -dc "$2" > t; tar -xf t userdata.img 2>/dev/null || true; rm t
simg2img userdata.img raw; rm userdata.img
truncate -s $(($(stat -c %s raw) + 4194304)) disk
sgdisk -n 1:2048:+$(($(stat -c %s raw) / 512)) -c 1:userdata disk
dd if=raw of=disk bs=1M seek=1 conv=notrunc,sparse status=none
mkdir -p m; mount -o loop,ro,noload raw m
uuid=$(sgdisk -i 1 disk | awk '/unique GUID/{print tolower($NF)}'); [ -n "$uuid" ]	# sgdisk hides its own errors

sed -E 's/ufs init; *//; s/scsi scan; *//; s/scsi 0/host 0/g; s/^kernel_addr_r=.*/kernel_addr_r=0x1000000/; s/^fdt_addr_r=.*/fdt_addr_r=0x800000/' "$3" > env.txt
grep -E '^(s10_|bootcmd|bootmenu_)' "$3"
timeout 120 "$SB" -c "host bind 0 $PWD/disk; host load hostfs - 100000 $PWD/env.txt; env import -t 100000 \${filesize}; run s10_load && echo LOADED; crc32 \${kernel_addr_r} \${filesize}; fdt addr \${fdt_addr_r}; fdt print / model; echo uuid=\${s10_uuid}=; setenv s10_image Image.prev; setenv s10_dtb prev.dtb; run s10_load && echo PREVIOUS" < /dev/null | tee out.txt
grep -q '^LOADED' out.txt; say "s10_load"
crc=$(python3 -c "import zlib;print('%08x'%zlib.crc32(open('m/boot/s10/Image','rb').read()))")
if [ -e m/boot/s10/Image.prev ]; then grep -q '^PREVIOUS' out.txt; say "s10_load, previous kernel"; fi
grep -q "==> $crc" out.txt; say "kernel read intact by U-Boot"
grep -q 'SM-G975' out.txt; say "S10+ device tree"
grep -qi "uuid=$uuid=" out.txt; say "root=PARTUUID"

D=m/boot/s10/exynos9820-beyond2lte.dtb; N=/reserved-memory/ramoops@fd910000
set -- $(fdtget -tx $D $N reg) $(for p in record-size console-size pmsg-size; do fdtget -tx $D $N $p; done)
echo "ramoops: $*"
grep -q "pstore set 0x$2 0x${*: -4:1} 0x${*: -3:1} 0x${*: -2:1} 0 0x${*: -1}" env.txt; say "the menu's kernel log address is the kernel's"
# room for kernel (with bss) below the device tree
end=$(python3 -c "import struct;print(0xa8000000+struct.unpack('<Q',open('m/boot/s10/Image','rb').read(24)[16:])[0])")
[ "$end" -lt $((0xb0000000)) ]; say "kernel and device tree do not overlap"
umount m
