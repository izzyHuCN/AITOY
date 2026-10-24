# ===================================================================
#  对齐自检：板子(本地) / 云端绑定 / 固件语言 三向核对
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-alignment.ps1
#     ... -Role tree -Lang zh        指定"应该对齐到哪一套"（可选；不传就只做通用核对）
#     ... -Log C:\AITOY\_serial-xxx.log   用现成的串口日志，不重新抓（排查/自测用）
#     ... -Duration 25 -Port COM7     显式指定串口（不写 = 自动识别板子）
#
#  为什么要它：2026-09-28 的真实事故是"三样东西各自为政"——
#    板子上装的是 elf-zh 的包、云端绑的是 ag_tree_zh、状态文件写的是别的固件，
#    用户按一个自己都说不清的名字唤不醒。三样必须同源，而且必须"实测"才算数。
#
#  三项怎么来的（都不是猜的）：
#    1) 板子：抓 25 秒开机日志（-Reset，会复位板子），读
#         CustomWakeWord: Command: <唤醒词>, Text: <显示名>  -> 拿唤醒词+显示名回查 voices.json
#         （西语/英语共用同一句英文唤醒词，所以必须靠显示名区分语言）
#         OTA server in use: <地址>          -> 自建智控台 :8002 / 小智官方 api.tenclass.net
#         voice pack: N/N clips present（N = 该套 lines.json 条数，现役 16）与 M bgm track(s)
#         name:mn7_cn / mn7_en               -> 固件唤醒语言（真值）
#    2) 云端：SELECT agent_id FROM ai_device WHERE mac_address=...
#    3) 状态文件：.flashed-firmware.txt，与"该套的 lang_code"比（zh->cn，en/es->en）
#
#  结束语：一致 [OK] / 不一致 逐项列 / 没实测到 [未知]；退出码 0=一致，1=其它。
#  本文件不写任何状态、不烧录、不改绑定（只读诊断）。
# ===================================================================
param(
    [string]$Role = "",
    [string]$Lang = "",
    # 串口：不写 = 自动识别板子（唯一实现 tools\find-com-port.ps1）；写了就用你给的（显式优先）
    [string]$Port = "",
    [int]$Duration = 25,
    [string]$Log = "",
    [switch]$NoReset,
    # ⚠ 这是**旧测试板**的 MAC（d0:cf:13:31:64:4c）。真机请显式传 -DeviceId，
    #   当前插着的哪块板子：跑 powershell -NoProfile -File C:\AITOY\tools\find-board-mac.ps1（输出即 MAC）。
    [string]$DeviceId = "d0:cf:13:31:64:4c",
    [string]$Root = "C:\AITOY"
)

$ErrorActionPreference = "Continue"
. "$Root\tools\doll-identity.ps1"

function Say([string]$msg) { Write-Host $msg }
$Bar = "============================================================"

# 兜底：任何没预料到的异常都要变成一句人话，不能甩 PowerShell 堆栈
trap {
    Write-Host ""
    Write-Host $Bar
    Write-Host ("  [失败] 自检没跑完：{0}" -f $_.Exception.Message)
    Write-Host ("         位置：{0}:{1}" -f $_.InvocationInfo.ScriptName, $_.InvocationInfo.ScriptLineNumber)
    Write-Host "         先跑 菜单第 13 项 -> 6（释放串口）与 -> 1（端口体检），再重跑本项。"
    Write-Host $Bar
    exit 1
}

# ---- 串口：-Port 显式优先；不写就自动识别（唯一实现 tools\find-com-port.ps1）----
#  本项全靠"抓一段串口日志"来核对，所以认不出口就**不猜**：说清怎么办 + exit 1
#  （本文件对外只有两个退出码：0=一致、1=其它，见文件头。）
if ([string]::IsNullOrWhiteSpace($Port)) {
    . "$Root\tools\find-com-port.ps1"       # 点源：只定义函数，不打印、不退出
    $Port = Find-AitoyComPort
    if (-not $Port) {
        Say ""
        foreach ($l in (Format-AitoyPortHint)) { Say $l }
        Say "       也可以显式指定端口：-Port COMx"
        Say "       本次没抓日志、没改任何东西（本项只读）。"
        exit 1
    }
    Say ("  [串口] 自动识别到 {0}（要指定就加 -Port COMx）" -f $Port)
}

