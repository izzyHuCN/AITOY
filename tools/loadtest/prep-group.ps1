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
    # 板子 MAC：不写 = 自动识别（唯一实现 tools\find-board-mac.ps1，从 USB 读）。
    # ✗ 这里以前写死 "d0:cf:13:31:64:4c"（旧板）—— 换一块板子以后，下面第 3 步那条 UPDATE
    #   改的是**旧板那一行**，新板一行动都不动（表现是"包烧了、唤醒也对，
    #   但一说话云端不认"）—— 一条假绿比报错更难查。所以改成当场从 USB 认。
    # 认不出来也**不猜**：第 3 步会明说"没认到 MAC、本次不改绑定"，前面刷固件/烧包照常。
    [string]$DeviceId = "",
    # 串口：不写 = 自动识别板子（唯一实现 tools\find-com-port.ps1）；写了就用你给的（显式优先）
    [string]$Port = "",
    [switch]$SkipPack,
    [switch]$PlanOnly,
    # 云端绑定：不传 -Server = 本机自建栈（现状）；传了 = 把绑定写到云服务器
    [string]$Server = "",
    [string]$User = "",
    [string]$KeyPath = "",
    [string]$RemoteRoot = "/opt/xiaozhi"
)

$ErrorActionPreference = "Continue"
if ($Line -ne "console") {
    [Console]::Error.WriteLine("[拒绝] official 是旧线路，未包含当前验收配置；请使用 -Line console 完整角色发布。")
    exit 2
}
# 子进程（build-console.bat / flash-assets.bat / idf.py）输出是 GBK。后台作业没有控制台时
# [Console]::OutputEncoding 不是 936，中文会被解成乱码 —— 2026-10-06 实测：桩件里同一句
# "[OK] 资源包已写入" 变成 "��Դ����д��"，把判成功的中文正则直接打成假失败。
# 判定已改成认 ASCII 哨兵（PACK_FLASHED），这里再把编码显式指一下，让进度也是人话。
try { [Console]::OutputEncoding = if ($PlanOnly) { New-Object Text.UTF8Encoding($false) } else { [Text.Encoding]::GetEncoding(936) } } catch { }
$Root = "C:\AITOY"
$XZ = "$Root\esp-spot\example\xiaozhi_wakeword_up"
$state = "$Root\.flashed-firmware.txt"
$loadtest = Split-Path -Parent $MyInvocation.MyCommand.Path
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

