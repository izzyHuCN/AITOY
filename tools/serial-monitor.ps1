# ===================================================================
#  轻量串口监视器（不需要 ESP-IDF 环境，秒开）—— 边摸板子边看日志用
#
#     powershell -NoProfile -File C:\AITOY\tools\serial-monitor.ps1
#     ... -Reset                先复位板子再开始（能看到完整开机日志）
#     ... -Port COM7            显式指定串口（不写 = 自动识别板子）
#     ... -Duration 60          只跑 60 秒（默认一直跑，按 Ctrl+C 退出）
#
#  为什么不用 monitor-idf55.bat：那个要求传工程目录 + 要激活 IDF 环境（慢 10 秒），
#  而且菜单里调用时没传参数 → 直接报错关窗（2026-09-26 用户踩到）。看娃娃的日志
#  只需要"读串口"，本脚本就是这样：即时打印 + 关键字高亮 + 同时写日志文件。
#
#  输出：屏幕实时打印；同时写 C:\AITOY\_serial-<时间戳>.log（结束后把路径告诉你）
# ===================================================================
param(
    # 串口：不写 = 自动识别板子（唯一实现 C:\AITOY\tools\find-com-port.ps1）；写了就用你给的
    [string]$Port = "",
    [int]$Baud = 115200,
    [switch]$Reset,
    [int]$Duration = 0,
    # 高亮这些关键字（正则），方便滚动时一眼看到关键行
    [string]$Mark = "touch|play |voice pack|Command:|bgm|OTA server in use|Resampling|ERROR|Wake|wake",
    [string]$Out = ""
)

$ErrorActionPreference = "Continue"

# ---- 串口：-Port 显式优先；不写就自动识别（唯一实现 tools\find-com-port.ps1）----
#  认不出口就**不猜**：说清怎么办 + exit 3（本脚本没有别的活可干，硬猜只会打不开）
if ([string]::IsNullOrWhiteSpace($Port)) {
    . "C:\AITOY\tools\find-com-port.ps1"    # 点源：只定义函数，不打印、不退出
    $Port = Find-AitoyComPort
    if (-not $Port) {
        Write-Host ""
        foreach ($l in (Format-AitoyPortHint)) { Write-Host $l }
        Write-Host "       也可以显式指定端口：-Port COMx"
        exit 3
    }
    Write-Host ("  [串口] 自动识别到 {0}（要指定就加 -Port COMx）" -f $Port)
}

if ([string]::IsNullOrWhiteSpace($Out)) {
    $Out = Join-Path "C:\AITOY" ("_serial-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".log")
}

$sp = $null
try {
    $sp = New-Object System.IO.Ports.SerialPort $Port, $Baud, "None", 8, "One"
    $sp.Encoding = [System.Text.Encoding]::UTF8
    $sp.ReadBufferSize = 65536
    $sp.ReadTimeout = 500
    $sp.DtrEnable = $false
    $sp.RtsEnable = $false
    $sp.Open()
} catch {
    Write-Host ("[失败] 打不开 {0}：{1}" -f $Port, $_.Exception.Message)
    Write-Host "       板子在不在？端口被监视器占着？跑一下 菜单第 13 项 -> 1（端口体检）"
    exit 2
}

if ($Reset) {
    try {
        $sp.DtrEnable = $false; $sp.RtsEnable = $true; Start-Sleep -Milliseconds 120
        $sp.DtrEnable = $false; $sp.RtsEnable = $false
        Write-Host "[提示] 已复位板子，下面是从开机开始的完整日志"
    } catch { Write-Host ("[提示] 复位失败：{0}" -f $_.Exception.Message) }
}

Write-Host "============================================================"
Write-Host ("  串口监视器 {0}   关键字会高亮   按 Ctrl+C 退出" -f $Port)
Write-Host ("  日志同时写入：{0}" -f $Out)
Write-Host "============================================================"

$sw = New-Object System.IO.StreamWriter($Out, $false, (New-Object System.Text.UTF8Encoding($false)))
$sw.AutoFlush = $true
$partial = ""
$deadline = if ($Duration -gt 0) { (Get-Date).AddSeconds($Duration) } else { [datetime]::MaxValue }

try {
    while ((Get-Date) -lt $deadline) {
        $chunk = ""
        try { $chunk = $sp.ReadExisting() } catch { break }
        if ([string]::IsNullOrEmpty($chunk)) { Start-Sleep -Milliseconds 25; continue }

        $sw.Write($chunk)
        $partial += $chunk
        while ($true) {
            $idx = $partial.IndexOf("`n")
            if ($idx -lt 0) { break }
            $line = $partial.Substring(0, $idx).TrimEnd("`r")
            $partial = $partial.Substring($idx + 1)
            if ($line.Trim().Length -eq 0) { continue }
            if ($line -match $Mark) { Write-Host (">>> " + $line) -ForegroundColor Yellow }
            else { Write-Host ("    " + $line) }
        }
    }
} finally {
    if ($partial.Trim().Length -gt 0) { Write-Host ("    " + $partial.Trim()) }
    $sw.Close()
    try { $sp.Close() } catch { }
    Write-Host ""
    Write-Host ("[完成] 日志已存：{0}" -f $Out)
}
