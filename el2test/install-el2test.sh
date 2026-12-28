#!/bin/sh
# Run on the phone as root from an extracted s10plus EL2 test artifact.
# Installs the test kernel as /boot/s10/Image.prev + prev.dtb, which U-Boot's
# "Ubuntu, previous kernel" menu entry loads. Existing previous-kernel files
# are kept as *.orig and can be restored with restore-el2test.sh.
set -eu

DIR=$(cd "$(dirname "$0")" && pwd)
B=/boot/s10
[ -d "$B" ] || { echo "missing $B" >&2; exit 1; }
[ -f "$DIR/boot/s10/Image.prev" ] || { echo "missing test Image.prev" >&2; exit 1; }
[ -f "$DIR/boot/s10/prev.dtb" ] || { echo "missing test prev.dtb" >&2; exit 1; }

if [ -f "$B/Image.prev" ] && [ ! -e "$B/Image.prev.orig" ]; then
	cp -a "$B/Image.prev" "$B/Image.prev.orig"
fi
if [ -f "$B/prev.dtb" ] && [ ! -e "$B/prev.dtb.orig" ]; then
	cp -a "$B/prev.dtb" "$B/prev.dtb.orig"
fi

install -m 0644 "$DIR/boot/s10/Image.prev" "$B/Image.prev"
install -m 0644 "$DIR/boot/s10/prev.dtb" "$B/prev.dtb"
sync
echo "EL2 test kernel installed as $B/Image.prev and $B/prev.dtb"
echo "Reboot, hold Volume Down in U-Boot, choose 'Ubuntu, previous kernel'."
