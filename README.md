# OmniUSB: one USB stick to install, rescue, repair and benchmark PCs

Turn any USB stick (32 GB or more; 64 GB fits everything) into a multiboot repair-shop tool:
**OmniUSB Live** (a desktop with a Test Center for CPU, RAM, GPU, disks, battery, screen, keyboard,
speakers, webcam and a one-click report), Windows 11, Ubuntu, Omarchy and Arch installers, Hiren's
BootCD PE, SystemRescue, Clonezilla, Memtest86+, Tails, ShredOS, the AMD hidden-BIOS-menu tool
(Smokeless UMAF) and a BIOS variables shell. One menu, one stick, everything checksummed.

`omniusb` downloads every image from its official source, checks it against a pinned SHA-256,
installs [Ventoy](https://www.ventoy.net) on the stick, copies everything over and reads it all back
to make sure the stick holds exactly what was downloaded.

<p>
<img src="docs/screenshots/menu.png" width="49%" alt="Main menu">
<img src="docs/screenshots/live.png" width="49%" alt="OmniUSB Live Test Center">
</p>

## Install

**Linux, macOS**

```sh
curl -fsSL https://raw.githubusercontent.com/Xmilon/OmniUSB/main/install.sh | bash
```

**Windows** (PowerShell)

```powershell
irm https://raw.githubusercontent.com/Xmilon/OmniUSB/main/install.ps1 | iex
```

The installer asks **where to put omniusb** (Enter keeps the default: `~/.local/share/omniusb`, or
`%LOCALAPPDATA%\omniusb` on Windows). To skip the question:

```sh
curl -fsSL https://raw.githubusercontent.com/Xmilon/OmniUSB/main/install.sh | bash -s -- --dir ~/tools/omniusb
```
```powershell
$env:OMNIUSB_DIR = 'D:\Tools\omniusb'; irm https://raw.githubusercontent.com/Xmilon/OmniUSB/main/install.ps1 | iex
```

**What the installer does, and doesn't**
- Downloads the release archive and refuses it unless its SHA-256 matches the one written in the
  installer.
- Copies a few small scripts into the folder you picked and adds a `omniusb` command
  (`~/.local/bin/omniusb`, or your user PATH on Windows).
- No sudo, no administrator rights, no disks touched. It won't install into `/`, your home folder,
  system folders, or a folder that already has other files in it.
- Uninstall: `... | bash -s -- --remove`, or `$env:OMNIUSB_REMOVE=1; irm ... | iex`. It only deletes a
  folder that has omniusb's `.omniusb` marker in it.

Prefer reading before running? Download [`install.sh`](install.sh) / [`install.ps1`](install.ps1),
read them (about 80 lines each), then run them.

## Build the stick

```sh
omniusb build
```

1. Lists the **USB disks** only. Internal disks, and the disk your system runs from, are never offered.
2. You type the disk's name (`sdb`, or `ERASE 2` on Windows) to confirm. Everything on it is erased.
3. Downloads everything (about 41 GB) and checks each checksum **before** the stick is touched.
4. Installs Ventoy (UEFI and legacy BIOS, Secure Boot supported), copies the files, re-reads every
   file from the stick and compares checksums.

Windows: run it from PowerShell **as administrator**. macOS can't install Ventoy, so build the stick
once on Linux or Windows; after that `omniusb update` and `omniusb verify` work on a Mac too.

Windows 11 is the one image you download yourself: Microsoft only hands it out through
[its website](https://www.microsoft.com/software-download/windows11) ("multi-edition ISO for x64
devices"). Pass it with `--win11 ~/Downloads/Win11_*.iso` or give the path when asked. If its checksum
isn't the one omniusb was tested with (Microsoft publishes new builds), omniusb shows the hash so you
can compare it with the one on Microsoft's page, and asks.

## What's on it

One flat list; the colour of each icon says what it does.

| | Entry | For |
|---|---|---|
| 🟩 | **OmniUSB Live** | Test, benchmark and repair a PC from a desktop (see below) |
| 🟩 | Memtest86+ | Full RAM test |
| 🟦 | Windows 11 | Install; TPM, Secure Boot and RAM checks are skipped on old PCs |
| 🟦 | Ubuntu 24.04 | Install, or the **repair toolbox** (see below) |
| 🟦 | Omarchy 4.6 / Arch Linux | Install |
| 🟧 | Hiren's BootCD PE | Windows PE: password resets, file recovery, Windows repair |
| 🟧 | SystemRescue | Linux rescue: GParted, fsck, chroot into a broken install |
| 🟧 | Clonezilla | Clone or image whole disks |
| 🟪 | Tails | Private live OS through Tor; forgets everything at shutdown. In a VM, pick "Troubleshooting Mode" in its menu |
| 🟨 | BIOS variables shell | `setup_var`: change hidden BIOS settings by offset (see the warning below) |
| 🟨 | UEFI Shell | Firmware shell: run `.efi` tools, flash utilities, inspect variables |
| 🟥 | ShredOS | Secure wipe with nwipe. **Destroys data**: unplug disks you want to keep |

**F6** opens the BIOS tools: **AMD hidden BIOS menus (Smokeless UMAF)**, reboot into this PC's
BIOS setup, reboot, power off.

<p>
<img src="docs/screenshots/f6.png" width="49%" alt="F6 menu">
<img src="docs/screenshots/umaf.png" width="49%" alt="Smokeless UMAF">
</p>

### OmniUSB Live

An Arch Linux live desktop (XFCE) built by [`live/build.sh`](live/build.sh) from Arch's official
`releng` profile. It logs in by itself and opens the **Test Center**:

full report (hardware, RAM modules, temperatures, SMART of every disk, battery wear), report + 10
minute stress, CPU stress with live clocks and temperatures (`s-tui`), RAM test (`memtester`), CPU
benchmark (`sysbench`, 7-Zip), GPU benchmark (`glmark2`, `vkmark`), GPU monitor (`nvtop`), disk
health (GSmartControl), disk speed (KDiskMark), GParted, file recovery (PhotoRec/TestDisk),
HardInfo2, CPU-X, dead-pixel display test, keyboard test, speakers, microphone, webcam, internet
speed, battery health, and a Windows password reset (`chntpw`).

Reports are saved on the stick in `OmniUSB-reports/`, so they come back to the shop with you.
Nothing else is kept between boots.

### The repair toolbox

Booting Ubuntu picks `ubuntu-toolbox.dat` after 8 seconds: a live Ubuntu with these preinstalled, and
anything you change or install stays on the stick:

`stress-ng` `memtester` `fio` `sysbench` `s-tui` `glmark2` `smartmontools` `gsmartcontrol` `nvme-cli`
`hdparm` `lm-sensors` `inxi` `hwinfo` `lshw` `cpu-x` `htop` `btop` `nvtop` `testdisk`/`photorec`
`ddrescue` `ntfs-3g` `chntpw` `gparted` `7zip`

and **`shop-report`**, a one-command check-in report for a customer's machine:

```sh
sudo shop-report               # hardware, RAM modules, temperatures, SMART health of every disk
sudo shop-report --stress 10   # plus 10 minutes of CPU + RAM stress, temperatures after
```

The report lands on the desktop as `report-<date>.txt`.

### Hidden BIOS settings

**AMD boards: Smokeless UMAF** (F6). [Smokeless UMAF](https://github.com/DavidS95/Smokeless_UMAF)
opens the firmware's own setup pages, including the AMD CBS / PBS / Overclocking menus most
vendors hide, in a normal menu: arrow keys and Enter, no offsets. It only works where the BIOS
still contains those pages (most AMD AM4/AM5 and Ryzen laptop BIOSes do); on Intel boards it shows
the standard pages only. Secure Boot must be off. Changing settings there is as risky as in any
BIOS: write down what you change, and know how to clear CMOS.
omniusb downloads UMAF from its GitHub repository (pinned commit and checksum) and puts it on
Ventoy's small FAT partition, because it loads its parts from a FAT disk.

**Any board: `setup_var`** (from [datasone/grub-mod-setup_var](https://github.com/datasone/grub-mod-setup_var))
writes raw values into the firmware's setup variables: unlocking CFG Lock, DVMT pre-allocation and
other options the BIOS menu hides. **A wrong offset can stop a PC from starting until you clear CMOS.**
Offsets differ for every board and BIOS version; get them from that exact BIOS with UEFITool and
IFRExtractor, never from a forum post for another model. Secure Boot must be off to run it.

## Commands

```sh
omniusb list                  # what goes on the stick, and what's already downloaded
omniusb disks                 # USB disks it may write to
omniusb download              # download + checksum everything now (or: omniusb download ubuntu arch)
omniusb build                 # erase a USB disk and build the stick
omniusb build --skip win11,omarchy        # leave some out
omniusb build --only ubuntu,toolbox,memtest
omniusb update                # copy new or changed files onto an existing stick, no erase
omniusb verify                # re-check every file on the stick
```

Windows uses the same commands with PowerShell options: `omniusb build -Skip win11 -Disk 2`.
Downloads are kept in `~/.cache/omniusb` (`%LOCALAPPDATA%\omniusb-cache`), so rebuilding or
building a second stick doesn't download again.

**Adding your own ISOs:** copy any `.iso`, `.img` or `.efi` into the stick's
`Boot/` folder (or a new folder inside it). It shows up in the menu on next boot.

## Try it in a VM

On Linux with QEMU (`qemu-system-x86`, `qemu-ui-gtk`, `qemu-hw-display-virtio-vga`, `edk2-ovmf`):

```sh
scripts/try-in-vm.sh          # UEFI
scripts/try-in-vm.sh bios     # old-PC legacy BIOS
```

It boots the plugged-in OMNIUSB stick in a window. The VM's writes go to a temporary file that is
thrown away when the window closes, so the stick stays as it is, and none of your PC's disks are
attached.

## Tested

- Every entry booted in QEMU/KVM with OVMF (UEFI): Windows 11 Setup, Ubuntu
  toolbox (all tools present, `shop-report` run), Omarchy and Arch installers, Hiren's desktop,
  SystemRescue shell, Tails (to its desktop), OmniUSB Live (Test Center, report and benchmarks run),
  Smokeless UMAF from F6, Clonezilla, Memtest86+, ShredOS, setup_var shell, UEFI Shell. Legacy BIOS
  (SeaBIOS): the menu and the Arch installer.
- `omniusb build` end to end on a loop device, then that image booted in QEMU; `update` and `verify`
  against it.
- CI runs the tests on Linux and macOS, and the installer (chosen folder, refusals, uninstall) on
  Windows.
- Not tested yet: Secure Boot turned on, a build run on Windows (only the Windows installer runs in
  CI), and real hardware.
  `setup_var` and UMAF were only started, never used to change a real BIOS. UMAF in a VM shows
  QEMU's plain setup pages; the AMD menus only appear on real AMD firmware.

## How it's made

- [`manifest.tsv`](manifest.tsv): every image, its folder, pinned SHA-256 and official URL.
- [`ventoy/`](ventoy): the menu theme, folder names, tips and the F6 menu.
- [`toolbox/build-toolbox.sh`](toolbox/build-toolbox.sh): builds `ubuntu-toolbox.dat` by running apt
  in a chroot of the Ubuntu ISO's live layers. The result is published as a
  [release asset](https://github.com/Xmilon/OmniUSB/releases) so Windows and macOS can use it too.
- [`live/`](live): the OmniUSB Live profile (packages, Test Center scripts). Built with archiso and
  published as a release asset.
- `firmware/Shell.efi`: the EDK II UEFI Shell (BSD-2-Clause, from the Arch `edk2-shell` package).

Updating an image: change its line in `manifest.tsv` (file name, checksum, URL) and the matching
path in `ventoy/ventoy.json`. The number in front of each file name sets its place in the menu; `tests/run.sh` fails if the two don't agree.

## License

MIT for omniusb itself. Every image it downloads keeps its own license; omniusb doesn't
redistribute them, except the UEFI Shell (BSD-2-Clause), the toolbox's persistence file
(Ubuntu packages under their own licenses) and the OmniUSB Live ISO (Arch Linux packages under
their own licenses).

Upgrading from megatool 1.x: `omniusb update` moves the files on an existing stick into the new
layout instead of copying them again. Rename the stick to `OMNIUSB` afterwards so OmniUSB Live finds it for
reports (Linux: `sudo exfatlabel /dev/sdX1 OMNIUSB`; Windows: right-click the drive > Rename).
