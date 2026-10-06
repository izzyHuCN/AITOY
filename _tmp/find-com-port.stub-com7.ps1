# ===================================================================
#  找出玩偶的串口 —— 全项目**唯一**的端口探测实现（谁要端口都跑这一支）
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\find-com-port.ps1
#         -> 标准输出**只有一行**：COM7
#     ... -List
#         -> 顺带把人看的候选清单也打出来（走 stderr，不影响上面那一行）
#
#  输出契约（给机器读的 和 给人看的 严格分开，别混）：
#     stdout   成功时**只有一行端口名**，形如 COM7；失败时**一行都没有**
#              —— .bat 直接 for /f 抓这一行，不用剥任何前缀，抓到什么就是什么
#     stderr   给人看的中文提示（没找到 / 有歧义 都会说明原因与下一步）
#     exit     0 = 找到并已输出端口；1 = 没找到或无法判断（**不猜**，宁可报错）
#
#  判定顺序（2026-09-28：新板子枚举在 COM7，写死 COM5 的入口全部烧不进去）：
#     1) 先找「Espressif 板子」：PnP DeviceID 含 VID_303A 且 Name 含 (COM\d+)
#        多于一个时只在 MI_00（接口 0，USB 串行/JTAG 的主口）里挑；
#        仍多于一个 = 无法判断 —— 报错，绝不"随便挑一个"（烧错板子比报错更糟）
#     2) 退一步：全系统**只有一个** (COM\d+) 设备时就用它（换线/换驱动也认）
#     3) 其它情况一律不猜：把候选列出来，让人自己显式指定 -Port
#
#  为什么不用 Win32_SerialPort 当唯一来源：ESP32-S3 的原生 USB 串行口不一定在那一类里
#  （看驱动），而 PnP 的 Name 一定带 (COMx)。两个来源取并集更稳（list-ports.ps1 只看前者）。
#
#  ⚠ 本脚本只"看"：不开串口、不写串口、不烧录、不碰任何文件 —— 跑一百遍也没有副作用。
#  ⚠ 提示一律用 [Console]::Error.WriteLine，**不要用 Write-Host**：
#     PS 5.1 的 Write-Host 走 Information 流，stdout 被 for /f 抓走时它会混进端口那一行，
#     结果 .bat 里 %%p 拿到中文串再传给 idf.py -p → 变成一个看不懂的报错（已实测）。
#
#  也能被点源（. C:\AITOY\tools\find-com-port.ps1）：点源时只定义下面两个函数，
#  不打印、不退出，调用方自己处理"找不到"（tools\*.ps1 就是这么用的）。
#  函数名都带 Aitoy 前缀，避免和调用方作用域里的变量/函数撞名（点源会带进 param 块）。
# ===================================================================
param(
    # 人看：把候选端口连同来源打到 stderr（排查用；不改变 stdout 的那一行）
    [switch]$List,
    # 只测"这一个口现在在不在"：在 = stdout 打出口名 + exit 0；不在 = exit 1（不打 stdout）
    # 给 .bat 的"等某个特定的口出现"用 —— 板子深睡时 USB 口会整个消失，要等它回来。
    [string]$Test = ""
)

function Get-AitoyComCandidates {
    <#
      出参：数组，每项 = [pscustomobject]@{ Port='COM7'; Names=@(..); Ids=@(..); Esp=<$true|$false>; Mi00=<$true|$false> }
      Esp=$true  表示这一项来自 VID_303A 的 Espressif 设备（板子的原生 USB 串行口）
      Mi00=$true 表示 DeviceID 里带 MI_00（USB 复合设备的主接口）
      排序：按 COM 号数值排（COM9 要排在 COM10 前面，字典序会排反）
    #>
    return @([pscustomobject]@{ Port='COM7'; Names=@('stub'); Ids=@('stub'); Esp=$true; Mi00=$true })   # <-- STUB (machine has COM7, dry-run only)
    $map = @{}

    # --- 来源 1：PnP 设备（Name 带 (COMx)，DeviceID 能看出是不是 Espressif）---
    foreach ($d in @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue)) {
        $name = [string]$d.Name
        if ($name -notmatch '\((COM\d+)\)') { continue }
        $port = $Matches[1].ToUpper()
        if (-not $map.ContainsKey($port)) {
            $map[$port] = [pscustomobject]@{ Port = $port; Names = @(); Ids = @(); Esp = $false; Mi00 = $false }
        }
        $e = $map[$port]
        if ($name -and ($e.Names -notcontains $name)) { $e.Names += $name }
        $dev = [string]$d.DeviceID
        if ($dev) {
            if ($e.Ids -notcontains $dev) { $e.Ids += $dev }
            if ($dev -match 'VID_303A') {
                $e.Esp = $true
                if ($dev -match 'MI_00') { $e.Mi00 = $true }
            }
        }
    }

    # --- 来源 2：Win32_SerialPort（老接口，可能看到 PnP 名字里没有的口）---
    foreach ($p in @(Get-CimInstance Win32_SerialPort -ErrorAction SilentlyContinue)) {
        $port = ([string]$p.DeviceID).ToUpper()
        if ($port -notmatch '^COM\d+$') { continue }
        if (-not $map.ContainsKey($port)) {
            $map[$port] = [pscustomobject]@{ Port = $port; Names = @(); Ids = @(); Esp = $false; Mi00 = $false }
        }
    }

    return @($map.Values | Sort-Object { [int]($_.Port -replace '\D', '') })
}

