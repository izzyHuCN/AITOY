# touch-raw-check.ps1 - 触摸原始值对照体检（不依赖任何产品固件）
#
# 为什么要有这个脚本：
#   2026-10-08 排查"触摸没反应"时，唯一一次把话说死的实验，是用项目自带的
#   example\simple_touch（标定例程，不联网、不含产品固件代码）读 5 个通道的
#   原始值，看手指按上去时数字有没有变。这个脚本把那次实验固化成一键：
#     找口 -> 烧标定例程 -> 抓串口 -> 统计每个通道的最小/最大/跨度 -> 给结论
#
# 用法：
#   tools\touch-raw-check.ps1                          # 自动找口，烧例程，抓 180 秒
#   tools\touch-raw-check.ps1 -Port COM5 -Seconds 240  # 指定口与时长
#   tools\touch-raw-check.ps1 -NoFlash                 # 只抓（板上已经是例程）
#   tools\touch-raw-check.ps1 -Out C:\AITOY\_tmp\logs\x.log
#
# 判定口径（脚本自己算，不看固件）：
#   跨度 = max - min
#   跨度 > 0 的通道数 >= 1  -> 触摸信号进得到芯片（硬件通），问题在固件逻辑
#   跨度 = 0（全部 0）      -> 手指按上去信号没进芯片（线/铜片/该通道硬件）
#   某个通道读数远大于其它（例如 30 万以上）-> 该通道饱和/被拉死，单独列出

param(
    [string]$Port = '',
    [int]$Seconds = 180,
    [string]$Out = '',
    [switch]$NoFlash
)

$ErrorActionPreference = 'Stop'
$ROOT = 'C:\AITOY'
$EX = Join-Path $ROOT 'esp-spot\example\simple_touch'
$BUILD = Join-Path $EX 'build'
$PY = 'C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe'
$MON = Join-Path $ROOT 'tools\serial-monitor.ps1'
$FIND = Join-Path $ROOT 'tools\find-com-port.ps1'

if (-not $Out) {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $Out = Join-Path $ROOT ("_tmp\logs\touch-raw-{0}.log" -f $stamp)
}

Write-Host '============================================================'
Write-Host ' 触摸原始值对照体检（项目自带标定例程，不联网、不含产品固件）'
Write-Host '============================================================'

# 1) 找口
if (-not $Port) {
    $p = (& powershell -NoProfile -ExecutionPolicy Bypass -File $FIND 2>&1 | Out-String).Trim()
    $line = ($p -split "`r?`n")[0].Trim()
    if ($line -match '^(COM\d+)$') {
        $Port = $Matches[1]
    } else {
        Write-Host ('  [失败] 没找到板子：' + $line)
        Write-Host '         插上板子再来，或用 -Port COMx 显式指定。'
        exit 2
    }
}
Write-Host ('  串口      : ' + $Port)

# 2) 烧标定例程
if (-not $NoFlash) {
    $bin = Join-Path $BUILD 'simple_touch.bin'
    $boot = Join-Path $BUILD 'bootloader\bootloader.bin'
    $part = Join-Path $BUILD 'partition_table\partition-table.bin'
    foreach ($f in @($PY, $bin, $boot, $part)) {
        if (-not (Test-Path $f)) { Write-Host ('  [失败] 缺文件: ' + $f); exit 3 }
    }
    Write-Host ('  烧例程    : ' + (Get-Item $bin).Length + ' 字节')
    $flArgs = @('-m', 'esptool', '--chip', 'esp32s3', '-p', $Port, '-b', '460800', 'write_flash',
                '0x0', $boot, '0x8000', $part, '0x10000', $bin)
    $fl = (& $PY @flArgs 2>&1 | Out-String)
    if ($fl -notmatch 'Hash of data verified') {
        Write-Host '  [失败] 烧录没成功，最后几行：'
        ($fl.Trim() -split "`r?`n" | Select-Object -Last 5) | ForEach-Object { '    ' + $_.Trim() }
        exit 4
    }
    Write-Host '  烧录      : OK（hash verified）'
}

# 3) 抓串口
Write-Host ('  开始抓取  : ' + $Seconds + ' 秒 —— 现在请依次按住 IO13 / IO14 / IO3 / IO9 / IO7（各 2 秒）')
& powershell -NoProfile -ExecutionPolicy Bypass -File $MON -Port $Port -Duration $Seconds -Reset -Out $Out | Out-Null
if (-not (Test-Path $Out)) { Write-Host '  [失败] 没抓到日志'; exit 5 }
Write-Host ('  日志      : ' + $Out + '（' + (Get-Item $Out).Length + ' 字节）')

# 4) 统计
$text = Get-Content $Out -Encoding UTF8 -ErrorAction SilentlyContinue
$stat = @{}
foreach ($l in $text) {
    if ($l -notmatch 'touch_cal:') { continue }
    foreach ($m in [regex]::Matches($l, '(IO\d+)[-\w]*\s+(\d+)\s+(\d+)')) {
        $ch = $m.Groups[1].Value
        $cur = [int64]$m.Groups[2].Value
        if (-not $stat.ContainsKey($ch)) { $stat[$ch] = New-Object System.Collections.ArrayList }
        [void]$stat[$ch].Add($cur)
    }
}
if ($stat.Count -eq 0) {
    Write-Host '  [失败] 日志里没有 touch_cal 读数行（板子没跑起来？口选错？）'
    exit 6
}

Write-Host ''
Write-Host '  通道        样本   最小        最大        跨度'
Write-Host '  ------------------------------------------------------------------'
$moving = 0
$saturated = @()
foreach ($ch in ($stat.Keys | Sort-Object)) {
    $v = $stat[$ch]
    $mn = ($v | Measure-Object -Minimum).Minimum
    $mx = ($v | Measure-Object -Maximum).Maximum
    $span = $mx - $mn
    if ($span -gt 0) { $moving++ }
    if ($mx -gt 200000) { $saturated += $ch }
    Write-Host ('  {0,-10} {1,6}   {2,-11} {3,-11} {4}' -f $ch, $v.Count, $mn, $mx, $span)
}
Write-Host ''
if ($moving -gt 0) {
    Write-Host ('  [结论] 有 ' + $moving + ' 个通道读数随手指变化 -> 触摸信号进得到芯片；')
    Write-Host '         若产品固件仍无反应，问题在固件逻辑（映射/过滤/状态机），不在硬件。'
} else {
    Write-Host '  [结论] 所有通道读数在抓取期间完全没变 -> 手指按上去信号没进芯片。'
    Write-Host '         请确认：手指直接压在引脚/铜片上（不是导线绝缘皮上）；'
    Write-Host '         换一块板子跑同一个脚本做对照（-Port COMx）。'
}
if ($saturated.Count -gt 0) {
    Write-Host ('  [注意] 这些通道读数离群（>20 万），像被拉死/饱和: ' + ($saturated -join ', '))
}
exit 0
