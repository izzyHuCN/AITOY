# ===================================================================
#  玩偶触摸测试 · 自动验收（测试菜单第 16 项）
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\touch-test-verify.ps1
#     ... -Port COM7              显式指定串口（不写 = 自动识别板子）
#     ... -BootSeconds 25         开机日志窗口（默认 25 秒，会复位板子）
#     ... -ActionSeconds 90       动作窗口（默认 90 秒，不再复位板子）
#     ... -Role santa_r05 -Lang zh 要验收的那一套（默认 = 产品档记录；都没写时按 santa·zh 判）
#     ... -SkipDocker             不查云端（本机没起 Docker 时用）
#     ... -Quiet                  抓串口时不实时刷屏（日志照样写文件）
#
#  它做什么：把菜单第 15 项那份"靠人肉对日志"的验收，变成一键跑完的所有判据 ——
#     A0   云端绑定回读（SQL 只读；**不看身份卡**，身份卡是静态拼的）
#     A1a  开机日志：资源包完整度（16/16 clips + 3 bgm）
#     A1b  开机日志：这确实是**本次产品档**的固件（期望映射那一行，逐字比）：
#          产品档 = _tmp\touch-profile.txt（菜单第 15 项写的：产品tag/角色/语言/档位/四个触点），
#          它的真源是 tools\touch-profiles.txt。期望串形如
#              touch pads ready (profile): IO3=belly(4) IO9=head(2) IO13=hand(2) IO14=foot(2)
#          （老 build-test 的**测试映射** = nose/hat/hand/foot：只有四触点与它逐字相同的档
#           才认那两行 TOUCH TEST MAPPING / touch pads ready (test mapping)。santa 档自
#           2026-10-03 起 = belly/hat/hand/foot，不再走这条兼容。）
#     A1d  阈值一致（2026-09-29 晚改：按**数值**比，不再按档位号）：
#          期望阈值 = 菜单第 15 项写在 _tmp\touch-level.txt 的 threshold（真源
#          tools\touch-levels.txt；自定义档是用户当场填的那个数，不在表里），
#          实测阈值 = 开机日志 "touch sensitivity: threshold=...: <x>" 同一行末尾的数值
#          （%.3f，写死了的编译期真值），|期望 - 实测| <= 0.001 才算过。
#          为什么按数值：自定义档根本没有档位号可比（tag=custom 不在表里），按号比会误判；
#          数值还有一个额外好处 —— 0.050 与 0.06 这种"看着差不多"的差异也能判出来。
#          另外把开机日志里那行 "motion desense: ..."（7 个摇晃旋钮）抄进验收记录，
#          以及第 1 层播放音量：期望值取 _tmp\touch-level.txt 的 volume=（第 15 项写的，
#          真源 = 该档 sdkconfig 的 CONFIG_ESP_SPOT_OUTPUT_VOLUME），实测值取开机日志的
#          "audio volume:" 那行。两者都只记录、**不参与 PASS/FAIL**（判 PASS/FAIL 的
#          只有 A1d 的**阈值数值**，容差 0.001）。
#          方便以后核对"摇晃到底烧的是哪套参数"，但它不参与 PASS/FAIL。
#          并把开机日志里 "audio volume: 100 / 100 (codec gain ...) volume default=100 pin=1"
#          那行抄进验收记录 —— 它是三层音量旋钮里的**第 1 层**（0~100 的实测播放
#          音量），同样只记录、不参与 PASS/FAIL（loud 档就靠它核对"是不是真拉满了"）。
#     A1c  开机日志：板子身份与线路（CustomWakeWord 回查 voices.json + OTA server in use）
#     A1e  灯环/状态灯（第 12 列 led）：非空 → 开机映射行必须有 ", led=IO<n> x<n>" 后缀
#          （与 config.h 的 DOLL_LED_TAG 一字不差）；缺省 → 反过来不许出现 ", led=IO"
#     A1f  深睡（第 13 列 sleep）：写 <n> → 开机日志要有 "Deep sleep timer enabled,
#          timeout=<n>s"（唤醒词叫不醒；摇/敲/按 KEY 唤醒）；off → 要有
#          "Deep sleep disabled (CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0)"；空 → 不查
#     A2   唤醒（Wake word detected -> play wake.ogg -> 方案B 上行静音窗 >= wake.ogg 时长）
#     A3a..A3e 四个触点（**按产品档**生成，不再写死 hand/foot）：
#          IO13 / IO14 / IO3 / IO9 各一条，功能名与 clip 从产品档 + config.h 的
#          DOLL_PAD_FN_* 表推出来；轮播触点要求见到前 min(条数,2) 条
#          （nose 短按 + 长按拆成两条）。
#     A3f  IO7 音乐点 -> bgm pad + bgm_N
#     A4   摇晃（IMU push/shake -> 上行唤醒 -> play wake.ogg；2026-10-03 起摇一摇也算唤醒；不播手势专属语音）
#     A5   云端对话（串口 >> ASR / << 回复 + docker [aitoy] 同源后期已装配 voice=<本套音色>）
#     A6   反向项：本地台词**不应**逐字出现在云端 ASR 里（方案B 生效的判据）
#
#  每条都把**原始日志行**打出来当证据（不是只给结论）；有 FAIL 时给常见原因。
#  验收记录写到 C:\AITOY\christmas-assets\touch-test-verify-<时间戳>.md。
#
#     powershell ... -LevelFile C:\AITOY\_tmp\touch-level.txt   指定"本次档位"记录
#          （默认就是这个路径，由菜单第 15 项写；不写档位文件 = 按默认档 v1b 判定并说明）
#     powershell ... -ProfileFile C:\AITOY\_tmp\touch-profile.txt 指定"本次产品档"记录
#          （默认就是这个路径，由菜单第 15 项写；不写 = 按默认 santa 产品档判定并说明）
#
#  退出码：0 = 全部 PASS；1 = 有 FAIL；2 = 无 FAIL 但有条目没观察到；3 = 串口认不到 / 打不开
#  本文件只"看"：抓串口、读日志、SELECT 数据库 —— 不烧录、不改绑定、不写设备。
#  没验到的一律写"未观察到"，不猜、不编。
# ===================================================================
param(
    [string]$Port = "",
    [int]$BootSeconds = 25,
    [int]$ActionSeconds = 90,
    [int]$LeadSeconds = 10,
    [string]$Role = "santa_r05",
    [string]$Lang = "zh",
    # 板子 MAC：不写 = 自动识别（唯一实现 tools\find-board-mac.ps1，从 USB 读）。
    # ✗ 这里以前写死 "d0:cf:13:31:64:4c"（旧板）：换板子以后 A0 回读的是**旧板那一行**，
    #   新板明明没绑也会显示 [PASS] —— 一条假绿的验收比报错更危险。
    [string]$DeviceId = "",
    # 本次档位从哪读（菜单第 15 项写的那个文件）。给了 '-LevelFile ""' 就是"没记录"。
    [string]$LevelFile = "C:\AITOY\_tmp\touch-level.txt",
    [string]$LevelTable = "C:\AITOY\tools\touch-levels.txt",
    # 本次**产品档**从哪读（菜单第 15 项写的那份）：产品tag / 角色 / 语言 / 档位 / 四个触点。
    # 第 16 项的**期望映射**与角色/语言从它来（A1b/A3 不再写死 hand/foot）。
    [string]$ProfileFile = "C:\AITOY\_tmp\touch-profile.txt",
    [string]$ProfileTable = "C:\AITOY\tools\touch-profiles.txt",
    [string]$Root = "C:\AITOY",
    [string]$OutDir = "",
    [switch]$SkipDocker,
    [switch]$NoReset,
    [string]$BootLog = "",
    [string]$ActionLog = "",
    [switch]$Quiet,
    [switch]$NoReport
)

$ErrorActionPreference = "Continue"
. (Join-Path $Root "tools\doll-identity.ps1")

if ([string]::IsNullOrWhiteSpace($OutDir)) { $OutDir = Join-Path $Root "christmas-assets" }
$Stamp  = Get-Date -Format "yyyyMMdd-HHmmss"
$Bar    = "============================================================"
$Bar2   = "------------------------------------------------------------"
$UpWake = ("{0}up" -f [char]0x0489)   # 上行唤醒占位词（BOOT 键 / 摇晃），见 board kUplinkWakeWord
$Slot   = ("{0}-{1}" -f $Role, $Lang)
$Agent  = ("ag_{0}_{1}" -f $Role, $Lang)

$script:Checks = New-Object System.Collections.ArrayList
$script:Fail   = $false

function Say([string]$m) { Write-Host $m }
function Add-Check {
    param([string]$Id, [string]$Name, [string]$State, $Evidence = @(), [string]$Why = "")
    [void]$script:Checks.Add([pscustomobject]@{ Id = $Id; Name = $Name; State = $State; Evidence = @($Evidence); Why = $Why })
    if ($State -eq "FAIL") { $script:Fail = $true }
}
function Format-State([string]$s) {
    switch ($s) {
        "PASS" { return "[PASS]" }
        "FAIL" { return "[FAIL]" }
        default { return "[未观察到]" }
    }
}
function Read-LogText([string]$p) {
    if ([string]::IsNullOrWhiteSpace($p)) { return "" }
    if (-not (Test-Path -LiteralPath $p)) { return "" }
    try { return [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8) } catch { return "" }
}
# 逐行匹配，返回**整行原文**（当证据用；不是只返回命中的那几个字）
function Get-MatchedLines {
    param([string]$Text, [string]$Pattern)
    $out = New-Object System.Collections.ArrayList
    if ([string]::IsNullOrEmpty($Text)) { return @() }
    foreach ($ln in ($Text -split "\r?\n")) {
        if ($ln -match $Pattern) { [void]$out.Add($ln.Trim()) }
    }
    return @($out)
}
# 逐行匹配，返回捕获组（默认第 1 组）
function Get-Captured {
    param([string]$Text, [string]$Pattern, [int]$Group = 1)
    $out = New-Object System.Collections.ArrayList
    if ([string]::IsNullOrEmpty($Text)) { return @() }
    foreach ($ln in ($Text -split "\r?\n")) {
        $m = [regex]::Match($ln, $Pattern)
        if ($m.Success) { [void]$out.Add($m.Groups[$Group].Value.Trim()) }
    }
    return @($out)
}
function Test-LinePattern {
    param([string]$Text, [string]$Pattern)
    if ([string]::IsNullOrEmpty($Text)) { return $false }
    foreach ($ln in ($Text -split "\r?\n")) { if ($ln -match $Pattern) { return $true } }
    return $false
}