Say ""
Say $Bar
Say "  对齐自检：板子(本地) / 云端绑定 / 固件语言 三向核对"
Say $Bar

# ---- 0) 参数自检 + 期望值 -------------------------------------------------
$wantSlot = $null
if (($Role -ne "") -or ($Lang -ne "")) {
    if (($Role -eq "") -or ($Lang -eq "")) {
        Say "  [失败] -Role 与 -Lang 要么都不给（通用核对），要么一起给。"
        exit 1
    }
    if (@("zh", "en", "es") -notcontains $Lang.ToLower()) {
        Say ("  [失败] -Lang 只能是 zh / en / es，给的是「{0}」。" -f $Lang)
        exit 1
    }
    $wantSlot = @(@(Get-DollSlots) | Where-Object { $_.Role -ceq $Role -and $_.Lang -ieq $Lang })[0]
    if ($null -eq $wantSlot) {
        Say ("  [失败] voices.json 里没有 {0}/{1} 这一套（角色清单：tools\list-roles.ps1）。" -f $Role, $Lang)
        exit 1
    }
    Say ("  期望对齐到：{0}（本地={1}·{2}，唤醒词「{3}」，agent={4}，固件={5}）" -f `
        (Format-DollCard $wantSlot), $wantSlot.Display, $wantSlot.Lang, $wantSlot.Wake, $wantSlot.Agent, $wantSlot.VariantConsole)
    Say ""
}

# ---- 1) 板子实际在跑什么 --------------------------------------------------
$logPath = $Log
$captured = $false
if ($logPath -eq "") {
    $free = "$Root\tools\free-serial-port.ps1"
    if (Test-Path -LiteralPath $free) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $free -Port $Port 2>&1 | Out-Null
    }
    $logPath = Join-Path $Root ("_serial-align-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".log")
    Say ("[1] 抓 {0} 秒开机日志（会复位板子；这 {0} 秒屏幕不刷日志，抓完一次性显示关键行）" -f $Duration)
    $sm = "$Root\tools\serial-monitor.ps1"
    if (-not (Test-Path -LiteralPath $sm)) {
        Say ("    [失败] 找不到 {0}" -f $sm)
        exit 1
    }
    $smArgs = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $sm, "-Port", $Port, "-Duration", "$Duration", "-Out", $logPath)
    if (-not $NoReset) { $smArgs += "-Reset" }
    & powershell @smArgs 2>&1 | Out-Null
    $captured = $true
} else {
    Say ("[1] 用现成日志（不抓串口）：{0}" -f $logPath)
}

$bi = Get-DollBootFacts -Path $logPath
$localSlot = $null
$localHow = "none"
$localNote = ""
$localWakeBroken = $false
$fwMeasured = ""

if ($bi.Ok) {
    $fwInfo = Get-DollFirmwareLang -Facts $bi
    $fwMeasured = $fwInfo.Lang
    $localWakeBroken = Test-DollInvalidWake -Text $bi.Text -Wake $bi.Wake
    $r = Find-DollSlotByWake -Wake $bi.Wake -Display $bi.WakeDisplay
    $localSlot = $r.Slot
    $localHow = $r.How
    $localNote = $r.Note
    Say ("    日志：{0}" -f $logPath)
    if ($bi.OtaUrl -ne "") {
        Say ("    OTA server in use: {0}   -> {1}" -f $bi.OtaUrl, (Format-DollLineName $bi.Line))
    } else {
        Say "    OTA server in use: （日志里没这行 —— 板子没走到联网那一步？）"
    }
    if ($bi.Clips -ne "") {
        $bgmTxt = if ($bi.Bgm -ge 0) { ("；{0} bgm track(s)（音乐点 IO7）" -f $bi.Bgm) } else { "；日志里没有 bgm 计数行" }
        $clipsMark = if ($bi.ClipsFound -eq $bi.ClipsTotal -and $bi.ClipsTotal -gt 0) { "[OK]" } else { "[注意]" }
        Say ("    voice pack: {0} clips present {1}{2}" -f $bi.Clips, $clipsMark, $bgmTxt)
    } else {
        Say "    voice pack: （日志里没这行 —— 资源包可能没烧成 / 板子没启动到位）"
    }
    if ($bi.HasWakeLine) {
        Say ("    唤醒词：{0}（显示名：{1}）" -f $bi.Wake, $bi.WakeDisplay)
    } else {
        Say "    唤醒词：日志里没有 CustomWakeWord 行 —— 唤醒词没注册上（包没烧进去？）"
    }
    # name:mn7_xx 是**包**的语言（multinet 模型随资源包走），不是固件语言
    if ($bi.ModelLang -ne "") { Say ("    包语言（实测模型 {0}）：{1}" -f $bi.ModelName, $bi.ModelLang) }
    else { Say "    包语言（实测模型）：日志里没有 name:mn7_xx 行，读不到" }
    if ($fwMeasured -ne "") { Say ("    固件音素化语言（推断）：{0}   <- {1}" -f $fwMeasured, $fwInfo.How) }
    else { Say ("    固件音素化语言（推断）：推断不出   <- {0}" -f $fwInfo.How) }
    if ($fwInfo.Invalids.Count -gt 0) {
        Say ("    [警告] 日志有 {0} 个命令词音素化失败（invalid command，例：{1}）—— 固件语言与板上这份包不匹配" -f `
            $fwInfo.Invalids.Count, (($fwInfo.Invalids | Select-Object -First 3) -join " / "))
    }
    if ($fwInfo.Crash) { Say "    [警告] 日志里板子崩过（Guru Meditation Error）—— 固件与包不匹配时会这样" }
    if ($bi.FallbackLang -ne "") {
        Say ("    [警告] 日志有「Language '{0}' multinet not found, falling back」：包声明的语言这份固件里没有 -> 语言不匹配" -f $bi.FallbackLang)
    }
    if ($localWakeBroken) {
        Say ("    [警告] 日志有「invalid command, please check format, {0}」：这个唤醒词在板上音素化失败 -> 永远唤不醒" -f $bi.Wake)
    }
    if ($null -ne $localSlot) {
        Say ("    => 板上这一套 = {0}·{1}（依据：{2}）" -f $localSlot.Display, $localSlot.Lang, $localHow)
    } elseif ($localNote -ne "") {
        Say ("    => 认不出板上是哪一套：{0}" -f $localNote)
    } else {
        Say "    => 认不出板上是哪一套：日志里没有可用的唤醒词行"
    }
} else {
    Say ("[1] 没能实测板子状态：{0}" -f $bi.NotFound)
    Say ("    日志：{0}" -f $logPath)
    Say "    板子不在 / 深睡 / 串口被占都会这样。先跑 菜单第 13 项 -> 1（端口体检）。"
}
Say ""

