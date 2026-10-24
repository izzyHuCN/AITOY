# downgrade-onegen.ps1 - flash a doll into "one generation" (local only) mode.
#
#   A  = 4 touch pads + BGM (tap to play) + shake + light ring, no Wi-Fi, no cloud
#   B  = no touch at all; every shake/push plays one random clip from the pack
#        (all body-part touch lines + every bgm_*.ogg)
#
# The firmware is persona independent (one generic build per version); a doll is
# chosen purely by the asset pack, so any of the voices can be downgraded at any
# time without recompiling.
#
# Examples
#   .\downgrade-onegen.ps1 -Role skeleton -Version B -Port COM22 -Flash
#   .\downgrade-onegen.ps1 -Role skeleton_mirror -Version A -Port COM22 -DryRun
#   .\downgrade-onegen.ps1 -Role skeleton -Restore -Tag skeleton_r31 -Port COM22 -Flash
#
# NOTE: this file must stay ASCII-only. Windows PowerShell 5.1 decodes a
# BOM-less UTF-8 .ps1 as GBK and then reports bogus syntax errors.

param(
    [Parameter(Mandatory=$true)][string]$Role,
    [ValidateSet('A','B')][string]$Version = 'A',
    [ValidateSet('zh','en','es')][string]$Lang = 'zh',
    [string]$Port = '',
    [switch]$Flash,
    [switch]$Restore,
    [string]$Tag = '',
    [string]$Nvs = '',
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$root    = 'C:\AITOY'
$fwDir   = Join-Path $root 'esp-spot\example\xiaozhi_wakeword_up'
$packDir = Join-Path $root 'doll-voice\packs'
$voices  = Join-Path $root 'doll-voice\voices.json'
$esptool = 'C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe'
$logDir  = Join-Path $root '_dist\onegen'
$logCsv  = Join-Path $logDir 'onegen-flash-log.csv'
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }

function Fail($msg) { Write-Host "[FAIL] $msg" -ForegroundColor Red; exit 1 }
function Info($msg) { Write-Host "[ ok ] $msg" }
function Warn($msg) { Write-Host "[warn] $msg" -ForegroundColor Yellow }

# ---------------------------------------------------------------- validate role
if (-not (Test-Path $voices)) { Fail "voices.json not found: $voices" }
$json = Get-Content $voices -Raw -Encoding UTF8 | ConvertFrom-Json
$roleNames = @($json.PSObject.Properties | Where-Object { $_.Name -notlike '_*' } | ForEach-Object { $_.Name })
if ($roleNames -notcontains $Role) {
    Fail ("role '{0}' is not in voices.json. Known roles (first 20): {1}" -f $Role, (($roleNames | Select-Object -First 20) -join ', '))
}
$pack = Join-Path $packDir ("{0}-{1}-assets.bin" -f $Role, $Lang)
if (-not (Test-Path $pack)) { Fail ("asset pack not found: {0}" -f $pack) }

# ------------------------------------------------------------- pick the images
# 2026-10-21: es has no firmware directory of its own -- build-test-profile.bat maps es to en,
# the wake model is the same EN MultiNet, only the asset pack differs. So es reuses build-en-<tag>.
$langDir = if ($Lang -eq 'es') { 'en' } else { $Lang }
if ($Lang -eq 'es') { Write-Host "[info] es reuses build-en-* images (no separate es firmware)" -ForegroundColor Cyan }
if ($Restore) {
    $tag = if ($Tag) { $Tag } else { $Role }
    $appDir = Join-Path $fwDir ("build-{0}-{1}" -f $langDir, $tag)
    if (-not (Test-Path (Join-Path $appDir 'xiaozhi.bin'))) {
        $avail = @(Get-ChildItem $fwDir -Directory -Filter ("build-{0}-*" -f $langDir) | ForEach-Object { $_.Name -replace ('^build-{0}-' -f $langDir), '' })
        Fail ("normal (cloud) firmware for tag '{0}' not found. Use -Tag <one of: {1}>" -f $tag, ($avail -join ', '))
    }
    $bootDir = Join-Path $fwDir 'build-rabbit_r26'
    $app  = Join-Path $appDir 'xiaozhi.bin'
    $mode = 'RESTORE'
} else {
    $appDir = Join-Path $fwDir ("build-onegen-{0}" -f $Version.ToLower())
    $bootDir = $appDir
    $app  = Join-Path $appDir 'xiaozhi.bin'
    $mode = "ONEGEN-$Version"
    if (-not (Test-Path $app)) {
        Fail ("{0} firmware not built yet: {1}`n       run: C:\AITOY\build-onegen.bat" -f $mode, $app)
    }
}

$bootloader = Join-Path $bootDir 'bootloader\bootloader.bin'
$partition  = Join-Path $bootDir 'partition_table\partition-table.bin'
$otadata    = Join-Path $bootDir 'ota_data_initial.bin'
foreach ($f in @($bootloader, $partition, $otadata, $app, $pack)) {
    if (-not (Test-Path $f)) { Fail ("missing image: {0}" -f $f) }
}