# ---- 方案B：本地音频播放期间的"上行静音窗"（成对：playing->muted / finished->resumed）----
function Get-MuteWindows([string]$Text) {
    $ev = New-Object System.Collections.ArrayList
    foreach ($ln in ($Text -split "\r?\n")) {
        $m = [regex]::Match($ln, '^\s*[IWEDV]\s*\((\d+)\).*?local clip (playing|finished) -> upstream (muted|resumed)')
        if ($m.Success) { [void]$ev.Add([pscustomobject]@{ Ms = [int]$m.Groups[1].Value; State = $m.Groups[2].Value }) }
    }
    $win = New-Object System.Collections.ArrayList
    $open = $null
    foreach ($e in $ev) {
        if ($e.State -eq "playing") { $open = $e.Ms; continue }
        if ($e.State -eq "finished" -and $null -ne $open) {
            [void]$win.Add([pscustomobject]@{
                StartMs = $open; EndMs = $e.Ms
                Seconds = [math]::Round(($e.Ms - $open) / 1000.0, 2)
            })
            $open = $null
        }
    }
    return @($win)
}
# 片段的期望总时长（秒）：从 christmas-assets\clip-audit-final.csv 取；取不到返回 -1（就不判时长）
function Get-ClipSeconds([string]$SlotName, [string]$Clip) {
    $p = Join-Path $OutDir "clip-audit-final.csv"
    if (-not (Test-Path -LiteralPath $p)) { return -1.0 }
    try {
        foreach ($r in @(Import-Csv -LiteralPath $p -Encoding UTF8)) {
            if (([string]$r.'槽位').Trim() -eq $SlotName -and ([string]$r.'片段').Trim() -eq $Clip) {
                $v = 0.0
                if ([double]::TryParse(([string]$r.'总时长'), [ref]$v)) { return $v }
            }
        }
    } catch { }
    return -1.0
}
# 只留落在 [From,To] 里的 docker 行（行首是 YYMMDD HH:MM:SS，容器与本机同一时钟）
function Get-DockerWindowLines {
    param([string]$Text, [datetime]$From, [datetime]$To)
    $out = New-Object System.Collections.ArrayList
    if ([string]::IsNullOrEmpty($Text)) { return @() }
    foreach ($ln in ($Text -split "\r?\n")) {
        $m = [regex]::Match($ln, '^(\d{2})(\d{2})(\d{2}) (\d{2}):(\d{2}):(\d{2})')
        if (-not $m.Success) { continue }
        try {
            $t = Get-Date -Year (2000 + [int]$m.Groups[1].Value) -Month ([int]$m.Groups[2].Value) -Day ([int]$m.Groups[3].Value) -Hour ([int]$m.Groups[4].Value) -Minute ([int]$m.Groups[5].Value) -Second ([int]$m.Groups[6].Value)
        } catch { continue }
        if ($t -ge $From -and $t -le $To) { [void]$out.Add($ln) }
    }
    return @($out)
}
# 报告里用的短格式：把结论行打出来
function Show-Check([pscustomobject]$c) {
    Say ""
    Say ("  " + (Format-State $c.State) + "  " + $c.Id + "  " + $c.Name)
    foreach ($e in $c.Evidence) { Say ("        " + $e) }
    if ($c.Why) { Say ("        -> " + $c.Why) }
}

