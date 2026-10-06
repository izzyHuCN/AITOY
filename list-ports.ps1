# ===================================================================
#  列出串口（给人看，也能给 .bat 抓）
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\list-ports.ps1
#         -> 一行：COM3,COM4,COM5     （一个都没认出来时：不打这一行，exit 1；原因在 stderr）
#     ... -Detail
#         -> 每个口一行（端口 / 是不是 Espressif / 设备名 / 枚举来源），加失败原因与下一步
#
#  ⚠ 端口探测的**唯一实现**是 tools\find-com-port.ps1，这里只是它"人看的壳"：
#     2026-10-06 以前这支脚本自己写了一句 Get-CimInstance Win32_SerialPort ——
#     在**本机**这一类恒返回 0 个端口（5 块板插着也输出空）。看到空输出别怀疑板子/线，
#     先想"是不是又有人在别处写了一份只查 WMI 的实现"。
# ===================================================================
param(
    # 人看：每个口一行 + 设备名 + 来源 + 认不出时的原因和下一步（不改变默认那一行的格式）
    [switch]$Detail
)

. (Join-Path "C:\AITOY" "tools\find-com-port.ps1")   # 点源：只定义函数，不打印、不退出

$c = @(Get-AitoyComCandidates)

if ($Detail) {
    if ($c.Count -eq 0) {
        "  (一个串口都没认出来)"
        $null = Find-AitoyComPort          # 只为把失败原因（分类码 + 人话）填进 script 作用域
        foreach ($l in (Format-AitoyPortHint)) { "  " + $l }
        exit 1
    }
    foreach ($x in $c) {
        $tag = if ($x.Esp) { "[Espressif]" } else { "[其它]" }
        "  {0,-6} {1,-12} {2}  <-{3}" -f $x.Port, $tag, ($x.Names -join ' / '), ($x.Src -join '+')
    }
    exit 0
}

if ($c.Count -gt 0) {
    Write-Output (($c | ForEach-Object { $_.Port }) -join ',')   # ← stdout：机器读这一行
    exit 0
}

$null = Find-AitoyComPort                  # 填失败原因，给下面提示用
foreach ($l in (Format-AitoyPortHint)) { [Console]::Error.WriteLine($l) }
exit 1
