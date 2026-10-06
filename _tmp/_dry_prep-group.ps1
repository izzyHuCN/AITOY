# ===================================================================
#  Prepare ONE acceptance group: right firmware + right voice pack + right
#  agent binding, then print exactly what to say and touch.
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File prep-group.ps1 -Role santa -Lang zh -Line console
#     ... -Role bear -Lang es -Line console      (self-hosted line)
#     ... -Role santa -Lang en -Line official    (xiaozhi console line)
#
#  -Line console  = self-hosted console line  -> firmware build-console[-en], binding via SQL
#  -Line official = xiaozhi.me line           -> firmware build[-en], binding must be done in the web console
#
#  Firmware vs pack language is the #1 source of "wake word registered but
#  never fires", so this script always keeps the two in sync (it remembers what
#  it flashed last in .flashed-firmware.txt).
#
#  2026-09-26 改版：每一步都检查成功与否（以前失败也照样写"已刷"记录）、
#  输出写成日志文件（tools\loadtest\logs\prep-*.log），结束时明确报 [OK]/[失败]。
# ===================================================================
param(
    # 角色清单不再写死：这里只要求必填，合法性在下面从 voices.json 动态校验
    # （唯一真源 = doll-voice\voices.json，以后加角色不用改本脚本）
    [Parameter(Mandatory=$true)][string]$Role,
    [Parameter(Mandatory=$true)][ValidateSet("zh","en","es")][string]$Lang,
    [ValidateSet("console","official")][string]$Line = "console",
    [string]$DeviceId = "d0:cf:13:31:64:4c",
    # 串口：不写 = 自动识别板子（唯一实现 tools\find-com-port.ps1）；写了就用你给的（显式优先）
    [string]$Port = "",
    [switch]$SkipPack,
    # 云端绑定：不传 -Server = 本机自建栈（现状）；传了 = 把绑定写到云服务器
    [string]$Server = "",
    [string]$User = "",
    [string]$KeyPath = "",
    [string]$RemoteRoot = "/opt/xiaozhi"
)

$ErrorActionPreference = "Continue"
$Root = "C:\AITOY"
$XZ = "$Root\esp-spot\example\xiaozhi_wakeword_up"
$state = "$Root\.flashed-firmware.txt"
$loadtest = "C:\AITOY\tools\loadtest"   # <-- DRY-RUN: this copy lives in _tmp
. (Join-Path $loadtest "cloud.ps1")
# 身份/变体/启动日志判读都走这一个口子（唯一真源 voices.json）。
#  点源会把本文件的 param 块带进本脚本作用域：所以那边参数名一律带 Doll 前缀，
#    不会把本脚本的 $Role/$Lang/$Line 清掉（踩过）。
. "$Root\tools\doll-identity.ps1"

