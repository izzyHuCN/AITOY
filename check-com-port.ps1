# ===================================================================
#  端口体检：板子在不在、是否深睡、哪个口能用
#
#     powershell -NoProfile -File C:\AITOY\check-com-port.ps1
#         -> 第 0 节：自动识别出要用的串口（唯一实现 tools\find-com-port.ps1）
#     ... -Port COM7
#         -> 第 0 节：只看你给的这个口（显式优先，不再自动识别）
#
#  退出码：0 = 有一个确定的端口可用；1 = 认不出 / 你给的口不在（原因都打印了）
#          —— 认不出就**不猜**：绝不拿一个默认口往下走（烧错板子比报错更糟）
#
#  ⚠ 本脚本只"看"：不开串口、不写串口、不烧录、不碰任何文件 —— 跑一百遍也没有副作用。
#     1~4 节是全系统照扫，认不出端口时正好用来定位原因。
#
#  2026-10-06 修：1~3 节以前各写一份"只查 WMI"的实现（Win32_PnPEntity / Win32_SerialPort），
#  在**本机**这三节恒为假 —— 5 块板插着还会说"没有任何 COM 端口""没有找到 Espressif USB 设备"，
#  连"你指定的 COMx 在不在"都是假阴性（它查 Name 里的 (COMx)，而这一类在本机 Name 全是空）。
#  现在统一点源 tools\find-com-port.ps1（唯一实现），并优先用 Get-PnpDevice 枚举。
# ===================================================================
param(
    # 串口：不写 = 自动识别板子（全项目唯一实现在 tools\find-com-port.ps1）；写了就只看你给的
    [string]$Port = ""
)

# 点源：只定义函数（Get-AitoyComCandidates / Find-AitoyComPort / Format-AitoyPortHint），不打印、不退出
. (Join-Path "C:\AITOY" "tools\find-com-port.ps1")
$cand = @(Get-AitoyComCandidates)

"=== 0. 要用的串口 ==="
if ([string]::IsNullOrWhiteSpace($Port)) {
    $Port = [string](Find-AitoyComPort)
    if ($Port) {
        "  自动识别：" + $Port + "（要指定就加 -Port COMx）"
    } else {
        "  自动识别：没认出来 —— 不猜"
        foreach ($l in (Format-AitoyPortHint)) { "  " + $l }
    }
} else {
    $q = $Port.Trim().ToUpper()
    if ($q -notmatch '^COM\d+$') {
        "  你指定的：" + $Port + "  <- 这个名字不对（应形如 COM7）"
        $Port = ""
    } else {
        $Port = $q
        # 走共享实现：以前这里查 Win32_PnPEntity 的 Name（本机恒空）→ 对插着的口也报"没有这个口"
        $hit = @($cand | Where-Object { $_.Port -eq $q })
        if ($hit.Count -ge 1) {
            $tag = if ($hit[0].Esp) { 'Espressif 板子' } else { '非 Espressif 设备' }
            ("  你指定的：{0}（现在系统里有这个口：{1}，枚举来源 {2}）" -f $Port, $tag, ($hit[0].Src -join '+'))
        } else {
            "  你指定的：" + $Port + "（现在系统里没有这个口 —— 板子深睡时 USB 口会整个消失）"
            $Port = ""
        }
    }
}
""

"=== 1. 系统里的 COM 端口（唯一实现 tools\find-com-port.ps1）==="
if ($cand.Count -gt 0) {
    foreach ($c in $cand) {
        $tag = if ($c.Esp) { "[Espressif]" } else { "[其它]" }
        "  {0,-6} {1,-12} {2}  <-{3}" -f $c.Port, $tag, ($c.Names -join ' / '), ($c.Src -join '+')
    }
    "  （来源：pnpe=Win32_PnPEntity / serial=Win32_SerialPort / pnpdev=Get-PnpDevice -Class Ports）"
} else {
    "  (没有任何 COM 端口)"
}

