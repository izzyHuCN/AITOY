# flash-es-board.ps1 - flash one board with a Spanish (es) persona and bind it.
#
# Spanish reuses the English firmware (build-en-<tag>): build-test-profile.bat maps
# es -> en, same EN MultiNet wake model. Only the asset pack and the DB binding differ.
#
# Examples
#   .\flash-es-board.ps1 -Role rabbit_r26 -Tag rabbit_r26 -Port COM17 -DryRun
#   .\flash-es-board.ps1 -Role skeleton -Tag skeleton_r31 -Port COM17 -Bind -Flash
#
# NOTE: keep this file ASCII-only and saved as UTF-8 **with BOM** (PS 5.1 decodes a
# BOM-less UTF-8 .ps1 as GBK and then reports bogus syntax errors).

param(
    [Parameter(Mandatory=$true)][string]$Role,
    [Parameter(Mandatory=$true)][string]$Tag,
    [string]$Port = '',
    [string]$Mac = '',
    [switch]$Bind,
    [switch]$Flash,
    [switch]$DryRun,
    [string]$Nvs = 'C:\AITOY\_dist\nvs\nvs-lte.bin'
)

$ErrorActionPreference = 'Stop'
$root    = 'C:\AITOY'
$fwDir   = Join-Path $root 'esp-spot\example\xiaozhi_wakeword_up'
$packDir = Join-Path $root 'doll-voice\packs'
$esptool = 'C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe'
$key     = 'C:\Users\26922\.ssh\aitoy-expo-key.pem'
$host_   = 'ecs-user@8.138.210.26'
$logDir  = Join-Path $root '_dist\es-rollout-20261021'
$logCsv  = Join-Path $logDir 'es-flash-log.csv'
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }

function Fail($msg) { Write-Host "[FAIL] $msg" -ForegroundColor Red; exit 1 }
function Info($msg) { Write-Host "[ ok ] $msg" }
function Warn($msg) { Write-Host "[warn] $msg" -ForegroundColor Yellow }

$appDir = Join-Path $fwDir ("build-en-{0}" -f $Tag)
$app    = Join-Path $appDir 'xiaozhi.bin'
$pack   = Join-Path $packDir ("{0}-es-assets.bin" -f $Role)
if (-not (Test-Path $app))  { Fail ("english firmware (used for es) not built: {0}" -f $app) }
if (-not (Test-Path $pack)) { Fail ("es asset pack not found: {0}" -f $pack) }

$segments = @(
    @{ addr = '0x0';      path = (Join-Path $fwDir 'build-rabbit_r26\bootloader\bootloader.bin') },
    @{ addr = '0x8000';   path = (Join-Path $fwDir 'build-rabbit_r26\partition_table\partition-table.bin') },
    @{ addr = '0x9000';   path = $Nvs },
    @{ addr = '0xd000';   path = (Join-Path $fwDir 'build-rabbit_r26\ota_data_initial.bin') },
    @{ addr = '0x20000';  path = $app },
    @{ addr = '0x800000'; path = $pack }
)
foreach ($s in $segments) { if (-not (Test-Path $s.path)) { Fail ("missing image: {0}" -f $s.path) } }

Write-Host ''
Write-Host ("  role      : {0}  (es)" -f $Role)
Write-Host ("  tag       : {0}" -f $Tag)
Write-Host ("  port      : {0}" -f ($(if ($Port) { $Port } else { '(not set)' })))
Write-Host ("  mac       : {0}" -f ($(if ($Mac) { $Mac } else { '(not set)' })))
Write-Host '  images    :'
foreach ($s in $segments) {
    $fi = Get-Item $s.path
    $h  = (Get-FileHash $s.path -Algorithm SHA256).Hash.Substring(0, 12)
    Write-Host ("    {0,-9} {1,-52} {2,10:N0} B  {3}" -f $s.addr, (Split-Path $s.path -Leaf), $fi.Length, $h)
}
Write-Host ''

if ($DryRun) { Info 'dry run only, nothing written'; exit 0 }
if (-not $Mac -and -not $Port) { Fail 'need -Port (flash) and/or -Mac (bind)' }

# ---------------------------------------------------------------- flash (if asked)
if ($Flash) {
    if (-not $Port) { Fail 'no -Port given (e.g. -Port COM17)' }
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
}

