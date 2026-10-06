# ===================================================================
#  找出玩偶的板子 MAC —— 全项目**唯一**的板子 MAC 探测实现（谁要板子 MAC 都跑这一支）
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\find-board-mac.ps1
#         -> 标准输出**只有一行**：d0:cf:13:31:64:48
#     ... -MacList
#         -> 顺带把人看的候选也打出来（走 stderr，不影响上面那一行）
#     ... -Mac d0:cf:13:31:64:48
#         -> 不探测：只把显式给的这一串规范化 + 校验后打出来（.bat 的"显式优先"用它）
#
#  输出契约（给机器读的 和 给人看的 严格分开，别混）：
#     stdout   成功时**只有一行 MAC**：小写、冒号分隔，形如 d0:cf:13:31:64:48
#              —— 与 ai_device.mac_address 同格式，.bat 直接 for /f 抓这一行去拼 SQL
#              失败时**一行都没有**
#     stderr   给人看的中文提示（没找到 / 有歧义 都会说明原因与下一步）
#     exit     0 = 找到并已输出；1 = 没找到或有歧义（**不猜**，宁可报错）
#
#  为什么要这个东西（2026-09-29）：
#     以前 flash-assets.bat / prep-group.ps1 里写死 DEVICE_MAC=d0:cf:13:31:64:4c（旧板）。
#     换一块板子（新板 = d0:cf:13:31:64:48）以后，"烧完把云端绑定切到 ag_xxx"这一步
#     照样照着旧 MAC 去 UPDATE —— 改的是**旧板那一行**，新板那一行动都不动，
#     表现就是"固件对了、包也烧进去了，但一说话云端不认"（比报错更难查）。
#     板子的 MAC 本来就能从 USB 直接读出来（ESP32-S3 原生 USB 的序列号就是 MAC），
#     所以当场认，不写死。
#
#  判定顺序（2026-09-29：新板插在 COM7，复合设备 DeviceID 末尾就是 MAC）：
#     只看形如 USB\VID_303A&PID_1001\D0:CF:13:31:64:48 的项 —— 最后一段即 MAC。
#     只认 VID_303A&PID_1001（Espressif 原生 USB）：MI_00 / MI_02 这些**接口实例**的
#     DeviceID 是 USB\VID_303A&PID_1001&MI_00\7&2944CD45&0&0000 这种端口路径，**不带 MAC**，
#     所以只取复合设备（不带 MI_）那一条。
#     认出 0 个 = 没插 / 没枚举出来；认出 2 个以上**不同**的 MAC = 插了两块板 ——
#     两种都报错，绝不"随便挑一个"（绑错板子比报错更糟）。
#
#  两个枚举来源（**2026-10-06 在本机实测过**；不是推测）：
#     来源 1  CIM Win32_PnPEntity —— 能枚举（219 个设备），但**带 MAC 的一个都没有**：
#                                    这台机器上这一类等于瞎的，只查它 = exit 1 / stdout 空
#     来源 2  Get-PnpDevice -Class USB / USBDevice -PresentOnly —— 带 MAC 的复合设备**只在这里**：
#                -Class USB      VID_303A 里带 MAC 的是 USB Composite Device（不带 MI_）那几条
#                -Class USBDevice 只有 &MI_02 接口实例；-Class Ports 只有 &MI_00（末尾是端口路径）
#             ⇒ 两个来源取并集、按 MAC 去重；Get-PnpDevice 取不到就静默跳过（老系统 PS 2.0）。
#     ⚠️ 必须带 -PresentOnly：不加会把以前插过的板的**幽灵 MAC 设备**一起列。2026-10-06 实测：
#        只插一块板（65:38）时不加会报 5 个 MAC（...63:d4/64:48/64:4c/64:f4/65:38，
#        其中只有 65:38 present=True），被当成"多块板挑不出"而拒绝。见 STATUS 铁律 16。
#     备注：...63:d4 cookie_r25 / ...64:48 santa_r05 / ...64:4c elf / ...64:f4 bear_r08 / ...65:38
#     是 C:\AITOY\测试板台账.md 里那 5 块板的**身份**，不等于此刻都插着。
#
#  MAC 写法一律**宽松进、严格出**：d0:cf:13:31:64:48 / D0-CF-13-31-64-48 / d0cf13316448
#  都认，一律输出小写冒号分隔那一种（下游 SQL 只用这一种写法）。
#
#  ⚠ 本脚本只"看"：不开串口、不烧录、不写任何文件 —— 跑一百遍也没有副作用。
#  ⚠ 提示一律用 [Console]::Error.WriteLine，**不要用 Write-Host**：
#     PS 5.1 的 Write-Host 走 Information 流，stdout 被 for /f 抓走时它会混进 MAC 那一行，
#     结果 .bat 里 %%m 拿到中文串再拼进 SQL → 一个看不懂的报错（find-com-port.ps1 已实测踩过）。
#
#  也能被点源（. C:\AITOY\tools\find-board-mac.ps1）：点源时只定义下面几个函数，
#  不打印、不退出，调用方自己处理"找不到"（prep-group.ps1 / touch-test-verify.ps1 就这么用）。
#  函数名都带 Aitoy 前缀；param 名故意取 -Mac / -MacList（**不叫 -List**），
#  避免和 find-com-port.ps1 的 -List 撞名 —— 两个脚本会被同一个调用方点源，
#  param 变量会一起落进调用方作用域（点源就是这个脾气）。
# ===================================================================
param(
    # 人看：把候选 MAC 连同来源打到 stderr（排查用；不改变 stdout 的那一行）
    [switch]$MacList,
    # 显式给一个 MAC：不探测，只规范化 + 校验后打出来（显式优先；给得不合法就报错退出）
    [string]$Mac = ""
)

