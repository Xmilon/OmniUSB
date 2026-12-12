# Install megatool for the current user (Windows 10/11, PowerShell 5.1+).
#   irm https://raw.githubusercontent.com/Xmilon/megatool/main/install.ps1 | iex
#   $env:MEGATOOL_DIR='D:\Tools\megatool'; irm .../install.ps1 | iex     install there without asking
#   $env:MEGATOOL_REMOVE=1; irm .../install.ps1 | iex                     uninstall
# Needs no administrator rights and never touches a disk: it only puts files in the folder you
# choose and adds its bin folder to your user PATH.
& {
  param([string]$Dir = $env:MEGATOOL_DIR, [switch]$Remove = ($env:MEGATOOL_REMOVE -eq '1'))
  $ErrorActionPreference = 'Stop'
  $ProgressPreference = 'SilentlyContinue'
  $Version = '1.0.0'
  $ZipSha = '4fa8958ed14f2325856ffe37396f4ec284d6b2034daea340bbcbd503a3e64a5d'
  $Url = "https://github.com/Xmilon/megatool/releases/download/v$Version/megatool-$Version.zip"
  $Default = Join-Path $env:LOCALAPPDATA 'megatool'
  $UserPath = [Environment]::GetEnvironmentVariable('Path', 'User'); if (-not $UserPath) { $UserPath = '' }
  function Die($m) { Write-Host "install: $m" -ForegroundColor Red; throw $m }

  if ($Remove) {
    $bin = ($UserPath -split ';' | Where-Object { $_ -and (Test-Path (Join-Path $_ 'megatool.cmd')) } | Select-Object -First 1)
    if (-not $bin) { Die "megatool isn't installed" }
    $root = Split-Path -Parent $bin
    if (-not (Test-Path (Join-Path $root '.megatool'))) { Die "$root has no .megatool marker; not deleting it" }
    Remove-Item $root -Recurse -Force
    [Environment]::SetEnvironmentVariable('Path', (($UserPath -split ';' | Where-Object { $_ -and $_ -ne $bin }) -join ';'), 'User')
    Write-Host "Removed $root. Downloads stay in $env:LOCALAPPDATA\megatool-cache (delete it to free the space)."
    return
  }

  if (-not $Dir) { $Dir = Read-Host "Install megatool where? [$Default]" }
  if (-not $Dir) { $Dir = $Default }
  $Dir = [IO.Path]::GetFullPath($Dir.Trim('"'))
  $bad = @($env:SystemDrive + '\', $env:windir, $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:USERPROFILE,
           (Join-Path $env:USERPROFILE 'Desktop'), (Join-Path $env:USERPROFILE 'Documents'), (Join-Path $env:USERPROFILE 'Downloads'))
  if ($Dir.Length -le 3 -or ($bad | Where-Object { $_ -and $Dir.TrimEnd('\') -ieq $_.TrimEnd('\') }) -or $Dir -ilike "$env:windir*") {
    Die "won't install into $Dir; pick a folder of its own, like $Default"
  }
  if (Test-Path $Dir -PathType Leaf) { Die "$Dir is a file, not a folder" }
  if ((Test-Path $Dir) -and (Get-ChildItem $Dir -Force | Where-Object { $_.Name -ne 'cache' }) -and -not (Test-Path (Join-Path $Dir '.megatool'))) {
    Die "$Dir already has other files in it; pick an empty or new folder"
  }

  $work = Join-Path ([IO.Path]::GetTempPath()) ("megatool-" + [guid]::NewGuid())
  New-Item -ItemType Directory -Path $work | Out-Null
  try {
    $here = if ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { '' }
    if ($here -and (Test-Path (Join-Path $here 'bin\megatool.ps1')) -and (Test-Path (Join-Path $here 'manifest.tsv'))) {
      Write-Host "Installing from $here"
      $src = $here
    } else {
      Write-Host "Downloading megatool $Version"
      $zip = Join-Path $work 'm.zip'
      Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $zip
      if ((Get-FileHash -Algorithm SHA256 $zip).Hash.ToLower() -ne $ZipSha) { Die "checksum mismatch: the download isn't the published release" }
      Expand-Archive -LiteralPath $zip -DestinationPath $work
      $src = (Get-ChildItem $work -Directory | Select-Object -First 1).FullName
    }
    New-Item -ItemType Directory -Force -Path $Dir | Out-Null
    foreach ($p in 'bin', 'ventoy', 'toolbox', 'firmware') {
      $t = Join-Path $Dir $p; if (Test-Path $t) { Remove-Item $t -Recurse -Force }
      Copy-Item (Join-Path $src $p) $t -Recurse
    }
    Copy-Item (Join-Path $src 'manifest.tsv') $Dir -Force
    Set-Content -Path (Join-Path $Dir '.megatool') -Value $Version
    Set-Content -Path (Join-Path $Dir 'bin\megatool.cmd') -Encoding ASCII -Value '@powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0megatool.ps1" %*'
  } finally { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }

  $bin = Join-Path $Dir 'bin'
  if (-not (($UserPath -split ';') -contains $bin)) {
    [Environment]::SetEnvironmentVariable('Path', (($UserPath.TrimEnd(';'), $bin) -join ';').TrimStart(';'), 'User')
  }
  $env:Path = "$env:Path;$bin"
  Write-Host "Installed megatool $Version in $Dir"
  Write-Host "Next: plug in a USB stick, open PowerShell as administrator and run:  megatool build"
} @args
