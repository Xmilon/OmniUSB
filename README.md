# MEGATOOL: one USB stick to install, rescue, repair and benchmark PCs

Turn any USB stick (32 GB or more; 64 GB fits everything) into a multiboot repair-shop tool:
Windows 11, Ubuntu, Omarchy and Arch installers, Hiren's BootCD PE, SystemRescue, Clonezilla,
Memtest86+, ShredOS, a hidden-BIOS-settings shell, and a ready-to-use Linux toolbox for testing
and benchmarking a customer's machine. One menu, one stick, everything checksummed.

`megatool` downloads every image from its official source, checks it against a pinned SHA-256,
installs [Ventoy](https://www.ventoy.net) on the stick, copies everything over and reads it all back
to make sure the stick holds exactly what was downloaded.

<p>
<img src="docs/screenshots/menu.png" width="32%" alt="Main menu">
<img src="docs/screenshots/install.png" width="32%" alt="Install an OS">
<img src="docs/screenshots/toolbox.png" width="32%" alt="Repair toolbox">
</p>

## Install

**Linux, macOS**

```sh
curl -fsSL https://raw.githubusercontent.com/Xmilon/megatool/main/install.sh | bash
```

**Windows** (PowerShell)

```powershell
irm https://raw.githubusercontent.com/Xmilon/megatool/main/install.ps1 | iex
```

The installer asks **where to put megatool** (Enter keeps the default: `~/.local/share/megatool`, or
`%LOCALAPPDATA%\megatool` on Windows). To skip the question:

```sh
curl -fsSL https://raw.githubusercontent.com/Xmilon/megatool/main/install.sh | bash -s -- --dir ~/tools/megatool
```
```powershell
$env:MEGATOOL_DIR = 'D:\Tools\megatool'; irm https://raw.githubusercontent.com/Xmilon/megatool/main/install.ps1 | iex
```

**What the installer does, and doesn't**
- Downloads the release archive and refuses it unless its SHA-256 matches the one written in the
  installer.
- Copies a few small scripts into the folder you picked and adds a `megatool` command
  (`~/.local/bin/megatool`, or your user PATH on Windows).
- No sudo, no administrator rights, no disks touched. It won't install into `/`, your home folder,
  system folders, or a folder that already has other files in it.
- Uninstall: `... | bash -s -- --remove`, or `$env:MEGATOOL_REMOVE=1; irm ... | iex`. It only deletes a
  folder that has megatool's `.megatool` marker in it.

Prefer reading before running? Download [`install.sh`](install.sh) / [`install.ps1`](install.ps1),
read them (about 80 lines each), then run them.

## Build the stick

```sh
megatool build
```

1. Lists the **USB disks** only. Internal disks, and the disk your system runs from, are never offered.
2. You type the disk's name (`sdb`, or `ERASE 2` on Windows) to confirm. Everything on it is erased.
3. Downloads everything (about 37 GB) and checks each checksum **before** the stick is touched.
4. Installs Ventoy (UEFI and legacy BIOS, Secure Boot supported), copies the files, re-reads every
   file from the stick and compares checksums.

Windows: run it from PowerShell **as administrator**. macOS can't install Ventoy, so build the stick
once on Linux or Windows; after that `megatool update` and `megatool verify` work on a Mac too.

Windows 11 is the one image you download yourself: Microsoft only hands it out through
[its website](https://www.microsoft.com/software-download/windows11) ("multi-edition ISO for x64
devices"). Pass it with `--win11 ~/Downloads/Win11_*.iso` or give the path when asked. If its checksum
isn't the one megatool was tested with (Microsoft publishes new builds), megatool shows the hash so you
can compare it with the one on Microsoft's page, and asks.

## What's on it

| Menu | Entry | For |
|---|---|---|
| Install an OS | Windows 11 | Install; TPM, Secure Boot and RAM checks are skipped on old PCs |
| | Ubuntu 24.04 | **Repair toolbox** (see below), live session, or install |
| | Omarchy 4.6 | Install |
| | Arch Linux | Install |
| Rescue & repair | Hiren's BootCD PE | Windows PE: password resets, file recovery, Windows repair |
| | SystemRescue | Linux rescue: GParted, fsck, chroot into a broken install |
| | Clonezilla | Clone or image whole disks |
| Hardware | Memtest86+ | RAM test |
| | ShredOS | Secure wipe with nwipe. **Destroys data**: unplug disks you want to keep |
| Firmware / BIOS | setup_var shell | Change hidden BIOS settings (UEFI only, see the warning below) |
| | UEFI Shell | Firmware shell: run `.efi` tools, flash utilities, inspect variables |

**F6** in the menu: reboot into BIOS/UEFI setup, reboot, power off.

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

`setup_var` (from [datasone/grub-mod-setup_var](https://github.com/datasone/grub-mod-setup_var))
writes raw values into the firmware's setup variables: unlocking CFG Lock, DVMT pre-allocation and
other options the BIOS menu hides. **A wrong offset can stop a PC from starting until you clear CMOS.**
Offsets differ for every board and BIOS version; get them from that exact BIOS with UEFITool and
IFRExtractor, never from a forum post for another model. Secure Boot must be off to run it.

## Commands

```sh
megatool list                  # what goes on the stick, and what's already downloaded
megatool disks                 # USB disks it may write to
megatool download              # download + checksum everything now (or: megatool download ubuntu arch)
megatool build                 # erase a USB disk and build the stick
megatool build --skip win11,omarchy        # leave some out
megatool build --only ubuntu,toolbox,memtest
megatool update                # copy new or changed files onto an existing stick, no erase
megatool verify                # re-check every file on the stick
```

Windows uses the same commands with PowerShell options: `megatool build -Skip win11 -Disk 2`.
Downloads are kept in `~/.cache/megatool` (`%LOCALAPPDATA%\megatool-cache`), so rebuilding or
building a second stick doesn't download again.

**Adding your own ISOs:** copy any `.iso`, `.img` or `.efi` into the stick's
`Boot/` folder (or a new folder inside it). It shows up in the menu on next boot.

## Try it in a VM

On Linux with QEMU (`qemu-system-x86`, `qemu-ui-gtk`, `edk2-ovmf`):

```sh
scripts/try-in-vm.sh          # UEFI
scripts/try-in-vm.sh bios     # old-PC legacy BIOS
```

It boots the plugged-in MEGATOOL stick in a window. The VM's writes go to a temporary file that is
thrown away when the window closes, so the stick stays as it is, and none of your PC's disks are
attached.

## Tested

- Every entry booted in QEMU/KVM with OVMF (UEFI): Windows 11 Setup, Ubuntu
  toolbox (all tools present, `shop-report` run), Omarchy and Arch installers, Hiren's desktop,
  SystemRescue shell, Clonezilla, Memtest86+, ShredOS, setup_var shell, UEFI Shell. Legacy BIOS
  (SeaBIOS): the menu and the Arch installer.
- `megatool build` end to end on a loop device, then that image booted in QEMU; `update` and `verify`
  against it.
- CI runs the tests on Linux and macOS, and the installer (chosen folder, refusals, uninstall) on
  Windows.
- Not tested yet: Secure Boot turned on, a build run on Windows (only the Windows installer runs in
  CI), and real hardware.
  `setup_var` was only started, never used to change a real BIOS.

## How it's made

- [`manifest.tsv`](manifest.tsv): every image, its folder, pinned SHA-256 and official URL.
- [`ventoy/`](ventoy): the menu theme, folder names, tips and the F6 menu.
- [`toolbox/build-toolbox.sh`](toolbox/build-toolbox.sh): builds `ubuntu-toolbox.dat` by running apt
  in a chroot of the Ubuntu ISO's live layers. The result is published as a
  [release asset](https://github.com/Xmilon/megatool/releases) so Windows and macOS can use it too.
- `firmware/Shell.efi`: the EDK II UEFI Shell (BSD-2-Clause, from the Arch `edk2-shell` package).

Updating an image: change its line in `manifest.tsv` (file name, checksum, URL) and the matching
path in `ventoy/ventoy.json`; `tests/run.sh` fails if the two don't agree.

## License

MIT for megatool itself. Every image it downloads keeps its own license; megatool doesn't
redistribute them, except the UEFI Shell (BSD-2-Clause) and the toolbox's persistence file
(Ubuntu packages under their own licenses).
