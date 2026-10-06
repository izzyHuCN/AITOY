# -*- coding: utf-8 -*-
# 第 16 项验收脚本：从**产品档**读期望映射与角色/语言（A1b/A3 不再写死 hand/foot）。
# 编码/换行必须原样：UTF-8 BOM + LF。
p = r'C:\AITOY\tools\touch-test-verify.ps1'
raw = open(p, 'rb').read()
assert raw[:3] == b'\xef\xbb\xbf', 'BOM missing'
t = raw.decode('utf-8-sig')
assert t.count('\r\n') == 0, 'file is not LF-only'


def sub(old, new, tag):
    global t
    n = t.count(old)
    if n != 1:
        raise SystemExit('ASSERT FAIL [%s]: matched %d times' % (tag, n))
    t = t.replace(old, new)
    print('  ok:', tag)


# ===================================================================
# P1  头部说明
# ===================================================================
sub("""#     A1b  开机日志：这确实是测试映射固件（两行 TOUCH TEST MAPPING / touch pads ready）
""",
"""#     A1b  开机日志：这确实是**本次产品档**的固件（期望映射那一行，逐字比）：
#          产品档 = _tmp\\touch-profile.txt（菜单第 15 项写的：产品tag/角色/语言/档位/四个触点），
#          它的真源是 tools\\touch-profiles.txt。期望串形如
#              touch pads ready (profile): IO3=belly(4) IO9=head(2) IO13=hand(2) IO14=foot(2)
#          （santa 档的四个触点 = nose/hat/hand/foot，与老 build-test 的**测试映射**逐字相同，
#           所以老那两行 TOUCH TEST MAPPING / touch pads ready (test mapping) 也认。）
""",
    'P1 A1b doc')

sub("""#     A3a  IO13 肚子点 -> hand_1 / hand_2 轮播
#     A3b  IO14 脖子点 -> foot_1 / foot_2 轮播
#     A3c  IO3  鼻子点短按 -> nose_1
#     A3d  IO3  鼻子点长按 -> nose_long
#     A3e  IO9  帽子点 -> hat_1
#     A3f  IO7  音乐点 -> bgm pad + bgm_N
""",
"""#     A3a..A3e 四个触点（**按产品档**生成，不再写死 hand/foot）：
#          IO13 / IO14 / IO3 / IO9 各一条，功能名与 clip 从产品档 + config.h 的
#          DOLL_PAD_FN_* 表推出来；轮播触点要求见到前 min(条数,2) 条
#          （nose 短按 + 长按拆成两条）。santa 档生成出来的就是原来的 A3a~A3e。
#     A3f  IO7 音乐点 -> bgm pad + bgm_N
""",
    'P1 A3 doc')

sub("""#     powershell ... -LevelFile C:\\AITOY\\_tmp\\touch-level.txt   指定"本次档位"记录
#          （默认就是这个路径，由菜单第 15 项写；不写档位文件 = 按默认档 v2 判定并说明）
""",
"""#     powershell ... -LevelFile C:\\AITOY\\_tmp\\touch-level.txt   指定"本次档位"记录
#          （默认就是这个路径，由菜单第 15 项写；不写档位文件 = 按默认档 v1b 判定并说明）
#     powershell ... -ProfileFile C:\\AITOY\\_tmp\\touch-profile.txt 指定"本次产品档"记录
#          （默认就是这个路径，由菜单第 15 项写；不写 = 按默认 santa 产品档判定并说明）
""",
    'P1 usage')

