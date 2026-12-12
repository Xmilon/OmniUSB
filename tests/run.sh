#!/usr/bin/env bash
# Checks that need no USB stick and no root. Run: tests/run.sh
set -uo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
fails=0
pass() { echo "ok   $*"; }
fail() { echo "FAIL $*"; fails=$((fails + 1)); }
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT

# --- manifest and menu agree ---
ids=()
while IFS=$'\t' read -r id folder file sha url; do
  [[ $id == \#* || -z $id ]] && continue
  ids+=("$id")
  [[ $sha =~ ^[0-9a-f]{64}$ ]] || fail "manifest: $id sha256 malformed"
  [ -n "$url" ] || fail "manifest: $id has no url"
  [[ $url == bundled:* ]] && { [ -f "$root/${url#bundled:}" ] || fail "manifest: $id bundled file missing"; }
  [ "$folder" = EFI-partition ] || grep -qF "\"/$folder/$file\"" "$root/ventoy/ventoy.json" || fail "ventoy.json doesn't mention /$folder/$file ($id)"
  [ "$folder" != EFI-partition ] || grep -q "omniusb/UMAF.efi" "$root/ventoy/ventoy_grub.cfg" || fail "F6 menu does not start UMAF"
done < "$root/manifest.tsv"
[ "$(printf '%s\n' "${ids[@]}" | sort | uniq -d)" = "" ] && pass "manifest ids unique, menu lists every file" || fail "duplicate ids"
python3 -c "import json,sys; json.load(open(sys.argv[1]))" "$root/ventoy/ventoy.json" && pass "ventoy.json parses" || fail "ventoy.json"
file "$root/ventoy/theme/omniusb/background.png" | grep -q '8-bit' && pass "background is 8-bit PNG (GRUB can't show 16-bit)" || fail "background depth"

# --- disk filter: fake lsblk/findmnt/swapon ---
mkdir -p "$t/fake"
cat > "$t/fake/lsblk" <<'EOF'
#!/bin/bash
case "$*" in
  *-dnpo*) printf '%s\n' "/dev/sda usb disk 57.7G Stick A" "/dev/sdb usb disk 32G Booted Stick" "/dev/nvme0n1 nvme disk 512G SSD" "/dev/sdc sata disk 1T HDD" ;;
  *-nslpo*" /dev/sdb2") printf '%s\n' "/dev/sdb2 part" "/dev/sdb disk" ;;
  *-nslpo*" /dev/mapper/root") printf '%s\n' "/dev/mapper/root crypt" "/dev/nvme0n1p2 part" "/dev/nvme0n1 disk" ;;
esac
EOF
cat > "$t/fake/findmnt" <<'EOF'
#!/bin/bash
case "$*" in *" /") echo "/dev/sdb2[/@]" ;; *" /home") echo "/dev/mapper/root" ;; esac
EOF
printf '#!/bin/sh\n' > "$t/fake/swapon"
chmod +x "$t/fake/"*
# -b is false for fake paths, so test a copy that treats them as block devices.
sed 's/\[ -b "\$src" \]/[ -n "$src" ]/g' "$root/bin/omniusb" > "$t/mt"; chmod +x "$t/mt"
out=$(PATH="$t/fake:$PATH" bash -c "eval \"\$(sed -n '/^system_disks()/,/^}/p;/^usb_disks()/,/^}/p' '$t/mt')\"; usb_disks")
[ "$out" = "/dev/sda 57.7G Stick A" ] && pass "only the non-system USB disk is offered" || fail "disk filter gave: $out"

# --- installer: chosen folder, refusals, remove ---
export HOME=$t/home; mkdir -p "$HOME"
bash "$root/install.sh" --dir "$t/tools/mt" >/dev/null && [ -x "$HOME/.local/bin/omniusb" ] && [ -f "$t/tools/mt/.omniusb" ] \
  && pass "install into chosen folder" || fail "install into chosen folder"
grep -q "^ubuntu" <<<"$("$HOME/.local/bin/omniusb" list)" && pass "installed command runs" || fail "installed command"
bash "$root/install.sh" --dir "$t/tools/mt" >/dev/null && pass "reinstall over own folder" || fail "reinstall"
for bad in / "$HOME" /usr /etc/omniusb; do
  bash "$root/install.sh" --dir "$bad" >/dev/null 2>&1 && fail "installer accepted $bad" || pass "installer refuses $bad"
done
mkdir -p "$t/busy"; touch "$t/busy/precious.txt"
bash "$root/install.sh" --dir "$t/busy" >/dev/null 2>&1 && fail "installer used a non-empty folder" || pass "installer refuses a non-empty folder"
[ -f "$t/busy/precious.txt" ] && pass "other files untouched" || fail "deleted user files"
touch "$t/afile"; bash "$root/install.sh" --dir "$t/afile" >/dev/null 2>&1 && fail "installer replaced a file" || pass "installer refuses a file path"
bash "$root/install.sh" --remove >/dev/null && [ ! -e "$t/tools/mt" ] && [ ! -e "$HOME/.local/bin/omniusb" ] \
  && pass "remove" || fail "remove"

# --- omniusb refuses non-USB disks and unknown devices ---
"$root/bin/omniusb" build --device /dev/null --dry-run >/dev/null 2>&1 && fail "build accepted /dev/null" || pass "build refuses a non-USB device"
OMNIUSB_ALLOW_LOOP=1 "$root/bin/omniusb" build --device /dev/sda1 --dry-run >/dev/null 2>&1 \
  && fail "build accepted a partition" || pass "build refuses a partition"

# --- update moves files from the 1.x layout instead of copying them again ---
st=$t/stick; mkdir -p "$st/ventoy" "$st/Boot/4-Firmware"; cp "$root/firmware/Shell.efi" "$st/Boot/4-Firmware/Shell.efi"
OMNIUSB_CACHE=$t/cache "$root/bin/omniusb" update --mount "$st" --only uefishell >"$t/up.log" 2>&1
[ -f "$st/Boot/5-Firmware/41-Shell.efi" ] && [ ! -e "$st/Boot/4-Firmware" ] && grep -q "same      uefishell" "$t/up.log" \
  && pass "update moves old-layout files" || fail "update moves old-layout files: $(cat "$t/up.log")"

echo; [ $fails = 0 ] && echo "all passed" || { echo "$fails failed"; exit 1; }
