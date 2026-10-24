# Only replace the currently active app; preserve identity, resources and OTA state.
param(
    [Parameter(Mandatory=$true)][string]$Port,
    [Parameter(Mandatory=$true)][string]$App,
    [switch]$DryRun,
    [string]$BackupDir = "",
    [string]$PartitionFile = "",
    [string]$OtaDataFile = ""
)
$ErrorActionPreference = 'Stop'
$Python = 'C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe'
$Root = Split-Path -Parent $PSScriptRoot
$App = (Resolve-Path -LiteralPath $App).Path
if ($BackupDir -eq '') { $BackupDir = Join-Path $Root ('_tmp\app-flash-backups\' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')) }
New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
$offline = ($PartitionFile -ne '' -and $OtaDataFile -ne '')
if (($PartitionFile -ne '' -or $OtaDataFile -ne '') -and -not ($offline -and $DryRun)) {
    Write-Host '[失败] 离线布局文件必须同时提供，且只能配合 -DryRun。'; exit 2
}
function Invoke-Esp([string[]]$Command, [string]$Tag) {
    $log = Join-Path $BackupDir ($Tag + '.log')
    $out = & $Python -m esptool --chip esp32s3 -p $Port --baud 460800 --before default_reset --after no_reset @Command 2>&1
    $code = $LASTEXITCODE
    $out | Out-File -LiteralPath $log -Encoding UTF8
    if ($code -ne 0) { throw ('esptool ' + $Tag + ' 失败，日志：' + $log) }
    return ($out -join "`n")
}
try {
    if (-not $offline) {
        $macText = Invoke-Esp @('read_mac') 'mac'
        $match = [regex]::Match($macText, '(?im)^MAC:\s*([0-9a-f]{2}(?::[0-9a-f]{2}){5})')
        if (-not $match.Success) { throw '无法读取当前串口的真实 MAC，拒绝烧录' }
        $mac = $match.Groups[1].Value.ToLower()
        $registry = Import-Csv -LiteralPath (Join-Path $Root 'tools\board-registry.csv')
        $protected = $mac -eq 'd0:cf:13:31:64:4c' -or @($registry | Where-Object { $_.mac -eq $mac -and $_.protected -eq 'yes' }).Count -gt 0
        if ($protected -and $env:AITOY_ALLOW_PROTECTED -ne '1') { throw '受保护板拒绝写入；已有授权时设置 AITOY_ALLOW_PROTECTED=1 后重试' }
        $PartitionFile = Join-Path $BackupDir 'partition-table.bin'
        $OtaDataFile = Join-Path $BackupDir 'ota-data.bin'
        Invoke-Esp @('read_flash','0x8000','0x1000',$PartitionFile) 'partition-read' | Out-Null
        Invoke-Esp @('read_flash','0xd000','0x2000',$OtaDataFile) 'ota-read' | Out-Null
    }
    $metaText = & $Python (Join-Path $PSScriptRoot 'flash-app-safe-layout.py') $PartitionFile $OtaDataFile $App 2>&1
    if ($LASTEXITCODE -ne 0) { throw ($metaText -join "`n") }
    $meta = ($metaText -join "`n") | ConvertFrom-Json
    $image = [IO.File]::ReadAllBytes($App)
    if ($image.Length -lt 24 -or $image[0] -ne 0xe9 -or [BitConverter]::ToUInt16($image,12) -ne 9) { throw '应用不是 ESP32-S3 固件镜像，拒绝烧录' }
    $offset = '0x{0:x}' -f [int]$meta.offset
    $meta | Add-Member -NotePropertyName app_sha256 -NotePropertyValue (Get-FileHash -LiteralPath $App -Algorithm SHA256).Hash
    $meta | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $BackupDir 'flash-plan.json') -Encoding UTF8
    Write-Host ('[检查] 活动应用=' + $meta.active_partition + ' 地址=' + $offset + '；保留资源、身份及分区表。')
    if ($DryRun) { Write-Host ('[OK] APP_DRY_RUN 校验通过；计划：' + $BackupDir); exit 0 }
    $backup = Join-Path $BackupDir 'previous-active-app.bin'
    Invoke-Esp @('read_flash',$offset,('0x{0:x}' -f [int]$meta.size),$backup) 'app-backup' | Out-Null
    $writeMac = Invoke-Esp @('read_mac') 'mac-before-write'
    if ($writeMac -notmatch [regex]::Escape($mac)) { throw '备份期间设备已变化，拒绝写入' }
    Invoke-Esp @('write_flash',$offset,$App) 'app-write' | Out-Null
    Invoke-Esp @('verify_flash',$offset,$App) 'app-verify' | Out-Null
    # Reset after verification; no other flash writes are performed.
    & $Python -m esptool --chip esp32s3 -p $Port --after hard_reset run 2>&1 | Out-File (Join-Path $BackupDir 'restart.log') -Encoding UTF8
    if ($LASTEXITCODE -ne 0) { throw '写入与校验完成，但复位失败；请重新插拔 USB。' }
    $restarted = $true
    Write-Host ('[OK] APP_FLASHED ' + $meta.active_partition + ' SHA256=' + $meta.app_sha256 + '；原应用备份：' + $backup)
    exit 0
} catch {
    Write-Host ('[失败] ' + $_.Exception.Message)
    Write-Host ('[记录] ' + $BackupDir)
    exit 1
}
 finally {
    if (-not $offline -and -not $restarted) {
        # Read-only planning and failures must not strand the board in download mode.
        & $Python -m esptool --chip esp32s3 -p $Port --after hard_reset run 2>&1 | Out-File (Join-Path $BackupDir 'restore-run-state.log') -Encoding UTF8
    }
}
