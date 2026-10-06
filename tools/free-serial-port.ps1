# ===================================================================
#  释放串口：结束占着 COM 口的残留进程
#
#     powershell -NoProfile -File C:\AITOY\tools\free-serial-port.ps1
#     ... -WhatIf        只看会杀谁，不动手
#
#  为什么需要它：烧录报 `run_serial_tool.cmake ... failed` 九成是串口被占 ——
#  残留的 idf.py monitor / esptool / 我们的串口监视器进程还握着串口。
#  本脚本只杀"命令行里明确带 monitor/esptool/serial-monitor"的进程，不动别的 python。
# ===================================================================
param(
    # 串口：只用来写提示文字（本脚本靠"命令行特征"杀进程，不真的开串口）。
    #       不写 = 自动识别；识别不到也不影响干活，提示里就写"串口"。
    [string]$Port = "",
    [switch]$WhatIf
)

$ErrorActionPreference = "Continue"

# 端口只为提示好看：-Port 显式优先，不写就自动识别；认不出也不报错（本脚本不开串口）
if ([string]::IsNullOrWhiteSpace($Port)) {
    . "C:\AITOY\tools\find-com-port.ps1"    # 点源：只定义函数，不打印、不退出
    $Port = [string](Find-AitoyComPort)
    if (-not $Port) { $Port = "串口" }
}

$patterns = @("idf_monitor", "esptool", "serial-monitor", "monitor\.py")

$procs = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^(python|pythonw|powershell|pwsh)\.exe$' }

$hits = @()
foreach ($p in $procs) {
    $cmd = [string]$p.CommandLine
    if ($cmd -eq "") { continue }
    foreach ($pat in $patterns) {
        if ($cmd -match $pat) {
            # 别把"本脚本自己"算进去
            if ($cmd -match "free-serial-port") { break }
            $hits += $p
            break
        }
    }
}

if ($hits.Count -eq 0) {
    Write-Host ("[OK] 没有发现占用 {0} 的残留进程（如果烧录仍失败，检查板子/驱动/端口号）" -f $Port)
    exit 0
}

foreach ($h in $hits) {
    $cmd = [string]$h.CommandLine
    $short = if ($cmd.Length -gt 100) { $cmd.Substring(0, 100) } else { $cmd }
    if ($WhatIf) {
        Write-Host ("[会杀] PID {0}  {1}" -f $h.ProcessId, $short)
    } else {
        Write-Host ("[杀掉] PID {0}  {1}" -f $h.ProcessId, $short)
        Stop-Process -Id $h.ProcessId -Force -ErrorAction SilentlyContinue
    }
}
Write-Host ("[完成] 处理 {0} 个进程{1}" -f $hits.Count, $(if ($WhatIf) { "（-WhatIf：没动手）" } else { "" }))
exit 0