Say ""
Say $Bar
Say ("  玩偶触摸测试 · 自动验收      {0}" -f $Slot)
Say $Bar
# ===================================================================
#  本次**产品档**：菜单第 15 项写在 _tmp\touch-profile.txt 里（真源 tools\touch-profiles.txt）。
#  第 16 项的**期望映射**与角色/语言从它来：
#    A1b  期望那一行 = "touch pads ready (profile): IO3=x(n) IO9=x(n) IO13=x(n) IO14=x(n)"
#    A3   四个触点答哪几条 clip = 产品档的功能名 -> config.h 的 DOLL_PAD_FN_* 表
#  没有这个文件 = 第 15 项还没选过产品档：按默认 santa 产品档判定，并且明说。
# ===================================================================
$Pf = @{ Tag = ""; Role = ""; Lang = ""; Level = ""; Io3 = ""; Io9 = ""; Io13 = ""; Io14 = ""; Led = ""; Sleep = ""; Src = ""; Default = $false }
# ---- 真源表（tools\touch-profiles.txt）：产品tag -> 角色/语言/档位/四个触点 ----
$profRows = New-Object System.Collections.ArrayList
if (Test-Path -LiteralPath $ProfileTable) {
    foreach ($ln in [System.IO.File]::ReadAllLines($ProfileTable)) {
        $l = $ln.Trim()
        if ($l -eq "" -or $l.StartsWith("#")) { continue }
        $f = $l -split "\|"
        if ($f.Count -lt 9) { continue }
        if ($f[0].Trim() -eq "product_tag") { continue }
        [void]$profRows.Add([pscustomobject]@{
            Tag = $f[0].Trim(); Role = $f[1].Trim(); Lang = $f[2].Trim(); Level = $f[3].Trim()
            Io3 = $f[4].Trim(); Io9 = $f[5].Trim(); Io13 = $f[6].Trim(); Io14 = $f[7].Trim()
            Led = $(if ($f.Count -ge 12) { $f[11].Trim() } else { "" })
            Sleep = $(if ($f.Count -ge 13) { $f[12].Trim() } else { "" })
        })
    }
}
function Use-ProfileRow($r) {
    $script:Pf.Tag = $r.Tag; $script:Pf.Role = $r.Role; $script:Pf.Lang = $r.Lang; $script:Pf.Level = $r.Level
    $script:Pf.Io3 = $r.Io3; $script:Pf.Io9 = $r.Io9; $script:Pf.Io13 = $r.Io13; $script:Pf.Io14 = $r.Io14
    $script:Pf.Led = $r.Led
    $script:Pf.Sleep = $r.Sleep
}
$profFromFile = $false
if ($ProfileFile -and (Test-Path -LiteralPath $ProfileFile)) {
    foreach ($ln in [System.IO.File]::ReadAllLines($ProfileFile)) {
        $l = $ln.Trim()
        if ($l -eq "" -or $l.StartsWith("#")) { continue }
        $i = $l.IndexOf("=")
        if ($i -le 0) { continue }
        $k = $l.Substring(0, $i).Trim().ToLower(); $v = $l.Substring($i + 1).Trim()
        switch ($k) {
            "product_tag" { $Pf.Tag = $v }
            "role"        { $Pf.Role = $v }
            "lang"        { $Pf.Lang = $v }
            "level_tag"   { $Pf.Level = $v }
            "io3"         { $Pf.Io3 = $v }
            "io9"         { $Pf.Io9 = $v }
            "io13"        { $Pf.Io13 = $v }
            "io14"        { $Pf.Io14 = $v }
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($Pf.Tag)) { $profFromFile = $true; $Pf.Src = $ProfileFile }
    # 第 12 列 led / 第 13 列 sleep 不在菜单写的 _tmp\touch-profile.txt 里 —— 按 tag 从真源表补上
    if ([string]::IsNullOrWhiteSpace($Pf.Led) -or [string]::IsNullOrWhiteSpace($Pf.Sleep)) {
        foreach ($r in $profRows) {
            if ($r.Tag -eq $Pf.Tag) {
                if ([string]::IsNullOrWhiteSpace($Pf.Led)) { $Pf.Led = $r.Led }
                if ([string]::IsNullOrWhiteSpace($Pf.Sleep)) { $Pf.Sleep = $r.Sleep }
                break
            }
        }
    }
}
if (-not $profFromFile) {
    # 没有记录 / 记录不可用 -> 从真源表里按"要验收的那一套（角色+语言）"找那一行；找不到用 santa。
    $Pf.Default = $true
    $hit = $null
    foreach ($r in $profRows) { if ($r.Role -eq $Role -and $r.Lang -eq $Lang) { $hit = $r; break } }
    if ($null -eq $hit) { foreach ($r in $profRows) { if ($r.Tag -eq "santa") { $hit = $r; break } } }
    if ($null -ne $hit) {
        Use-ProfileRow $hit
        $Pf.Src = "（没有 $ProfileFile -> 按真源表里的产品档 $($hit.Tag) 判定）"
    } else {
        $Pf.Src = "（没有 $ProfileFile，真源表 $ProfileTable 也读不到 -> 按默认 santa 档判）"
        $Pf.Tag = "santa"; $Pf.Role = "santa_r05"; $Pf.Lang = "zh"; $Pf.Level = "v1b"
        $Pf.Io3 = "belly"; $Pf.Io9 = "hat"; $Pf.Io13 = "hand"; $Pf.Io14 = "foot"
    }
}
# 角色/语言没显式给 = 用产品档那一套（第 16 项按产品档验收，不再默认写死 santa·zh）
if (-not $PSBoundParameters.ContainsKey("Role") -and $Pf.Role) { $Role = $Pf.Role }
if (-not $PSBoundParameters.ContainsKey("Lang") -and $Pf.Lang) { $Lang = $Pf.Lang }
$Slot  = ("{0}-{1}" -f $Role, $Lang)
$Agent = ("ag_{0}_{1}" -f $Role, $Lang)

# ---- 引脚功能表：从 main\boards\esp-spot\config.h 的 DOLL_PAD_FN_* 现读（那是唯一真源）；
#      读不到才用下面这份镜像（与 config.h 逐字一致，只作回退）。----
$padCfg = Join-Path $Root "esp-spot\example\xiaozhi_wakeword_up\main\boards\esp-spot\config.h"
$fnTable = @{}
$fnTableSrc = ""
if (Test-Path -LiteralPath $padCfg) {
    try {
        $cfgTxt = [System.IO.File]::ReadAllText($padCfg)
        $okAll = $true
        $tmp = @{}
        for ($i = 1; $i -le 8; $i++) {
            $mN = [regex]::Match($cfgTxt, ('#define\s+DOLL_PAD_FN_NAME_'   + $i + '\s+"([^"]*)"'))
            $mP = [regex]::Match($cfgTxt, ('#define\s+DOLL_PAD_FN_PREFIX_' + $i + '\s+"([^"]*)"'))
            $mF = [regex]::Match($cfgTxt, ('#define\s+DOLL_PAD_FN_FIXED_'  + $i + '\s+"([^"]*)"'))
            $mL = [regex]::Match($cfgTxt, ('#define\s+DOLL_PAD_FN_LONG_'   + $i + '\s+"([^"]*)"'))
            $mC = [regex]::Match($cfgTxt, ('#define\s+DOLL_PAD_FN_CNT_'    + $i + '\s+(\d+)'))
            if (-not ($mN.Success -and $mP.Success -and $mF.Success -and $mL.Success -and $mC.Success)) { $okAll = $false; break }
            $tmp[$mN.Groups[1].Value] = [pscustomobject]@{
                Name = $mN.Groups[1].Value; Prefix = $mP.Groups[1].Value; Fixed = $mF.Groups[1].Value
                Long = $mL.Groups[1].Value; Cnt = [int]$mC.Groups[1].Value
            }
        }
        if ($okAll -and $tmp.Count -ge 8) { $fnTable = $tmp; $fnTableSrc = $padCfg }
    } catch { }
}
if ($fnTable.Count -lt 8) {
    $fnTable = @{
        hand  = [pscustomobject]@{ Name = "hand";  Prefix = "hand_";  Fixed = "";           Long = "";              Cnt = 2 }
        foot  = [pscustomobject]@{ Name = "foot";  Prefix = "foot_";  Fixed = "";           Long = "";              Cnt = 2 }
        belly = [pscustomobject]@{ Name = "belly"; Prefix = "belly_"; Fixed = "";           Long = "";              Cnt = 4 }
        head  = [pscustomobject]@{ Name = "head";  Prefix = "head_";  Fixed = "";           Long = "";              Cnt = 2 }
        nose  = [pscustomobject]@{ Name = "nose";  Prefix = "";       Fixed = "nose_1.ogg"; Long = "nose_long.ogg"; Cnt = 2 }
        hat   = [pscustomobject]@{ Name = "hat";   Prefix = "";       Fixed = "hat_1.ogg";  Long = "";              Cnt = 1 }
        neck  = [pscustomobject]@{ Name = "neck";  Prefix = "";       Fixed = "neck_1.ogg"; Long = "";              Cnt = 1 }
        off   = [pscustomobject]@{ Name = "off";   Prefix = "";       Fixed = "";           Long = "";              Cnt = 0 }
    }
    $fnTableSrc = "（内置镜像 —— config.h 读不到：$padCfg）"
}
# 中文短名（只用于人看的标题；功能名本身一律用产品档里的英文）
$fnCn = @{ hand = "手"; foot = "脚"; belly = "肚子"; head = "头"; nose = "鼻子"; hat = "帽子"; neck = "脖子"; off = "关掉" }
function Get-FnCn([string]$n) { if ($fnCn.ContainsKey($n)) { return $fnCn[$n] } else { return $n } }
function Get-PadShort([string]$io, [string]$fn) {
    # 给标题用：既有引脚号也有功能与中文（物理摸点按**功能**走：产品档说这个引脚答什么）
    return ("{0}（{1} = {2}）" -f $io, $fn, (Get-FnCn $fn))
}
function Get-PadExpect([string]$fn) {
    # 给人看的"应见到哪些日志"（与 A3 的判据同一份表）
    if (-not $fnTable.ContainsKey($fn)) { return "（功能名 $fn 不认识）" }
    $f = $fnTable[$fn]
    if ($fn -eq "off") { return "off：该引脚不注册，摸不到东西（不该有任何 touch 行）" }
    if ($f.Prefix -ne "") {
        $p = @(); for ($k = 1; $k -le $f.Cnt; $k++) { $p += ("{0}{1}.ogg" -f $f.Prefix, $k) }
        return ("应 touch: {0} 1..{0} {1} + play {2}" -f $f.Name, $f.Cnt, ($p -join " / "))
    }
    if ($f.Long -ne "") { return ("应 touch: {0} / touch: {1}（短按 / 长按）" -f $f.Fixed, $f.Long) }
    return ("应 touch: {0}" -f $f.Fixed)
}
# 期望映射那一行（与 build-test-profile.bat / config.h 同一句格式）
$expMap = ""
$expMapOk = $false
if ($fnTable.ContainsKey($Pf.Io3) -and $fnTable.ContainsKey($Pf.Io9) `
    -and $fnTable.ContainsKey($Pf.Io13) -and $fnTable.ContainsKey($Pf.Io14)) {
    $expMap = ("touch pads ready (profile): IO3={0}({1}) IO9={2}({3}) IO13={4}({5}) IO14={6}({7})" -f `
        $Pf.Io3, $fnTable[$Pf.Io3].Cnt, $Pf.Io9, $fnTable[$Pf.Io9].Cnt, `
        $Pf.Io13, $fnTable[$Pf.Io13].Cnt, $Pf.Io14, $fnTable[$Pf.Io14].Cnt)
    $expMapOk = $true
}
# 老 build-test 的测试映射 = nose/hat/hand/foot：只有四触点与它逐字相同的档，A1b 才认
# 老那两行（santa 自 2026-10-03 = belly/hat/hand/foot，不走这条兼容）。
$legacyMapOk = ($Pf.Io3 -eq "nose" -and $Pf.Io9 -eq "hat" -and $Pf.Io13 -eq "hand" -and $Pf.Io14 -eq "foot")

# A2 抬头用的"本档唤醒名"：按产品档的角色/语言从角色表（voices.json 的 wake_display）反查。
# 拿不到就退回 "角色-语言" —— 绝不写死某一句（原先把"圣诞老人"写死了，熊档一跑就会挂错名）。
$wakeName = ("{0}-{1}" -f $Pf.Role, $Pf.Lang)
if (-not [string]::IsNullOrWhiteSpace($Pf.Role)) {
    $slotHit = @(Get-DollSlots | Where-Object { $_.Role -eq $Pf.Role -and $_.Lang -eq $Pf.Lang })
    if ($slotHit.Count -ge 1 -and -not [string]::IsNullOrWhiteSpace($slotHit[0].Display)) { $wakeName = [string]$slotHit[0].Display }
}
Say ("  [产品档] {0}   角色 {1} / 语言 {2}   档位 {3}" -f $Pf.Tag, $Pf.Role, $Pf.Lang, $Pf.Level)
Say ("           四个触点：IO3={0}  IO9={1}  IO13={2}  IO14={3}" -f $Pf.Io3, $Pf.Io9, $Pf.Io13, $Pf.Io14)
if ($expMapOk) { Say ("           期望映射：{0}" -f $expMap) } else { Say "           [提示] 产品档的四个触点里有不认识的取值 —— 期望映射拼不出来（A1b/A3 会按「未观察到」处理）" }
Say ("           来源：{0}" -f $Pf.Src)
if ($Pf.Default) { Say "           注意：第 15 项没记录产品档，上面这一行是按真源表/默认推的 —— 别当成板上真的是这个档。" }
Say ("           引脚功能表：{0}" -f $fnTableSrc)
Say ""


# ===================================================================
#  本次档位：菜单第 15 项写在 _tmp\touch-level.txt 里（真源 tools\touch-levels.txt）。
#  没有这个文件 = 第 15 项还没选过档：按默认 v1b 判定，并且明说（不假装知道烧的是哪一档）。
# ===================================================================
$Lv = @{ Tag = ""; Thresh = ""; Text = ""; Sens = ""; Builddir = ""; Src = ""; Volume = ""; VolPin = "" }
$LvDefault = $false
if ($LevelFile -and (Test-Path -LiteralPath $LevelFile)) {
    foreach ($ln in [System.IO.File]::ReadAllLines($LevelFile)) {
        $l = $ln.Trim()
        if ($l -eq "" -or $l.StartsWith("#")) { continue }
        $i = $l.IndexOf("=")
        if ($i -le 0) { continue }
        $k = $l.Substring(0, $i).Trim(); $v = $l.Substring($i + 1).Trim()
        switch ($k.ToLower()) {
            "tag"            { $Lv.Tag = $v }
            "threshold"      { $Lv.Thresh = $v }
            "threshold_text" { $Lv.Text = $v }
            "sens_level"     { $Lv.Sens = $v }
            "builddir"       { $Lv.Builddir = $v }
            "volume"         { $Lv.Volume = $v }
            "volume_pin"     { $Lv.VolPin = $v }
        }
    }
    $Lv.Src = $LevelFile
}
if ([string]::IsNullOrWhiteSpace($Lv.Tag)) {
    $LvDefault = $true
    $Lv.Src = "（没有 $LevelFile -> 按默认档 v1b 判定）"
    $Lv.Tag = "v1b"; $Lv.Thresh = "0.045"; $Lv.Text = "0.045"; $Lv.Sens = "9"; $Lv.Builddir = "build-test-v1b"
    $Lv.Volume = "100"; $Lv.VolPin = "1"
    # 无选档文件时仍以当前真源 v1b 为准，避免未来更新又漏改验收默认。
    if (Test-Path -LiteralPath $LevelTable) {
        foreach ($row in [IO.File]::ReadAllLines($LevelTable)) {
            if ($row.Trim().StartsWith("#")) { continue }
            $fields = $row -split "\|"
            if ($fields.Count -ge 8 -and $fields[1].Trim() -eq "v1b") {
                $Lv.Thresh = $fields[2].Trim(); $Lv.Text = $fields[3].Trim()
                $Lv.Sens = $fields[4].Trim(); $Lv.Builddir = $fields[5].Trim()
                break
            }
        }
    }
}
Say ("  [档位] {0}   阈值 {1}   sens level {2}   产物 {3}\xiaozhi.bin" -f $Lv.Tag, $Lv.Thresh, $Lv.Sens, $Lv.Builddir)
if ($Lv.Volume -ne "") { Say ("  [音量] 第 1 层播放音量 = {0} / 100（pin={1}；第 15 项记录的那个数；只记录、不参与 PASS/FAIL）" -f $Lv.Volume, $(if ($Lv.VolPin -eq "") { "?" } else { $Lv.VolPin })) }
Say ("         来源：{0}" -f $Lv.Src)
if ($LvDefault) { Say "         注意：第 15 项没记录档位，上面这一行是默认值 —— A1d 会按它判，别当成板上真的是 v1b。" }
# 真源那份表里这一档的完整信息（拿不到就说明，不编）
if (Test-Path -LiteralPath $LevelTable) {
    foreach ($ln in [System.IO.File]::ReadAllLines($LevelTable)) {
        $l = $ln.Trim()
        if ($l -eq "" -or $l.StartsWith("#") -or $l.StartsWith("menuid")) { continue }
        $f = $l -split "\|"
        if ($f.Count -ge 8 -and $f[1].Trim() -eq $Lv.Tag) {
            Say ("         真源表（tools\touch-levels.txt）：{0} 号 {1} 阈值 {2} sens {3} 烧录器 build-test-sens.bat {1}" -f $f[0].Trim(), $f[1].Trim(), $f[2].Trim(), $f[4].Trim())
        }
    }
} else { Say ("         [提示] 档位真源表不在：{0}" -f $LevelTable) }

# ===================================================================
#  0) 串口：-Port 显式优先；不写 = 自动识别（唯一实现 tools\find-com-port.ps1）
#     认不出口就不猜：说清怎么办 + exit 3
# ===================================================================
if ([string]::IsNullOrWhiteSpace($Port)) {
    . (Join-Path $Root "tools\find-com-port.ps1")
    $Port = [string](Find-AitoyComPort)
    if ([string]::IsNullOrWhiteSpace($Port)) {
        Say ""
        foreach ($l in (Format-AitoyPortHint)) { Say $l }
        Say "       也可以显式指定端口：-Port COMx"
        Say "       本次没抓日志、没改任何东西。"
        exit 3
    }
    Say ("  [串口] 自动识别到 {0}（要指定就加 -Port COMx）" -f $Port)
} else {
    Say ("  [串口] 用你指定的 {0}" -f $Port)
}

$bootPath   = if ($BootLog) { $BootLog } else { Join-Path $OutDir ("touch-test-verify-{0}.boot.log" -f $Stamp) }
$actionPath = if ($ActionLog) { $ActionLog } else { Join-Path $OutDir ("touch-test-verify-{0}.action.log" -f $Stamp) }
$dockerPath = Join-Path $OutDir ("touch-test-verify-{0}.docker.log" -f $Stamp)
$reportPath = Join-Path $OutDir ("touch-test-verify-{0}.md" -f $Stamp)

# ===================================================================
#  A0  云端绑定：SQL **只读**回读（身份卡是按 voices.json 静态拼的，不能当验收依据）
# ===================================================================
Say ""
Say $Bar2
Say "  [A0] 云端绑定回读（SQL 只读；不看身份卡）"
Say $Bar2
$cloudAgent = ""
$cloudWhy = ""
# ---- 板子 MAC：-DeviceId 显式优先；不写 = 当场从 USB 认（唯一实现 tools\find-board-mac.ps1）----
#   认不出来 = A0 判"未观察到"（不是 FAIL）：没把握就不给结论，但也不假绿。
$macWhy = ""
$MacSrc = "你指定的（-DeviceId）"
if ([string]::IsNullOrWhiteSpace($DeviceId)) {
    . (Join-Path $Root "tools\find-board-mac.ps1")   # 点源：只定义函数，不打印、不退出
    $DeviceId = [string](Find-AitoyBoardMac)
    if ([string]::IsNullOrWhiteSpace($DeviceId)) {
        $macWhy = ("认不出板子 MAC：{0}。加 -DeviceId d0:cf:13:31:64:48 可显式指定" -f $script:AitoyMacWhy)
        $MacSrc = "认不出来"
    } else {
        Say ("  [MAC] 自动识别到板子 {0}（要指定就加 -DeviceId）" -f $DeviceId)
        $MacSrc = "自动识别（tools\find-board-mac.ps1 从 USB 读）"
    }
} else {
    Say ("  [MAC] 用你指定的 {0}" -f $DeviceId)
}

if ($macWhy -ne "") {
    $cloudWhy = $macWhy
} elseif (Get-Command docker -ErrorAction SilentlyContinue) {
    $q = "SELECT agent_id FROM ai_device WHERE mac_address='$DeviceId'"
    $o = & docker exec xiaozhi-esp32-server-db mysql -uroot -pREDACTED -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e $q 2>$null
    $code = $LASTEXITCODE
    foreach ($ln in @($o)) { if ("$ln".Trim() -ne "") { $cloudAgent = "$ln".Trim() } }
    if ($code -ne 0) { $cloudWhy = "docker exec 查询失败（服务器没起？先跑菜单第 8 项）" }
} else {
    $cloudWhy = "本机没有 docker 命令"
}
if ($cloudWhy -eq "") {
    $evA0 = @(
        "docker exec xiaozhi-esp32-server-db mysql ... -e `"SELECT agent_id FROM ai_device WHERE mac_address='$DeviceId'`"",
        "-> $DeviceId  agent_id = $cloudAgent"
    )
    if ($cloudAgent -ieq $Agent) {
        Add-Check "A0" "云端绑定 = $Agent（SQL 回读）" "PASS" $evA0
    } elseif ($cloudAgent -eq "" -or $cloudAgent -eq "NULL") {
        Add-Check "A0" "云端绑定 = $Agent（SQL 回读）" "FAIL" $evA0 ("ai_device 里没有 MAC=$DeviceId 这一行（新板第一次跑就是这样）—— 先让板子配网 + 上电联网跑一次，云端才会自动给它建行；然后跑菜单第 15 项把绑定切到 $Agent")
    } else {
        Add-Check "A0" "云端绑定 = $Agent（SQL 回读）" "FAIL" $evA0 ("回读到的是「$cloudAgent」，不是 $Agent —— 跑菜单第 15 项会把它切过来")
    }
} else {
    Add-Check "A0" "云端绑定 = $Agent（SQL 回读）" "未观察到" @() $cloudWhy
}
Show-Check $script:Checks[$script:Checks.Count - 1]