# ---- 2) 云端绑定 ----------------------------------------------------------
$cloudAgent = ""
$cloudOk = $false
$cloudWhy = ""
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    $cloudWhy = "本机没有 docker 命令"
} else {
    $out = & docker exec xiaozhi-esp32-server-db mysql -uroot -pREDACTED -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "SELECT agent_id FROM ai_device WHERE mac_address='$DeviceId'" 2>$null
    $code = $LASTEXITCODE
    foreach ($line in @($out)) {
        $t = "$line".Trim()
        if ($t -ne "") { $cloudAgent = $t }
    }
    if ($code -eq 0) { $cloudOk = $true }
    else { $cloudWhy = "docker exec 取绑定失败（服务器没起？先跑 菜单第 8 项）" }
}
$cloudRole = ""
$cloudLang = ""
if ($cloudAgent -match "^ag_(?<r>.+)_(?<l>zh|en|es)$") {
    $cloudRole = $Matches["r"]
    $cloudLang = $Matches["l"]
}
Say "[2] 云端绑定"
if ($cloudOk) {
    if ($cloudAgent -eq "") {
        Say ("    ai_device 里查不到 {0} —— 设备还没注册过？先让板子上电联网一次。" -f $DeviceId)
    } elseif ($cloudRole -ne "") {
        Say ("    ai_device.agent_id = {0}   -> {1}·{2}" -f $cloudAgent, $cloudRole, $cloudLang)
    } else {
        Say ("    ai_device.agent_id = {0}   -> 名字不符合 ag_<角色>_<语言>，本项按原样核对" -f $cloudAgent)
    }
} else {
    Say ("    读不到云端绑定：{0}" -f $cloudWhy)
}
Say ""