# ===================================================================
# P2  参数
# ===================================================================
sub("""    [string]$LevelFile = "C:\\AITOY\\_tmp\\touch-level.txt",
    [string]$LevelTable = "C:\\AITOY\\tools\\touch-levels.txt",
""",
"""    [string]$LevelFile = "C:\\AITOY\\_tmp\\touch-level.txt",
    [string]$LevelTable = "C:\\AITOY\\tools\\touch-levels.txt",
    # 本次**产品档**从哪读（菜单第 15 项写的那份）：产品tag / 角色 / 语言 / 档位 / 四个触点。
    # 第 16 项的**期望映射**与角色/语言从它来（A1b/A3 不再写死 hand/foot）。
    [string]$ProfileFile = "C:\\AITOY\\_tmp\\touch-profile.txt",
    [string]$ProfileTable = "C:\\AITOY\\tools\\touch-profiles.txt",
""",
    'P2 params')

# ===================================================================
# P3  产品档装载 + 引脚功能表（放在"本次档位"块之前，标题之后）
# ===================================================================
PROFILE_BLOCK = r'''# ===================================================================
#  本次**产品档**：菜单第 15 项写在 _tmp\touch-profile.txt 里（真源 tools\touch-profiles.txt）。
#  第 16 项的**期望映射**与角色/语言从它来：
#    A1b  期望那一行 = "touch pads ready (profile): IO3=x(n) IO9=x(n) IO13=x(n) IO14=x(n)"
#    A3   四个触点答哪几条 clip = 产品档的功能名 -> config.h 的 DOLL_PAD_FN_* 表
#  没有这个文件 = 第 15 项还没选过产品档：按默认 santa 产品档判定，并且明说。
# ===================================================================
$Pf = @{ Tag = ""; Role = ""; Lang = ""; Level = ""; Io3 = ""; Io9 = ""; Io13 = ""; Io14 = ""; Src = ""; Default = $false }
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
        })
    }
}
function Use-ProfileRow($r) {
    $script:Pf.Tag = $r.Tag; $script:Pf.Role = $r.Role; $script:Pf.Lang = $r.Lang; $script:Pf.Level = $r.Level
    $script:Pf.Io3 = $r.Io3; $script:Pf.Io9 = $r.Io9; $script:Pf.Io13 = $r.Io13; $script:Pf.Io14 = $r.Io14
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
        $Pf.Tag = "santa"; $Pf.Role = "santa"; $Pf.Lang = "zh"; $Pf.Level = "v1b"
        $Pf.Io3 = "nose"; $Pf.Io9 = "hat"; $Pf.Io13 = "hand"; $Pf.Io14 = "foot"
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
        hand  = [pscustomobject]@{ Name = "hand";  Prefix = "hand_";  Fixed = "";            Long = "";              Cnt = 2 }
        foot  = [pscustomobject]@{ Name = "foot";  Prefix = "foot_";  Fixed = "";            Long = "";              Cnt = 2 }
        belly = [pscustomobject]@{ Name = "belly"; Prefix = "belly_"; Fixed = "";            Long = "";              Cnt = 4 }
        head  = [pscustomobject]@{ Name = "head";  Prefix = "head_";  Fixed = "";            Long = "";              Cnt = 2 }
        nose  = [pscustomobject]@{ Name = "nose";  Prefix = "";       Fixed = "nose_1.ogg";  Long = "nose_long.ogg"; Cnt = 2 }
        hat   = [pscustomobject]@{ Name = "hat";   Prefix = "";       Fixed = "hat_1.ogg";   Long = "";              Cnt = 1 }
        neck  = [pscustomobject]@{ Name = "neck";  Prefix = "";       Fixed = "neck_1.ogg";  Long = "";              Cnt = 1 }
        off   = [pscustomobject]@{ Name = "off";   Prefix = "";       Fixed = "";            Long = "";              Cnt = 0 }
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
# 期望映射那一行（与 build-test-profile.bat / config.h 同一句格式）
$expMap = ""
$expMapOk = $false
if ($Pf.Io3 -and $fnTable.ContainsKey($Pf.Io3) -and $fnTable.ContainsKey($Pf.Io9) `
    -and $fnTable.ContainsKey($Pf.Io13) -and $fnTable.ContainsKey($Pf.Io14)) {
    $expMap = ("touch pads ready (profile): IO3={0}({1}) IO9={2}({3}) IO13={4}({5}) IO14={6}({7})" -f `
        $Pf.Io3, $fnTable[$Pf.Io3].Cnt, $Pf.Io9, $fnTable[$Pf.Io9].Cnt, `
        $Pf.Io13, $fnTable[$Pf.Io13].Cnt, $Pf.Io14, $fnTable[$Pf.Io14].Cnt)
    $expMapOk = $true
}
# santa 档（nose/hat/hand/foot）与老 build-test 的测试映射逐字相同 -> A1b 也认老那两行
$legacyMapOk = ($Pf.Io3 -eq "nose" -and $Pf.Io9 -eq "hat" -and $Pf.Io13 -eq "hand" -and $Pf.Io14 -eq "foot")

Say ""
Say $Bar
Say ("  [产品档] {0}   角色 {1} / 语言 {2}   档位 {3}" -f $Pf.Tag, $Pf.Role, $Pf.Lang, $Pf.Level)
Say ("           四个触点：IO3={0}  IO9={1}  IO13={2}  IO14={3}" -f $Pf.Io3, $Pf.Io9, $Pf.Io13, $Pf.Io14)
if ($expMapOk) { Say ("           期望映射：{0}" -f $expMap) } else { Say ("           [提示] 产品档的四个触点里有不认识的取值 —— 期望映射拼不出来（A1b/A3 会按"未观察到"处理）") }
Say ("           来源：{0}" -f $Pf.Src)
if ($Pf.Default) { Say "           注意：第 15 项没记录产品档，上面这一行是按真源表/默认推的 —— 别当成板上真的是这个档。" }
Say ("           引脚功能表：{0}" -f $fnTableSrc)
Say $Bar

'''
sub("""Say ""
Say $Bar
Say ("  玩偶触摸测试 · 自动验收      {0}" -f $Slot)
Say $Bar
""",
"""Say ""
Say $Bar
Say ("  玩偶触摸测试 · 自动验收      {0}" -f $Slot)
Say $Bar
""" + PROFILE_BLOCK,
    'P3 profile block')