# ===================================================================
#  1) 抓开机日志（默认 25 秒，含 -Reset）-> 判 A1a / A1b / A1c
# ===================================================================
Say ""
Say $Bar2
Say ("  [A1] 抓 {0} 秒开机日志（会复位板子；这 {0} 秒屏幕不刷日志，抓完一次性给结论）" -f $BootSeconds)
Say $Bar2
if ($BootLog) {
    Say ("  用现成日志（不抓串口）：{0}" -f $bootPath)
} else {
    $sm1 = Join-Path $Root "tools\serial-monitor.ps1"
    if (-not (Test-Path -LiteralPath $sm1)) {
        Say ("  [失败] 找不到 {0}" -f $sm1)
        exit 3
    }
    $smArgs = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $sm1, "-Port", $Port, "-Duration", "$BootSeconds", "-Out", $bootPath)
    if (-not $NoReset) { $smArgs += "-Reset" }
    & powershell @smArgs 2>&1 | Out-Null
    Say ("  抓完 -> {0}" -f $bootPath)
}
$bootText = Read-LogText $bootPath

# --- A1a 资源包完整度 ---
$clipsFound = @(Get-Captured $bootText 'voice pack:\s*(\d+)/(\d+)\s*clips present' 1)
$clipsTotal = @(Get-Captured $bootText 'voice pack:\s*(\d+)/(\d+)\s*clips present' 2)
$bgmN       = @(Get-Captured $bootText 'voice pack:\s*(\d+)\s*bgm track' 1)
$evA1a      = @(Get-MatchedLines $bootText 'voice pack:')
if ($clipsFound.Count -eq 0) {
    Add-Check "A1a" "资源包完整度（期望 16/16 clips + 3 bgm）" "未观察到" $evA1a "开机日志里没有「voice pack:」行 —— 板子没走到资源包那一步（头号原因：没配网，卡在配网模式）"
} elseif ([int]$clipsFound[0] -eq [int]$clipsTotal[0] -and [int]$clipsFound[0] -gt 0 -and $bgmN.Count -ge 1 -and [int]$bgmN[0] -ge 3) {
    Add-Check "A1a" "资源包完整度（期望 16/16 clips + 3 bgm）" "PASS" $evA1a
} else {
    $bgmTxt = if ($bgmN.Count -ge 1) { $bgmN[0] } else { "日志里没有 bgm 行" }
    Add-Check "A1a" "资源包完整度（期望 16/16 clips + 3 bgm）" "FAIL" $evA1a ("clips = $($clipsFound[0])/$($clipsTotal[0])（应 16/16），bgm = $bgmTxt（应 3）—— 资源包没烧对，重跑菜单第 15 项")
}

# --- A1b 产品档的真实映射（期望串从产品档来，不写死 hand/foot）---
$nameA1b = ("这跑的是产品档 {0} 的固件（引脚映射 = {1}）" -f $Pf.Tag, $expMap)
$evA1b = @()
$evA1b += @(Get-MatchedLines $bootText ([regex]::Escape($expMap)))
$evA1bLegacy = @()
$evA1bLegacy += @(Get-MatchedLines $bootText 'TOUCH TEST MAPPING')
$evA1bLegacy += @(Get-MatchedLines $bootText 'touch pads ready \(test mapping\)')
if (-not $expMapOk) {
    Add-Check "A1b" $nameA1b "未观察到" @() "产品档 $($Pf.Tag) 的四个触点里有不认识的取值（IO3=$($Pf.Io3) IO9=$($Pf.Io9) IO13=$($Pf.Io13) IO14=$($Pf.Io14)）—— 期望映射拼不出来；看 tools\touch-profiles.txt 那一行"
} elseif ($evA1b.Count -ge 1) {
    Add-Check "A1b" $nameA1b "PASS" $evA1b
} elseif ($legacyMapOk -and $evA1bLegacy.Count -ge 2) {
    Add-Check "A1b" $nameA1b "PASS" $evA1bLegacy "（板上是**老测试映射**固件 build-test-sens.bat；它的四个触点 nose/hat/hand/foot 与产品档 $($Pf.Tag) 逐字相同，所以这条算过。产品档固件本身打的是上面那句 (profile)）"
} elseif ($evA1bLegacy.Count -ge 1) {
    Add-Check "A1b" $nameA1b "FAIL" $evA1bLegacy "老测试映射日志只见到 1 行（正常两行都在）—— 固件可能编到一半"
} elseif ((Test-LinePattern $bootText 'touch pads ready')) {
    Add-Check "A1b" $nameA1b "FAIL" @(Get-MatchedLines $bootText 'touch pads ready') ("板上的映射不是产品档 {0} 要的那一套（期望 {1}）—— 重跑菜单第 15 项按这个产品档烧" -f $Pf.Tag, $expMap)
} else {
    Add-Check "A1b" $nameA1b "未观察到" @() "开机日志里没有 touch pads 行（板子没启动到位）"
}

