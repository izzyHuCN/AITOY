# -*- coding: utf-8 -*-
"""tools\\touch-test-verify.ps1：
   ① A1d 改成按**阈值数值**比对（期望值取 _tmp\\touch-level.txt，容差 0.001）—— 自定义档没有档位号
   ② 默认档 v2 -> v1
   ③ 验收记录里写明「期望阈值 / 实测阈值 / 档位名」，并把 motion desense 那行（7 个摇晃旋钮）抄进去
   编码 UTF-8+BOM / LF，原样保留。"""
import io

P = r"C:\AITOY\tools\touch-test-verify.ps1"
t = io.open(P, "r", encoding="utf-8-sig", newline="").read()
o = t
def rep(a, b):
    global t
    assert t.count(a) == 1, "anchor x%d: %r" % (t.count(a), a[:80])
    t = t.replace(a, b)

# ---------- ① 文件头：A1d 的说明 ----------
rep(r"""#     A1d  档位/阈值一致：菜单第 15 项记录的档位（_tmp\touch-level.txt，真源
#          tools\touch-levels.txt）与串口日志里的
#          "touch sensitivity: threshold=<x> (sens level <n>)" 必须一致（v2/v2s 还要求
#          看到 motion desense: push_threshold_mg=300，即摇晃降敏真的编进去了）
""",
r"""#     A1d  阈值一致（2026-09-29 晚改：按**数值**比，不再按档位号）：
#          期望阈值 = 菜单第 15 项写在 _tmp\touch-level.txt 的 threshold（真源
#          tools\touch-levels.txt；自定义档是用户当场填的那个数，不在表里），
#          实测阈值 = 开机日志 "touch sensitivity: threshold=...: <x>" 同一行末尾的数值
#          （%.3f，写死了的编译期真值），|期望 - 实测| <= 0.001 才算过。
#          为什么按数值：自定义档根本没有档位号可比（tag=custom 不在表里），按号比会误判；
#          数值还有一个额外好处 —— 0.050 与 0.06 这种"看着差不多"的差异也能判出来。
#          另外把开机日志里那行 "motion desense: ..."（7 个摇晃旋钮）抄进验收记录，
#          方便以后核对"摇晃到底烧的是哪套参数"，但它不参与 PASS/FAIL。
""")

# ---------- ② 默认档 v2 -> v1 ----------
rep(r"""if ([string]::IsNullOrWhiteSpace($Lv.Tag)) {
    $LvDefault = $true
    $Lv.Src = "（没有 $LevelFile -> 按默认档 v2 判定）"
    $Lv.Tag = "v2"; $Lv.Thresh = "0.035"; $Lv.Text = "0.035"; $Lv.Sens = "5"; $Lv.Builddir = "build-test-v2"
}
""",
r"""if ([string]::IsNullOrWhiteSpace($Lv.Tag)) {
    $LvDefault = $true
    $Lv.Src = "（没有 $LevelFile -> 按默认档 v1 判定）"
    $Lv.Tag = "v1"; $Lv.Thresh = "0.050"; $Lv.Text = "0.050"; $Lv.Sens = "7"; $Lv.Builddir = "build-test-v1"
}
""")
rep(r"""if ($LvDefault) { Say "         注意：第 15 项没记录档位，上面这一行是默认值 —— A1d 会按它判，别当成板上真的是 v2。" }
""",
r"""if ($LvDefault) { Say "         注意：第 15 项没记录档位，上面这一行是默认值 —— A1d 会按它判，别当成板上真的是 v1。" }
""")