# ===================================================================
# P4  A1b：按产品档的期望映射判
# ===================================================================
sub("""# --- A1b 测试映射固件 ---
$evA1b = @()
$evA1b += @(Get-MatchedLines $bootText 'TOUCH TEST MAPPING')
$evA1b += @(Get-MatchedLines $bootText 'touch pads ready \\(test mapping\\)')
if ($evA1b.Count -ge 2) {
    Add-Check "A1b" "这跑的是测试映射固件（IO13=hand / IO14=foot）" "PASS" $evA1b
} elseif ($evA1b.Count -eq 1) {
    Add-Check "A1b" "这跑的是测试映射固件（IO13=hand / IO14=foot）" "FAIL" $evA1b "两行测试映射日志只见到 1 行（正常两行都在）—— 固件可能不是 build-test"
}""",
"""# --- A1b 产品档的真实映射（期望串从产品档来，不写死 hand/foot）---
$nameA1b = ("这跑的是产品档 {0} 的固件（期望映射 {1}）" -f $Pf.Tag, $expMap)
$evA1b = @()
$evA1b += @(Get-MatchedLines $bootText ([regex]::Escape($expMap)))
$evA1bLegacy = @()
$evA1bLegacy += @(Get-MatchedLines $bootText 'TOUCH TEST MAPPING')
$evA1bLegacy += @(Get-MatchedLines $bootText 'touch pads ready \\(test mapping\\)')
if (-not $expMapOk) {
    Add-Check "A1b" $nameA1b "未观察到" @() "产品档 $($Pf.Tag) 的四个触点里有不认识的取值（IO3=$($Pf.Io3) IO9=$($Pf.Io9) IO13=$($Pf.Io13) IO14=$($Pf.Io14)）—— 期望映射拼不出来；看 tools\\touch-profiles.txt 那一行"
} elseif ($evA1b.Count -ge 1) {
    Add-Check "A1b" $nameA1b "PASS" $evA1b
} elseif ($legacyMapOk -and $evA1bLegacy.Count -ge 2) {
    Add-Check "A1b" $nameA1b "PASS" $evA1bLegacy "（板上是**老测试映射**固件 build-test-sens.bat；它的四个触点 nose/hat/hand/foot 与产品档 santa 逐字相同，所以这条算过。产品档固件本身打的是上面那句 (profile)）"
} elseif ($evA1bLegacy.Count -ge 1) {
    Add-Check "A1b" $nameA1b "FAIL" $evA1bLegacy "老测试映射日志只见到 1 行（正常两行都在）—— 固件可能编到一半"
}""",
    'P4 A1b')