# --- A1e 灯环/状态灯（第 12 列 led）：非空 -> 开机映射行必须有 ", led=IO<n> x<n>" 后缀；
#     缺省 -> 反过来不许有 ", led=IO"（那一行一个字都不差，老档 bin 才逐字节不变）---
$nameA1e = ("灯环/状态灯（第 12 列 led={0}）" -f $Pf.Led)
if ($Pf.Led -match '^([0-9]{1,2})x([0-9]{1,2})$') {
    $lg = $Matches[1]; $lc = $Matches[2]
    $ledSuffix = (', led=IO{0} x{1}' -f $lg, $lc)
    $evA1e = @(Get-MatchedLines $bootText ([regex]::Escape($ledSuffix)))
    if ($evA1e.Count -ge 1) {
        Add-Check "A1e" $nameA1e "PASS" $evA1e ('开机日志有灯环后缀 ", led=IO{0} x{1}"（与 config.h 的 DOLL_LED_TAG 一字不差）' -f $lg, $lc)
    } elseif ((Test-LinePattern $bootText 'touch pads ready \(profile\)')) {
        Add-Check "A1e" $nameA1e "FAIL" @(Get-MatchedLines $bootText 'touch pads ready \(profile\)') ('产品档要 led=IO{0} x{1}，但开机映射行没有这个后缀 —— 这份固件的灯环没编进去（重跑菜单第 15 项）' -f $lg, $lc)
    } else {
        Add-Check "A1e" $nameA1e "未观察到" @() "开机日志里没有 (profile) 映射行（板子没启动到位）"
    }
} elseif ([string]::IsNullOrWhiteSpace($Pf.Led)) {
    if ((Test-LinePattern $bootText 'touch pads ready')) {
        $evLeak = @(Get-MatchedLines $bootText ', led=IO')
        if ($evLeak.Count -eq 0) {
            Add-Check "A1e" $nameA1e "PASS" @() '第 12 列缺省（= 11x1 板载单颗）：开机日志没有 ", led=IO" 后缀（那一行没变）'
        } else {
            Add-Check "A1e" $nameA1e "FAIL" $evLeak '第 12 列缺省（= 11x1 板载单颗），但开机日志出现了 ", led=IO" 后缀 —— 灯环被编进去了'
        }
    } else {
        Add-Check "A1e" $nameA1e "未观察到" @() "开机日志里没有 touch pads 行（板子没启动到位）"
    }
} else {
    Add-Check "A1e" $nameA1e "未观察到" @() ("产品档的 led 列取值不认识（$($Pf.Led)）—— 看 tools\touch-profiles.txt 那一行")
}

# --- A1f 深睡（第 13 列 sleep）：写 <n> -> "Deep sleep timer enabled, timeout=<n>s"；
#     off -> "Deep sleep disabled (CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0)"；空 -> 不加这一条 ---
$nameA1f = ("深睡（第 13 列 sleep={0}）" -f $Pf.Sleep)
if ($Pf.Sleep -match '^[0-9]{1,4}$') {
    $evA1f = @(Get-MatchedLines $bootText ("Deep sleep timer enabled, timeout=" + $Pf.Sleep + "s"))
    if ($evA1f.Count -ge 1) {
        Add-Check "A1f" $nameA1f "PASS" $evA1f ("待机 $($Pf.Sleep) 秒无动作进深睡（摸触点/按 KEY/摇一摇都会重新计时）；唤醒词在深睡中叫不醒，摇一摇/敲一下/按 KEY 唤醒")
    } else {
        Add-Check "A1f" $nameA1f "FAIL" @() ("产品档写 sleep=$($Pf.Sleep)，但开机日志里没有 ""Deep sleep timer enabled, timeout=$($Pf.Sleep)s"" —— 这份固件没编深睡（或值不对）")
    }
} elseif ($Pf.Sleep -eq "off") {
    $evA1f = @(Get-MatchedLines $bootText 'Deep sleep disabled \(CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0\)')
    if ($evA1f.Count -ge 1) {
        Add-Check "A1f" $nameA1f "PASS" $evA1f "显式不睡（off）：开机日志有 Deep sleep disabled 那行"
    } else {
        Add-Check "A1f" $nameA1f "FAIL" @() "产品档写 sleep=off，但开机日志里没有 Deep sleep disabled (...) 那行"
    }
}

# --- A1c 板子身份 + 线路 ---
$bi = Get-DollBootFacts -Path $bootPath
$wakeFound = ""
if ($bi.Ok -and $bi.HasWakeLine) {
    $r = Find-DollSlotByWake -Wake $bi.Wake -Display $bi.WakeDisplay
    if ($null -ne $r.Slot) { $wakeFound = ("{0}-{1}" -f $r.Slot.Role, $r.Slot.Lang) }
}
$evA1c = @()
$evA1c += @(Get-MatchedLines $bootText 'CustomWakeWord: Command:')
$evA1c += @(Get-MatchedLines $bootText 'OTA server in use:')
if ($bi.Ok -and $bi.HasWakeLine -and $wakeFound -eq $Slot) {
    if ($bi.OtaUrl -ne "" -and $bi.Line -eq "console") {
        Add-Check "A1c" "板子身份 = $Slot，线路 = 自建智控台" "PASS" $evA1c
    } else {
        Add-Check "A1c" "板子身份 = $Slot，线路 = 自建智控台" "FAIL" $evA1c ("线路不是自建智控台 8002（OTA server in use: $($bi.OtaUrl)）")
    }
} elseif ($bi.Ok -and $bi.HasWakeLine) {
    $a1cWhy = ("板上这一套认出来是「$wakeFound」，不是 $Slot（唤醒词「$($bi.Wake)」显示名「$($bi.WakeDisplay)」）")
    #  唤醒词+显示名不唯一 = 角色表里本来就是"同名双胞胎"（基础角色与它的 _rNN 变体共用
    #  同一句唤醒词与同一个显示名，45 套里 39 组如此：bear/bear_r08、santa/santa_r05...）。
    #  这种时候 A1c 分不出是哪一套 —— 不是"烧错了"，别让看的人误会。决定性的那条是
    #  A0（SQL 回读 agent_id）与 A3（四个触点答什么），A1c 只在这里把话说明白。
    if ($r.Candidates.Count -gt 1) {
        $twins = @($r.Candidates | ForEach-Object { ("{0}-{1}" -f $_.Role, $_.Lang) })
        $a1cWhy += ("。这一对唤醒词+显示名在角色表里对应 {0} 套（{1}）—— 光看开机日志分不出是哪一套（不是烧错了）。板上到底是哪一套看 A0 的 SQL 回读（应 = {2}）与 A3 的四个触点" -f $r.Candidates.Count, ($twins -join " / "), $Agent)
    }
    Add-Check "A1c" "板子身份 = $Slot，线路 = 自建智控台" "FAIL" $evA1c $a1cWhy
} else {
    $why = "开机日志里没有 CustomWakeWord 行 —— 板子没走到注册唤醒词那一步"
    if (Test-LinePattern $bootText 'WifiConfigurationAp: Access Point started') {
        $why += "（日志显示板子在**配网模式**：它没有可用的 Wi-Fi，网络起不来就不会往下走）"
    }
    Add-Check "A1c" "板子身份 = $Slot，线路 = 自建智控台" "未观察到" $evA1c $why
}
# --- A1d 阈值一致（**按数值**：期望阈值 vs 开机日志里的实测阈值，容差 0.001）---
#  期望值来自 _tmp\touch-level.txt（第 15 项写的 threshold）。自定义档填的数不在真源表里，
#  没有档位号可比 —— 这正是本项按数值判的原因。
$evA1d = @()
$evA1d += @(Get-MatchedLines $bootText 'touch sensitivity: threshold=')
$evA1d += @(Get-MatchedLines $bootText 'motion desense: push_threshold_mg=')
$evA1d += @(Get-MatchedLines $bootText 'audio volume:')
$logThText  = @(Get-Captured $bootText 'touch sensitivity: threshold=(\S+)' 1)      # 文本（自定义档可能是 <unlisted>）
$logThMilli = @(Get-Captured $bootText 'milli=(\d+)' 1)                             # 同一个 TAG 里的整数（有就抄进记录）
#  实测数值 = 同一行末尾那个 %.3f（写死的编译期真值）。它对所有档都一样可靠：
#  "touch sensitivity: threshold=0.050 milli=50 (sens level 7): 0.050 charge_times=234..."
$logThNum = @(Get-Captured $bootText 'touch sensitivity: threshold=\S+[^\r\n]*?:\s*([0-9]+\.[0-9]+)' 1)
$expTh = 0.0
$expOk = [double]::TryParse([string]$Lv.Thresh, [ref]$expTh)
$gotTh = 0.0
$gotOk = (($logThNum.Count -gt 0) -and [double]::TryParse([string]$logThNum[0], [ref]$gotTh))
$nameA1d = ("期望阈值 = {0}（档位 {1}）＝ 开机日志里的实测阈值（容差 0.001）" -f $Lv.Thresh, $Lv.Tag)
if (-not $expOk) {
    Add-Check "A1d" $nameA1d "未观察到" $evA1d ("_tmp\touch-level.txt 里的 threshold=「{0}」不是数字 —— 重跑菜单第 15 项选档（它会重写这个文件）" -f $Lv.Thresh)
} elseif ($logThText.Count -eq 0) {
    # 板上这一份固件根本没有阈值日志行：老固件（build-test\ 那份 2026-09-28 编的就没有）。
    Add-Check "A1d" $nameA1d "未观察到" $evA1d ("开机日志里没有 'touch sensitivity: threshold=' 这行 —— 板上固件早于「档位日志」这个特性（旧 build-test\ 就是），没法证明烧的是哪一档。重跑菜单第 15 项烧 v1/v2/v2s/base/自定义 里的任一份，这行就有了")
} elseif (-not $gotOk) {
    Add-Check "A1d" $nameA1d "FAIL" $evA1d ("日志里有那行，但同一行里解析不出数值（threshold={0}）—— 固件版本不对或日志被截断了" -f ($logThText -join ","))
} elseif ([math]::Abs($gotTh - $expTh) -gt 0.001) {
    Add-Check "A1d" $nameA1d "FAIL" $evA1d ("实测阈值 {0} ≠ 期望阈值 {1}（差 {2}，超过容差 0.001）—— 板上烧的固件与第 15 项记录的**不是同一个阈值**：要么重跑第 15 项按记录的阈值烧，要么重跑第 15 项重新选档/重新填数" -f $gotTh.ToString("0.###"), $expTh.ToString("0.###"), [math]::Abs($gotTh - $expTh).ToString("0.###"))
} else {
    Add-Check "A1d" $nameA1d "PASS" $evA1d
}
#  摇晃参数（motion desense 那行）：抄进记录，方便以后核对"摇晃烧的是哪套"，不参与 PASS/FAIL。
$script:A1dExpTh = $Lv.Thresh
$script:A1dTag = $Lv.Tag
$script:A1dGotTh = $(if ($gotOk) { $gotTh.ToString("0.000") } else { "（没解析到）" })
#  播放音量（"audio volume:" 那行 = 三层音量里的**第 1 层**，0~100 的那级）：
#  抄进验收记录，方便核对"这份固件烧的是不是音量拉满档"，**不参与 PASS/FAIL**。
#  实测值来自 NVS 或这份固件的编译期默认（见 audio_codec.cc 的 Start()）；
#  同一行末尾的 "volume default=<n> pin=<0|1>" 是编译期字面量，可证明固件这一档。
$script:A1dVolume = "未观察到（开机日志里没有 audio volume 那行 —— 板上固件早于「音量日志」这个特性？）"
$volLines = @(Get-MatchedLines $bootText 'audio volume:')
if ($volLines.Count -gt 0) { $script:A1dVolume = [string]$volLines[0] }
$script:A1dMilli = $(if ($logThMilli.Count -gt 0) { $logThMilli[0] } else { "无" })
$script:A1dDesense = "未观察到（开机日志里没有 motion desense 那行）"
$desLines = @(Get-MatchedLines $bootText 'motion desense: push_threshold_mg=')
if ($desLines.Count -gt 0) {
    $keys = @('push_threshold_mg','push_min_hold_ms','push_gyro_gate_dps','shake_threshold_mg','shake_min_peaks','shake_cooldown_ms','imu_push_cooldown_ms')
    $parts = @()
    foreach ($k in $keys) {
        $m = [regex]::Match([string]$desLines[0], $k + '=(\d+)')
        $parts += ($k + '=' + $(if ($m.Success) { $m.Groups[1].Value } else { "?" }))
    }
    $script:A1dDesense = ($parts -join "  ")
}

