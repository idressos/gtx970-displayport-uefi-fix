#!/bin/bash
# Read or write the vBIOS of an NVIDIA card with nvflash on Linux.
#
#   sudo ./flash.sh read  backup.rom
#   sudo ./flash.sh write roms/NV316MH_1K1_gop20011.rom
#
# Run it over SSH inside screen/tmux. It stops the display manager and unloads the
# nvidia driver, so the local screen goes black until it finishes.

set -u
NVFLASH=${NVFLASH:-$(dirname "$(readlink -f "$0")")/nvflash}
BLOCK=/run/modprobe.d/nvflash-block.conf
MODS="nvidia_uvm nvidia_drm nvidia_modeset nvidia"

die() { echo "error: $*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || die "run as root"
[ $# = 2 ] || die "usage: $0 read|write <file.rom>"
[ -x "$NVFLASH" ] || die "nvflash not found at $NVFLASH (set NVFLASH=/path/to/nvflash)"
[ -t 0 ] || die "needs a terminal (nvflash asks for confirmation)"
grep -q '^\[none\]' /sys/kernel/security/lockdown 2>/dev/null \
    || die "kernel lockdown is on (Secure Boot). nvflash cannot reach the card."

mode=$1
rom=$(readlink -f "$2")
[ "$mode" = read ] || [ "$mode" = write ] || die "usage: $0 read|write <file.rom>"
[ "$mode" = read ] || [ -f "$rom" ] || die "$rom not found"

loaded() { lsmod | grep -q '^nvidia'; }

cleanup() {
    trap - EXIT HUP INT TERM
    rm -f "$BLOCK"
    modprobe nvidia_drm
    modprobe nvidia_uvm
    systemctl start display-manager
}
trap cleanup EXIT HUP INT TERM

systemctl stop display-manager
systemctl stop nvidia-persistenced 2>/dev/null
sleep 3

# udev reloads the driver a few seconds after rmmod unless it is blocked
mkdir -p /run/modprobe.d
for m in $MODS; do echo "install $m /bin/false"; done > "$BLOCK"

for v in /sys/class/vtconsole/vtcon*; do
    grep -qi 'frame buffer' "$v/name" 2>/dev/null && echo 0 > "$v/bind"
done
for m in $MODS; do
    lsmod | grep -q "^$m " && rmmod "$m"
done
sleep 5
loaded && die "nvidia driver is still loaded, nothing was done"

if [ "$mode" = read ]; then
    "$NVFLASH" --save "$rom"
    exit $?
fi

before=$(mktemp --suffix=.rom)
after=$(mktemp --suffix=.rom)
rm -f "$before" "$after"

"$NVFLASH" --save "$before" >/dev/null || die "cannot read the card, nothing was written"
cp "$before" "backup-$(date +%Y%m%d-%H%M%S).rom"
echo "current firmware saved to $(ls -t backup-*.rom | head -1)"

# from here a Ctrl+C or a dropped SSH session must not kill nvflash
trap '' HUP INT TERM
"$NVFLASH" "$rom" </dev/tty >/dev/tty 2>&1
trap cleanup EXIT HUP INT TERM

"$NVFLASH" --save "$after" >/dev/null
if cmp -s "$rom" "$after"; then
    echo "OK: card now holds $(basename "$rom")"
elif cmp -s "$before" "$after"; then
    echo "unchanged: card still holds the previous firmware"
else
    echo "WARNING: card contents match neither the old nor the new image. Do not reboot."
    cp "$after" readback-unexpected.rom
fi
rm -f "$before" "$after"
