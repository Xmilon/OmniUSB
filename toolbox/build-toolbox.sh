#!/bin/bash
# Builds the Ubuntu live persistence file (casper-rw) with repair/benchmark tools preinstalled.
# Usage: sudo toolbox/build-toolbox.sh ubuntu-24.04.5.1-desktop-amd64.iso ubuntu-toolbox.dat [SIZE_MB]
# Runs apt inside a chroot of the ISO's live layer stack; never boots anything on this PC.
set -euo pipefail
ISO=$1; OUT=$2; SIZE_MB=${3:-8192}
# Ventoy's CreatePersistentImg.sh; 'megatool build' leaves Ventoy in its cache.
VT=${VENTOY_DIR:-$(eval echo "~${SUDO_USER:-$USER}")/.cache/megatool/ventoy-1.1.19}
[ -x "$VT/CreatePersistentImg.sh" ] || { echo "set VENTOY_DIR to an extracted ventoy-*-linux folder" >&2; exit 1; }
W=$(mktemp -d /tmp/toolbox.XXXX)
mkdir -p "$W"/{iso,p,root} "$W"/l1 "$W"/l2 "$W"/l3

cleanup() {
  set +e
  for m in root/dev/pts root/dev root/proc root/sys root/run root l3 l2 l1 p iso; do
    mountpoint -q "$W/$m" && umount -l "$W/$m"
  done
}
trap cleanup EXIT

rm -f "$OUT"
(cd "$VT" && ./CreatePersistentImg.sh -s "$SIZE_MB" -l casper-rw -o "$OUT")
mount -t iso9660 -o loop,ro "$ISO" "$W/iso"
mount -t ext4 -o loop "$OUT" "$W/p"
mkdir -p "$W/p/upper" "$W/p/work"

# Same lower stack casper uses for the live session (top layer first in lowerdir).
C=$W/iso/casper
mount -t squashfs -o loop,ro "$C/minimal.squashfs" "$W/l1"
mount -t squashfs -o loop,ro "$C/minimal.standard.squashfs" "$W/l2"
mount -t squashfs -o loop,ro "$C/minimal.standard.live.squashfs" "$W/l3"
mount -t overlay overlay -o "lowerdir=$W/l3:$W/l2:$W/l1,upperdir=$W/p/upper,workdir=$W/p/work" "$W/root"

R=$W/root
mount --bind /dev "$R/dev"; mount --bind /dev/pts "$R/dev/pts"
mount -t proc proc "$R/proc"; mount -t sysfs sys "$R/sys"; mount -t tmpfs tmp "$R/run"
# resolv.conf is a symlink into /run (tmpfs here), so DNS setup leaves nothing in the persistence file.
mkdir -p "$R/run/systemd/resolve"; cat /etc/resolv.conf > "$R/run/systemd/resolve/stub-resolv.conf"

install -m755 "$(dirname "$0")/shop-report" "$R/usr/local/bin/shop-report"

chroot "$R" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin DEBIAN_FRONTEND=noninteractive HOME=/root bash -euc '
  sed -i "s/^Components:.*/Components: main restricted universe multiverse/" /etc/apt/sources.list.d/ubuntu.sources
  printf "#!/bin/sh\nexit 101\n" > /usr/sbin/policy-rc.d; chmod +x /usr/sbin/policy-rc.d
  apt-get update
  apt-get install -y --no-install-recommends \
    stress-ng memtester fio sysbench s-tui glmark2-x11 glmark2-wayland \
    smartmontools gsmartcontrol nvme-cli hdparm lm-sensors \
    inxi hwinfo lshw dmidecode cpu-x htop btop nvtop \
    testdisk gddrescue ntfs-3g chntpw gparted 7zip
  rm -f /usr/sbin/policy-rc.d
  apt-get clean; rm -rf /var/lib/apt/lists/*
'
du -sh "$W/p/upper"
echo TOOLBOX_OK