function ConvertTo-AitoyMac {
    <#
      把任意写法的 MAC 规范成「小写 + 冒号分隔」；长度不对（去掉分隔符后不是 12 位）返回 $null。
      入参：d0:cf:13:31:64:48 / D0-CF-13-31-64-48 / d0cf13316448 / .d0:CF:13:31:64:48
      出参：d0:cf:13:31:64:48  或  $null
    #>
    param([string]$Value)
    $hex = (([string]$Value).Trim().ToUpper() -replace '[^0-9A-F]', '')
    if ($hex.Length -ne 12) { return $null }
    $parts = @()
    for ($i = 0; $i -lt 12; $i += 2) { $parts += $hex.Substring($i, 2) }
    return (($parts -join ':').ToLower())
}

function Test-AitoyMac {
    <# 出参：$true = 这一串是个合法 MAC（任意写法） #>
    param([string]$Value)
    return ($null -ne (ConvertTo-AitoyMac $Value))
}

function Get-AitoyBoardMacCandidates {
    <#
      出参：数组，每项 = [pscustomobject]@{ Mac='d0:cf:13:31:64:48'; DeviceID='USB\VID_303A&PID_1001\D0:CF...';
                                          Name='USB Composite Device'; Src='cim'|'pnpdev:USB'|'pnpdev:USBDevice' }
      同一块板子可能被枚举出多条（复合设备 + 接口实例），但**只有带 MAC 的那条**会进来，
      所以这里天然是"一块板子一条"；真出现两条同 MAC 的会自动去重（Src 保留先到的那个）。
      排序：按 MAC 字符串排（纯粹为了输出稳定，方便人眼比对）

      副作用（给失败提示用，别当业务数据）：
        $script:AitoyMacEnumOk   有任意一个来源枚举成功 = $true（区分"真没插"和"枚举渠道坏了"）
        $script:AitoyMacEspRaw   枚举到的 VID_303A 设备实例数（含 &MI_xx 接口实例，用来区分
                                 "板子在但枚举不到复合设备" 和 "根本没插"）
    #>
    $seen = @{}
    $out = New-Object System.Collections.ArrayList
    $script:AitoyMacEnumOk = $false
    $script:AitoyMacEspRaw = 0

    # 只认 Espressif 原生 USB 的**复合设备**那一条：DeviceID/InstanceId 最后一段就是 MAC
    #   （带 &MI_xx 的接口实例最后一段是 7&2944CD45&0&0000，匹配不上，自然被过滤掉）
    $macRe = '^USB\\VID_303A&PID_1001\\([0-9A-Fa-f]{2}(?::[0-9A-Fa-f]{2}){5})$'

    # 两个来源先把"原始设备清单"收齐，再统一过滤去重（同一段判定逻辑不抄两遍）
    $raw = New-Object System.Collections.ArrayList

    # --- 来源 1：CIM Win32_PnPEntity ---
    #     2026-10-06 本机实测：这一类**带 MAC 的一个都没有**（219 个设备里 VID_303A = 0），
    #     所以在有 PnpDevice 的机器上它多半是空的；留着是因为老系统/老驱动上仍可能有效，
    #     而且它不依赖 PnpDevice 模块。
    try {
        foreach ($d in @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop)) {
            [void]$raw.Add([pscustomobject]@{ Dev = [string]$d.DeviceID; Name = [string]$d.Name; Src = 'cim' })
        }
        $script:AitoyMacEnumOk = $true
    } catch { }

    # --- 来源 2：Get-PnpDevice -Class USB / USBDevice（走 cfgmgr32，不依赖 WMI）---
    #     2026-10-06 本机实测：带 MAC 的复合设备**只在这里**；
    #     ⚠️ 必须 -PresentOnly：不加会把以前插过的板的 MAC 设备也算进来（幽灵设备）。
    #        实测：用户只插一块板（65:38）时，不加会报 5 个 MAC → 被当成"多板挑不出"。
    #     没有 PnpDevice 模块（PS 2.0 / 精简系统）就静默跳过，契约不变。
    foreach ($cls in @('USB', 'USBDevice')) {
        try {
            foreach ($d in @(Get-PnpDevice -Class $cls -PresentOnly -ErrorAction Stop)) {
                [void]$raw.Add([pscustomobject]@{ Dev = [string]$d.InstanceId; Name = [string]$d.FriendlyName; Src = ('pnpdev:' + $cls) })
            }
            $script:AitoyMacEnumOk = $true
        } catch { }
    }

    foreach ($r in $raw) {
        $dev = [string]$r.Dev
        if ($dev -match 'VID_303A') { $script:AitoyMacEspRaw++ }
        $m = [regex]::Match($dev, $macRe)
        if (-not $m.Success) { continue }

        $mac = ConvertTo-AitoyMac $m.Groups[1].Value
        if ($null -eq $mac) { continue }
        if ($seen.ContainsKey($mac)) { continue }
        $seen[$mac] = $true

        [void]$out.Add([pscustomobject]@{ Mac = $mac; DeviceID = $dev; Name = [string]$r.Name; Src = [string]$r.Src })
    }

    return @($out | Sort-Object { $_.Mac })
}