foreach ($c in @($script:Checks | Where-Object { $_.Id -like "A1*" })) { Show-Check $c }

# 额外提示：配网模式（"什么都没发生"的头号原因，单独吼一声）
$apSsid = @(Get-Captured $bootText 'WifiConfigurationAp: Access Point started with SSID (\S+)' 1)
if ($apSsid.Count -ge 1) {
    Say ""
    Say ("  [注意] 板子现在在**配网模式**（热点 {0}）：它没有可用的 Wi-Fi，" -f $apSsid[0])
    Say  "          所以不会联网、不会播 wake、不会有云端对话 —— A1a / A2 / A4 / A5 都会缺。"
    Say ("          修：手机连热点 {0} -> 浏览器开 http://192.168.4.1 -> 填家里 Wi-Fi -> 板子自动重启。" -f $apSsid[0])
}

# ===================================================================
#  2) 动作窗口：打印动作表 -> 抓 ActionSeconds 秒
# ===================================================================
Say ""
Say $Bar
Say ("  动作表   接下来 {0} 秒请你按顺序做（每条约 5 秒；做错不用慌，重做一遍就行）" -f $ActionSeconds)
Say $Bar
Say ""
Say "   ① 说「圣诞老人」            -> 应 Wake word detected + play wake.ogg"
if ($expMapOk) {
    Say ("   ② {0} -> {1}" -f (Get-PadShort "IO13" $Pf.Io13), (Get-PadExpect $Pf.Io13))
    Say ("   ③ {0} -> {1}" -f (Get-PadShort "IO14" $Pf.Io14), (Get-PadExpect $Pf.Io14))
    Say ("   ④ {0} -> {1}" -f (Get-PadShort "IO3"  $Pf.Io3),  (Get-PadExpect $Pf.Io3))
    Say ("   ⑤ {0} -> {1}" -f (Get-PadShort "IO9"  $Pf.Io9),  (Get-PadExpect $Pf.Io9))
} else {
    Say "   ②③④⑤ 四个触点：产品档的取值不认识，期望日志见上面的 [提示]"
}
Say "   ⑥ IO7  音乐点 摸一下        -> 应 touch: bgm pad + bgm bgm_N.ogg requested"
Say "   ⑦ 摇一摇                   -> 应 IMU push/shake detected -> Wake word detected: 上行 -> play wake.ogg"
Say "   ⑧ 唤醒后说「讲个圣诞故事」  -> 应串口 >> <ASR> / << <回复>，云端出现本套音色"
Say ""
Say "   做完不用回车；到时自动停。"
Say ""
if ($ActionLog) {
    Say ("  用现成动作日志（不抓串口）：{0}" -f $actionPath)
    $winStart = (Get-Date).AddSeconds(-1); $winEnd = (Get-Date)
} else {
    $sm2 = Join-Path $Root "tools\serial-monitor.ps1"
    if (-not (Test-Path -LiteralPath $sm2)) {
        Say ("  [失败] 找不到 {0}" -f $sm2)
        exit 3
    }
    for ($i = $LeadSeconds; $i -gt 0; $i--) {
        Write-Host ("`r  {0} 秒后开始抓取（现在就开始做也行）...   " -f $i) -NoNewline
        Start-Sleep -Seconds 1
    }
    Write-Host ""
    $smArgs2 = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $sm2, "-Port", $Port, "-Duration", "$ActionSeconds", "-Out", $actionPath)
    $winStart = Get-Date
    & powershell @smArgs2 2>&1 | Out-Null
    $winEnd = Get-Date
    Say ("  抓完 -> {0}" -f $actionPath)
}
$actionText = Read-LogText $actionPath

# ===================================================================
#  3) 同时间窗的云端日志（docker logs）
# ===================================================================
$dockText = ""
$dockWin = @()
if (-not $SkipDocker) {
    if (Get-Command docker -ErrorAction SilentlyContinue) {
        $since = "{0}s" -f ($ActionSeconds + 600)
        $dockText = (& docker logs --since $since xiaozhi-esp32-server 2>&1 | Out-String)
        try { [System.IO.File]::WriteAllText($dockerPath, $dockText, (New-Object System.Text.UTF8Encoding($false))) } catch { }
        $dockWin = @(Get-DockerWindowLines -Text $dockText -From $winStart.AddSeconds(-15) -To $winEnd.AddSeconds(15))
    }
}

# ===================================================================
#  4) 逐条判 A2 ~ A6
# ===================================================================
Say ""
Say $Bar
Say "  逐条判定（下面每条都附串口/云端日志原文当证据）"
Say $Bar

# ---- A2 唤醒 ----
$allWakes = @(Get-Captured $actionText 'Wake word detected:\s*(.+?)\s*$' 1)
$wakeWords = @($allWakes | Where-Object { $_ -ne $UpWake -and $_ -ne "" })
$playWake = @(Get-MatchedLines $actionText 'play wake\.ogg \(\d+ bytes\)')
$mutes = @(Get-MuteWindows $actionText)
$wakeNeed = Get-ClipSeconds $Slot 'wake'
$evA2 = @()
$evA2 += @(Get-MatchedLines $actionText 'Wake word detected:')
$evA2 += $playWake
$evA2 += @(Get-MatchedLines $actionText 'local clip (playing|finished) -> upstream')
if ($wakeWords.Count -ge 1 -and $playWake.Count -ge 1) {
    $longest = 0.0
    foreach ($w in $mutes) { if ($w.Seconds -gt $longest) { $longest = $w.Seconds } }
    if ($wakeNeed -gt 0 -and $longest -gt 0) {
        $evA2 += ("（静音窗最长 = {0}s ；wake.ogg 时长 = {1}s）" -f $longest, $wakeNeed)
        if ($longest -ge $wakeNeed) {
            Add-Check "A2" ("唤醒「{0}」-> 本地 wake.ogg 完整播完" -f $wakeName) "PASS" $evA2
        } else {
            Add-Check "A2" ("唤醒「{0}」-> 本地 wake.ogg 完整播完" -f $wakeName) "FAIL" $evA2 ("静音窗 {0}s < wake.ogg {1}s —— 唤醒语被掐断了" -f $longest, $wakeNeed)
        }
    } else {
        Add-Check "A2" ("唤醒「{0}」-> 本地 wake.ogg 完整播完" -f $wakeName) "PASS" $evA2 "（没拿到 wake.ogg 期望时长，只核了唤醒 + 播放两行）"
    }
} elseif ($playWake.Count -ge 1) {
    Add-Check "A2" ("唤醒「{0}」-> 本地 wake.ogg 完整播完" -f $wakeName) "未观察到" $evA2 "有 play wake.ogg，但没有「Wake word detected」行（更像是摇晃触发的上行唤醒）"
} else {
    Add-Check "A2" ("唤醒「{0}」-> 本地 wake.ogg 完整播完" -f $wakeName) "未观察到" $evA2 "动作窗口里没抓到唤醒（说了吗？还是板子没在听？）"
}

