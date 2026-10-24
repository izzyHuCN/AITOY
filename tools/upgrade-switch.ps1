param(
    [Parameter(Mandatory=$true)][string]$Port,
    [Parameter(Mandatory=$true)][string]$Tag,
    [ValidateSet('en','zh','es')][string]$Lang = 'en',
    [string]$ExpectFrag = '',          # 期望出现在启动日志里的片段（如 christmas gnome）
    [string]$Ledger = 'C:\AITOY\_dist\switch-upgrade-20261023\flash-log.csv'
)
# 只升级开关相关代码：只写 app 分区（0x20000），语音包(0x800000)与配网(0x9000)一律不动。
$ErrorActionPreference = 'Stop'
$root = 'C:\AITOY'
$py   = 'C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe'
$dir  = if ($Lang -eq 'zh') { "build-$Tag" } else { "build-en-$Tag" }
$bin  = Join-Path $root "esp-spot\example\xiaozhi_wakeword_up\$dir\xiaozhi.bin"

if (-not (Test-Path $bin)) { throw "没有这个档的产物：$bin（可能还没编到，或档名写错）" }
$txt = [System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes($bin))
if (-not ($txt.Contains('Entering deep sleep while charging') -and $txt.Contains('KEY off: try real power-off first'))) {
    throw "这个产物不含新版开关代码，拒绝烧：$bin"
}
$bytes = (Get-Item $bin).Length
$sha   = (Get-FileHash $bin -Algorithm SHA256).Hash
Write-Host ("固件 {0}  {1:N0} B  {2}" -f $dir, $bytes, $sha.Substring(0,16))

Write-Host "烧 app -> 0x20000（不碰 0x9000 / 0x800000）..."
& $py -m esptool --chip esp32s3 -p $Port -b 921600 --before default_reset --after hard_reset `
    write_flash 0x20000 $bin 2>&1 | Select-String -Pattern 'Wrote|Hash of data' | ForEach-Object { "  " + $_.Line.Trim() }

# 抓启动日志
$logFile = Join-Path $root ("_tmp\boot-{0}-{1}.log" -f $Tag, (Get-Date -Format 'HHmmss'))
$cap = @"
`$sp=New-Object System.IO.Ports.SerialPort('$Port',115200)
`$sp.ReadTimeout=300; `$sp.DtrEnable=`$false; `$sp.RtsEnable=`$false
`$sp.Open(); `$sp.DtrEnable=`$false; `$sp.RtsEnable=`$true; Start-Sleep -Milliseconds 120; `$sp.RtsEnable=`$false
`$sb=New-Object System.Text.StringBuilder; `$sw=[Diagnostics.Stopwatch]::StartNew()
while(`$sw.Elapsed.TotalSeconds -lt 20){ try{ `$s=`$sp.ReadExisting(); if(`$s){[void]`$sb.Append(`$s)} }catch{}; Start-Sleep -Milliseconds 50 }
`$sp.Close(); [System.IO.File]::WriteAllText('$logFile',`$sb.ToString(),(New-Object System.Text.UTF8Encoding(`$false)))
"@
$capPath = Join-Path $root '_tmp\cap_upg.ps1'
[System.IO.File]::WriteAllText($capPath, $cap, (New-Object System.Text.UTF8Encoding($false)))
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $capPath
$t = if (Test-Path $logFile) { Get-Content $logFile -Raw -Encoding UTF8 } else { '' }

$wifi = if ($t -match 'Got IP: ([\d\.]+)') { $matches[1] } else { '' }
$wake = if ($t -match 'Command: ([^,]+),') { $matches[1].Trim() } else { '' }
$boot = if ($t -match 'play boot\.ogg \((\d+) bytes\)') { $matches[1] } else { '' }
$ws   = if ($t -match 'WS: Session ID') { 'yes' } else { 'no' }
$pads = ([regex]::Matches($t, 'touch_fsm: Channel \d+: Baseline found') | Measure-Object).Count
$okExpect = if ($ExpectFrag) { $t -match [regex]::Escape($ExpectFrag) } else { $true }

Write-Host ""
Write-Host ("IP={0}  唤醒词={1}  boot.ogg={2}B  WS={3}  触摸通道={4}  期望片段={5}" -f $wifi,$wake,$boot,$ws,$pads,$okExpect)
$verdict = if ($ws -eq 'yes' -and $okExpect) { 'OK' } elseif ($boot -and -not $wifi) { 'NO_WIFI' } else { 'CHECK' }

if (-not (Test-Path $Ledger)) { 'at,tag,lang,port,bin_bytes,sha256,ip,wake,boot_ogg,ws,pads,verdict,log' | Set-Content -Encoding UTF8 $Ledger }
("{0},{1},{2},{3},{4},{5},{6},{7},{8},{9},{10},{11},{12}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'),$Tag,$Lang,$Port,$bytes,$sha,$wifi,$wake,$boot,$ws,$pads,$verdict,$logFile) |
    Add-Content -Encoding UTF8 $Ledger
Write-Host "判定: $verdict   台账: $Ledger"