# ---- 3) 状态文件 ----------------------------------------------------------
$st = Get-DollFlashedState -Path (Join-Path $Root ".flashed-firmware.txt")
Say "[3] .flashed-firmware.txt（记录值；只有 prep-group 实测通过后才写）"
if (-not $st.Exists) {
    Say ("    文件不存在：{0} -> 这一次忽略固件核对" -f $st.Path)
} elseif (-not $st.Valid) {
    Say ("    记录值 = 「{0}」认不出来（应为 console-cn / console-en / official-cn / official-en）" -f $st.Raw)
} else {
    Say ("    记录值 = {0}（语言={1}，线路={2}）" -f $st.Variant, $st.Lang, (Format-DollLineName $st.Line))
}
if ($fwMeasured -ne "" -and $st.Valid -and $fwMeasured -ne $st.Lang) {
    Say ("    [警告] 记录值说固件语言={0}，实测推断是 {1} -> 状态文件与板子不符（这正是要根治的那类假记录）" -f $st.Lang, $fwMeasured)
}
Say ""

# ---- 4) 三向对照 ----------------------------------------------------------
# 锚点：给了 -Role/-Lang 就按它；没给就用"板上实测到的那一套"，其次用云端推出来的那一套
$anchor = $wantSlot
$anchorFrom = "命令行指定的期望值"
if ($null -eq $anchor -and $null -ne $localSlot) {
    $anchor = $localSlot; $anchorFrom = "板上实测"
}
if ($null -eq $anchor -and $cloudRole -ne "" -and $cloudLang -ne "") {
    $anchor = @(@(Get-DollSlots) | Where-Object { $_.Role -ceq $cloudRole -and $_.Lang -ieq $cloudLang })[0]
    if ($null -ne $anchor) { $anchorFrom = "云端绑定" }
}

$problems = New-Object System.Collections.ArrayList

