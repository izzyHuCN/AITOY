# -*- coding: utf-8 -*-
# item 16 (tools\touch-test-verify.ps1): read the playback volume recorded by item 15,
# write it into the acceptance record, and make the built-in fallback level v1b.
# The file is UTF-8 BOM + LF: keep both.
import sys

p = r'C:\AITOY\tools\touch-test-verify.ps1'
raw = open(p, 'rb').read()
bom = raw[:3] == b'\xef\xbb\xbf'
t = raw.decode('utf-8-sig')
n_brace_before = t.count('}')

pairs = []

# ---- header comment ----
pairs.append((
"""#          另外把开机日志里那行 "motion desense: ..."（7 个摇晃旋钮）抄进验收记录，""",
"""#          另外把开机日志里那行 "motion desense: ..."（7 个摇晃旋钮）抄进验收记录，
#          以及第 1 层播放音量：期望值取 _tmp\\touch-level.txt 的 volume=（第 15 项写的，
#          真源 = 该档 sdkconfig 的 CONFIG_ESP_SPOT_OUTPUT_VOLUME），实测值取开机日志的
#          "audio volume:" 那行。两者都只记录、**不参与 PASS/FAIL**（判 PASS/FAIL 的
#          只有 A1d 的**阈值数值**，容差 0.001）。"""))

# ---- 1) read the volume out of the level file ----
pairs.append((
"""$Lv = @{ Tag = ""; Thresh = ""; Text = ""; Sens = ""; Builddir = ""; Src = "" }""",
"""$Lv = @{ Tag = ""; Thresh = ""; Text = ""; Sens = ""; Builddir = ""; Src = ""; Volume = ""; VolPin = "" }"""))

pairs.append((
"""            "builddir"       { $Lv.Builddir = $v }
        }
    }
    $Lv.Src = $LevelFile""",
"""            "builddir"       { $Lv.Builddir = $v }
            "volume"         { $Lv.Volume = $v }
            "volume_pin"     { $Lv.VolPin = $v }
        }
    }
    $Lv.Src = $LevelFile"""))

# ---- 2) built-in fallback: v1b (item 15's default moved from v1 to v1b) ----
pairs.append((
"""if ([string]::IsNullOrWhiteSpace($Lv.Tag)) {
    $LvDefault = $true
    $Lv.Src = "（没有 $LevelFile -> 按默认档 v1 判定）"
    $Lv.Tag = "v1"; $Lv.Thresh = "0.050"; $Lv.Text = "0.050"; $Lv.Sens = "7"; $Lv.Builddir = "build-test-v1"
}
Say ("  [档位] {0}   阈值 {1}   sens level {2}   产物 {3}\\xiaozhi.bin" -f $Lv.Tag, $Lv.Thresh, $Lv.Sens, $Lv.Builddir)
Say ("         来源：{0}" -f $Lv.Src)
if ($LvDefault) { Say "         注意：第 15 项没记录档位，上面这一行是默认值 —— A1d 会按它判，别当成板上真的是 v1。" }""",
"""if ([string]::IsNullOrWhiteSpace($Lv.Tag)) {
    $LvDefault = $true
    $Lv.Src = "（没有 $LevelFile -> 按默认档 v1b 判定）"
    $Lv.Tag = "v1b"; $Lv.Thresh = "0.050"; $Lv.Text = "0.050"; $Lv.Sens = "9"; $Lv.Builddir = "build-test-v1b"
    $Lv.Volume = "100"; $Lv.VolPin = "1"
}
Say ("  [档位] {0}   阈值 {1}   sens level {2}   产物 {3}\\xiaozhi.bin" -f $Lv.Tag, $Lv.Thresh, $Lv.Sens, $Lv.Builddir)
if ($Lv.Volume -ne "") { Say ("  [音量] 第 1 层播放音量 = {0} / 100（pin={1}；第 15 项记录的那个数；只记录、不参与 PASS/FAIL）" -f $Lv.Volume, $(if ($Lv.VolPin -eq "") { "?" } else { $Lv.VolPin })) }
Say ("         来源：{0}" -f $Lv.Src)
if ($LvDefault) { Say "         注意：第 15 项没记录档位，上面这一行是默认值 —— A1d 会按它判，别当成板上真的是 v1b。" }"""))

# ---- 3) the record: expected volume next to the measured one ----
pairs.append((
"""    [void]$md.Add(("- 播放音量（开机日志 audio volume 原文 = 第 1 层 0~100 的实测值；只记录、不参与 PASS/FAIL）：{0}" -f $script:A1dVolume))""",
"""    [void]$md.Add(("- 播放音量（第 1 层 0~100；只记录、不参与 PASS/FAIL）：期望 **{0} / 100**（第 15 项记录，pin={1}，真源 = 该档 sdkconfig 的 CONFIG_ESP_SPOT_OUTPUT_VOLUME）｜ 实测（开机日志 audio volume 原文）**{2}**" -f $(if ($Lv.Volume -ne "") { $Lv.Volume } else { "（第 15 项没记）" }), $(if ($Lv.VolPin -ne "") { $Lv.VolPin } else { "?" }), $script:A1dVolume))"""))

for i, (a, b) in enumerate(pairs, 1):
    n = t.count(a)
    if n != 1:
        print('FAIL pair %d count=%d : %r' % (i, n, a[:80]))
        sys.exit(1)
    t = t.replace(a, b)

# brace sanity: text added inside strings may carry brace pairs, so what must hold
# is the BALANCE (opens == closes) - a dropped/re-added brace shows up right here.
if t.count('{') - t.count('}') != raw.decode('utf-8-sig').count('{') - raw.decode('utf-8-sig').count('}'):
    print('FAIL brace balance changed: {=%d }=%d' % (t.count('{'), t.count('}')))
    sys.exit(1)

out = t.encode('utf-8')
open(p, 'wb').write((b'\xef\xbb\xbf' if bom else b'') + out)
print('touch-test-verify.ps1 OK, pairs: %d, braces %d -> %d' % (len(pairs), n_brace_before, t.count('}')))