# A1b 的 else 分支（原来是生产映射那一条）
sub("""} else {
    Add-Check "A1b" "这跑的是测试映射固件（IO13=hand / IO14=foot）" "FAIL" @(Get-MatchedLines $bootText 'touch pads ready:') "板上是**生产映射**（belly/neck），不是测试映射 —— 重跑 build-test.bat flash"
} else {
    Add-Check "A1b" "这跑的是测试映射固件（IO13=hand / IO14=foot）" "未观察到" @() "开机日志里没有 touch pads 行（板子没启动到位）"
}""",
"""} else {
    Add-Check "A1b" $nameA1b "FAIL" @(Get-MatchedLines $bootText 'touch pads ready') ("板上的映射不是产品档 {0} 要的那一套（期望 {1}）—— 重跑菜单第 15 项按这个产品档烧" -f $Pf.Tag, $expMap)
} else {
    Add-Check "A1b" $nameA1b "未观察到" @() "开机日志里没有 touch pads 行（板子没启动到位）"
}""",
    'P4 A1b else')

# ===================================================================
# P5  A3：按产品档生成四个触点的判据
# ===================================================================
sub("""Add-TouchCheck "A3a" "IO13 肚子点 -> hand_1 / hand_2 轮播" @("touch: hand 1", "touch: hand 2") @("hand_1.ogg", "hand_2.ogg") "动作窗口里没有 IO13 的记录（摸了吗？IO13 = 肚子点）"
Add-TouchCheck "A3b" "IO14 脖子点 -> foot_1 / foot_2 轮播" @("touch: foot 1", "touch: foot 2") @("foot_1.ogg", "foot_2.ogg") "动作窗口里没有 IO14 的记录（摸了吗？IO14 = 脖子点）"
Add-TouchCheck "A3c" "IO3 鼻子点短按 -> nose_1" @("touch: nose_1.ogg") @("nose_1.ogg") "动作窗口里没有 IO3 短按的记录"
Add-TouchCheck "A3d" "IO3 鼻子点长按 -> nose_long" @("touch: nose_long.ogg") @("nose_long.ogg") "动作窗口里没有 IO3 长按的记录（长按要按住约 2 秒）"
Add-TouchCheck "A3e" "IO9 帽子点 -> hat_1" @("touch: hat_1.ogg") @("hat_1.ogg") "动作窗口里没有 IO9 的记录"
""",
r'''# A3a..：四个触点**按产品档生成**（引脚顺序沿用 IO13 / IO14 / IO3 / IO9，santa 档生成出来的
# 与原 A3a~A3e 一一对应）。轮播触点要求见到前 min(条数, 2) 条；nose 拆成短按 + 长按两条。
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
''',
    'P5 A3')