# ---- A3 五个触点 ----
function Add-TouchCheck {
    param([string]$Id, [string]$Name, [string[]]$NeedTouch, [string[]]$NeedPlay, [string]$MissWhy)
    $ev = New-Object System.Collections.ArrayList
    foreach ($t in $NeedTouch) { foreach ($l in @(Get-MatchedLines $actionText ([regex]::Escape($t) + '\s*$'))) { [void]$ev.Add($l) } }
    foreach ($p in $NeedPlay) { foreach ($l in @(Get-MatchedLines $actionText ('play ' + [regex]::Escape($p) + ' \(\d+ bytes\)'))) { [void]$ev.Add($l) } }
    $missT = @($NeedTouch | Where-Object { -not (Test-LinePattern $actionText ([regex]::Escape($_) + '\s*$')) })
    $missP = @($NeedPlay | Where-Object { -not (Test-LinePattern $actionText ('play ' + [regex]::Escape($_) + ' \(\d+ bytes\)')) })
    if ($missT.Count -eq 0 -and $missP.Count -eq 0) {
        Add-Check $Id $Name "PASS" @($ev)
    } elseif ($ev.Count -eq 0) {
        Add-Check $Id $Name "未观察到" @() $MissWhy
    } else {
        $w = @()
        if ($missT.Count -gt 0) { $w += ("缺触摸行：" + ($missT -join ' / ')) }
        if ($missP.Count -gt 0) { $w += ("缺播放行：" + ($missP -join ' / ')) }
        Add-Check $Id $Name "FAIL" @($ev) ($w -join "；")
    }
}
# A3a..：四个触点**按产品档生成**（引脚顺序沿用 IO13 / IO14 / IO3 / IO9）。
# 轮播触点要求见到前 min(条数, 2) 条；nose 拆成短按 + 长按两条。
if (-not $expMapOk) {
    Add-Check "A3" "四个触点（IO13 / IO14 / IO3 / IO9）按产品档 $($Pf.Tag) 判" "未观察到" @() "产品档的四个触点里有不认识的取值 —— 期望 clip 推不出来；先修 tools\touch-profiles.txt 那一行"
} else {
    $letters = @("a", "b", "c", "d", "e", "f")
    $li = 0
    foreach ($pp in @(
        @{ Io = "IO13"; Fn = $Pf.Io13 },
        @{ Io = "IO14"; Fn = $Pf.Io14 },
        @{ Io = "IO3";  Fn = $Pf.Io3  },
        @{ Io = "IO9";  Fn = $Pf.Io9  })) {
        $f = $fnTable[$pp.Fn]
        $pad = Get-PadShort $pp.Io $pp.Fn
        if ($null -eq $f -or $pp.Fn -eq "off") {
            Add-Check ("A3" + $letters[$li]) ("{0} -> off（该引脚不注册，摸不到东西）" -f $pad) "PASS" @() "产品档把这个引脚写成 off：不注册、不该有任何 touch 行 —— 无需动作"
            $li++
            continue
        }
        if ($f.Prefix -ne "") {
            $n = [math]::Min($f.Cnt, 2)
            $needT = @(); $needP = @()
            for ($k = 1; $k -le $n; $k++) {
                $needT += ("touch: {0} {1}" -f $f.Name, $k)
                $needP += ("{0}{1}.ogg" -f $f.Prefix, $k)
            }
            Add-TouchCheck ("A3" + $letters[$li]) ("{0} -> {1}_1..{1}_{2} 轮播（这里要求前 {3} 条）" -f $pad, $f.Name, $f.Cnt, $n) $needT $needP ("动作窗口里没有 {0} 的记录（摸了吗？{1}）" -f $pp.Io, $pad)
            $li++
        } else {
            Add-TouchCheck ("A3" + $letters[$li]) ("{0} -> {1}" -f $pad, $f.Fixed) @("touch: " + $f.Fixed) @($f.Fixed) ("动作窗口里没有 {0} 的记录（摸了吗？{1}）" -f $pp.Io, $pad)
            $li++
            if ($f.Long -ne "") {
                Add-TouchCheck ("A3" + $letters[$li]) ("{0} 长按 -> {1}" -f $pad, $f.Long) @("touch: " + $f.Long) @($f.Long) ("动作窗口里没有 {0} 长按的记录（长按要按住约 2 秒）" -f $pp.Io)
                $li++
            }
        }
    }
}

# A3f 音乐点：触摸行 + bgm 请求行（不再要求 play，播放走流式任务）
$evA3f = @()
$evA3f += @(Get-MatchedLines $actionText 'touch: bgm pad')
$evA3f += @(Get-MatchedLines $actionText 'bgm bgm_\d+\.ogg requested')
if ((Test-LinePattern $actionText 'touch: bgm pad\s*$') -and (Test-LinePattern $actionText 'bgm bgm_\d+\.ogg requested')) {
    $tracks = @(Get-Captured $actionText 'track (\d+)/(\d+)' 1)
    if ($tracks.Count -ge 2) {
        $same = $false
        for ($i = 1; $i -lt $tracks.Count; $i++) { if ($tracks[$i] -eq $tracks[$i - 1]) { $same = $true } }
        $evA3f += ("（本窗口取到 {0} 条曲目号：{1}；连续同曲 = {2}）" -f $tracks.Count, ($tracks -join ','), $(if ($same) { "是（异常）" } else { "否" }))
    }
    Add-Check "A3f" "IO7 音乐点 -> bgm pad + bgm_N" "PASS" $evA3f
} elseif ($evA3f.Count -eq 0) {
    Add-Check "A3f" "IO7 音乐点 -> bgm pad + bgm_N" "未观察到" @() "动作窗口里没有 IO7 的记录（摸了吗？IO7 = 音乐点）"
} else {
    Add-Check "A3f" "IO7 音乐点 -> bgm pad + bgm_N" "FAIL" $evA3f "只见到一半（正常应有 touch: bgm pad 与 bgm bgm_N.ogg requested 两行）—— 这个包可能没带 bgm_*.ogg"
}

# ---- A4 摇晃 ----
$imu  = @(Get-MatchedLines $actionText 'IMU (push|shake) detected, direction=')
$upEv = @(Get-MatchedLines $actionText ('Wake word detected:\s*' + [regex]::Escape($UpWake) + '\s*$'))
$evA4 = @()
$evA4 += $imu
$evA4 += $upEv
$evA4 += $playWake
if ($imu.Count -ge 1 -and $upEv.Count -ge 1 -and $playWake.Count -ge 1) {
    Add-Check "A4" "摇晃 -> 上行唤醒 -> 本地应答（本版口径：不播手势专属语音）" "PASS" $evA4
} elseif ($imu.Count -ge 1 -and $upEv.Count -eq 0) {
    Add-Check "A4" "摇晃 -> 上行唤醒 -> 本地应答（本版口径：不播手势专属语音）" "未观察到" $evA4 "有 IMU 事件但没有上行唤醒：可能正好落在冷却窗内（1.2s）或正在播音频；推/拉还要求 X/Y/Z 轴向（非轴向按设计忽略），摇一摇（IMU shake detected）不用轴向"
} elseif ($evA4.Count -eq 0) {
    Add-Check "A4" "摇晃 -> 上行唤醒 -> 本地应答（本版口径：不播手势专属语音）" "未观察到" @() "动作窗口里没有摇晃的记录（摇了吗？）"
} else {
    Add-Check "A4" "摇晃 -> 上行唤醒 -> 本地应答（本版口径：不播手势专属语音）" "未观察到" $evA4
}

# ---- A5 云端对话 ----
$asrSerial = @(Get-Captured $actionText 'Application: >> (.+?)\s*$' 1)
$repSerial = @(Get-Captured $actionText 'Application: << (.+?)\s*$' 1)
$aitoyVoice = @(Get-Captured $dockText '\[aitoy\] 同源后期已装配 voice=(\S+)' 1)
$expectVoice = ""
$j = Get-DollVoices
if ($null -ne $j) {
    $s = $j.PSObject.Properties[$Role]
    if ($null -ne $s) { $expectVoice = [string]$s.Value.$Lang.volc_voice }
}
$evA5 = @()
$evA5 += @(Get-MatchedLines $actionText 'Application: >> ')
$evA5 += @(Get-MatchedLines $actionText 'Application: << ')
if (-not $SkipDocker) { $evA5 += @(Get-MatchedLines $dockText '\[aitoy\] 同源后期已装配') }
$voiceOk = $true
if ($expectVoice -ne "") { $voiceOk = (@($aitoyVoice | Where-Object { $_ -eq $expectVoice }).Count -ge 1) }
if ($asrSerial.Count -ge 1 -and $repSerial.Count -ge 1 -and $voiceOk) {
    Add-Check "A5" "云端对话（>> ASR / << 回复 + 本套音色后期）" "PASS" $evA5
} elseif ($asrSerial.Count -ge 1 -and $repSerial.Count -ge 1) {
    Add-Check "A5" "云端对话（>> ASR / << 回复 + 本套音色后期）" "FAIL" $evA5 ("云端对话通了，但没看到本套音色的后期装配行（期望 voice=$expectVoice）—— 云端人设/音色可能不是这一套")
} elseif ($evA5.Count -ge 1) {
    Add-Check "A5" "云端对话（>> ASR / << 回复 + 本套音色后期）" "未观察到" $evA5 "云端有动静，但串口没抓到成对的 >> / <<（第 ⑧ 步说了吗？）"
} else {
    Add-Check "A5" "云端对话（>> ASR / << 回复 + 本套音色后期）" "未观察到" @() "动作窗口里串口与云端都没有对话记录"
}

# ---- A6 反向项 ----
$asrDock = New-Object System.Collections.ArrayList
foreach ($ln in $dockWin) {
    $m = [regex]::Match($ln, '识别(?:到)?文本: (.+)$')
    if ($m.Success) { [void]$asrDock.Add($m.Groups[1].Value.Trim()) }
}
$asrDock = @($asrDock)
$linesPath = Join-Path $Root ("doll-voice\{0}\{1}\lines.json" -f $Role, $Lang)
$localSet = @{}
try {
    $lj = (Read-LogText $linesPath) | ConvertFrom-Json
    foreach ($pr in $lj.PSObject.Properties) {
        if ($pr.Name.StartsWith("_")) { continue }
        $v = [string]$pr.Value
        if ($v.Trim() -ne "") { $localSet[$v.Trim()] = $pr.Name }
    }
} catch { }
$leaks = @()
foreach ($a in $asrDock) { if ($localSet.ContainsKey($a)) { $leaks += ("ASR「$a」 == 本地台词 $($localSet[$a]).ogg") } }
if ($asrDock.Count -eq 0) {
    Add-Check "A6" "反向项：本地台词没漏成云端 ASR（应 0 条）" "未观察到" @() "本时间窗内云端一条 ASR 都没有（对话没发生）—— 没法证明静音生效，先让 A5 通过再看这条"
} elseif ($leaks.Count -eq 0) {
    Add-Check "A6" "反向项：本地台词没漏成云端 ASR（应 0 条）" "PASS" @(("本窗口云端 ASR 共 {0} 条，与 {1} 的 {2} 条本地台词逐字相同的：0 条" -f $asrDock.Count, $Slot, $localSet.Count))
} else {
    Add-Check "A6" "反向项：本地台词没漏成云端 ASR（应 0 条）" "FAIL" $leaks ("有 {0} 条本地台词被云端 ASR 转成了文字（方案B 没生效）" -f $leaks.Count)
}

foreach ($c in @($script:Checks | Where-Object { $_.Id -notlike "A1*" -and $_.Id -ne "A0" })) { Show-Check $c }

