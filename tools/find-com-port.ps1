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
#  为什么要三个来源（**2026-10-06 在本机实测过**，不是推测）：
#     来源 1  CIM Win32_PnPEntity   —— 能枚举（219 个设备），但**看不到 USB 串行口**：
#                                      Name 里带 (COMx) 的 0 个、Caption 也 0 个、VID_303A 0 个
#     来源 2  CIM Win32_SerialPort  —— **0 个端口**（这台机器上完全空，别信它）
#     来源 3  Get-PnpDevice -Class Ports -PresentOnly —— 唯一能用的通道（走 cfgmgr32，不依赖 WMI）
#     ⇒ 只看来源 1/2 等于瞎的：改动前跑这支脚本会报"系统里一个串口都没有"，而板子就插着。
#     ⚠️ 来源 3 必须带 -PresentOnly：不加会把**幽灵设备**一起列 —— 2026-10-06 用户现场实测：
#        只插一块板（65:38）、不带 -PresentOnly 却报出 5 个 VID_303A 串口（COM5/7/8/9/10，
#        其中只有 COM8 present=True），于是被判成 MULTI_ESP、拒绝自动选口。见 STATUS 铁律 16。
#     别的机器上前两个来源可能仍然有效（老系统/老驱动），所以三个都留着取并集，别删。
#     它是 PS 3.0+ 的 PnpDevice 模块 cmdlet，取不到就静默跳过（不改变契约）。
#     C:\AITOY\list-ports.ps1 与 C:\AITOY\check-com-port.ps1 现在都点源本文件取端口，
#     不再各自写一份（它们以前自己查 Win32_SerialPort / PnPEntity，在**本机**恒为 0 个）。
#
#  失败原因分类（2026-10-06 新增，给"下一步到底该干嘛"用；也是 stderr 首行的一部分）：
#     NO_COM_DEVICE  系统里真的一个 (COMx) 都没有    → 线/供电/驱动都没到位
#     ENUM_FAILED    三个来源全都没能枚举成功        → 枚举渠道坏了，不是板子的问题
#     ESP_NO_COM     看得到 VID_303A 的板子，但它没拿到 COM 号 → 驱动/端口占用的典型症状
#     MULTI_ESP      多个 Espressif 串口，挑不出哪块是板子      → 拔掉多余的板子或 -Port 指定
#     AMBIGUOUS      没有 VID_303A 而有多个串口                  → 驱动没装成 Espressif，或板子没连
#  分类码放在 $script:AitoyPortCode（点源调用方也能读），人话解释仍在 $script:AitoyPortWhy。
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
      出参：数组，每项 = [pscustomobject]@{ Port='COM7'; Names=@(..); Ids=@(..); Esp=<$true|$false>;
                                          Mi00=<$true|$false>; Src=@('pnpe'|'serial'|'pnpdev') }
      Esp=$true  表示这一项来自 VID_303A 的 Espressif 设备（板子的原生 USB 串行口）
      Mi00=$true 表示 DeviceID 里带 MI_00（USB 复合设备的主接口）
      Src        这一项是被哪些来源枚举到的（排查"为什么这次能/不能找到"）
      排序：按 COM 号数值排（COM9 要排在 COM10 前面，字典序会排反）

      副作用（给失败分类用，别当业务数据）：
        $script:AitoyEnumOk      有任意一个来源枚举成功 = $true（区分"真没设备"和"枚举坏了"）
        $script:AitoyEspNoCom    枚举到 VID_303A 设备但 Name 里没有 (COMx) 的清单（端口没分配）
    #>
    $map = @{}
    $script:AitoyEnumOk = $false
    $script:AitoyEspNoCom = @()

    # --- 来源 1：CIM Win32_PnPEntity（Name 带 (COMx)，DeviceID 能看出是不是 Espressif）---
    #     用 -ErrorAction Stop + try/catch，是为了把"查不动"和"查得到但没设备"分开：
    #     只有查询本身成功过，才敢说"系统里真没有串口"。
    $src1 = @()
    try {
        $src1 = @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop)
        $script:AitoyEnumOk = $true
    } catch { $src1 = @() }
    foreach ($d in $src1) {
        $name = [string]$d.Name
        $dev = [string]$d.DeviceID
        # Name 一般就带 (COMx)；少数系统只把它放在 Caption 里，兜一下
        # （本机 2026-10-06 实测两者都为 0，这一步是留给别的机器的，多一次匹配不花钱）
        $label = $name
        if ($label -notmatch '\((COM\d+)\)') { $label = [string]$d.Caption }
        if ($label -notmatch '\((COM\d+)\)') {
            # 有板子但没 COM 号：驱动没装好 / 端口被占 —— 单独记一笔，失败提示要用
            if ($dev -match 'VID_303A') { $script:AitoyEspNoCom += ($name + '  [' + $dev + ']') }
            continue
        }
        $port = $Matches[1].ToUpper()
        if (-not $map.ContainsKey($port)) {
            $map[$port] = [pscustomobject]@{ Port = $port; Names = @(); Ids = @(); Esp = $false; Mi00 = $false; Src = @() }
        }
        $e = $map[$port]
        if ($e.Src -notcontains 'pnpe') { $e.Src += 'pnpe' }
        if ($name -and ($e.Names -notcontains $name)) { $e.Names += $name }
        if ($dev) {
            if ($e.Ids -notcontains $dev) { $e.Ids += $dev }
            if ($dev -match 'VID_303A') {
                $e.Esp = $true
                if ($dev -match 'MI_00') { $e.Mi00 = $true }
            }
        }
    }

    # --- 来源 2：CIM Win32_SerialPort（老接口，可能看到 PnP 名字里没有的口）---
    $src2 = @()
    try {
        $src2 = @(Get-CimInstance Win32_SerialPort -ErrorAction Stop)
        $script:AitoyEnumOk = $true
    } catch { $src2 = @() }
    foreach ($p in $src2) {
        $port = ([string]$p.DeviceID).ToUpper()
        if ($port -notmatch '^COM\d+$') { continue }
        if (-not $map.ContainsKey($port)) {
            $map[$port] = [pscustomobject]@{ Port = $port; Names = @(); Ids = @(); Esp = $false; Mi00 = $false; Src = @() }
        }
        $e = $map[$port]
        if ($e.Src -notcontains 'serial') { $e.Src += 'serial' }
        if ($p.Name -and ($e.Names -notcontains [string]$p.Name)) { $e.Names += [string]$p.Name }
    }

    # --- 来源 3：Get-PnpDevice -Class Ports（走 cfgmgr32，不依赖 WMI；WMI 坏掉时的兜底）---
    #     取不到（老系统没 PnpDevice 模块 / 语言模式不允许）就静默跳过，契约不变。
    #     ⚠️ 必须 -PresentOnly：不加会把**幽灵设备**一起列（Windows 记着以前插过的每个
    #        端口实例）。2026-10-06 实测：用户只插了一块板（65:38），却报了 5 个
    #        VID_303A 串口，于是被判成 MULTI_ESP 拒绝自动选口 —— 根因就是这里。
    $src3 = @()
    try {
        $src3 = @(Get-PnpDevice -Class Ports -PresentOnly -ErrorAction Stop)
        $script:AitoyEnumOk = $true
    } catch { $src3 = @() }
    foreach ($d in $src3) {
        $name = [string]$d.FriendlyName
        $dev = [string]$d.InstanceId
        if ($name -notmatch '\((COM\d+)\)') {
            # InstanceId 形如 USB\VID_303A&PID_1001\... 或 ...&MI_00\...
            if ($dev -match 'VID_303A') { $script:AitoyEspNoCom += ($name + '  [' + $dev + ']') }
            continue
        }
        $port = $Matches[1].ToUpper()
        if (-not $map.ContainsKey($port)) {
            $map[$port] = [pscustomobject]@{ Port = $port; Names = @(); Ids = @(); Esp = $false; Mi00 = $false; Src = @() }
        }
        $e = $map[$port]
        if ($e.Src -notcontains 'pnpdev') { $e.Src += 'pnpdev' }
        if ($name -and ($e.Names -notcontains $name)) { $e.Names += $name }
        if ($dev) {
            if ($e.Ids -notcontains $dev) { $e.Ids += $dev }
            if ($dev -match 'VID_303A') {
                $e.Esp = $true
                if ($dev -match 'MI_00') { $e.Mi00 = $true }
            }
        }
    }

    return @($map.Values | Sort-Object { [int]($_.Port -replace '\D', '') })
}