# ===================================================================
# P6  动作表（屏幕上那份）：按产品档的四个触点
# ===================================================================
sub(r'''Say "   ② IO13 肚子点 摸两下        -> 应 touch: hand 1 / hand 2 + play hand_1.ogg / hand_2.ogg"
Say "   ③ IO14 脖子点 摸两下        -> 应 touch: foot 1 / foot 2 + play foot_1.ogg / foot_2.ogg"
Say "   ④ IO3  鼻子点 短按一下+长按 -> 应 touch: nose_1.ogg / touch: nose_long.ogg"
Say "   ⑤ IO9  帽子点 摸一下        -> 应 touch: hat_1.ogg"
''',
r'''if ($expMapOk) {
    Say ("   ② {0} -> {1}" -f (Get-PadShort "IO13" $Pf.Io13), (Get-PadExpect $Pf.Io13))
    Say ("   ③ {0} -> {1}" -f (Get-PadShort "IO14" $Pf.Io14), (Get-PadExpect $Pf.Io14))
    Say ("   ④ {0} -> {1}" -f (Get-PadShort "IO3"  $Pf.Io3),  (Get-PadExpect $Pf.Io3))
    Say ("   ⑤ {0} -> {1}" -f (Get-PadShort "IO9"  $Pf.Io9),  (Get-PadExpect $Pf.Io9))
} else {
    Say "   ②③④⑤ 四个触点：产品档的取值不认识，期望日志见上面的 [提示]"
}
''',
    'P6 action table')

# Get-PadExpect 辅助函数（放在 Get-PadShort 后面）
sub('''function Get-PadShort([string]$io, [string]$fn) {
    # 给标题用：既有引脚号也有功能与中文（物理摸点按**功能**走：产品档说这个引脚答什么）
    return ("{0}（{1} = {2}）" -f $io, $fn, (Get-FnCn $fn))
}
''',
'''function Get-PadShort([string]$io, [string]$fn) {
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
''',
    'P6 Get-PadExpect')

# ===================================================================
# P7  验收记录：写明 角色/语言/映射/档位/音量
# ===================================================================
sub('''    [void]$md.Add(("- 固件档位：{0}  阈值 {1}  sens level {2}  产物 {3}\\xiaozhi.bin" -f $Lv.Tag, $Lv.Thresh, $Lv.Sens, $Lv.Builddir))
''',
'''    [void]$md.Add(("- 产品档：**{0}**  角色 **{1}**  语言 **{2}**  档位 tag **{3}**（来源：{4}）" -f $Pf.Tag, $Pf.Role, $Pf.Lang, $Pf.Level, $Pf.Src))
    [void]$md.Add(("- 期望映射（A1b/A3 的判据，来自产品档 + config.h 的 DOLL_PAD_FN_*）：``{0}``" -f $expMap))
    [void]$md.Add(("- 四个触点：IO3 = {0} ｜ IO9 = {1} ｜ IO13 = {2} ｜ IO14 = {3}（引脚功能表：{4}）" -f $Pf.Io3, $Pf.Io9, $Pf.Io13, $Pf.Io14, $fnTableSrc))
    [void]$md.Add(("- 固件档位：{0}  阈值 {1}  sens level {2}  产物 {3}\\xiaozhi.bin" -f $Lv.Tag, $Lv.Thresh, $Lv.Sens, $Lv.Builddir))
''',
    'P7 report head')

sub('''    [void]$md.Add(("- 固件：测试映射（build-test-sens.bat {0}：中文唤醒 + 智控台 + CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING=y）" -f $Lv.Tag))
''',
'''    if ($legacyMapOk -and $Lv.Tag -ne "") {
        [void]$md.Add(("- 固件：产品档 {0}（build-test-profile.bat {0} flash）；这份产品档的四个触点与老**测试映射**固件逐字相同，所以 A1b 也认老那两行" -f $Pf.Tag))
    } else {
        [void]$md.Add(("- 固件：产品档 {0}（build-test-profile.bat {0} flash：中文唤醒 + 智控台 + **真实映射**，开机打的是 (profile) 那一行）" -f $Pf.Tag))
    }
''',
    'P7 report firmware')