# ---------------------------------------------------------------- 产品档（2026-10-05 起第一项也认它）
#  真源 = tools\touch-profiles.txt（一行一款产品）。以前只有第 15 项认产品档，第 1 项烧的是
#  通用 build-console（四触点 = 生产映射）—— 产品角色（骷髅/扫把/卫兵熊/腊肠犬…）走第 1 项就
#  拿不到"肚子/头/手/脚"那套映射。现在：中文线路 + 该角色有产品档行 = 编/烧
#  build-test-profile.bat <产品tag> 的那份固件（四触点按产品档走），判定见第 [1/4] 步。
#  英文/西语包以前只能走通用 build-console-en（esp-sr 一个固件只认一种唤醒语言，而产品档
#  固件当时只有中文唤醒的）—— 于是四触点退回生产映射，体验卡说的与听到的不一样
#  （用户 2026-10-06 报的就是这个）。
#  2026-10-06 起：build-test-profile.bat 多了第 4 个参数 = 语言（zh|en|es），
#  en/es 出 sdkconfig.console-en-<tag> + build-en-<tag>（只把 4 个 SR 语言键换成 EN
#  multinet，四触点/阈值/摇晃/音量/音乐点/过滤/灯/深睡一字不动）
$script:ProdRows = @()
function Initialize-ProductProfiles {
    $p = Join-Path $Root "tools\touch-profiles.txt"
    $script:ProdRows = @()
    if (-not (Test-Path -LiteralPath $p)) { return }
    foreach ($raw in [System.IO.File]::ReadAllLines($p)) {
        $line = "$raw".Trim()
        if ($line -eq "" -or $line.StartsWith("#")) { continue }
        $c = @($line.Split("|"))
        if ($c.Count -lt 8) { continue }                      # 只收 ≥8 列的数据行（备注及以后可省）
        $script:ProdRows += ,([pscustomobject]@{
            Tag   = $c[0].Trim(); Role = $c[1].Trim(); Lang = $c[2].Trim(); Level = $c[3].Trim()
            Pads  = @($c[4].Trim(), $c[5].Trim(), $c[6].Trim(), $c[7].Trim())
            Bgm   = $(if ($c.Count -gt 9)  { $c[9].Trim() }  else { "" })
            Filter= $(if ($c.Count -gt 10) { $c[10].Trim() } else { "" })
            Led   = $(if ($c.Count -gt 11) { $c[11].Trim() } else { "" })
            Sleep = $(if ($c.Count -gt 12) { $c[12].Trim() } else { "" })
        })
    }
}
function Get-ProductProfile([string]$RoleSlug) {
    # 同角色多行时取**第一行**（cookie_r25 的"备用行 cookie_r25_bgm"排在后面，属于老档对照）
    foreach ($r in $script:ProdRows) { if ($r.Role -ceq $RoleSlug) { return $r } }
    return $null
}
# The normal flash flow and read-only 150-suite validation share this exact resolver.
function Resolve-PrepRolePlan([string]$RoleSlug, [string]$Language) {
    Initialize-ProductProfiles
    $profile = Get-ProductProfile $RoleSlug
    $fwLang = if ($Language -eq 'zh') { 'zh' } else { 'en' }
    $base = if ($fwLang -eq 'zh') { 'console-cn' } else { 'console-en' }
    if ($null -ne $profile) {
        $build = if ($fwLang -eq 'zh') { 'build-' + $profile.Tag } else { 'build-en-' + $profile.Tag }
        $sdk = if ($fwLang -eq 'zh') { 'sdkconfig.console-' + $profile.Tag } else { 'sdkconfig.console-en-' + $profile.Tag }
        $pads = $profile.Pads
        $need = if ($fwLang -eq 'zh') { 'profile-' + $profile.Tag } else { 'profile-en-' + $profile.Tag }
    } else {
        $build = if ($fwLang -eq 'zh') { 'build-console' } else { 'build-console-en' }
        $sdk = if ($fwLang -eq 'zh') { 'sdkconfig.console' } else { 'sdkconfig.console-en' }
        $pads = @('nose', 'hat', 'belly', 'neck')
        $need = $base
    }
    return [pscustomobject][ordered]@{
        role = $RoleSlug; lang = $Language; line = 'console'
        profile = $(if ($null -ne $profile) { $profile.Tag } else { $null })
        firmware_lang = $fwLang; bin = Join-Path $XZ ($build + '\xiaozhi.bin')
        sdk = Join-Path $XZ $sdk; pack = Join-Path $Root ('doll-voice\packs\' + $RoleSlug + '-' + $Language + '-assets.bin')
        agent_code = 'ag_' + $RoleSlug + '_' + $Language
        mapping = [ordered]@{ IO3=$pads[0]; IO9=$pads[1]; IO13=$pads[2]; IO14=$pads[3] }
        build_dir = $build; need_base = $base; need = $need; profile_definition = $profile
    }
}

function Get-PadClipCount([string]$fn) {
    # 与固件/生成器一致的轮播条数：belly 4 / hand·foot·head·nose 2 / hat·neck 1 / off·default 0
    switch ($fn.ToLower()) {
        "belly" { return 4 }
        "hand"  { return 2 }
        "foot"  { return 2 }
        "head"  { return 2 }
        "nose"  { return 2 }
        "hat"   { return 1 }
        "neck"  { return 1 }
        default { return 0 }
    }
}
function Get-ProfilePadsLine($prof) {
    # 与固件开机日志逐字一致的期望行片段（touch-test-verify.ps1 的 A1b 用同一算法）
    $io = @("IO3", "IO9", "IO13", "IO14")
    $parts = @()
    for ($i = 0; $i -lt 4; $i++) {
        $parts += ("{0}={1}({2})" -f $io[$i], $prof.Pads[$i], (Get-PadClipCount $prof.Pads[$i]))
    }
    return ("touch pads ready (profile): " + ($parts -join " "))
}
function Get-MeasuredPadsLine([string]$Text) {
    # 日志里"产品档"那一行（通用固件没有这行；有别的形式 = 生产/测试映射）
    if ([string]::IsNullOrWhiteSpace($Text)) { return "" }
    $m = [regex]::Match($Text, "touch pads ready \(profile\):\s*IO3=\w+\(\d+\)\s*IO9=\w+\(\d+\)\s*IO13=\w+\(\d+\)\s*IO14=\w+\(\d+\)")
    if ($m.Success) { return $m.Value }
    return ""
}
function Test-HalloweenRole([string]$RoleSlug) {
    # 万圣/圣诞家族不问人、不问表 —— 直接看该角色的 BGM 来源（万圣曲在 来源与许可.txt 里带
    # "Halloween"/"Spooky" 字样）。这样以后再加万圣角色，体验卡里的测试台词自动跟着变。
    $p = Join-Path $Root ("doll-voice\{0}\bgm\来源与许可.txt" -f $RoleSlug)
    if (Test-Path -LiteralPath $p) {
        $t = ""
        try { $t = [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8) } catch { }
        if ($t -match "Halloween|Spooky") { return $true }
        if ($t -match "Jingle|Christmas|Navidad|Merry") { return $false }
    }
    return ($RoleSlug -in @("pumpkin_pillow", "pumpkin_monster", "pumpkin_r23", "skeleton", "skeleton_r24", "skeleton_r31", "skeleton_r32", "broom_r35"))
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
$releasePlan = Resolve-PrepRolePlan $Role $Lang
if ($PlanOnly) {
    $releasePlan | Select-Object role,lang,line,profile,firmware_lang,bin,sdk,pack,agent_code,mapping | ConvertTo-Json -Depth 6 -Compress
    exit 0
}

$packPath = $releasePlan.pack
if (-not $SkipPack -and -not (Test-Path -LiteralPath $packPath)) {
    Fail-Usage ("资源包还没打：{0}" -f $packPath) @(
        ("  先生成这个包：powershell -File C:\AITOY\doll-voice\build-all-packs.ps1 -Only {0}-{1}" -f $Role, $Lang),
        "  只想先刷固件 / 改绑定：加 -SkipPack 跳过烧包这一步",
        "  角色名不确定：先跑 tools\list-roles.ps1 看清单")
}

$logDir = "$Root\tools\loadtest\logs"
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$log = Join-Path $logDir ("prep-{0}-{1}-{2}.log" -f $Role, $Lang, (Get-Date -Format "yyyyMMdd-HHmmss"))
try { Start-Transcript -Path $log -Force | Out-Null } catch { }

$failed = New-Object System.Collections.ArrayList

function Say([string]$msg) { Write-Host $msg }

# ---- 串口：-Port 显式优先；不传就自动识别（全项目唯一实现在 tools\find-com-port.ps1）----
#  为什么卡在这儿：下面每一步（清占用 / 抓开机日志 / 烧固件 / 烧资源包）都要串口。
#  认不出就**不猜**：说清怎么办 + 非零退出 —— 别拿一个猜来的口跑 5 分钟再报错。
if ([string]::IsNullOrWhiteSpace($Port)) {
    . "$Root\tools\find-com-port.ps1"       # 点源：只定义函数，不打印、不退出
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

# ---- 板子 MAC：-DeviceId 显式优先；不写 = 当场从 USB 认（唯一实现 tools\find-board-mac.ps1）----
#  和端口一起认：下面第 2 步烧包（要把 MAC 传给 flash-assets.bat）与第 3 步写绑定都要它。
#  两边必须是**同一个** MAC，否则第 3 步回读会对不上。
if ([string]::IsNullOrWhiteSpace($DeviceId)) {
    . "$Root\tools\find-board-mac.ps1"      # 点源：只定义函数，不打印、不退出
    $DeviceId = [string](Find-AitoyBoardMac)
    if ([string]::IsNullOrWhiteSpace($DeviceId)) {
        Say ("  [MAC] 认不出板子 MAC（{0}）" -f $script:AitoyMacWhy)
        Say  "        第 3 步的云端绑定会跳过（不改任何一行），固件与资源包照常烧。"
        Say  "        要指定就加 -DeviceId d0:cf:13:31:64:48"
    } else {
        Say ("  板子 MAC：{0}（自动识别；要指定就加 -DeviceId）" -f $DeviceId)
    }
} else {
    Say ("  板子 MAC：{0}（你指定的）" -f $DeviceId)
}

Say "============================================================"
Say ("  准备一组：{0} / {1}   线路={2}" -f $Role, $Lang, $Line)
Say ("  日志：{0}" -f $log)
Say "============================================================"
Say ""

$needBase = $releasePlan.need_base
$have = if (Test-Path $state) { (Get-Content $state -Raw).Trim() } else { "" }
$needLang = if ($Lang -eq "zh") { "cn" } else { "en" }
$prof = $releasePlan.profile_definition
$profStatePath = "$Root\.flashed-profile.txt"
$profHave = if (Test-Path $profStatePath) { (Get-Content $profStatePath -Raw).Trim() } else { "" }
$profWanted = $null -ne $prof
$profEn = $profWanted -and ($Lang -ne "zh")
$profBuildDir = $releasePlan.build_dir
$need = $releasePlan.need
if ($null -ne $prof) {
    if ($profWanted) {
        Say ("  产品档：{0}（四触点 IO3={1} / IO9={2} / IO13={3} / IO14={4}，档位 {5}）-> 走产品档固件 {6}" -f `
             $prof.Tag, $prof.Pads[0], $prof.Pads[1], $prof.Pads[2], $prof.Pads[3], $prof.Level, $need)
    } else {
        Say ("  产品档：{0} 有登记，但本线路没有产品档固件（只有自建 console 线才有）" -f $prof.Tag)
        Say "          -> 四触点 = 生产映射"
    }
} elseif ($needBase -eq "console-cn") {
    Say "  产品档：该角色没有登记（四触点 = 生产映射：IO3=鼻子 / IO9=帽子 / IO13=肚子 / IO14=脖子）"
}
$slot = @(@(Get-DollSlots) | Where-Object { $_.Role -ceq $Role -and $_.Lang -ieq $Lang })[0]

# 抓一次开机日志（会复位板子）——固件判定的唯一依据，见下面的 [1/4]
function Get-PrepBootLog([string]$tag, [int]$Duration = 25) {
    $free = "$Root\tools\free-serial-port.ps1"
    if (Test-Path -LiteralPath $free) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $free -Port $Port 2>&1 | Out-Null
    }
    $p = Join-Path $Root ("_serial-prep-{0}-{1}.log" -f $tag, (Get-Date -Format "yyyyMMdd-HHmmss"))
    $sm = "$Root\tools\serial-monitor.ps1"
    if (Test-Path -LiteralPath $sm) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $sm -Port $Port -Duration $Duration -Reset -Out $p 2>&1 | Out-Null
    }
    return $p
}

# 真实测量故障与“固件烧录成功”分开报告，避免把映射校验当触点验收。
function Show-PrepTouchFaults($BootFacts) {
    $pads = @([regex]::Matches($BootFacts.Text, 'touch (IO\d+) quarantined') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
    if ($pads.Count -gt 0) {
        Say ('      [警告] 测量超时的触点已隔离：' + ($pads -join ', ') + '；其余触点继续工作。')
        Say '             烧录/映射校验成功不代表全部触点验收通过，需检查该触点的电极/线束/引脚。'
    }
}

# Release behavior must match the accepted revision, not merely the old guard.
$script:PrepWrittenAppSha = ''
function Test-PrepReleaseFirmware([string]$Text) {
    $baseOk = ($Text -match 'local arbitration revision=3:') -and
              ($Text -match 'touch sensitivity: threshold=0\.045\s+milli=45\b') -and
              ($Text -match 'sens level 9') -and ($Text -match 'latest-request')
    if (-not $baseOk) { return $false }
    if ($Text -match 'bgm=hold1s') { return $true }
    # Generic log lacks the product-only suffix: require a fresh verified write.
    if ($profWanted -or $script:PrepWrittenAppSha -eq '') { return $false }
    if ($Text -notmatch 'bgm touch sensitivity: threshold=0\.080') { return $false }
    $header = Join-Path (Split-Path -Parent $releasePlan.bin) 'config\sdkconfig.h'
    if (-not (Test-Path -LiteralPath $header) -or -not (Test-Path -LiteralPath $releasePlan.bin)) { return $false }
    $compiled = [IO.File]::ReadAllLines($header)
    if ($compiled -notcontains '#define CONFIG_ESP_SPOT_BGM_HOLD_MS 1000' -or
        $compiled -notcontains '#define CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL 7') { return $false }
    return (Get-FileHash -LiteralPath $releasePlan.bin -Algorithm SHA256).Hash -eq $script:PrepWrittenAppSha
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
$touchGuardOk = $false
$stateOk = ($have -eq $needBase) -and ($profHave -eq $(if ($profWanted) { $prof.Tag } else { "" }))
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
    Show-PrepTouchFaults $facts
    $touchGuardOk = ($facts.Text -match 'touch fault guard enabled:')
    if (-not $touchGuardOk) {
        Say '      [需重刷] 当前固件缺触摸测量超时恢复/故障隔离，单通道异常可能拖停全部触点'
    }
    # 四触点映射：产品档目标要求日志里那行恰等于产品档的映射；通用固件目标要求**没有**那行
    # （板子若还带着某款产品档的映射，哪怕语言/线路都对，也得重刷成通用固件）。
    $padsMeasured = Get-MeasuredPadsLine $facts.Text
    $padsExpected = if ($profWanted) { Get-ProfilePadsLine $prof } else { "" }
    $padsOk = $true
    if ($profWanted) {
        $padsOk = ($padsMeasured -ne "") -and ($padsMeasured -eq $padsExpected)
        if ($padsMeasured -ne "") {
            Say ("      板上四触点（实测）：{0}" -f $padsMeasured)
            if (-not $padsOk) { Say ("      产品档要求：      {0}" -f $padsExpected) }
        } elseif ($measured) {
            Say "      板上四触点（实测）：日志里没有产品档那行（板子现在是通用固件）"
        }
    } elseif ($padsMeasured -ne "") {
        Say ("      板上四触点（实测）：{0}   <- 这是别的产品档的映射，与通用固件目标不符" -f $padsMeasured)
    }
} else {
    Say ("      [提示] 未能实测固件状态（{0}），按记录值 {1} 继续" -f $facts.NotFound, $(if ($have -ne "") { $have } else { "（空）" }))
    Say "             板子不在 / 深睡 / 串口被占都会这样；菜单第 13 项 -> 1 可做端口体检。"
}

if ($measured) {
    if ($langOk -and $lineOk -and $stateOk -and $padsOk -and $touchGuardOk -and (Test-PrepReleaseFirmware $facts.Text)) {
        Say ("      [OK] 实测 = {0}（线路 {1} OK、语言 {2} OK、四触点映射 OK、故障隔离 OK、状态文件 {3} OK）-> 跳过固件重刷" -f $need, $Line, $needLang, $have)
        Say "           依据：实测启动日志（不是 .flashed-firmware.txt）"
    } elseif (-not $langOk) {
        Say ("      [需重刷] 实测固件唤醒语言 = {0}，本项要 {1}（{2}）" -f $(if ($fwMeasured -ne "") { $fwMeasured } else { "测不到" }), $needLang, $need)
    } elseif (-not $lineOk) {
        Say ("      [需重刷] 实测线路 = {0}，本项要 {1}（{2}）" -f (Format-DollLineName $facts.Line), $Line, $need)
    } elseif (-not $padsOk) {
        Say ("      [需重刷] 四触点映射与目标不符（要 {0}）" -f $need)
    } elseif (-not $touchGuardOk) {
        Say '      [需重刷] 语言和映射一致，但当前固件没有触摸故障隔离修复'
    } else {
        Say ("      [需重刷] 实测与所需固件一致，但状态文件记的是「{0}」（要 {1}）—— 这条记录不可信，按本项重刷一次并改成实测值" -f $have, $needBase)
    }
} else {
    if (-not $stateOk) {
        Say ("      [需重刷] 没能实测，且状态文件记的是「{0}」（要 {1}）" -f $have, $needBase)
    } else {
        Say ("      [跳过重刷] 没能实测，状态文件记录与所需一致：{0}" -f $have)
    }
}
$needReflash = $true # No measured release evidence: never trust the cross-board state file alone.
if ($measured) { $needReflash = -not ($langOk -and $lineOk -and $stateOk -and $padsOk -and $touchGuardOk -and (Test-PrepReleaseFirmware $facts.Text)) }

if ($needReflash) {
    Say ("[1/4] 烧固件 -> {0}" -f $need)
    Say "      [提示] 要编译 + 烧录，约 3~5 分钟；下面只滚动关键行（编译细节省略）。"
    Say "         期间板子会自己重启一次，属正常。"
    Say "         烧完固件必须再烧资源包（本项第 2 步会自动做），否则第 5 个触摸点/触摸语音会丢。"
    $fwLines = New-Object System.Collections.ArrayList
    $fwFilter = 'Compiling|Linking|Writing at|Hash of data verified|Leaving|\[OK\]|\[ERROR\]|error:|FAILED|Successfully created'
    function Invoke-Fw([string]$cmdLine) {
        & cmd /c $cmdLine 2>&1 | ForEach-Object {
            $l = "$_"
            [void]$fwLines.Add($l)
            if ($l -match $fwFilter) { Say ("      | " + $l) }
        }
    }
    if ($need -like "profile-*") {
        # 产品档固件：build-test-profile.bat <tag> flash [COMx] [zh|en] —— 它自己读
        # touch-profiles.txt 生成 sdkconfig.console[-en]-<tag> 再编 + 烧（自检 11 条，
        # 缺一条非零退出）。en/es 只把 4 个 SR 语言键换成 EN multinet，映射一字不动。
        $fwLangArg = if ($profEn) { " en" } else { "" }
        Invoke-Fw ("`"{0}\build-test-profile.bat`" {1} flash {2}{3}" -f $Root, $prof.Tag, $Port, $fwLangArg)
    } else {
        switch ($need) {
            "console-cn"  { Invoke-Fw "`"$Root\build-console.bat`" cn flash $Port" }
            "console-en"  { Invoke-Fw "`"$Root\build-console.bat`" en flash $Port" }
            "official-cn" { Invoke-Fw "`"$Root\flash-idf55.bat`" `"$XZ`" $Port" }
            "official-en" { Invoke-Fw "`"$Root\build-lang-en.bat`" flash $Port" }
        }
    }
    $fwCode = $LASTEXITCODE
    $writeStamp = [regex]::Match(($fwLines -join "`n"), '\[OK\]\s+APP_FLASHED\s+ota_[01]\s+SHA256=([0-9A-Fa-f]{64})')
    $fwOk = ($fwCode -eq 0) -and $writeStamp.Success
    if ($fwOk) { $script:PrepWrittenAppSha = $writeStamp.Groups[1].Value }
    if ($fwOk) {
        # 状态文件只在"实测确认"之后才写：刷完再抓一次日志，确认线路与唤醒语言都对得上。
        # （避免再出现"文件说 en、板子实际 cn"这种假记录）
        Say "      [提示] 固件刷完，再抓一次日志实测确认（约 25 秒）…"
        $probe2 = Get-PrepBootLog "verify" -Duration 45
        $facts2 = Get-DollBootFacts -Path $probe2
        $confLang = ""
        $confLine = ""
        $confPads = ""
        $confOk = $false
        if ($facts2.Ok) {
            Show-PrepTouchFaults $facts2
            $confLang = Get-MeasuredFwLang $facts2
            $confLine = $facts2.Line
            $confPads = Get-MeasuredPadsLine $facts2.Text
            $confPadsOk = if ($profWanted) { $confPads -eq (Get-ProfilePadsLine $prof) } else { $confPads -eq "" }
            $confOk = ($confLang -eq $needLang) -and ($confLine -eq $Line) -and $confPadsOk -and ($facts2.Text -match 'touch fault guard enabled:') -and (Test-PrepReleaseFirmware $facts2.Text)
        }
        if ($confOk) {
            Set-Content -Path $state -Value $needBase -Encoding ASCII
            Set-Content -Path $profStatePath -Value $(if ($profWanted) { $prof.Tag } else { "" }) -Encoding ASCII
            Say ("      [OK] 固件已刷并实测确认：{0}（日志：{1}）" -f $need, $probe2)
            if ($profWanted) { Say ("           四触点实测 = {0}" -f $confPads) }
        } else {
            [void]$failed.Add("固件实测确认")
            Say ("      [失败] 固件刷了，但没能实测确认（实测语言=「{0}」，线路=「{1}」，四触点=「{2}」；日志：{3}）" -f `
                $(if ($confLang -ne "") { $confLang } else { "测不到" }), $(if ($confLine -ne "") { $confLine } else { "测不到" }), `
                $(if ($confPads -ne "") { $confPads } else { "无（通用固件）" }), $probe2)
            Say "             因此不改状态文件 —— 下次会再刷一遍。"
            Say "             常见原因：板子在深睡没重启成功（敲一下板子 / 按 KEY 后重跑本项）。"
        }
    } else {
        [void]$failed.Add("固件烧录")
        # 保护闸优先：build-test-profile.bat 认出"受保护台架板"会直接 [拒绝] 且根本不构建，
        # 这时再讲"板子在深睡"是误导（2026-10-06 骷髅怪那次就是这么被带偏的）。
        $gateHit = ($fwLines | Where-Object { $_ -match "AITOY_ALLOW_PROTECTED" } | Select-Object -First 1)
        if ($gateHit) {
            Say "      [失败] 固件没烧：被保护闸拦下了（不是板子深睡）。脚本原话："
            Say ("             " + $gateHit.Trim())
            Say "             这块是受保护的台架板；确实要烧它，先 set `"AITOY_ALLOW_PROTECTED=1`" 再重跑本项。"
        } else {
            Say "      [失败] 固件烧录没成功 —— 看上面带 [ERROR] 的行；多半是板子在深睡："
            Say "             敲板子 / 按 KEY / 拔插电池唤醒它，关掉串口监视窗口，再重跑本项。"
        }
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
$fwBin = $releasePlan.bin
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

# Do not continue with resource/binding writes after a real app failure or gate refusal.
if ($failed.Contains("固件烧录")) {
    Say "[失败] 应用烧录未完成，本次停止；未写资源包、未修改绑定。"
    try { Stop-Transcript | Out-Null } catch { }
    exit 1
}

# 2) voice pack for this role/lang
#     flash-assets.bat 烧完包会**自动**把云端绑定切到 ag_<角色>_<语言>（本地身份与云端
#    人设必须同源）。下面第 3 步再核对一遍，纯属"回读确认"，重复写一次不会有害。
if (-not $SkipPack) {
    Say ("[2/4] 烧资源包 -> {0}/{1}（约 1 分钟，会看到写入百分比；烧完自动切云端绑定）" -f $Role, $Lang)
    # 第 4 个参数 = 板子 MAC：本脚本已经认好了就显式传下去，
    # 别让下游重认一次（两边必须是同一个 MAC，否则第 3 步回读会对不上）。
    $pkMac = if ([string]::IsNullOrWhiteSpace($DeviceId)) { "" } else { " " + $DeviceId }
    $pkOut = & cmd /c "`"$Root\flash-assets.bat`" $Role $Lang $Port$pkMac 2>&1"
    $pkCode = $LASTEXITCODE
    $pkLines = @($pkOut | ForEach-Object { "$_" })
    foreach ($l in ($pkLines | Select-Object -Last 12)) { Say ("      | " + $l) }
    $pkOk = ($pkCode -eq 0) -and (($pkLines -join "`n") -match "\[OK\]\s*(资源包已写入|PACK_FLASHED)")
    if ($pkOk) { Say "      [OK] 资源包已烧（含唤醒词与本套 16 段触摸语音）" }
    else { [void]$failed.Add("资源包烧录"); Say ("      [失败] 资源包烧录没成功（exit {0}）" -f $pkCode) }
} else {
    Say "[2/4] -SkipPack：不再烧包"
}
Say ""

# Language can only be inferred reliably after the matching resource pack is loaded.
# Recheck the complete pair before binding, including the new wake threshold.
if ($failed.Contains("固件实测确认") -or (-not $SkipPack -and $pkOk)) {
    $finalProbe = Get-PrepBootLog "complete" -Duration 45
    $finalFacts = Get-DollBootFacts -Path $finalProbe
    $finalPads = Get-MeasuredPadsLine $finalFacts.Text
    $finalPadsOk = if ($profWanted) { $finalPads -eq (Get-ProfilePadsLine $prof) } else { $finalPads -eq "" }
    $finalOk = $finalFacts.Ok -and ((Get-MeasuredFwLang $finalFacts) -eq $needLang) -and
               ($finalFacts.Line -eq $Line) -and $finalPadsOk -and
               (Test-PrepReleaseFirmware $finalFacts.Text) -and
               ($finalFacts.Text -match 'touch fault guard enabled:')
    if ($finalOk) {
        [void]$failed.Remove("固件实测确认")
        Set-Content -Path $state -Value $needBase -Encoding ASCII
        Set-Content -Path $profStatePath -Value $(if ($profWanted) { $prof.Tag } else { "" }) -Encoding ASCII
        Show-PrepTouchFaults $finalFacts
        Say ('      [OK] 固件已实测符合完整角色配置；应用与资源配对通过：' + $finalProbe)
    } elseif (-not $failed.Contains("固件实测确认")) {
        [void]$failed.Add("固件实测确认")
        Say ('      [失败] 完整固件与资源配对启动未通过：' + $finalProbe)
    }
}

# 3) agent binding —— 只有前面都成功才动云端。
# 否则会留下"设备还是上一套、云端已换成新一套"的错配（听感上就是两副嗓子 / 干脆没反应）。
$agent = "ag_{0}_{1}" -f $Role, $Lang
if ($Line -eq "console") {
    if ($failed.Count -gt 0) {
        Say ("[3/4] 跳过绑定（前面有步骤失败：{0}）" -f ($failed -join "、"))
        Say "      云端仍是上一组 —— 这样设备与云端不会错配。修好前面再重跑，或手动执行："
        Say ("      UPDATE ai_device SET agent_id='{0}' WHERE mac_address='{1}';" -f $agent, $DeviceId)
    } elseif ([string]::IsNullOrWhiteSpace($DeviceId)) {
        Say "[3/4] 跳过绑定：没认到板子 MAC（认不到就别猜，免得改错行）"
        Say "      显式指定再重跑：-DeviceId d0:cf:13:31:64:48（资源包不用再烧，可加 -SkipPack）"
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
                if ($rows -eq 0 -and "$actual".Trim() -eq "") {
                    Say ("             ai_device 里没有 MAC={0} 这一行（影响 0 行、回读为空）：" -f $DeviceId)
                    Say  "             新板要先上电联网跑一次，云端才会自动给它建行；建完重跑本项即可。"
                } else {
                    Say ("             检查这个 MAC 是否在 ai_device 表里：{0}" -f $DeviceId)
                }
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
if ($null -ne $prof) {
    # 按**本产品的产品档**报触点（2026-10-05 起；以前这里写死 santa 的映射，别的产品对不上）
    $padNames = @{ belly = "肚子"; hand = "手"; foot = "脚"; head = "头"; nose = "鼻子"; hat = "帽子"; neck = "脖子"; off = "关" }
    $padIos = @("IO3", "IO9", "IO13", "IO14")
    for ($i = 0; $i -lt 4; $i++) {
        $fn = $prof.Pads[$i]
        $label = if ($padNames.ContainsKey($fn.ToLower())) { $padNames[$fn.ToLower()] } else { $fn }
        switch ($fn.ToLower()) {
            "belly" { Say ("     {0} {1} 连摸 4 次会换 4 句:" -f $label, $padIos[$i])
                      Say ("       1) {0}" -f $lines.belly_1); Say ("       2) {0}" -f $lines.belly_2)
                      Say ("       3) {0}" -f $lines.belly_3); Say ("       4) {0}" -f $lines.belly_4) }
            "hand"  { Say ("     {0} {1}（两条轮播）:" -f $label, $padIos[$i])
                      Say ("       1) {0}" -f $lines.hand_1);  Say ("       2) {0}" -f $lines.hand_2) }
            "foot"  { Say ("     {0} {1}（两条轮播）:" -f $label, $padIos[$i])
                      Say ("       1) {0}" -f $lines.foot_1);  Say ("       2) {0}" -f $lines.foot_2) }
            "head"  { Say ("     {0} {1}（两条轮播）:" -f $label, $padIos[$i])
                      Say ("       1) {0}" -f $lines.head_1);  Say ("       2) {0}" -f $lines.head_2) }
            "nose"  { Say ("     {0} {1} 点一下: {2}" -f $label, $padIos[$i], $lines.nose_1)
                      Say ("     {0} {1} 长按  : {2}" -f $label, $padIos[$i], $lines.nose_long) }
            "hat"   { Say ("     {0} {1}        : {2}" -f $label, $padIos[$i], $lines.hat_1) }
            "neck"  { Say ("     {0} {1}        : {2}" -f $label, $padIos[$i], $lines.neck_1) }
            default { Say ("     {0} {1}        : （本产品这一路是关的，摸它不出声）" -f $label, $padIos[$i]) }
        }
    }
    Say ("     [产品档 {0}；改映射见 tools\touch-profiles.txt]" -f $prof.Tag)
} else {
    Say ("     鼻子 IO3 点一下 : {0}" -f $lines.nose_1)
    Say ("     鼻子 IO3 长按   : {0}" -f $lines.nose_long)
    Say ("     帽子 IO9        : {0}" -f $lines.hat_1)
    Say ("     肚子 IO13 连摸 4 次会换 4 句:")
    Say ("       1) {0}" -f $lines.belly_1)
    Say ("       2) {0}" -f $lines.belly_2)
    Say ("       3) {0}" -f $lines.belly_3)
    Say ("       4) {0}" -f $lines.belly_4)
    Say ("     脖子 IO14       : {0}" -f $lines.neck_1)
}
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
# 万圣角色别拿圣诞台词去测（那样判"口吻像该角色"会失真）。
# 2026-10-05 起不问人、不看 slug 名单 —— 直接看该角色 BGM 的来源文件（万圣曲带
# Halloween/Spooky 字样）：新加的骷髅/扫把自动归万圣，不用回来改这里。
$family = if (Test-HalloweenRole $Role) { "halloween" } else { "christmas" }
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

if ($failed.Count -gt 0) { exit 1 }
exit 0
