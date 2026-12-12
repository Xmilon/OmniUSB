#!/usr/bin/env bash
# Boot the MEGATOOL stick in a VM window, without changing it.
#   scripts/try-in-vm.sh            UEFI
#   scripts/try-in-vm.sh bios       legacy BIOS
# snapshot=on: every write the VM makes goes to a temp file and is thrown away when it closes.
# The VM only sees the stick; none of this PC's disks are attached.
set -euo pipefail
mode=${1:-uefi}
dev=$(lsblk -lnpo NAME,LABEL,PKNAME | awk '$2=="MEGATOOL"{print $3; exit}')
[ -n "$dev" ] || { echo "MEGATOOL stick not found; plug it in." >&2; exit 1; }
[ "$(lsblk -dno TRAN "$dev")" = usb ] || { echo "$dev isn't a USB disk; refusing." >&2; exit 1; }
for p in $(lsblk -lnpo NAME "$dev" | tail -n +2); do udisksctl unmount -b "$p" >/dev/null 2>&1 || true; done

echo "Booting $dev ($(lsblk -dno SIZE,MODEL "$dev" | xargs)) read-only. Close the window to stop."
sudo setfacl -m "u:$USER:r" "$dev"            # read access for this run only
trap 'sudo setfacl -x "u:$USER" "$dev"' EXIT
fw=(); gfx=(-vga std)  # legacy BIOS needs a VGA card
if [ "$mode" = uefi ]; then
  vars=$(mktemp); cp /usr/share/edk2/x64/OVMF_VARS.4m.fd "$vars"
  # shellcheck disable=SC2054  # commas are QEMU syntax
  fw=(-drive if=pflash,format=raw,readonly=on,file=/usr/share/edk2/x64/OVMF_CODE.4m.fd -drive if=pflash,format=raw,file="$vars")
  gfx=(-vga none -device ramfb)  # Windows Setup's screen shows up on ramfb, not on std VGA
fi
qemu-system-x86_64 -enable-kvm -machine q35 -cpu host -smp 4 -m 6G "${fw[@]}" \
  -drive if=none,id=usb,file="$dev",format=raw,snapshot=on \
  -device qemu-xhci -device usb-storage,drive=usb,bootindex=0 \
  -device usb-tablet "${gfx[@]}" -display gtk,zoom-to-fit=on \
  -nic user,model=virtio-net-pci -name "MEGATOOL test VM"