function Find-AitoyComPort {
    <#
      出参：找到 = 端口名字符串（如 'COM7'）；找不到/无法判断 = $null。
      失败原因留在 $script:AitoyPortWhy（调用方要不要打印、怎么打印自己决定）。
    #>
    $script:AitoyPortWhy = ""
    $all = @(Get-AitoyComCandidates)
    if ($all.Count -eq 0) {
        $script:AitoyPortWhy = "系统里一个 (COMx) 设备都没有"
        return $null
    }

    # 1) 先找 Espressif 板子
    $esp = @($all | Where-Object { $_.Esp })
    if ($esp.Count -eq 1) { return $esp[0].Port }
    if ($esp.Count -gt 1) {
        # 多个 Espressif 口：只在 USB 串行/JTAG 的主接口（MI_00）里挑
        $main = @($esp | Where-Object { $_.Mi00 })
        if ($main.Count -eq 1) { return $main[0].Port }
        $script:AitoyPortWhy = ("有 {0} 个 Espressif 串口（{1}），挑不出哪个是这块板子" -f `
            $esp.Count, (($esp | ForEach-Object { $_.Port }) -join '/'))
        return $null
    }

    # 2) 没有 Espressif 设备：全系统只有一个串口才敢用
    if ($all.Count -eq 1) { return $all[0].Port }

    $script:AitoyPortWhy = ("没有 VID_303A 的 Espressif 设备，而系统里有 {0} 个串口（{1}），挑不出哪个是板子" -f `
        $all.Count, (($all | ForEach-Object { $_.Port }) -join '/'))
    return $null
}

function Format-AitoyPortHint {
    <# 统一的中文提示（内容给 stderr 用）：把"原因"和"下一步怎么做"一次说清 #>
    $lines = @()
    $lines += "[失败] 没找到板子：确认 USB 插好、不是纯充电线；用 list-ports.ps1 看端口；也可显式指定 -Port COMx"
    if ($script:AitoyPortWhy) { $lines += ("       原因：" + $script:AitoyPortWhy) }
    $all = @(Get-AitoyComCandidates)
    if ($all.Count -gt 0) {
        $shown = @($all | ForEach-Object { $_.Port + $(if ($_.Esp) { '(Espressif)' } else { '' }) })
        $lines += ("       当前系统里的串口：" + ($shown -join '  '))
    }
    return $lines
}

# ---- 直接运行（-File / 双击）才输出并退出；被点源时上面只定义函数，这里什么都不做 ----
if ($MyInvocation.InvocationName -ne '.') {
    # 只测一个指定的口在不在（.bat 的"等这个口出现"用它）
    if ($Test) {
        $t = $Test.Trim().ToUpper()
        if ($t -notmatch '^COM\d+$') {
            [Console]::Error.WriteLine(("[失败] 端口名不对：{0}（应形如 COM7）" -f $Test))
            exit 1
        }
        $hit = @(Get-AitoyComCandidates | Where-Object { $_.Port -eq $t })
        if ($hit.Count -ge 1) {
            Write-Output $t
            exit 0
        }
        [Console]::Error.WriteLine(("[失败] 端口 {0} 现在不在系统里（板子深睡时 USB 口会消失）" -f $t))
        exit 1
    }

    if ($List) {
        [Console]::Error.WriteLine("=== 串口候选（端口  来源  PnP 设备名）===")
        foreach ($c in @(Get-AitoyComCandidates)) {
            $tag = if ($c.Esp) { "[Espressif]" } else { "[其它]" }
            [Console]::Error.WriteLine(("  {0,-6} {1,-12} {2}" -f $c.Port, $tag, ($c.Names -join ' / ')))
        }
        [Console]::Error.WriteLine("")
    }

    $found = Find-AitoyComPort
    if ($found) {
        Write-Output $found          # ← stdout：只有这一行，机器就读它
        exit 0
    }
    foreach ($l in (Format-AitoyPortHint)) { [Console]::Error.WriteLine($l) }
    exit 1
}
