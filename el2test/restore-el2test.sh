#!/bin/sh
# Restore the /boot/s10 previous-kernel files saved by install-el2test.sh.
set -eu

B=/boot/s10
[ -d "$B" ] || { echo "missing $B" >&2; exit 1; }

if [ -e "$B/Image.prev.orig" ]; then
	mv -f "$B/Image.prev.orig" "$B/Image.prev"
else
	rm -f "$B/Image.prev"
fi
if [ -e "$B/prev.dtb.orig" ]; then
	mv -f "$B/prev.dtb.orig" "$B/prev.dtb"
else
	rm -f "$B/prev.dtb"
fi
sync
echo "previous-kernel files restored; normal Ubuntu entry was never changed"