# ---- 角色与资源包预检（原来的写死清单改成动态：唯一真源 doll-voice\voices.json）----
#  这两处以前是 throw：菜单里跑起来就是满屏 "所在位置 / CategoryInfo / FullyQualifiedErrorId"
#    加一句"按任意键关闭本窗口"，看着像脚本崩了。输入打错属于用法问题，说人话 + exit 1 就行。
$voicesJson = [System.IO.File]::ReadAllText("$Root\doll-voice\voices.json", [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$allRoles = @($voicesJson.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" })

function Format-RoleLines([string[]]$roles) {
    # 每行 4 个、只用一个逗号加一个空格：整串排一行会被控制台折行，折出来的空白看着像乱码
    $lines = @()
    for ($i = 0; $i -lt $roles.Count; $i += 4) {
        $chunk = @($roles[$i..([Math]::Min($i + 3, $roles.Count - 1))]) -join ", "
        if ($i -eq 0) { $lines += ("  可选角色：" + $chunk) }
        else          { $lines += ("            " + $chunk) }   # 12 空格对齐到"可选角色："之后
    }
    return $lines
}

function Fail-Usage([string]$title, [string[]]$detail) {
    # 这里只能用 Write-Host：本函数跑在 Start-Transcript 之前
    Write-Host ""
    Write-Host "============================================================"
    Write-Host ("  [失败] " + $title)
    foreach ($d in $detail) { Write-Host $d }
    Write-Host "============================================================"
    exit 1
}

if ($allRoles -notcontains $Role) {
    Fail-Usage ("未知角色：{0}" -f $Role) ((Format-RoleLines $allRoles) + @(
        "  提示：角色名是上面清单里括号外的英文词（如 beard = 圣诞胡须），不确定先跑 tools\list-roles.ps1",
        "  没刷固件、没烧包、没改云端绑定 —— 把角色名改对后重跑本项即可。"))
}
$packPath = "$Root\doll-voice\packs\{0}-{1}-assets.bin" -f $Role, $Lang
if (-not $SkipPack -and -not (Test-Path -LiteralPath $packPath)) {
    Fail-Usage ("资源包还没打：{0}" -f $packPath) @(
        ("  先生成这个包：powershell -File C:\AITOY\doll-voice\build-all-packs.ps1 -Only {0}-{1}" -f $Role, $Lang),
        "  只想先刷固件 / 改绑定：加 -SkipPack 跳过烧包这一步",
        "  角色名不确定：先跑 tools\list-roles.ps1 看清单")
}

$logDir = "$Root\_tmp\logs"   # <-- DRY-RUN: log stays in _tmp
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$log = Join-Path $logDir ("prep-{0}-{1}-{2}.log" -f $Role, $Lang, (Get-Date -Format "yyyyMMdd-HHmmss"))
try { Start-Transcript -Path $log -Force | Out-Null } catch { }

$failed = New-Object System.Collections.ArrayList

function Say([string]$msg) { Write-Host $msg }

# ---- 串口：-Port 显式优先；不传就自动识别（全项目唯一实现在 tools\find-com-port.ps1）----
#  为什么卡在这儿：下面每一步（清占用 / 抓开机日志 / 烧固件 / 烧资源包）都要串口。
#  认不出就**不猜**：说清怎么办 + 非零退出 —— 别拿一个猜来的口跑 5 分钟再报错。
if ([string]::IsNullOrWhiteSpace($Port)) {
    . (Join-Path $Root "_tmp\find-com-port.stub-empty.ps1")   # <-- DRY-RUN STUB：强制认不出端口
    $Port = Find-AitoyComPort
    if (-not $Port) {
        Say ""
        foreach ($l in (Format-AitoyPortHint)) { Say $l }
        Say "       也可以显式指定端口：-Port COMx（不写 -Port 时本脚本才会自动识别）"
        Say "       没刷固件、没烧包、没改云端绑定。"
        exit 1
    }
    Say ("  串口：{0}（自动识别；要指定就加 -Port COMx）" -f $Port)
}

Say "============================================================"
Say ("  准备一组：{0} / {1}   线路={2}" -f $Role, $Lang, $Line)
Say ("  日志：{0}" -f $log)
Say "============================================================"
Say ""

$need = if ($Line -eq "console") { if ($Lang -eq "zh") { "console-cn" } else { "console-en" } }
        else { if ($Lang -eq "zh") { "official-cn" } else { "official-en" } }
$have = if (Test-Path $state) { (Get-Content $state -Raw).Trim() } else { "" }
$needLang = if ($Lang -eq "zh") { "cn" } else { "en" }
$slot = @(@(Get-DollSlots) | Where-Object { $_.Role -ceq $Role -and $_.Lang -ieq $Lang })[0]

# 抓一次开机日志（会复位板子）——固件判定的唯一依据，见下面的 [1/4]
function Get-PrepBootLog([string]$tag) {
    $free = "$Root\tools\free-serial-port.ps1"
    if (Test-Path -LiteralPath $free) {
        & cmd /c "echo [DRY] skipped free-serial-port" 2>&1 | Out-Null
    }
    $p = Join-Path $Root ("_serial-prep-{0}-{1}.log" -f $tag, (Get-Date -Format "yyyyMMdd-HHmmss"))
    $sm = "$Root\tools\serial-monitor.ps1"
    if (Test-Path -LiteralPath $sm) {
        & cmd /c "echo [DRY] skipped serial capture" 2>&1 | Out-Null
    }
    return $p
}

# 固件编译进去的"音素化语言"（要重刷固件的唯一依据）。
# 注意：name:mn7_xx 是**包**的语言（模型随包走），不能拿来当固件语言 ——
# 判据见 doll-identity.ps1 里 Get-DollFirmwareLang 的注释（0 条 invalid => 固件==包语言；
# 有 invalid 就看括号：带 (音素)=英文固件，不带=中文固件）。
function Get-MeasuredFwLang($facts) {
    $fw = Get-DollFirmwareLang -Facts $facts
    return $fw.Lang
}

# 1) 固件：先实测板子（不盲信 .flashed-firmware.txt），再决定刷不刷
#    事故背景：文件写 console-en、板子实际是 console-cn -> 白等 3~5 分钟重刷，
#              或者该刷的固件被跳过（唤醒词注册成功但永不触发）。
Say "[1/4] 固件：先实测板子现状（抓 25 秒开机日志；会复位板子）"
$probe = Get-PrepBootLog "probe"
$facts = Get-DollBootFacts -Path $probe
$fwMeasured = ""
$langOk = $false
$lineOk = $false
$stateOk = ($have -eq $need)
$measured = $false
if ($facts.Ok) {
    $measured = $true
    $fwInfo = Get-DollFirmwareLang -Facts $facts
    $fwMeasured = $fwInfo.Lang
    if ($facts.OtaUrl -ne "") {
        Say ("      OTA server in use: {0}   -> {1}" -f $facts.OtaUrl, (Format-DollLineName $facts.Line))
    } else {
        Say "      OTA server in use: （日志里没这行）"
    }
    if ($facts.Clips -ne "") {
        $bgmTxt = if ($facts.Bgm -ge 0) { ("；{0} bgm track(s)" -f $facts.Bgm) } else { "" }
        Say ("      voice pack: {0} clips present{1}" -f $facts.Clips, $bgmTxt)
    }
    if ($facts.HasWakeLine) {
        $cur = Find-DollSlotByWake -Wake $facts.Wake -Display $facts.WakeDisplay
        if ($null -ne $cur.Slot) {
            Say ("      板上当前一套：{0}·{1}（唤醒词 {2}）" -f $cur.Slot.Display, $cur.Slot.Lang, $facts.Wake)
        } else {
            Say ("      板上当前唤醒词：{0}（显示名 {1}）—— 不在 voices.json 里" -f $facts.Wake, $facts.WakeDisplay)
        }
        if (Test-DollInvalidWake -Text $facts.Text -Wake $facts.Wake) {
            Say ("      [警告] 日志有 invalid command, please check format, {0} —— 板上这份包与固件语言不匹配（唤醒词注册了也唤不醒）" -f $facts.Wake)
        }
    }
    if ($fwMeasured -ne "") {
        Say ("      固件音素化语言（推断）：{0}   <- {1}" -f $(if ($fwMeasured -ne "") { $fwMeasured } else { "推断不出" }), $fwInfo.How)
        if ($fwInfo.Invalids.Count -gt 0) {
            Say ("      [警告] 日志有 {0} 个命令词音素化失败（invalid command，例：{1}）—— 固件语言与板上这份包不匹配" -f `
                $fwInfo.Invalids.Count, (($fwInfo.Invalids | Select-Object -First 2) -join " / "))
        }
        if ($fwInfo.Crash) { Say "      [警告] 日志里板子崩过（Guru Meditation Error）—— 固件与包不匹配时会这样" }
    } else {
        Say "      固件音素化语言（推断）：推断不出（日志里没有 name:mn7_xx / fst / invalid 行）"
    }
    $langOk = ($fwMeasured -ne "" -and $fwMeasured -eq $needLang)
    $lineOk = ($facts.Line -eq $Line)
} else {
    Say ("      [提示] 未能实测固件状态（{0}），按记录值 {1} 继续" -f $facts.NotFound, $(if ($have -ne "") { $have } else { "（空）" }))
    Say "             板子不在 / 深睡 / 串口被占都会这样；菜单第 13 项 -> 1 可做端口体检。"
}

if ($measured) {
    if ($langOk -and $lineOk -and $stateOk) {
        Say ("      [OK] 实测 = {0}（线路 {1} OK、语言 {2} OK、状态文件 {3} OK）-> 跳过固件重刷" -f $need, $Line, $needLang, $have)
        Say "           依据：实测启动日志（不是 .flashed-firmware.txt）"
    } elseif (-not $langOk) {
        Say ("      [需重刷] 实测固件唤醒语言 = {0}，本项要 {1}（{2}）" -f $(if ($fwMeasured -ne "") { $fwMeasured } else { "测不到" }), $needLang, $need)
    } elseif (-not $lineOk) {
        Say ("      [需重刷] 实测线路 = {0}，本项要 {1}（{2}）" -f (Format-DollLineName $facts.Line), $Line, $need)
    } else {
        Say ("      [需重刷] 实测与所需固件一致，但 .flashed-firmware.txt 记的是「{0}」（要 {1}）—— 这条记录不可信，按本项重刷一次并改成实测值" -f $have, $need)
    }
} else {
    if (-not $stateOk) {
        Say ("      [需重刷] 没能实测，且状态文件记的是「{0}」（要 {1}）" -f $have, $need)
    } else {
        Say ("      [跳过重刷] 没能实测，状态文件记录与所需一致：{0}" -f $have)
    }
}
$needReflash = (-not $stateOk)
if ($measured) { $needReflash = -not ($langOk -and $lineOk -and $stateOk) }

if ($needReflash) {
    Say ("[1/4] 烧固件 -> {0}" -f $need)
    Say "      [提示] 要编译 + 烧录，约 3~5 分钟；下面只滚动关键行（编译细节省略）。"
    Say "         期间板子会自己重启一次，属正常。"
    Say "         烧完固件必须再烧资源包（本项第 2 步会自动做），否则第 5 个触摸点/触摸语音会丢。"
    $fwLines = New-Object System.Collections.ArrayList
    $fwFilter = 'Compiling|Linking|Writing at|Hash of data verified|Leaving|\[OK\]|\[ERROR\]|error:|FAILED|Successfully created'
    function Invoke-Fw([string]$cmdLine) {
        & cmd /c "echo [DRY] skipped: $cmdLine" 2>&1 | ForEach-Object {
            $l = "$_"
            [void]$fwLines.Add($l)
            if ($l -match $fwFilter) { Say ("      | " + $l) }
        }
    }
    switch ($need) {
        "console-cn"  { Invoke-Fw "`"$Root\build-console.bat`" cn flash $Port" }
        "console-en"  { Invoke-Fw "`"$Root\build-console.bat`" en flash $Port" }
        "official-cn" { Invoke-Fw "`"$Root\flash-idf55.bat`" `"$XZ`" $Port" }
        "official-en" { Invoke-Fw "`"$Root\build-lang-en.bat`" flash $Port" }
    }
    $fwCode = $LASTEXITCODE
    $fwOk = ($fwCode -eq 0) -and (($fwLines -join "`n") -match "\[OK\]|Hash of data verified|Leaving")
    if ($fwOk) {
        # 状态文件只在"实测确认"之后才写：刷完再抓一次日志，确认线路与唤醒语言都对得上。
        # （避免再出现"文件说 en、板子实际 cn"这种假记录）
        Say "      [提示] 固件刷完，再抓一次日志实测确认（约 25 秒）…"
        $probe2 = Get-PrepBootLog "verify"
        $facts2 = Get-DollBootFacts -Path $probe2
        $confLang = ""
        $confLine = ""
        $confOk = $false
        if ($facts2.Ok) {
            $confLang = Get-MeasuredFwLang $facts2
            $confLine = $facts2.Line
            $confOk = ($confLang -eq $needLang) -and ($confLine -eq $Line)
        }
        if ($confOk) {
            Set-Content -Path $state -Value $need -Encoding ASCII
            Say ("      [OK] 固件已刷并实测确认：{0}（日志：{1}）" -f $need, $probe2)
        } else {
            [void]$failed.Add("固件实测确认")
            Say ("      [失败] 固件刷了，但没能实测确认（实测语言=「{0}」，线路=「{1}」；日志：{2}）" -f `
                $(if ($confLang -ne "") { $confLang } else { "测不到" }), $(if ($confLine -ne "") { $confLine } else { "测不到" }), $probe2)
            Say ("             因此不改 .flashed-firmware.txt（仍是「{0}」）—— 下次会再刷一遍。" -f $have)
            Say "             常见原因：板子在深睡没重启成功（敲一下板子 / 按 KEY 后重跑本项）。"
        }
    } else {
        [void]$failed.Add("固件烧录")
        Say "      [失败] 固件烧录没成功 —— 看上面带 [ERROR] 的行；多半是板子在深睡："
        Say "             敲板子 / 按 KEY / 拔插电池唤醒它，关掉串口监视窗口，再重跑本项。"
    }
} else {
    Say ("[1/4] 固件已是 {0}，跳过（不必重刷）" -f $need)
}

# 1b) 预检：这份固件里到底有没有把第 5 个触摸点（BGM 专用）编进去。
# 2026-09-26 的坑：新增的 Kconfig 选项不会自动补进已有的 sdkconfig，而
# `#if TOUCH_PAD_BGM_CHANNEL > 0` 遇到未定义符号按 0 处理 → 第 5 个点被静默删掉，
# 表现是"唤醒/触摸/对话都正常，只有 BGM 没反应"。这里用二进制里的字符串判定。
$binMap = @{
    "console-cn"  = "build-console\xiaozhi.bin";    "console-en"  = "build-console-en\xiaozhi.bin"
    "official-cn" = "build\xiaozhi.bin";             "official-en" = "build-en\xiaozhi.bin"
}
$fwBin = Join-Path $XZ $binMap[$need]
if (Test-Path $fwBin) {
    $bytes = [System.IO.File]::ReadAllBytes($fwBin)
    $ascii = [System.Text.Encoding]::ASCII.GetString($bytes)
    if ($ascii.IndexOf("bgm=IO") -lt 0) {
        [void]$failed.Add("固件缺 BGM 通道")
        Say ("      [失败] {0} 里没有 BGM 触摸点（应有 bgm=IO 字样）" -f (Split-Path -Leaf $fwBin))
        Say "             sdkconfig 缺 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL → 第 5 个点会被静默删掉"
        Say "             修法：把该行写进对应的 sdkconfig（0=禁用 / 7=IO7），重编重烧"
    } else {
        Say "      [OK] 固件含 BGM 触摸点（二进制里有 bgm=IO）"
    }
} else {
    Say ("      [提示] 找不到固件文件 {0}，跳过 BGM 通道预检" -f $fwBin)
}
Say ""

# 2) voice pack for this role/lang
#     flash-assets.bat 烧完包会**自动**把云端绑定切到 ag_<角色>_<语言>（本地身份与云端
#    人设必须同源）。下面第 3 步再核对一遍，纯属"回读确认"，重复写一次不会有害。
if (-not $SkipPack) {
    Say ("[2/4] 烧资源包 -> {0}/{1}（约 1 分钟，会看到写入百分比；烧完自动切云端绑定）" -f $Role, $Lang)
    $pkOut = & cmd /c "`"$Root\flash-assets.bat`" $Role $Lang $Port 2>&1"
    $pkCode = $LASTEXITCODE
    $pkLines = @($pkOut | ForEach-Object { "$_" })
    foreach ($l in ($pkLines | Select-Object -Last 12)) { Say ("      | " + $l) }
    $pkOk = ($pkCode -eq 0) -and (($pkLines -join "`n") -match "\[OK\]\s*资源包已写入")
    if ($pkOk) { Say "      [OK] 资源包已烧（含唤醒词与本套 16 段触摸语音）" }
    else { [void]$failed.Add("资源包烧录"); Say ("      [失败] 资源包烧录没成功（exit {0}）" -f $pkCode) }
} else {
    Say "[2/4] -SkipPack：不再烧包"
}
Say ""

# 3) agent binding —— 只有前面都成功才动云端。
# 否则会留下"设备还是上一套、云端已换成新一套"的错配（听感上就是两副嗓子 / 干脆没反应）。
$agent = "ag_{0}_{1}" -f $Role, $Lang
if ($Line -eq "console") {
    if ($failed.Count -gt 0) {
        Say ("[3/4] 跳过绑定（前面有步骤失败：{0}）" -f ($failed -join "、"))
        Say "      云端仍是上一组 —— 这样设备与云端不会错配。修好前面再重跑，或手动执行："
        Say ("      UPDATE ai_device SET agent_id='{0}' WHERE mac_address='{1}';" -f $agent, $DeviceId)
    } else {
        $T = New-AitoyTarget -Server $Server -User $User -KeyPath $KeyPath -RemoteRoot $RemoteRoot
        # 先确认云端真有这个智能体：没有就别写绑定（写进去设备会指向一个不存在的 agent，
        # 表现是"连得上但没人应答"，比不绑定更难查）。
        $exists = $false
        $cntOut = Invoke-AitoyMysql $T "USE xiaozhi_esp32_server; SELECT COUNT(*) FROM ai_agent WHERE id='$agent';"
        $cntLine = @($cntOut | Where-Object { "$_" -match '^\d+$' } | Select-Object -Last 1)
        if ($cntLine -and [int]"$cntLine" -ge 1) { $exists = $true }
        if (-not $exists) {
            [void]$failed.Add("云端缺 $agent")
            Say ("[3/4] 云端缺 {0}：先跑菜单第 1 项（选 {1} + {2}）或第 12 项（音色矩阵：预览/同步）把智能体建出来；本项不改绑定。" -f $agent, $Role, $Lang)
            Say ("      查了一下：SELECT COUNT(*) FROM ai_agent WHERE id='{0}' -> {1}" -f $agent, $(if ($cntLine) { "$cntLine" } else { "查不到（数据库/容器没起？菜单第 8 项）" }))
            Say "      这样本地与云端都不会被改错 —— 修好云端再重跑本项。"
        } else {
            Say ("[3/4] 绑定 -> {0}（目标：{1}）" -f $agent, $T.Label)
            # ROW_COUNT 只统计"被改动的行"：本来就是这个 agent 时会返回 0（假失败）。
            # 所以回读一次实际值来判定，ROW_COUNT 只作为提示。
            $sql = "USE xiaozhi_esp32_server; UPDATE ai_device SET agent_id='$agent' WHERE mac_address='$DeviceId'; SELECT ROW_COUNT(); SELECT agent_id FROM ai_device WHERE mac_address='$DeviceId';"
            $bindOut = Invoke-AitoyMysql $T $sql
            $rows = 0
            $rowsLine = $bindOut | Where-Object { "$_" -match '^\d+$' } | Select-Object -Last 1
            if ($rowsLine) { $rows = [int]$rowsLine }
            $actual = (@($bindOut | Where-Object { "$_" -match "^ag_" }) | Select-Object -Last 1)
            if ("$actual".Trim() -eq $agent) {
                Clear-AitoyCache $T
                Say ("      [OK] 已切换（影响 {0} 行，回读={1}；缓存已清；唤醒一次即生效）" -f $rows, "$actual".Trim())
                if ($null -ne $slot) { Say ("           身份卡：{0}" -f (Format-DollCard $slot)) }
            } else {
                [void]$failed.Add("云端绑定")
                Say ("      [失败] 绑定没生效（影响 {0} 行，回读='{1}'）" -f $rows, "$actual".Trim())
                Say ("             检查这个 MAC 是否在 ai_device 表里：{0}" -f $DeviceId)
            }
        }
    }
} else {
    Say "[3/4] 绑定：小智侧必须在网页里手动换绑 —— https://xiaozhi.me/devices"
    Say ("      设备卡片 -> 操作 -> 更换智能体 -> 选「{0} · {1}」-> 保存 -> 重启娃娃" -f $Role, $Lang)
}
Say ""

# 4) 全套体验卡：按顺序走一遍（唤醒 -> 四个触摸点 -> 音乐点 -> 云端对话）
$voices = [System.IO.File]::ReadAllText("$Root\doll-voice\voices.json", [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$lines = [System.IO.File]::ReadAllText("$Root\doll-voice\$Role\$Lang\lines.json", [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$cfg = $voices.$Role.$Lang
$bgmDir = Join-Path $Root (Join-Path "doll-voice" (Join-Path $Role "bgm"))
$bgmCount = 0
if (Test-Path $bgmDir) { $bgmCount = @(Get-ChildItem -Path $bgmDir -Filter "bgm_*.ogg").Count }

Say "============================================================"
Say ("  全套体验卡：{0} · {1}（{2}）" -f $cfg.wake_display, $Lang, $Role)
if ($null -ne $slot) { Say ("  身份卡：{0}" -f (Format-DollCard $slot)) }
Say "============================================================"
Say "  按 ① -> ② -> ③ -> ④ 走一遍，就是这套玩偶的全部体验。"
Say ""
Say "  ① 唤醒（说这个词）:"
Say ("     说：「{0}」    （设备端显示名：{1}）" -f $cfg.wake, $cfg.wake_display)
Say ("     应听到本地应答: {0}" -f $lines.wake)
Say ""
Say "  ② 摸四个触摸点（本地音频，断网也响）："
Say ("     鼻子 IO3 点一下 : {0}" -f $lines.nose_1)
Say ("     鼻子 IO3 长按   : {0}" -f $lines.nose_long)
Say ("     帽子 IO9        : {0}" -f $lines.hat_1)
Say ("     肚子 IO13 连摸 4 次会换 4 句:")
Say ("       1) {0}" -f $lines.belly_1)
Say ("       2) {0}" -f $lines.belly_2)
Say ("       3) {0}" -f $lines.belly_3)
Say ("       4) {0}" -f $lines.belly_4)
Say ("     脖子 IO14       : {0}" -f $lines.neck_1)
Say ""
if ($bgmCount -gt 0) {
    Say ("  ③ 摸第 5 个点（音乐专用，IO7）：随机播 3 首 BGM 之一（该角色包里有 {0} 首）" -f $bgmCount)
    Say "     摸 10 次看：三首是否都出现／有没有连着播同一首／音量是否压过台词"
    Say "     如果完全不出声：先确认线接在 IO7，且固件 Kconfig 的 BGM 通道不是 0"
} else {
    Say "  ③ 第 5 个点（音乐专用，IO7）：该角色还没放音乐，摸它不出声（行为与以前一致）"
}
Say ""
$dlg = @{
    christmas = @{
        zh = @("讲一个圣诞故事", "我今年想要一个拼图，你觉得呢？", "你叫什么名字？")
        en = @("Tell me a Christmas story.", "I would like a puzzle this year, what do you think?", "What is your name?")
        es = @("Cuéntame un cuento de Navidad.", "Este año quiero un rompecabezas, ¿tú qué crees?", "¿Cómo te llamas?")
    }
    halloween = @{
        zh = @("讲一个万圣节的故事", "万圣节我想要一个南瓜灯，你觉得呢？", "你叫什么名字？")
        en = @("Tell me a Halloween story.", "I would like a jack-o'-lantern this year, what do you think?", "What is your name?")
        es = @("Cuéntame un cuento de Halloween.", "Este año quiero una calabaza iluminada, ¿tú qué crees?", "¿Cómo te llamas?")
    }
}
# 万圣角色别拿圣诞台词去测（那样判"口吻像该角色"会失真）
$family = if ($Role -in @("pumpkin_pillow", "pumpkin_monster", "skeleton")) { "halloween" } else { "christmas" }
Say ("  ④ 云端对话 3 句（{0} 家族；现在云端也是火山音色，应与本地同一把嗓子）:" -f $family)
foreach ($s in $dlg[$family][$Lang]) { Say ("       " + $s) }
Say ""
Say "  判据：①开机日志 OTA server in use 与本线路一致 ②voice pack 10/10（有音乐会多一行 bgm 计数）"
Say "        ③唤醒有本地应答 ④四个触摸点各自出声 ⑤（接了第 5 个点）音乐随机、不连播同一首、无爆音"
Say "        ⑥三轮对话：语言对、口吻像该角色、对话音色 == 本地触摸音色"
Say ""
if ($failed.Count -eq 0) {
    Say "============================================================"
    Say "  [OK] 全部完成 —— 按上面的体验卡 ①->④ 走一遍即可"
    Say "============================================================"
} else {
    Say "============================================================"
    Say ("  [失败] 有步骤没成功：{0}" -f ($failed -join "、"))
    Say ("  日志：{0}" -f $log)
    Say "  常见原因：板子在深睡（敲板子/按 KEY 后重跑）、服务器没起（先跑菜单第 8 项）"
    Say "============================================================"
}
try { Stop-Transcript | Out-Null } catch { }
