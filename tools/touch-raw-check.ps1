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
# 判定先检查采样健康：扫描完成计数 / FSM 有效数据 / 读数覆盖时长。
# raw 有波动不等于手指触发；raw 冻结不等于硬件故障。
# -AnalyzeLog <日志> 只回放已有日志，不探测端口、不烧录、不复位。

param(
    [string]$Port = '',
    [int]$Seconds = 180,
    [string]$Out = '',
    [switch]$NoFlash,
    [string]$AnalyzeLog = ''
)

$ErrorActionPreference = 'Stop'
$ROOT = 'C:\AITOY'
$EX = Join-Path $ROOT 'esp-spot\example\simple_touch'
$BUILD = Join-Path $EX 'build'
$PY = 'C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe'
$MON = Join-Path $ROOT 'tools\serial-monitor.ps1'
$FIND = Join-Path $ROOT 'tools\find-com-port.ps1'
$ANALYZER = Join-Path $ROOT 'tools\analyze-touch-log.py'
function Invoke-TouchAnalysis([string]$LogPath) {
    $json = & $PY $ANALYZER $LogPath --json
    $code = $LASTEXITCODE
    if (-not $json) { Write-Host '  [失败] 日志分析器没有输出'; exit 6 }
    $report = ($json -join "`n") | ConvertFrom-Json
    Write-Host '  通道       样本       最小       最大       跨度    覆盖秒数'
    foreach ($property in $report.channels.PSObject.Properties) {
        $row = $property.Value
        Write-Host ('  {0,-8} {1,6} {2,10} {3,10} {4,10} {5,9:N1}' -f $property.Name, $row.samples, $row.min, $row.max, $row.span, ($row.duration_ms / 1000.0))
    }
    Write-Host ('  [{0}] {1}' -f $report.code, $report.conclusion)
    exit $code
}
if ($AnalyzeLog) { Invoke-TouchAnalysis $AnalyzeLog }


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

# 3) 预检：先确认"读数正在流"，再让用户动手
#    （2026-10-08 血的教训：有一次窗口里例程只打印了 2.5 秒就再没输出，
#      整轮 4 分钟白抓 —— 用户在那边认真做动作，这边一个字都没记下来。）
$pre = Join-Path ([System.IO.Path]::GetDirectoryName($Out)) '_preflight.log'
$okPre = $false
for ($try = 1; $try -le 3; $try++) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File $MON -Port $Port -Duration 12 -Reset -Out $pre | Out-Null
    $n = 0
    if (Test-Path $pre) {
        $n = @(Get-Content $pre -Encoding UTF8 -ErrorAction SilentlyContinue | Select-String -Pattern 'touch_cal:.*IO\d+').Count
    }
    Write-Host ('  预检第 ' + $try + ' 次: 12 秒里收到 ' + $n + ' 行读数')
    if ($n -ge 5) {
        $preText = [System.IO.File]::ReadAllText($pre, [System.Text.Encoding]::UTF8)
        $rows = @($preText -split "`r?`n" | Where-Object { $_ -match 'touch_cal:.*IO\d+[-\w]*\s+\d+\s+\d+\s+[+-]?\d+(\.\d+)?%' })
        $invalid = @($rows | Where-Object { $_ -match '\s-100\.00%' }).Count
        if ($rows.Count -gt 0 -and $invalid -eq $rows.Count) {
            Write-Host '  [失败] FSM 平滑值持续为零（-100%），打印在滚动不代表采样在工作。'
            Write-Host '         先检查扫描完成计数、中断和超时恢复；本次不要求用户做触摸动作。'
            exit 8
        }
        $okPre = $true
        break
    }
    Start-Sleep -Seconds 2
}
if (-not $okPre) {
    Write-Host '  [失败] 例程没有在持续输出读数 —— 不浪费你的时间，先不开窗口。'
    Write-Host '         请检查：板子是否在跑（灯亮）、串口线是否插紧、有没有别的程序占着串口。'
    exit 7
}
Write-Host '  预检      : 通过（读数在流）'

# 4) 抓串口
Write-Host ('  开始抓取  : ' + $Seconds + ' 秒 —— 现在请按提示动手（4 分钟版看聊天里的时间表）')
& powershell -NoProfile -ExecutionPolicy Bypass -File $MON -Port $Port -Duration $Seconds -Out $Out | Out-Null
if (-not (Test-Path $Out)) { Write-Host '  [失败] 没抓到日志'; exit 5 }
Write-Host ('  日志      : ' + $Out + '（' + (Get-Item $Out).Length + ' 字节）')

# 5) 回放统一判据：没有有效采样证据时，不归因硬件。
Invoke-TouchAnalysis $Out