function Find-AitoyComPort {
    <#
      出参：找到 = 端口名字符串（如 'COM7'）；找不到/无法判断 = $null。
      失败原因留在 $script:AitoyPortWhy（人话）+ $script:AitoyPortCode（分类码，见文件头）。
    #>
    $script:AitoyPortWhy = ""
    $script:AitoyPortCode = ""
    $all = @(Get-AitoyComCandidates)
    if ($all.Count -eq 0) {
        # 分三种"一个串口都没有"：板子在但没端口 / 枚举渠道坏了 / 系统里真没有
        if ($script:AitoyEspNoCom.Count -gt 0) {
            $script:AitoyPortCode = "ESP_NO_COM"
            $script:AitoyPortWhy = ("枚举到 {0} 个 VID_303A 设备，但它们都没有 (COMx) 端口号" -f $script:AitoyEspNoCom.Count)
        } elseif (-not $script:AitoyEnumOk) {
            $script:AitoyPortCode = "ENUM_FAILED"
            $script:AitoyPortWhy = "三个枚举来源（CIM Win32_PnPEntity / Win32_SerialPort / Get-PnpDevice）全都失败了"
        } else {
            $script:AitoyPortCode = "NO_COM_DEVICE"
            $script:AitoyPortWhy = "系统里一个 (COMx) 设备都没有（枚举本身是成功的，所以是真没有）"
        }
        return $null
    }

    # 1) 先找 Espressif 板子
    $esp = @($all | Where-Object { $_.Esp })
    if ($esp.Count -eq 1) { return $esp[0].Port }
    if ($esp.Count -gt 1) {
        # 多个 Espressif 口：只在 USB 串行/JTAG 的主接口（MI_00）里挑
        $main = @($esp | Where-Object { $_.Mi00 })
        if ($main.Count -eq 1) { return $main[0].Port }
        $script:AitoyPortCode = "MULTI_ESP"
        $script:AitoyPortWhy = ("有 {0} 个 Espressif 串口（{1}），挑不出哪个是这块板子" -f `
            $esp.Count, (($esp | ForEach-Object { $_.Port }) -join '/'))
        return $null
    }

    # 2) 没有 Espressif 设备：全系统只有一个串口才敢用
    if ($all.Count -eq 1) { return $all[0].Port }

    $script:AitoyPortCode = "AMBIGUOUS"
    $script:AitoyPortWhy = ("没有 VID_303A 的 Espressif 设备，而系统里有 {0} 个串口（{1}），挑不出哪个是板子" -f `
        $all.Count, (($all | ForEach-Object { $_.Port }) -join '/'))
    return $null
}

function Format-AitoyPortHint {
    <# 统一的中文提示（内容给 stderr 用）：把"原因"和"下一步怎么做"一次说清 #>
    # 每个分类码配一条**具体**的下一步 —— 以前不管什么原因都只说"确认 USB 插好"，等于没说。
    $nextStep = @{
        'NO_COM_DEVICE' = "插好数据线（不是纯充电线）、确认板子通电；设备管理器里看有没有带感叹号的串口"
        'ENUM_FAILED'   = "枚举渠道坏了，不是板子的问题：用**管理员** PowerShell 重试；仍失败则查 WMI 服务 Winmgmt 是否在跑"
        'ESP_NO_COM'    = "板子在但没拿到 COM 号：设备管理器里卸载带感叹号的「USB 串行设备」后重新插拔，或换 USB 口/数据线"
        'MULTI_ESP'     = "拔掉多余的 Espressif 板子只留一块，或用 -Port COMx 明确指定"
        'AMBIGUOUS'     = "驱动没装成 Espressif（VID_303A）：先装板子的 USB 串行驱动，或用 -Port COMx 明确指定"
    }
    $head = "[失败] 没找到板子"
    if ($script:AitoyPortCode) { $head += (" [{0}]" -f $script:AitoyPortCode) }
    $head += "：另外可用 list-ports.ps1 看端口，或显式指定 -Port COMx"
    $lines = @($head)
    if ($script:AitoyPortWhy) { $lines += ("       原因：" + $script:AitoyPortWhy) }
    if ($script:AitoyPortCode -and $nextStep.ContainsKey($script:AitoyPortCode)) {
        $lines += ("       下一步：" + $nextStep[$script:AitoyPortCode])
    }
    $all = @(Get-AitoyComCandidates)
    if ($all.Count -gt 0) {
        $shown = @($all | ForEach-Object { $_.Port + $(if ($_.Esp) { '(Espressif)' } else { '' }) })
        $lines += ("       当前系统里的串口：" + ($shown -join '  '))
        $bySrc = @($all | Where-Object { $_.Src.Count -gt 0 } | ForEach-Object { $_.Port + '<-' + ($_.Src -join '+') })
        if ($bySrc.Count -gt 0) { $lines += ("       枚举来源（pnpe=Win32_PnPEntity / serial=Win32_SerialPort / pnpdev=Get-PnpDevice）：" + ($bySrc -join '  ')) }
    }
    if ($script:AitoyEspNoCom.Count -gt 0) {
        $lines += ("       有 VID_303A 设备但没端口号：")
        foreach ($n in $script:AitoyEspNoCom) { $lines += ("         - " + $n) }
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
