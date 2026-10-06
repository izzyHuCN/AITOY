# -*- coding: utf-8 -*-
# 第 16 项验收脚本（续）：修正 A1b 的 else 分支 + A3 按产品档生成 + 动作表 + 验收记录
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
# P4b  A1b 剩下的两个分支（生产映射 / 完全没启动）
# ===================================================================
sub("""} elseif ((Test-LinePattern $bootText 'touch pads ready: nose=')) {
    Add-Check "A1b" "这跑的是测试映射固件（IO13=hand / IO14=foot）" "FAIL" @(Get-MatchedLines $bootText 'touch pads ready:') "板上是**生产映射**（belly/neck），不是测试映射 —— 重跑 build-test.bat flash"
} else {
    Add-Check "A1b" "这跑的是测试映射固件（IO13=hand / IO14=foot）" "未观察到" @() "开机日志里没有 touch pads 行（板子没启动到位）"
}""",
"""} elseif ((Test-LinePattern $bootText 'touch pads ready')) {
    Add-Check "A1b" $nameA1b "FAIL" @(Get-MatchedLines $bootText 'touch pads ready') ("板上的映射不是产品档 {0} 要的那一套（期望 {1}）—— 重跑菜单第 15 项按这个产品档烧" -f $Pf.Tag, $expMap)
} else {
    Add-Check "A1b" $nameA1b "未观察到" @() "开机日志里没有 touch pads 行（板子没启动到位）"
}""",
    'P4b A1b tail')

# ===================================================================
# P5  A3：按产品档生成四个触点的判据
# ===================================================================
sub("""Add-TouchCheck "A3a" "IO13 肚子点 -> hand_1 / hand_2 轮播" @("touch: hand 1", "touch: hand 2") @("hand_1.ogg", "hand_2.ogg") "动作窗口里没有 IO13 的记录（摸了吗？IO13 = 肚子点）"
Add-TouchCheck "A3b" "IO14 脖子点 -> foot_1 / foot_2 轮播" @("touch: foot 1", "touch: foot 2") @("foot_1.ogg", "foot_2.ogg") "动作窗口里没有 IO14 的记录（摸了吗？IO14 = 脖子点）"
Add-TouchCheck "A3c" "IO3 鼻子点短按 -> nose_1" @("touch: nose_1.ogg") @("nose_1.ogg") "动作窗口里没有 IO3 短按的记录"
Add-TouchCheck "A3d" "IO3 鼻子点长按 -> nose_long" @("touch: nose_long.ogg") @("nose_long.ogg") "动作窗口里没有 IO3 长按的记录（长按要按住约 2 秒）"
Add-TouchCheck "A3e" "IO9 帽子点 -> hat_1" @("touch: hat_1.ogg") @("hat_1.ogg") "动作窗口里没有 IO9 的记录"
""",
r'''# A3a..：四个触点**按产品档生成**（引脚顺序沿用 IO13 / IO14 / IO3 / IO9；santa 档生成出来的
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
# P6  Get-PadExpect 辅助函数 + 屏幕上那份动作表
# ===================================================================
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
'''    if ($expMapOk) {
        if ($legacyMapOk) {
            [void]$md.Add(("- 固件：产品档 {0}（build-test-profile.bat {0} flash）；这份产品档的四个触点与老**测试映射**固件逐字相同，所以 A1b 也认老那两行" -f $Pf.Tag))
        } else {
            [void]$md.Add(("- 固件：产品档 {0}（build-test-profile.bat {0} flash：中文唤醒 + 智控台 + **真实映射**，开机打的是 (profile) 那一行）" -f $Pf.Tag))
        }
    }
''',
    'P7 report firmware')

sub('''    [void]$md.Add(("| 1 | 说「圣诞老人」 | ``Wake word detected`` + ``play wake.ogg (N bytes)`` + 成对 ``local clip playing -> upstream muted`` / ``finished -> upstream resumed`` |")
    [void]$md.Add("| 2 | IO13 肚子点 摸两下 | ``touch: hand 1`` / ``touch: hand 2`` + ``play hand_1.ogg`` / ``hand_2.ogg`` |")
    [void]$md.Add("| 3 | IO14 脖子点 摸两下 | ``touch: foot 1`` / ``touch: foot 2`` + ``play foot_1.ogg`` / ``foot_2.ogg`` |")
    [void]$md.Add("| 4 | IO3 鼻子点 短按 + 长按 | ``touch: nose_1.ogg`` / ``touch: nose_long.ogg`` |")
    [void]$md.Add("| 5 | IO9 帽子点 摸一下 | ``touch: hat_1.ogg`` |")
''',
'''    [void]$md.Add(("| 1 | 说唤醒词（本档 = 角色 {0} 的唤醒词） | ``Wake word detected`` + ``play wake.ogg (N bytes)`` + 成对 ``local clip playing -> upstream muted`` / ``finished -> upstream resumed`` |" -f $Pf.Role))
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
'''    [void]$md.Add(("| 8 | 唤醒后说一句话（本档 = 角色 {0}） | 串口 ``>> <ASR>`` / ``<< <回复>``；云端 ``[aitoy] 同源后期已装配 voice=`` |" -f $Pf.Role))
''',
    'P7 report action 8')

sub('''    [void]$md.Add(("- 本档：**{0}** 阈值 **{1}** sens level **{2}**（档位表 tools\\touch-levels.txt；自定义档不在表里 —— A1d 拿**阈值数值**和串口日志比，不按档位号）" -f $Lv.Tag, $Lv.Text, $Lv.Sens))
''',
'''    [void]$md.Add(("- 本档：**{0}** 阈值 **{1}** sens level **{2}**（档位表 tools\\touch-levels.txt；自定义档不在表里 —— A1d 拿**阈值数值**和串口日志比，不按档位号）" -f $Lv.Tag, $Lv.Text, $Lv.Sens))
    [void]$md.Add(("- 本产品档：**{0}**（角色 **{1}** / 语言 **{2}**；四个触点 = IO3 {3} / IO9 {4} / IO13 {5} / IO14 {6}）—— 判据来自产品档表 tools\\touch-profiles.txt" -f $Pf.Tag, $Pf.Role, $Pf.Lang, $Pf.Io3, $Pf.Io9, $Pf.Io13, $Pf.Io14))
''',
    'P7 report action4 head')

open(p, 'wb').write(b'\xef\xbb\xbf' + t.replace('\r\n', '\n').encode('utf-8'))
print('ps1 continuation done')
