# omniusb: build and maintain the OMNIUSB multiboot USB (Windows, PowerShell 5.1+).
# Same commands as the Linux/macOS version: list, disks, download, build, update, verify.
param(
  [Parameter(Position = 0)][string]$Command = 'help',
  [Parameter(Position = 1, ValueFromRemainingArguments = $true)][string[]]$Ids,
  [int]$Disk = -1,
  [string]$Only = '',
  [string]$Skip = '',
  [string]$Win11 = '',
  [string]$Cache = '',
  [string]$Mount = '',
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$Version = '2.0.0'
$VentoyVer = '1.1.19'
$VentoySha = '08c5b2ffabcb81da89eb24fc3607842cb58ada3ee67579f16682208aef685b00'
$Label = 'OMNIUSB'
$Here = Split-Path -Parent $PSScriptRoot
$Manifest = Join-Path $Here 'manifest.tsv'
if (-not $Cache) { $Cache = if ($env:OMNIUSB_CACHE) { $env:OMNIUSB_CACHE } else { Join-Path $env:LOCALAPPDATA 'omniusb-cache' } }
if ($Ids) { $Only = ($Ids -join ',') }

function Die($m) { Write-Host "omniusb: $m" -ForegroundColor Red; exit 1 }
function Say($m) { Write-Host "==> $m" -ForegroundColor Yellow }
function Sha($p) { (Get-FileHash -Algorithm SHA256 -LiteralPath $p).Hash.ToLower() }

function Entries {
  Get-Content $Manifest | Where-Object { $_ -and -not $_.StartsWith('#') } | ForEach-Object {
    $f = $_ -split "`t"
    [pscustomobject]@{ Id = $f[0]; Folder = $f[1]; File = $f[2]; Sha = $f[3]; Url = $f[4] }
  }
}
# The cache keeps the upstream name; on the stick a number prefix sets the menu order.
function CacheName($e) { $e.File -replace '^\d\d-', '' }
function Want($id) {
  if ($Only -and ((",$Only,") -notlike "*,$id,*")) { return $false }
  if ((",$Skip,") -like "*,$id,*") { return $false }
  return $true
}

function Fetch($e) {
  New-Item -ItemType Directory -Force -Path $Cache | Out-Null
  $out = Join-Path $Cache (CacheName $e)
  if ((Test-Path $out) -and (Sha $out) -eq $e.Sha) { Write-Host "ok        $($e.Id)"; return }
  if ($e.Url -eq 'manual') {
    $src = $Win11
    if (-not $src) {
      Write-Host "Windows 11: Microsoft only gives it out through its site."
      Write-Host "  Download 'Windows 11 (multi-edition ISO for x64 devices)' from"
      Write-Host "  https://www.microsoft.com/software-download/windows11"
      $src = Read-Host "  Path to the ISO (empty = skip Windows)"
    }
    if (-not $src) { Write-Host "skipped   $($e.Id)"; return }
    $src = $src.Trim('"')
    if (-not (Test-Path -LiteralPath $src)) { Die "no such file: $src" }
    if ($DryRun) { Write-Host "would copy $src"; return }
    Copy-Item -LiteralPath $src "$out.part" -Force
    $h = Sha "$out.part"
    if ($h -ne $e.Sha) {
      Write-Host "  This ISO's checksum isn't the one omniusb was tested with (Microsoft publishes new builds)."
      Write-Host "  Compare it with the SHA-256 on Microsoft's download page: $h"
      if ((Read-Host "  Use it anyway? [y/N]") -ne 'y') { Remove-Item "$out.part"; Die "Windows ISO not accepted" }
    }
    Move-Item "$out.part" $out -Force; Write-Host "ok        $($e.Id) (your ISO)"; return
  }
  if ($e.Url -like 'bundled:*') {
    if ($DryRun) { Write-Host "would copy bundled $($e.File)"; return }
    Copy-Item (Join-Path $Here $e.Url.Substring(8)) $out -Force
  } else {
    if ($DryRun) { Write-Host "would download $($e.Id)  <- $($e.Url)"; return }
    Write-Host "download  $($e.Id)"
    $tmp = "$out.dl"
    & curl.exe -fL --retry 3 -C - --progress-bar -o $tmp $e.Url
    if ($LASTEXITCODE -ne 0) { Die "download failed: $($e.Url)" }
    if ($e.Url -like '*.zip' -and $e.File -notlike '*.iso') { Move-Item $tmp $out -Force }  # kept zipped (UMAF)
    elseif ($e.Url -like '*.zip') {
      $d = Join-Path $Cache '.unzip'; Remove-Item $d -Recurse -Force -ErrorAction SilentlyContinue
      Expand-Archive -LiteralPath $tmp -DestinationPath $d
      Get-ChildItem $d -Recurse -Filter *.iso | Select-Object -First 1 | Move-Item -Destination $out -Force
      Remove-Item $d, $tmp -Recurse -Force
    } elseif ($e.Url -like '*.gz') {
      $in = [IO.File]::OpenRead($tmp); $o = [IO.File]::Create($out)
      try { $gz = New-Object IO.Compression.GZipStream($in, [IO.Compression.CompressionMode]::Decompress); $gz.CopyTo($o) }
      finally { $o.Close(); $in.Close() }
      Remove-Item $tmp
    } else { Move-Item $tmp $out -Force }
  }
  if ((Sha $out) -ne $e.Sha) { Move-Item $out "$out.bad" -Force; Die "checksum mismatch for $($e.Id) (kept as $out.bad)" }
  Write-Host "verified  $($e.Id)"
}
function DownloadAll { Entries | Where-Object { Want $_.Id } | ForEach-Object { Fetch $_ } }

# USB disks that are not the boot or system disk. Nothing else is ever offered.
function UsbDisks { Get-Disk | Where-Object { $_.BusType -eq 'USB' -and -not $_.IsBoot -and -not $_.IsSystem } }

function FindStick {
  if ($Mount) { if (-not (Test-Path (Join-Path $Mount 'ventoy'))) { Die "$Mount doesn't look like a OMNIUSB stick" }; return $Mount }
  $v = Get-Volume | Where-Object { $_.FileSystemLabel -in @($Label, 'MEGATOOL') -and $_.DriveLetter }  # MEGATOOL: sticks built by megatool 1.x | Select-Object -First 1
  if (-not $v) { Die "OMNIUSB stick not found. Plug it in, or pass -Mount E:\" }
  return "$($v.DriveLetter):\"
}

function CopyTo($dst) {
  Say "Copying to $dst"
  $vd = Join-Path $dst 'ventoy'; New-Item -ItemType Directory -Force -Path $vd | Out-Null
  Copy-Item (Join-Path $Here 'ventoy\*') $vd -Recurse -Force
  foreach ($e in Entries) {
    if (-not (Want $e.Id) -or $e.Folder -eq 'EFI-partition') { continue }  # EFI-partition: see CopyEfi
    $src = Join-Path $Cache (CacheName $e); if (-not (Test-Path $src)) { continue }
    $dir = Join-Path $dst $e.Folder; $to = Join-Path $dir $e.File
    $boot = Join-Path $dst 'Boot'
    if (-not (Test-Path $to) -and (Test-Path $boot)) {  # from an older layout: move instead of copying again
      $old = Get-ChildItem $boot -Recurse -File | Where-Object { $_.Name -eq $e.File -or $_.Name -eq (CacheName $e) } | Select-Object -First 1
      if ($old) { New-Item -ItemType Directory -Force -Path $dir | Out-Null; Move-Item -LiteralPath $old.FullName $to }
    }
    if ((Test-Path $to) -and (Sha $to) -eq (Sha $src)) { Write-Host "same      $($e.Id)"; continue }
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    Write-Host "copy      $($e.Id)"
    try { Copy-Item $src "$to.part" -Force } catch { Remove-Item "$to.part" -ErrorAction SilentlyContinue; Die "copying $($e.Id) failed (stick full?)" }
    Move-Item "$to.part" $to -Force
  }
  $boot = Join-Path $dst 'Boot'
  if (Test-Path $boot) { Get-ChildItem $boot -Recurse -Directory | Sort-Object { $_.FullName.Length } -Descending |
    Where-Object { -not (Get-ChildItem -LiteralPath $_.FullName -Force) } | Remove-Item }
}

# UMAF loads its other .efi files from the partition root, and firmware reads only FAT,
# so it goes on Ventoy's small FAT partition (VTOYEFI) and starts from the F6 menu.
function CopyEfi($diskNumber) {
  $zip = Join-Path $Cache 'UMAF.zip'
  if (-not (Want 'umaf') -or -not (Test-Path $zip)) { return }
  $p = Get-Partition -DiskNumber $diskNumber | Where-Object { (Get-Volume -Partition $_ -ErrorAction SilentlyContinue).FileSystemLabel -eq 'VTOYEFI' } | Select-Object -First 1
  if (-not $p) { Write-Host "skipped   umaf (no VTOYEFI partition)"; return }
  $added = $false
  try {
    if (-not $p.DriveLetter) { $p | Add-PartitionAccessPath -AssignDriveLetter; $added = $true; $p = Get-Partition -DiskNumber $diskNumber -PartitionNumber $p.PartitionNumber }
    $r = "$($p.DriveLetter):\"
    $d = Join-Path $Cache '.umaf'; Remove-Item $d -Recurse -Force -ErrorAction SilentlyContinue
    Expand-Archive -LiteralPath $zip -DestinationPath $d
    New-Item -ItemType Directory -Force -Path (Join-Path $r 'omniusb') | Out-Null
    Get-ChildItem $d -Filter *.efi | Copy-Item -Destination $r -Force
    Copy-Item (Join-Path $d 'EFI\Boot\Bootx64.efi') (Join-Path $r 'omniusb\UMAF.efi') -Force
    Write-Host "ok        umaf (F6 menu)"
  } catch { Write-Host "skipped   umaf (Windows wouldn't open the VTOYEFI partition: $_)" }
  finally { if ($added -and $p.DriveLetter) { $p | Remove-PartitionAccessPath -AccessPath "$($p.DriveLetter):\" -ErrorAction SilentlyContinue } }
}

function VerifyOn($dst) {
  Say "Verifying $dst"
  $bad = $false
  foreach ($e in Entries) {
    if ($e.Folder -eq 'EFI-partition') { continue }
    $p = Join-Path (Join-Path $dst $e.Folder) $e.File; $c = Join-Path $Cache (CacheName $e)
    if (-not (Test-Path $p)) { if ((Want $e.Id) -and (Test-Path $c)) { Write-Host "missing   $($e.Id)"; $bad = $true }; continue }
    $h = Sha $p
    if ($h -eq $e.Sha -or ($e.Url -eq 'manual' -and (Test-Path $c) -and $h -eq (Sha $c))) { Write-Host "ok        $($e.Id)" }
    else { Write-Host "BAD       $($e.Id)" -ForegroundColor Red; $bad = $true }
  }
  if ($bad) { Die "some files are damaged: run 'omniusb update' again" } else { Say "All good." }
}

function Build {
  $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
  if (-not $admin -and -not $DryRun) { Die "erasing a disk needs an administrator PowerShell (right-click > Run as administrator)" }
  $disks = @(UsbDisks)
  if ($Disk -ge 0) { $d = $disks | Where-Object { $_.Number -eq $Disk } }
  else {
    if (-not $disks) { Die "no USB disk found (system disks are never offered)" }
    $disks | Format-Table Number, FriendlyName, @{n = 'Size (GB)'; e = { [math]::Round($_.Size / 1GB, 1) } } -AutoSize | Out-Host
    $n = Read-Host "Which disk number?"
    $d = $disks | Where-Object { "$($_.Number)" -eq $n }
  }
  if (-not $d) { Die "that is not a USB disk omniusb may erase (see 'omniusb disks')" }
  if ($DryRun) { Say "Dry run: would erase disk $($d.Number) ($($d.FriendlyName)), install Ventoy $VentoyVer, then:"; DownloadAll; return }
  Write-Host ""
  Write-Host "  !! Everything on disk $($d.Number) ($($d.FriendlyName), $([math]::Round($d.Size / 1GB, 1)) GB) will be ERASED. !!" -ForegroundColor Red
  if ((Read-Host "  Type 'ERASE $($d.Number)' to erase it") -cne "ERASE $($d.Number)") { Die "not confirmed, nothing changed" }

  Say "Downloading (checksums checked; nothing is written to the USB until this is done)"
  DownloadAll
  $vt = Join-Path $Cache "ventoy-$VentoyVer"
  $exe = Join-Path $vt 'Ventoy2Disk.exe'
  if (-not (Test-Path $exe)) {
    $zip = Join-Path $Cache 'ventoy-windows.zip'
    & curl.exe -fL --progress-bar -o $zip "https://github.com/ventoy/Ventoy/releases/download/v$VentoyVer/ventoy-$VentoyVer-windows.zip"
    if ((Sha $zip) -ne $VentoySha) { Die "Ventoy download checksum mismatch" }
    Expand-Archive -LiteralPath $zip -DestinationPath $Cache -Force
  }
  Say "Installing Ventoy on disk $($d.Number)"
  Remove-Item (Join-Path $vt 'cli_*.txt') -ErrorAction SilentlyContinue
  Start-Process -FilePath $exe -ArgumentList 'VTOYCLI', '/I', "/PhyDrive:$($d.Number)" -WorkingDirectory $vt -Wait
  $done = Join-Path $vt 'cli_done.txt'
  if (-not (Test-Path $done) -or (Get-Content $done -Raw).Trim() -ne '0') { Die "Ventoy install failed; see $(Join-Path $vt 'cli_log.txt')" }
  Start-Sleep 3; Update-Disk -Number $d.Number
  $part = Get-Partition -DiskNumber $d.Number -PartitionNumber 1
  if (-not $part.DriveLetter) { $part | Add-PartitionAccessPath -AssignDriveLetter; $part = Get-Partition -DiskNumber $d.Number -PartitionNumber 1 }
  Set-Volume -DriveLetter $part.DriveLetter -NewFileSystemLabel $Label
  $dst = "$($part.DriveLetter):\"
  CopyTo $dst; CopyEfi $d.Number; VerifyOn $dst
  Say "Done. Eject $dst and unplug it."
}

switch ($Command) {
  'list' {
    foreach ($e in Entries) {
      $st = if (Test-Path (Join-Path $Cache (CacheName $e))) { 'downloaded' } elseif ($e.Url -eq 'manual') { 'you supply it (-Win11)' } else { 'not downloaded' }
      '{0,-11} {1,-16} {2}' -f $e.Id, $e.Folder, $st
    }
  }
  'disks' { $u = @(UsbDisks); if ($u) { $u | Format-Table Number, FriendlyName, @{n = 'Size (GB)'; e = { [math]::Round($_.Size / 1GB, 1) } } -AutoSize } else { '  (none)' } }
  'download' { DownloadAll }
  'build' { Build }
  'update' {
    $m = FindStick; DownloadAll
    if (-not $DryRun) {
      CopyTo $m
      $dl = $m.Substring(0, 1); $n = (Get-Partition -DriveLetter $dl -ErrorAction SilentlyContinue).DiskNumber
      if ($null -ne $n) { CopyEfi $n }
      VerifyOn $m
    }
  }
  'verify' { VerifyOn (FindStick) }
  'version' { "omniusb $Version" }
  default {
    @"
omniusb ${Version}: multiboot USB for installing, rescuing, repairing and benchmarking PCs.

  omniusb list                  what goes on the stick, and what's already downloaded
  omniusb disks                 USB disks it is allowed to write to
  omniusb download [IDS]        download and checksum everything (or only IDS)
  omniusb build [options]       ERASE a USB disk, install Ventoy, copy everything, verify (run as administrator)
  omniusb update [-Mount E:\]   copy new or changed files to an existing OMNIUSB stick (no erase)
  omniusb verify [-Mount E:\]   re-check every file on the stick against its checksum

Options: -Disk N  -Only a,b  -Skip a,b  -Win11 FILE  -Cache DIR  -DryRun
"@
  }
}