"`n=== 2. 所有名字/实例里带 COM 的设备（PnP）==="
$pnp = @()
try { $pnp = @(Get-PnpDevice -ErrorAction Stop | Where-Object { [string]$_.FriendlyName -match 'COM\d+' -or [string]$_.InstanceId -match 'COM\d+' }) } catch { }
if ($pnp.Count -eq 0) {
    # 没有 PnpDevice 模块（老系统）时的退路
    $pnp = @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | Where-Object { [string]$_.Name -match 'COM\d+' })
}
if ($pnp.Count -gt 0) {
    # ⚠️ 在场 vs 残留：Windows 会记住以前插过的每个端口实例（幽灵设备，present=False）。
    #    2026-10-06 用户只插一块板却被列成 5 个 VID_303A 串口，就是没分开这两类。
    $live2  = @($pnp | Where-Object { [string]$_.Status -eq 'OK' })
    $ghost2 = @($pnp | Where-Object { [string]$_.Status -ne 'OK' })
    foreach ($d in $live2) {
        $n = if ([string]$d.FriendlyName) { [string]$d.FriendlyName } else { [string]$d.Name }
        "  [在场] " + $n
    }
    if ($ghost2.Count -gt 0) {
        $gn = @($ghost2 | ForEach-Object { if ([string]$_.FriendlyName) { [string]$_.FriendlyName } else { [string]$_.Name } })
        "  另有 {0} 个**残留（不在场）**：{1}" -f $ghost2.Count, ($gn -join ', ')
        "        （Windows 记着以前插过的端口实例；它们不是插着的板子，选口时不算）"
    }
} else { "  (没有)" }

"`n=== 3. Espressif USB 设备（VID 303A，正常烧录时应能看到）==="
$esp = @()
try { $esp = @(Get-PnpDevice -ErrorAction Stop | Where-Object { [string]$_.InstanceId -match 'VID_303A' }) } catch { }
if ($esp.Count -eq 0) {
    $esp = @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue |
             Where-Object { [string]$_.DeviceID -match 'VID_303A' -or [string]$_.Name -match 'Espressif|USB 串行|JTAG' })
}
if ($esp.Count -gt 0) {
    $live3  = @($esp | Where-Object { [string]$_.Status -eq 'OK' })
    $ghost3 = @($esp | Where-Object { [string]$_.Status -ne 'OK' })
    foreach ($d in $live3) {
        $n = if ([string]$d.FriendlyName) { [string]$d.FriendlyName } else { [string]$d.Name }
        $id = if ([string]$d.InstanceId) { [string]$d.InstanceId } else { [string]$d.DeviceID }
        $cls = if ([string]$d.Class) { [string]$d.Class } else { '?' }
        "  [在场] [{0,-10}] {1}   [{2}]  {3}" -f $cls, $n, [string]$d.Status, $id
    }
    if ($ghost3.Count -gt 0) {
        "  另有 {0} 个残留（不在场，全部列出）：" -f $ghost3.Count
        foreach ($d in $ghost3) {
            $n = if ([string]$d.FriendlyName) { [string]$d.FriendlyName } else { [string]$d.Name }
            $id = if ([string]$d.InstanceId) { [string]$d.InstanceId } else { [string]$d.DeviceID }
            $cls = if ([string]$d.Class) { [string]$d.Class } else { '?' }
            "     [{0,-10}] {1}  {2}" -f $cls, $n, $id
        }
        "        （板子深睡时 USB 会整个消失；这里只影响「看着像插了很多块」的观感，选口只看在场）"
    }
    "  （带 MAC 的复合设备只在 -Class USB 里；-Class Ports 是 &MI_00 接口实例，末尾不是 MAC）"
} else { "  (没有找到 Espressif USB 设备 —— 板子处于深睡或 USB 没插好)" }

"`n=== 4. 有问题的设备（黄色感叹号）==="
$bad = @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | Where-Object { $_.ConfigManagerErrorCode -ne 0 })
if ($bad.Count -gt 0) {
    $bad | Select-Object -First 6 | ForEach-Object { "  " + [string]$_.Name + "  err=" + [string]$_.ConfigManagerErrorCode }
}
# 再补一刀：PnpDevice 里的 Error/Degraded（CIM 的 ConfigManagerErrorCode 有些机器给不出来）
$hard = @()
$unknown = 0
try {
    foreach ($d in @(Get-PnpDevice -ErrorAction Stop)) {
        $st = [string]$d.Status
        if ($st -eq 'Error' -or $st -eq 'Degraded') { $hard += $d }
        elseif ($st -eq 'Unknown') { $unknown++ }
    }
} catch { }
if ($hard.Count -gt 0) {
    $hard | Select-Object -First 6 | ForEach-Object { "  " + [string]$_.FriendlyName + "  status=" + [string]$_.Status + "  " + [string]$_.InstanceId }
}
if ($bad.Count -eq 0 -and $hard.Count -eq 0) { "  (无)" }
if ($unknown -gt 0) { "  （另有 {0} 个设备状态是 Unknown：Get-PnpDevice 在多数 class 上就给 Unknown（实测 153 个），2026-10-06 实测；不是故障）" -f $unknown }

""
if ($Port) { exit 0 } else { exit 1 }