# ------------------------------------------------------------------- describe
$segments = @(
    @{ addr = '0x0';      path = $bootloader },
    @{ addr = '0x8000';   path = $partition  },
    @{ addr = '0xd000';   path = $otadata    },
    @{ addr = '0x20000';  path = $app        },
    @{ addr = '0x800000'; path = $pack       }
)
if ($Nvs) {
    if (-not (Test-Path $Nvs)) { Fail ("nvs image not found: {0}" -f $Nvs) }
    $segments += @{ addr = '0x9000'; path = $Nvs }
}

Write-Host ''
Write-Host ("  role      : {0}  ({1})" -f $Role, $Lang)
Write-Host ("  mode      : {0}" -f $mode)
Write-Host ("  port      : {0}" -f ($(if ($Port) { $Port } else { '(not set)' })))
Write-Host '  images    :'
foreach ($s in $segments) {
    $fi = Get-Item $s.path
    $h  = (Get-FileHash $s.path -Algorithm SHA256).Hash.Substring(0, 12)
    Write-Host ("    {0,-9} {1,-52} {2,10:N0} B  {3}" -f $s.addr, (Split-Path $s.path -Leaf), $fi.Length, $h)
}
Write-Host ''

if ($DryRun) { Info 'dry run only, nothing written'; exit 0 }
if (-not $Flash) { Warn 'nothing flashed (add -Flash to actually write the board)'; exit 0 }
if (-not $Port) { Fail 'no -Port given (e.g. -Port COM22)' }

# --------------------------------------------------------------------- flash
$esptoolArgs = @('-m', 'esptool', '--chip', 'esp32s3', '-p', $Port, '-b', '921600',
          '--before', 'default_reset', '--after', 'hard_reset', 'write_flash')
foreach ($s in $segments) { $esptoolArgs += $s.addr; $esptoolArgs += $s.path }
$out = & $esptool @esptoolArgs 2>&1
$verified = @($out | Select-String -Pattern 'Hash of data verified').Count
$out | Select-Object -Last 3 | ForEach-Object { Write-Host $_ }
if ($verified -lt $segments.Count) {
    Fail ("flash verification incomplete: {0}/{1} segments verified" -f $verified, $segments.Count)
}
Info ("{0}/{1} segments verified" -f $verified, $segments.Count)

# --------------------------------------------------------------- boot capture
$expect = if ($Restore) { 'STATE: listening' } else { 'LOCAL-ONLY build' }
$captured = ''
try {
    Start-Sleep -Milliseconds 400
    $sp = New-Object System.IO.Ports.SerialPort $Port, 115200, 'None', 8, 'One'
    $sp.ReadTimeout = 400
    for ($i = 0; $i -lt 20; $i++) { try { $sp.Open(); break } catch { Start-Sleep -Milliseconds 300 } }
    if ($sp.IsOpen) {
        $sp.DtrEnable = $false; $sp.RtsEnable = $true; Start-Sleep -Milliseconds 200; $sp.RtsEnable = $false
        $sb = New-Object System.Text.StringBuilder
        $deadline = (Get-Date).AddSeconds(15)
        while ((Get-Date) -lt $deadline) {
            try { $s = $sp.ReadExisting(); if ($s) { [void]$sb.Append($s) } } catch {}
            Start-Sleep -Milliseconds 70
        }
        $sp.Close()
        $captured = $sb.ToString()
        $logPath = Join-Path $logDir ("boot-{0}-{1}-{2}.log" -f $Role, $mode, (Get-Date -Format 'HHmmss'))
        [System.IO.File]::WriteAllText($logPath, $captured, (New-Object System.Text.UTF8Encoding($false)))
        if ($captured -match [regex]::Escape($expect)) {
            Info ("boot log confirms '{0}'" -f $expect)
        } else {
            Warn ("boot log did not show '{0}' - check {1}" -f $expect, $logPath)
        }
    } else {
        Warn 'serial port could not be opened for the boot check'
    }
} catch {
    Warn ("boot capture skipped: {0}" -f $_.Exception.Message)
}

# ---------------------------------------------------------------------- ledger
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
if (-not (Test-Path $logCsv)) {
    'time,role,lang,mode,port,app_sha256,pack_sha256,result' | Set-Content $logCsv -Encoding UTF8
}
$appSha  = (Get-FileHash $app  -Algorithm SHA256).Hash
$packSha = (Get-FileHash $pack -Algorithm SHA256).Hash
$line = '{0},{1},{2},{3},{4},{5},{6},{7}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Role, $Lang, $mode, $Port, $appSha, $packSha, 'flashed'
Add-Content $logCsv $line -Encoding UTF8
Info ("ledger updated: {0}" -f $logCsv)