# ===================================================================
#  5) 汇总 + 验收记录
# ===================================================================
$passN = @($script:Checks | Where-Object { $_.State -eq "PASS" }).Count
$failN = @($script:Checks | Where-Object { $_.State -eq "FAIL" }).Count
$unkN  = @($script:Checks | Where-Object { $_.State -ne "PASS" -and $_.State -ne "FAIL" }).Count
Say ""
Say $Bar
Say ("  汇总：PASS {0} ｜ FAIL {1} ｜ 未观察到 {2}   （共 {3} 条）" -f $passN, $failN, $unkN, $script:Checks.Count)
Say $Bar
if ($failN -gt 0) {
    Say "  可能原因（按这条排查）："
    Say "    1) 板子没配网：日志里若有「WifiConfigurationAp: Access Point started」，手机连热点"
    Say "       Xiaozhi-xxxx -> 浏览器开 http://192.168.4.1 填 Wi-Fi，板子会自己重启。"
    Say "    2) 没插紧 / 线是纯充电线：跑菜单第 13 项 -> 1（端口体检）。"
    Say "    3) 板子深睡：敲一下板子 / 按 KEY / 拔插电池，再跑本项。"
    Say "    4) 串口被监视器占着：先跑菜单第 13 项 -> 6（释放串口）。"
    Say "    5) 包没烧对：重跑菜单第 15 项（按产品档烧固件 + 资源包 + 绑 ag_角色_语言）。"
    Say "    6) 绑定没切：本项 A0 会直接报出来；跑菜单第 15 项会重新切并回读。"
}
if ($unkN -gt 0) {
    Say "  有条目「未观察到」：多数是动作没做到位（第 ②~⑧ 步），照上面的动作表再做一遍、重跑本项即可。"
}

if (-not $NoReport) {
    $md = New-Object System.Collections.ArrayList
    [void]$md.Add("# 玩偶触摸测试 · 自动验收记录")
    [void]$md.Add("")
    [void]$md.Add(("- 时间：{0}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss")))
    [void]$md.Add(("- 槽位：{0}" -f $Slot))
    [void]$md.Add(("- 串口：{0}    设备 MAC：{1}" -f $Port, $DeviceId))
    [void]$md.Add(("- MAC 来源：{0}" -f $MacSrc))
    [void]$md.Add(("- 产品档：**{0}**  角色 **{1}**  语言 **{2}**  档位 tag **{3}**（来源：{4}）" -f $Pf.Tag, $Pf.Role, $Pf.Lang, $Pf.Level, $Pf.Src))
    [void]$md.Add(("- 期望映射（A1b/A3 的判据，来自产品档 + config.h 的 DOLL_PAD_FN_*）：``{0}``" -f $expMap))
    [void]$md.Add(("- 四个触点：IO3 = {0} ｜ IO9 = {1} ｜ IO13 = {2} ｜ IO14 = {3}（引脚功能表：{4}）" -f $Pf.Io3, $Pf.Io9, $Pf.Io13, $Pf.Io14, $fnTableSrc))
    [void]$md.Add(("- 固件档位：{0}  阈值 {1}  sens level {2}  产物 {3}\xiaozhi.bin" -f $Lv.Tag, $Lv.Thresh, $Lv.Sens, $Lv.Builddir))
    [void]$md.Add(("- 阈值比对（A1d，按数值，容差 0.001）：期望阈值 **{0}**  ｜  实测阈值 **{1}**  ｜  档位名 **{2}**" -f $script:A1dExpTh, $script:A1dGotTh, $script:A1dTag))
    [void]$md.Add(("- 开机日志里的整数：milli={0}（自定义档的 threshold= 文本可能是 <unlisted>，数值看这个与上面那行）" -f $script:A1dMilli))
    [void]$md.Add(("- 摇晃参数（开机日志 motion desense 原文，7 个旋钮；不参与 PASS/FAIL）：{0}" -f $script:A1dDesense))
    [void]$md.Add(("- 播放音量（第 1 层 0~100；只记录、不参与 PASS/FAIL）：期望 **{0} / 100**（第 15 项记录，pin={1}，真源 = 该档 sdkconfig 的 CONFIG_ESP_SPOT_OUTPUT_VOLUME）｜ 实测（开机日志 audio volume 原文）**{2}**" -f $(if ($Lv.Volume -ne "") { $Lv.Volume } else { "（第 15 项没记）" }), $(if ($Lv.VolPin -ne "") { $Lv.VolPin } else { "?" }), $script:A1dVolume))
    [void]$md.Add(("- 档位来源：{0}" -f $Lv.Src))
    if ($expMapOk) {
        if ($legacyMapOk) {
            [void]$md.Add(("- 固件：产品档 {0}（build-test-profile.bat {0} flash）；这份产品档的四个触点与老**测试映射**固件逐字相同，所以 A1b 也认老那两行" -f $Pf.Tag))
        } else {
            [void]$md.Add(("- 固件：产品档 {0}（build-test-profile.bat {0} flash：中文唤醒 + 智控台 + **真实映射**，开机打的是 (profile) 那一行）" -f $Pf.Tag))
        }
    }
    [void]$md.Add(("- 动作窗口：{0} ~ {1}（{2} 秒）" -f $winStart.ToString("HH:mm:ss"), $winEnd.ToString("HH:mm:ss"), $ActionSeconds))
    [void]$md.Add(("- 汇总：PASS {0} ｜ FAIL {1} ｜ 未观察到 {2}（共 {3} 条）" -f $passN, $failN, $unkN, $script:Checks.Count))
    [void]$md.Add("")
    [void]$md.Add("## 一、结论总表")
    [void]$md.Add("")
    [void]$md.Add("| 条目 | 判据 | 结论 |")
    [void]$md.Add("|---|---|---|")
    foreach ($c in $script:Checks) {
        [void]$md.Add(("| {0} | {1} | {2} |" -f $c.Id, ($c.Name -replace '\|', '\|'), (Format-State $c.State)))
    }
    [void]$md.Add("")
    [void]$md.Add("## 二、逐条证据（原始日志行）")
    foreach ($c in $script:Checks) {
        [void]$md.Add("")
        [void]$md.Add(("### {0} {1}  {2}" -f $c.Id, (Format-State $c.State), $c.Name))
        if ($c.Why) { [void]$md.Add(("- 说明：{0}" -f $c.Why)) }
        if ($c.Evidence.Count -eq 0) {
            [void]$md.Add("- （没有可引用的原始行）")
        } else {
            [void]$md.Add('```')
            foreach ($e in $c.Evidence) { [void]$md.Add([string]$e) }
            [void]$md.Add('```')
        }
    }
    [void]$md.Add("")
    [void]$md.Add("## 三、原始日志路径")
    [void]$md.Add(("- 开机日志（{0}s，含复位）：{1}" -f $BootSeconds, $bootPath))
    [void]$md.Add(("- 动作窗口日志（{0}s，不复位）：{1}" -f $ActionSeconds, $actionPath))
    [void]$md.Add(("- 云端日志（docker logs 同时间窗）：{0}" -f $dockerPath))
    [void]$md.Add(("- 本记录：{0}" -f $reportPath))
    [void]$md.Add("")
    [void]$md.Add("## 四、验收动作表（照做一次就能复验）")
    [void]$md.Add("")
    [void]$md.Add(("- 本档：**{0}** 阈值 **{1}** sens level **{2}**（档位表 tools\touch-levels.txt；自定义档不在表里 —— A1d 拿**阈值数值**和串口日志比，不按档位号）" -f $Lv.Tag, $Lv.Text, $Lv.Sens))
    [void]$md.Add(("- 本产品档：**{0}**（角色 **{1}** / 语言 **{2}**；四个触点 = IO3 {3} / IO9 {4} / IO13 {5} / IO14 {6}）—— 判据来自产品档表 tools\touch-profiles.txt" -f $Pf.Tag, $Pf.Role, $Pf.Lang, $Pf.Io3, $Pf.Io9, $Pf.Io13, $Pf.Io14))
    [void]$md.Add("")
    [void]$md.Add("| # | 动作 | 期望日志 |")
    [void]$md.Add("|---|---|---|")
    [void]$md.Add(("| 1 | 说唤醒词（本档 = 角色 {0} 的唤醒词） | ``Wake word detected`` + ``play wake.ogg (N bytes)`` + 成对 ``local clip playing -> upstream muted`` / ``finished -> upstream resumed`` |" -f $Pf.Role))
    if ($expMapOk) {
        [void]$md.Add(("| 2 | {0} 摸两下 | {1} |" -f (Get-PadShort "IO13" $Pf.Io13), (Get-PadExpect $Pf.Io13)))
        [void]$md.Add(("| 3 | {0} 摸两下 | {1} |" -f (Get-PadShort "IO14" $Pf.Io14), (Get-PadExpect $Pf.Io14)))
        [void]$md.Add(("| 4 | {0} | {1} |" -f (Get-PadShort "IO3" $Pf.Io3), (Get-PadExpect $Pf.Io3)))
        [void]$md.Add(("| 5 | {0} | {1} |" -f (Get-PadShort "IO9" $Pf.Io9), (Get-PadExpect $Pf.Io9)))
    }
    [void]$md.Add("| 6 | IO7 音乐点 摸一下 | ``touch: bgm pad`` + ``bgm bgm_N.ogg requested`` |")
    [void]$md.Add("| 7 | 摇一摇（本档带摇晃降敏，要明显摇一下） | ``IMU (push/shake) detected, direction=`` -> 上行唤醒 ``Wake word detected`` -> ``play wake.ogg`` |")
    [void]$md.Add(("| 8 | 唤醒后说一句话（本档 = 角色 {0}） | 串口 ``>> <ASR>`` / ``<< <回复>``；云端 ``[aitoy] 同源后期已装配 voice=`` |" -f $Pf.Role))
    try {
        [System.IO.File]::WriteAllText($reportPath, (($md -join "`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
        Say ""
        Say ("  [OK] 验收记录已写：{0}" -f $reportPath)
    } catch {
        Say ("  [失败] 验收记录没写成：{0}" -f $_.Exception.Message)
    }
    Say ("  原始日志：{0}" -f $bootPath)
    Say ("            {0}" -f $actionPath)
    Say ("            {0}" -f $dockerPath)
}

if ($failN -gt 0) { exit 1 }
if ($unkN -gt 0) { exit 2 }
exit 0
