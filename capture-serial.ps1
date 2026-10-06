# ===================================================================
#  Capture a few seconds of the board's serial log to a file.
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File capture-serial.ps1 `
#        -Seconds 18 -Out C:\AITOY\christmas-assets\captures\santa-zh.log
#     ... -Port COM7    显式指定串口（不写 = 自动识别板子）
#     ... -Reset        先复位板子再抓（能抓到完整启动日志）
#
#  Used by doll-test-21.ps1 to check the boot lines a variant must print
#  (voice pack present, wake word registered).  Read-only: it never writes
#  to the board.  If the port disappears (the board fell asleep) it stops
#  early and says so instead of hanging.
#
#  2026-09-26 两个修复：
#   · 驱动缓冲默认 4 KB，启动刷屏时溢出丢行 → 提到 64 KB + 有数据时不睡
#   · 想抓"开机那几行"就必须同一个进程里复位：串口同一时刻只能被一个进程占用，
#     先用 esptool 复位再启动抓包会漏掉启动段 → 加 -Reset，用 DTR/RTS 复位（esptool 同款时序）
# ===================================================================
param(
    # 串口：不写 = 自动识别板子（唯一实现 C:\AITOY\tools\find-com-port.ps1）；写了就用你给的
    [string]$Port = "",
    [int]$Seconds = 18,
    [string]$Out = "",
    [int]$Baud = 115200,
    [switch]$Reset
)

$ErrorActionPreference = "Continue"

# ---- 串口：-Port 显式优先；不写就自动识别（唯一实现 tools\find-com-port.ps1）----
#  认不出口就**不猜**：说清怎么办 + exit 2（与"打不开串口"同码：都是"没抓到"）
if ([string]::IsNullOrWhiteSpace($Port)) {
    . "C:\AITOY\tools\find-com-port.ps1"    # 点源：只定义函数，不打印、不退出
    $Port = Find-AitoyComPort
    if (-not $Port) {
        Write-Host ""
        foreach ($l in (Format-AitoyPortHint)) { Write-Host $l }
        Write-Host "       也可以显式指定端口：-Port COMx"
        exit 2
    }
    Write-Host ("  [serial] 自动识别到 {0}（要指定就加 -Port COMx）" -f $Port)
}

$sp = $null
$captured = New-Object System.Text.StringBuilder
try {
    $sp = New-Object System.IO.Ports.SerialPort $Port, $Baud, "None", 8, "One"
    # default is ASCII, which turns every Chinese byte into "?" - then the
    # acceptance check cannot match lines like  Text: 圣诞老人
    $sp.Encoding = [System.Text.Encoding]::UTF8
    $sp.ReadTimeout = 500
    # 默认驱动缓冲只有 4 KB：启动刷屏时会溢出、整段日志丢失（2026-09-26 实测丢了 14 秒）
    $sp.ReadBufferSize = 65536
    $sp.DtrEnable = $false
    $sp.RtsEnable = $false
    $sp.Open()
} catch {
    Write-Host ("  [serial] cannot open {0}: {1}" -f $Port, $_.Exception.Message)
    exit 2
}

$deadline = (Get-Date).AddSeconds($Seconds)

if ($Reset) {
    # esptool 的 classic reset 时序：IO0 保持高（正常启动），EN 拉低再放开
    try {
        $sp.DtrEnable = $false
        $sp.RtsEnable = $true
        Start-Sleep -Milliseconds 120
        $sp.DtrEnable = $false
        $sp.RtsEnable = $false
        Write-Host "  [serial] 已复位板子（DTR/RTS），开始抓启动日志"
    } catch {
        Write-Host ("  [serial] 复位失败：{0}" -f $_.Exception.Message)
    }
}

while ((Get-Date) -lt $deadline) {
    try {
        $chunk = $sp.ReadExisting()
        if ($chunk.Length -gt 0) {
            [void]$captured.Append($chunk)
            # 有数据时不要睡：启动那几秒输出很密，睡太久会把驱动缓冲填满丢行
            continue
        }
    } catch {
        break
    }
    Start-Sleep -Milliseconds 25
}

try { $sp.Close() } catch { }
try { $sp.Dispose() } catch { }

$text = $captured.ToString()
if ($Out -ne "") {
    $dir = Split-Path -Parent $Out
    if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    # strip NULs so the file opens cleanly in any editor
    $clean = $text -replace "`0", ""
    [System.IO.File]::WriteAllText($Out, $clean, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ("  [serial] {0} chars captured -> {1}" -f $text.Length, $Out)
} else {
    Write-Host $text
}

if ($text.Length -eq 0) { exit 3 }
exit 0