# 4a 本地
if ($null -eq $localSlot) {
    [void]$problems.Add(("本地：没能实测板子身份（{0}）" -f $(if ($bi.Ok) { "日志里没有可判定的唤醒词行" } else { $bi.NotFound })))
} elseif ($null -ne $anchor -and ($localSlot.Role -cne $anchor.Role -or $localSlot.Lang -ine $anchor.Lang)) {
    [void]$problems.Add(("本地：板上装的是 {0}·{1}（唤醒词「{2}」），期望 {3}·{4}" -f `
        $localSlot.Display, $localSlot.Lang, $localSlot.Wake, $anchor.Display, $anchor.Lang))
}
if ($localWakeBroken) {
    [void]$problems.Add(("本地：唤醒词「{0}」在板上音素化失败（invalid command）-> 固件唤醒语言与这份包不匹配" -f $bi.Wake))
}

# 4b 云端
if (-not $cloudOk) {
    [void]$problems.Add(("云端：读不到绑定（{0}）" -f $cloudWhy))
} elseif ($cloudAgent -eq "") {
    [void]$problems.Add(("云端：ai_device 里没有 {0} 的绑定记录" -f $DeviceId))
} elseif ($null -ne $anchor -and $cloudAgent -ine $anchor.Agent) {
    [void]$problems.Add(("云端：绑定 = {0}，期望 {1}" -f $cloudAgent, $anchor.Agent))
}

# 4c 固件（记录值 + 实测值，两个都算）
if ($null -ne $anchor) {
    if (-not $st.Exists) {
        [void]$problems.Add(("固件：{0} 不存在，无法核对（期望 {1}）" -f $st.Path, $anchor.VariantConsole))
    } elseif (-not $st.Valid) {
        [void]$problems.Add(("固件：状态文件记录值「{0}」认不出来（期望 {1}）" -f $st.Raw, $anchor.VariantConsole))
    } elseif ($st.Lang -ne $anchor.LangCode) {
        [void]$problems.Add(("固件：状态文件说 {0}（语言={1}），这一套需要语言={2}（{3}）" -f `
            $st.Variant, $st.Lang, $anchor.LangCode, $anchor.VariantConsole))
    }
    if ($fwMeasured -ne "" -and $fwMeasured -ne $anchor.LangCode) {
        [void]$problems.Add(("固件：实测推断的固件语言 = {0}，这一套需要 {1}（{2}）-> 板子上这份固件带不动这个包（唤醒词永不触发）" -f `
            $fwMeasured, $anchor.LangCode, $anchor.VariantConsole))
    }
}
if ($fwMeasured -ne "" -and $st.Valid -and $fwMeasured -ne $st.Lang) {
    [void]$problems.Add(("固件：状态文件记录 {0}，实测却是 {1}（记录与板子不符）" -f $st.Variant, $fwMeasured))
}

# ---- 5) 结论 --------------------------------------------------------------
$locTxt = if ($null -ne $localSlot) { ("{0}·{1}" -f $localSlot.Display, $localSlot.Lang) } else { "（没实测到）" }
$cloudTxt = if ($cloudAgent -ne "") { $cloudAgent } else { "（没读到）" }
$fwTxt = if ($st.Valid) { $st.Variant } else { ("（{0}）" -f $(if ($st.Raw) { $st.Raw } else { "无记录" })) }

Say $Bar
Say ("  本地={0} ｜ 云端={1} ｜ 固件={2}" -f $locTxt, $cloudTxt, $fwTxt)
Say $Bar

# 本地没实测到的时候，那一条单独算"未知"，别把它当成"不一致"；
# 其余问题（云端/固件）该报还是要报。
$localUnknown = ($null -eq $localSlot)
$realProblems = @($problems | Where-Object { "$_" -notlike "本地：没能实测*" })

if ($problems.Count -eq 0) {
    $slotForCard = $localSlot
    Say ("[OK] 三向一致：本地={0} ｜ 云端={1} ｜ 固件={2}" -f $locTxt, $cloudTxt, $fwTxt)
    Say $Bar
    Say ("  唤醒词「{0}」；摸鼻子/帽子/肚子/脖子应有本地应答，云端对话应与本地同一把嗓子。" -f $bi.Wake)
    Say ("  想听整套体验卡：菜单第 1 项（选 {0} + {1}）" -f $slotForCard.Role, $slotForCard.Lang)
    Say $Bar
    exit 0
}

if ($localUnknown -and $realProblems.Count -eq 0) {
    Say "[未知] 没能实测板子状态 -> 不算通过（退出码 1）"
    Say $Bar
    Say "  怎么做：确认板子在、没深睡、串口没被占（菜单第 13 项 -> 1 / -> 6），再重跑本项；"
    Say "         也可以加 -Role/-Lang 指定这一套，至少把「云端 vs 固件」两项核对掉。"
    Say $Bar
    exit 1
}

Say ("[不一致] 本地={0} ｜ 云端={1} ｜ 固件={2}" -f $locTxt, $cloudTxt, $fwTxt)
Say $Bar
foreach ($p in $problems) { Say ("    - " + $p) }
Say ""
# 修法一律指向"锚点"那一套：给了 -Role/-Lang 就是它；没给就是板上实测到的那一套
# （板上是真相：云端与固件都该跟着它走）。
if ($null -ne $anchor) {
    Say ("  修法：跑菜单第 1 项对齐（选 {0} + {1}）" -f $anchor.Role, $anchor.Lang)
} else {
    Say "  修法：先确认板子在（菜单第 13 项 -> 1 端口体检），再跑菜单第 1 项选好角色+语言对齐"
}
Say "        （第 1 项会：刷固件[若与实测不符] -> 烧对应资源包 -> 把云端绑定切到 ag_<角色>_<语言>）"
if ($null -ne $anchor -and $cloudAgent -ne "" -and $cloudAgent -ine $anchor.Agent -and $realProblems.Count -eq 1) {
    Say "        只想改绑定、不烧包（先跑 菜单第 13 项 -> 6 释放串口）："
    Say ("        docker exec xiaozhi-esp32-server-db mysql -uroot -pREDACTED -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e `"UPDATE ai_device SET agent_id='{0}' WHERE mac_address='{1}'`"" -f $anchor.Agent, $DeviceId)
}
Say $Bar
exit 1