# ---------- ③ A1d 本体 ----------
old = r"""# --- A1d 档位/阈值一致（本次档位 vs 串口日志）---
$evA1d = @()
$evA1d += @(Get-MatchedLines $bootText 'touch sensitivity: threshold=')
$evA1d += @(Get-MatchedLines $bootText 'motion desense: push_threshold_mg=')
$logTh = @(Get-Captured $bootText 'touch sensitivity: threshold=(\S+)' 1)
$logSens = @(Get-Captured $bootText '\(sens level (\d+)\)' 1)
$logPush = @(Get-Captured $bootText 'motion desense: push_threshold_mg=(\d+)' 1)
$nameA1d = ("本次档位 = {0}（阈值 {1} / sens level {2}），串口日志里的同一行也要是它" -f $Lv.Tag, $Lv.Text, $Lv.Sens)
if ($logTh.Count -eq 0) {
    # 板上这一份固件根本没有阈值日志行：老固件（build-test\ 那份 2026-09-28 编的就没有）。
    Add-Check "A1d" $nameA1d "未观察到" $evA1d ("开机日志里没有 'touch sensitivity: threshold=' 这行 —— 板上固件早于「档位日志」这个特性（旧 build-test\ 就是），没法证明烧的是哪一档。重跑菜单第 15 项烧 base/v2/v2s 里的任一份，这行就有了")
} elseif (($logTh | Select-Object -First 1) -ne $Lv.Text -or ($logSens | Select-Object -First 1) -ne $Lv.Sens) {
    Add-Check "A1d" $nameA1d "FAIL" $evA1d ("日志里是 threshold={0} (sens level {1})，第 15 项记录的是 {2} (sens level {3}) —— 板上烧的和记录的**不是同一档**：要么重跑第 15 项按记录的档位烧，要么重跑第 15 项重新选档" -f ($logTh | Select-Object -First 1), ($logSens | Select-Object -First 1), $Lv.Text, $Lv.Sens)
} elseif ($Lv.Tag -ne "base" -and ($logPush.Count -eq 0 -or ($logPush | Select-Object -First 1) -ne "300")) {
    Add-Check "A1d" $nameA1d "FAIL" $evA1d ("档位/阈值对得上，但没看到摇晃降敏：期望 motion desense: push_threshold_mg=300，实际 {0} —— 这份固件少了降敏（旧档？）或者根本没打这行" -f ($(if ($logPush.Count -eq 0) { "没有这行" } else { $logPush -join "," })))
} else {
    Add-Check "A1d" $nameA1d "PASS" $evA1d
}
"""
assert t.count(old) == 1, "A1d anchor"
new = r"""# --- A1d 阈值一致（**按数值**：期望阈值 vs 开机日志里的实测阈值，容差 0.001）---
#  期望值来自 _tmp\touch-level.txt（第 15 项写的 threshold）。自定义档填的数不在真源表里，
#  没有档位号可比 —— 这正是本项按数值判的原因。
$evA1d = @()
$evA1d += @(Get-MatchedLines $bootText 'touch sensitivity: threshold=')
$evA1d += @(Get-MatchedLines $bootText 'motion desense: push_threshold_mg=')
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
"""
t = t.replace(old, new)

# ---------- ④ 验收记录里加两行 ----------
rep(r"""    [void]$md.Add(("- 固件档位：{0}  阈值 {1}  sens level {2}  产物 {3}\xiaozhi.bin" -f $Lv.Tag, $Lv.Thresh, $Lv.Sens, $Lv.Builddir))
""",
r"""    [void]$md.Add(("- 固件档位：{0}  阈值 {1}  sens level {2}  产物 {3}\xiaozhi.bin" -f $Lv.Tag, $Lv.Thresh, $Lv.Sens, $Lv.Builddir))
    [void]$md.Add(("- 阈值比对（A1d，按数值，容差 0.001）：期望阈值 **{0}**  ｜  实测阈值 **{1}**  ｜  档位名 **{2}**" -f $script:A1dExpTh, $script:A1dGotTh, $script:A1dTag))
    [void]$md.Add(("- 开机日志里的整数：milli={0}（自定义档的 threshold= 文本可能是 <unlisted>，数值看这个与上面那行）" -f $script:A1dMilli))
    [void]$md.Add(("- 摇晃参数（开机日志 motion desense 原文，7 个旋钮；不参与 PASS/FAIL）：{0}" -f $script:A1dDesense))
""")

rep(r"""    [void]$md.Add(("- 本档：**{0}** 阈值 **{1}** sens level **{2}**（真源 tools\touch-levels.txt；A1d 就是拿它和串口日志比）" -f $Lv.Tag, $Lv.Text, $Lv.Sens))
""",
r"""    [void]$md.Add(("- 本档：**{0}** 阈值 **{1}** sens level **{2}**（档位表 tools\touch-levels.txt；自定义档不在表里 —— A1d 拿**阈值数值**和串口日志比，不按档位号）" -f $Lv.Tag, $Lv.Text, $Lv.Sens))
""")

assert t != o
io.open(P, "w", encoding="utf-8-sig", newline="").write(t)
b = io.open(P, "rb").read()
print("[ok] touch-test-verify.ps1；bom", b[:3] == b"\xef\xbb\xbf", "crlf", b.count(b"\r\n"), "lf", b.count(b"\n"))