# ---------------------------------------------------------------- bind (if asked)
if ($Bind) {
    if (-not $Mac) { Fail 'no -Mac given (e.g. -Mac 68:EE:8F:60:77:38)' }
    $devId = 'dev_' + ($Mac -replace ':', '').ToLower()
    $agent = 'ag_' + $Role + '_es'
    $sql = "INSERT INTO ai_device (id,user_id,mac_address,auto_update,board,alias,agent_id,app_version,sort,creator,create_date,updater,update_date) " +
           "VALUES ('$devId',2102406302298660866,'$Mac',0,'esp-spot','es-$Role-20261021','$agent','2.0.5',0,2102406302298660866,NOW(),2102406302298660866,NOW()) " +
           "ON DUPLICATE KEY UPDATE agent_id=VALUES(agent_id),alias=VALUES(alias),update_date=NOW();"
    $remote = "sudo -n docker exec xiaozhi-esp32-server-db sh -c 'MYSQL_PWD=`"`$MYSQL_ROOT_PASSWORD`" exec mysql -uroot -N -B xiaozhi_esp32_server -e `"$sql`"'"
    # 2026-10-21：PS 5.1 会把带引号的 ssh 参数搓乱（SQL 里有括号和空格），
    # 改成把 SQL 写成 .sh 再 scp 上去执行，和运维脚本同一套路。
    $stag = Join-Path $env:TEMP ('bind-es-' + ($Mac -replace ':', '') + '.sh')
    $body = @(
        '#!/bin/bash',
        'set -e',
        ('SQL=' + "'" + $sql.Replace("'", "'\''") + "'"),
        'sudo -n docker exec xiaozhi-esp32-server-db sh -c "MYSQL_PWD=\"\$MYSQL_ROOT_PASSWORD\" exec mysql -uroot -N -B xiaozhi_esp32_server -e \"$SQL\""',
        'echo BIND_OK'
    ) -join "`n"
    [System.IO.File]::WriteAllText($stag, $body + "`n", (New-Object System.Text.UTF8Encoding($false)))
    $rpath = '/tmp/' + (Split-Path $stag -Leaf)
    & scp -o BatchMode=yes -i $key $stag ($host_ + ':' + $rpath) 2>&1 | Out-Null
    $bindOut = & ssh -o BatchMode=yes -i $key $host_ ('bash ' + $rpath) 2>&1
    if (($bindOut -join ' ') -notmatch 'BIND_OK') { Fail ("bind failed: {0}" -f ($bindOut -join ' ')) }
    Info ("bound {0} -> {1}" -f $devId, $agent)

    # 2026-10-21：**每块新板都必须进 AITOY_TARGET_MACS**，否则音乐/新闻/天气/本地路由
    # 四个补丁一律 skip（表现为"问音乐新闻没反应"，2026-10-21 17:57 在 5F:49:4C 上复现）。
    # 这里顺手把 MAC 补进白名单（幂等；只有真的缺才重建容器，约 15 秒）。
    $wl = 'C:\AITOY\tools\add_target_mac.sh'
    if (-not (Test-Path $wl)) { Warn 'add_target_mac.sh not found locally; MAC whitelist NOT updated' }
    if (Test-Path $wl) {
        & scp -o BatchMode=yes -i $key $wl ($host_ + ':/tmp/add_target_mac.sh') 2>&1 | Out-Null
        $wlOut = & ssh -o BatchMode=yes -i $key $host_ ('bash /tmp/add_target_mac.sh ' + $Mac.ToLower()) 2>&1
        if (($wlOut -join ' ') -match '\[skip\]') { Info 'MAC already whitelisted' }
        elseif (($wlOut -join ' ') -match 'Started|health: starting|healthy') { Info 'MAC added to AITOY_TARGET_MACS (container recreated)' }
        else { Warn ('MAC whitelist update unclear: ' + ($wlOut -join ' ')) }
    }
}

# --------------------------------------------------------------- boot capture
if ($Flash -and $Port) {
    $captured = ''
    try {
        Start-Sleep -Milliseconds 400
        $sp = New-Object System.IO.Ports.SerialPort $Port, 115200, 'None', 8, 'One'
        $sp.ReadTimeout = 400
        for ($i = 0; $i -lt 20; $i++) { try { $sp.Open(); break } catch { Start-Sleep -Milliseconds 300 } }
        if ($sp.IsOpen) {
            $sp.DtrEnable = $false; $sp.RtsEnable = $true; Start-Sleep -Milliseconds 200; $sp.RtsEnable = $false
            $sb = New-Object System.Text.StringBuilder
            $deadline = (Get-Date).AddSeconds(22)
            while ((Get-Date) -lt $deadline) {
                try { $s = $sp.ReadExisting(); if ($s) { [void]$sb.Append($s) } } catch {}
                Start-Sleep -Milliseconds 70
            }
            $sp.Close()
            $captured = $sb.ToString()
            $logPath = Join-Path $logDir ("boot-{0}-es-{1}.log" -f $Role, (Get-Date -Format 'HHmmss'))
            [System.IO.File]::WriteAllText($logPath, $captured, (New-Object System.Text.UTF8Encoding($false)))
            if ($captured -match 'STATE: listening') { Info 'boot log: STATE: listening' } else { Warn ("boot log has no 'STATE: listening' - check {0}" -f $logPath) }
            if ($captured -match 'led=IO8 x8')      { Info 'boot log: led=IO8 x8' }      else { Warn 'boot log has no led marker' }
            if ($captured -match 'Got IP')          { Info 'boot log: Got IP' }          else { Warn 'boot log has no Got IP' }
        } else {
            Warn 'serial port could not be opened for the boot check'
        }
    } catch {
        Warn ("boot capture skipped: {0}" -f $_.Exception.Message)
    }
}

# ---------------------------------------------------------------------- ledger
if (-not (Test-Path $logCsv)) {
    'time,role,tag,port,mac,agent,app_sha256,pack_sha256,result' | Set-Content $logCsv -Encoding UTF8
}
$appSha  = (Get-FileHash $app  -Algorithm SHA256).Hash
$packSha = (Get-FileHash $pack -Algorithm SHA256).Hash
$line = '{0},{1},{2},{3},{4},{5},{6},{7},{8}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Role, $Tag, $Port, $Mac, ('ag_' + $Role + '_es'), $appSha, $packSha, 'flashed'
Add-Content $logCsv $line -Encoding UTF8
Info ("ledger updated: {0}" -f $logCsv)
