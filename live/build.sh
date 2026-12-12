#!/usr/bin/env bash
# Build OmniUSB Live: Arch's official 'releng' live ISO plus an XFCE desktop, test and benchmark
# tools and the OmniUSB Test Center. Needs Arch Linux with the archiso package, and root.
#   sudo live/build.sh [WORKDIR]     -> WORKDIR/out/omniusb-live-YYYY.MM.DD-x86_64.iso
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
work=${1:-/var/tmp/omniusb-live}
[ "$(id -u)" = 0 ] || { echo "run with sudo" >&2; exit 1; }
[ -d /usr/share/archiso/configs/releng ] || { echo "install archiso first: pacman -S archiso" >&2; exit 1; }

rm -rf "$work/profile" "$work/work"
mkdir -p "$work"
cp -r /usr/share/archiso/configs/releng "$work/profile"
p=$work/profile

grep -v '^#' "$here/packages.extra" | grep . >> "$p/packages.x86_64"
# Own package cache: the host's may hold same-named packages from other repos (Omarchy's, say).
mkdir -p "$work/pkgcache"
sed -i "/^\[options\]/a CacheDir = $work/pkgcache" "$p/pacman.conf"
cp -r "$here/airootfs/." "$p/airootfs/"

# NetworkManager (with a tray icon) instead of releng's systemd-networkd + iwd.
w=$p/airootfs/etc/systemd/system
rm -f "$w/multi-user.target.wants/systemd-networkd.service" "$w/multi-user.target.wants/iwd.service" \
      "$w/sockets.target.wants/systemd-networkd.socket" \
      "$w/network-online.target.wants/systemd-networkd-wait-online.service" \
      "$w/dbus-org.freedesktop.network1.service"
rm -rf "$p/airootfs/etc/systemd/network"
mkdir -p "$w/multi-user.target.wants"
ln -sf /usr/lib/systemd/system/NetworkManager.service "$w/multi-user.target.wants/NetworkManager.service"
ln -sf /etc/systemd/system/omniusb-user.service "$w/multi-user.target.wants/omniusb-user.service"
ln -sf /usr/lib/systemd/system/lightdm.service "$w/display-manager.service"
# Boot to the desktop, not to releng's root shell on tty1.
rm -rf "$w/getty@tty1.service.d"

sed -i \
  -e 's/^iso_name=.*/iso_name="omniusb-live"/' \
  -e 's/^iso_label=.*/iso_label="OMNIUSB_LIVE"/' \
  -e 's/^iso_publisher=.*/iso_publisher="OmniUSB <https:\/\/github.com\/Xmilon\/OmniUSB>"/' \
  -e 's/^iso_application=.*/iso_application="OmniUSB Live: test, benchmark, repair"/' \
  -e 's/^airootfs_image_tool_options=.*/airootfs_image_tool_options=("-comp" "zstd" "-Xcompression-level" "19" "-b" "1M")/' \
  "$p/profiledef.sh"
perms=""
for f in "$here"/airootfs/usr/local/bin/*; do perms+="  [\"/usr/local/bin/$(basename "$f")\"]=\"0:0:755\"\n"; done
perms+='  ["/etc/sudoers.d/live"]="0:0:440"\n'
sed -i "s|^file_permissions=(|file_permissions=(\n$perms|" "$p/profiledef.sh"

mkarchiso -v -r -w "$work/work" -o "$work/out" "$p"
ls -la "$work/out"