sub('''    [void]$md.Add("| 1 | 说「圣诞老人」 | ``Wake word detected`` + ``play wake.ogg (N bytes)`` + 成对 ``local clip playing -> upstream muted`` / ``finished -> upstream resumed`` |")
    [void]$md.Add("| 2 | IO13 肚子点 摸两下 | ``touch: hand 1`` / ``touch: hand 2`` + ``play hand_1.ogg`` / ``hand_2.ogg`` |")
    [void]$md.Add("| 3 | IO14 脖子点 摸两下 | ``touch: foot 1`` / ``touch: foot 2`` + ``play foot_1.ogg`` / ``foot_2.ogg`` |")
    [void]$md.Add("| 4 | IO3 鼻子点 短按 + 长按 | ``touch: nose_1.ogg`` / ``touch: nose_long.ogg`` |")
    [void]$md.Add("| 5 | IO9 帽子点 摸一下 | ``touch: hat_1.ogg`` |")
''',
'''    [void]$md.Add("| 1 | 说唤醒词（本档 = 角色 $($Pf.Role) 的唤醒词） | ``Wake word detected`` + ``play wake.ogg (N bytes)`` + 成对 ``local clip playing -> upstream muted`` / ``finished -> upstream resumed`` |")
    if ($expMapOk) {
        [void]$md.Add(("| 2 | {0} 摸两下 | {1} |" -f (Get-PadShort "IO13" $Pf.Io13), (Get-PadExpect $Pf.Io13)))
        [void]$md.Add(("| 3 | {0} 摸两下 | {1} |" -f (Get-PadShort "IO14" $Pf.Io14), (Get-PadExpect $Pf.Io14)))
        [void]$md.Add(("| 4 | {0} | {1} |" -f (Get-PadShort "IO3" $Pf.Io3), (Get-PadExpect $Pf.Io3)))
        [void]$md.Add(("| 5 | {0} | {1} |" -f (Get-PadShort "IO9" $Pf.Io9), (Get-PadExpect $Pf.Io9)))
    }
''',
    'P7 report action table')

sub('''    [void]$md.Add(("| 8 | 唤醒后说「讲个圣诞故事」 | 串口 ``>> <ASR>`` / ``<< <回复>``；云端 ``[aitoy] 同源后期已装配 voice=`` |"))
''',
'''    [void]$md.Add(("| 8 | 唤醒后说一句话（本档 = 角色 $($Pf.Role)） | 串口 ``>> <ASR>`` / ``<< <回复>``；云端 ``[aitoy] 同源后期已装配 voice=`` |"))
''',
    'P7 report action 8')

sub('''    [void]$md.Add(("- 本档：**{0}** 阈值 **{1}** sens level **{2}**（档位表 tools\\touch-levels.txt；自定义档不在表里 —— A1d 拿**阈值数值**和串口日志比，不按档位号）" -f $Lv.Tag, $Lv.Text, $Lv.Sens))
''',
'''    [void]$md.Add(("- 本档：**{0}** 阈值 **{1}** sens level **{2}**（档位表 tools\\touch-levels.txt；自定义档不在表里 —— A1d 拿**阈值数值**和串口日志比，不按档位号）" -f $Lv.Tag, $Lv.Text, $Lv.Sens))
    [void]$md.Add(("- 本产品档：**{0}**（角色 **{1}** / 语言 **{2}**；四个触点 = IO3 {3} / IO9 {4} / IO13 {5} / IO14 {6}）—— 判据来自产品档表 tools\\touch-profiles.txt" -f $Pf.Tag, $Pf.Role, $Pf.Lang, $Pf.Io3, $Pf.Io9, $Pf.Io13, $Pf.Io14))
''',
    'P7 report action table head')

# $Slot / $Agent 后面不能再用旧的"写死 santa"提示
sub('''Say ("  玩偶触摸测试 · 自动验收      {0}" -f $Slot)
''',
'''Say ("  玩偶触摸测试 · 自动验收      {0}" -f $Slot)
''',
    'P7 noop title')

open(p, 'wb').write(b'\xef\xbb\xbf' + t.replace('\r\n', '\n').encode('utf-8'))
print('ps1 edits done')