function Find-AitoyBoardMac {
    <#
      出参：找到 = MAC 字符串（如 'd0:cf:13:31:64:48'）；没找到/无法判断 = $null。
      失败原因留在 $script:AitoyMacWhy（调用方要不要打印、怎么打印自己决定）。
    #>
    $script:AitoyMacWhy = ""
    $all = @(Get-AitoyBoardMacCandidates)
    if ($all.Count -eq 0) {
        # 三种"一个 MAC 都没有"要分开说，不然人只会去拔插线（而原因可能是驱动或枚举）
        if ($script:AitoyMacEspRaw -gt 0) {
            $script:AitoyMacWhy = ("枚举到 {0} 个 VID_303A 设备实例，但没有一个是带 MAC 的复合设备（形如 USB\VID_303A&PID_1001\<MAC>）—— 驱动/枚举状态不对" -f $script:AitoyMacEspRaw)
        } elseif (-not $script:AitoyMacEnumOk) {
            $script:AitoyMacWhy = "两个枚举来源（CIM Win32_PnPEntity / Get-PnpDevice）全都失败了"
        } else {
            $script:AitoyMacWhy = "系统里没有 VID_303A&PID_1001 且 InstanceId 带 MAC 的 USB 设备（两个来源都查过了）"
        }
        return $null
    }
    if ($all.Count -eq 1) { return $all[0].Mac }

    $script:AitoyMacWhy = ("认出 {0} 块板子（{1}），挑不出该用哪一个" -f `
        $all.Count, (($all | ForEach-Object { $_.Mac }) -join ' / '))
    return $null
}

function Format-AitoyMacHint {
    <# 统一的中文提示（内容给 stderr 用）：把"原因"和"下一步怎么做"一次说清 #>
    $lines = @()
    $lines += "[失败] 认不出板子 MAC：确认 USB 插好、不是纯充电线；也可显式指定 -Mac d0:cf:13:31:64:48"
    if ($script:AitoyMacWhy) { $lines += ("       原因：" + $script:AitoyMacWhy) }
    $all = @(Get-AitoyBoardMacCandidates)
    if ($all.Count -gt 0) {
        $shown = @($all | ForEach-Object { $_.Mac })
        $lines += ("       当前能认出的板子 MAC：" + ($shown -join '  '))
        $bySrc = @($all | ForEach-Object { $_.Mac + '<-' + $_.Src })
        $lines += ("       枚举来源（cim=Win32_PnPEntity / pnpdev:USB=Get-PnpDevice -Class USB）：" + ($bySrc -join '  '))
    } else {
        $lines += "       下一步：加 -MacList 看候选；带 MAC 的复合设备只在 Get-PnpDevice -Class USB 里（2026-10-06 实测），查不到就先装/修 ESP32-S3 原生 USB 驱动"
    }
    $lines += "       想只看不改绑：不传 -Mac 时认不到会跳过绑定（固件/资源包照烧）"
    return $lines
}

# ---- 直接运行（-File / 双击）才输出并退出；被点源时上面只定义函数，这里什么都不做 ----
if ($MyInvocation.InvocationName -ne '.') {

    # --- 显式给了 -Mac：不探测，只规范化 + 校验（显式优先）---
    if (-not [string]::IsNullOrWhiteSpace($Mac)) {
        $fixed = ConvertTo-AitoyMac $Mac
        if ($null -eq $fixed) {
            [Console]::Error.WriteLine(("[失败] -Mac 给的不是个合法 MAC：{0}" -f $Mac))
            [Console]::Error.WriteLine("       应形如 d0:cf:13:31:64:48（12 位十六进制，冒号/横杠/不写分隔符都行）")
            exit 1
        }
        Write-Output $fixed          # ← stdout：只有这一行
        exit 0
    }

    if ($MacList) {
        [Console]::Error.WriteLine("=== 板子候选（MAC  PnP 设备名）===")
        foreach ($c in @(Get-AitoyBoardMacCandidates)) {
            [Console]::Error.WriteLine(("  {0}  {1}  {2}" -f $c.Mac, $c.Name, $c.DeviceID))
        }
        [Console]::Error.WriteLine("")
    }

    $found = Find-AitoyBoardMac
    if ($found) {
        Write-Output $found          # ← stdout：只有这一行，机器就读它
        exit 0
    }
    foreach ($l in (Format-AitoyMacHint)) { [Console]::Error.WriteLine($l) }
    exit 1
}
