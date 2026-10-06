# -*- coding: utf-8 -*-
"""tools\check-touch-levels.ps1：① 摇晃降敏期望值改从 build-test-sens.bat 的 set PUSHMG 取
   ② 支持第 15 项 4 号"自定义阈值"档。编码 UTF-8+BOM / LF 原样保留。"""
import io
P = r"C:\AITOY\tools\check-touch-levels.ps1"
t = io.open(P, "r", encoding="utf-8-sig", newline="").read()
o = t
def rep(a, b):
    global t
    assert t.count(a) == 1, "anchor x%d: %r" % (t.count(a), a[:80])
    t = t.replace(a, b)

rep(r"""#    3) 每个档位的 sdkconfig 文件在、且 CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI /
#       _SENS_LEVEL 与表一致
""",
r"""#    3) 每个档位的 sdkconfig 文件在、且 CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI /
#       _SENS_LEVEL 与表一致；摇晃降敏 CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG 与
#       build-test-sens.bat 该档的 set PUSHMG= 一致（v1=200 轻微 / v2v2s=300 /
#       base=150 —— "降多少敏"和"烧哪一档"必须是同一个数）
""")
rep(r"""#    7) _tmp\touch-level.txt（第 15 项记录的本次档位）若在，必须与表一致
""",
r"""#    7) _tmp\touch-level.txt（第 15 项记录的本次档位）若在，必须与表一致；
#       tag=custom 是第 15 项的 4 号选项（用户自己填的阈值）—— 不在表里是**正常的**，
#       只查它的阈值在合法范围内（0.005~0.06）且与 threshold_text / builddir 自洽
""")

rep("""$rows = New-Object System.Collections.ArrayList
""",
"""$pushMgOf = @{}          # tag -> build-test-sens.bat 该档的 set PUSHMG=（摇晃降敏的期望值）
$rows = New-Object System.Collections.ArrayList
""")

rep(r"""        $blk = $m.Groups[1].Value
        $want = @{
""",
r"""        $blk = $m.Groups[1].Value
        # 摇晃降敏的期望值不在真源表里（表是固定 8 字段），它住在 build-test-sens.bat，
        # 所以这里抓出来给第 3 步用 —— 以后加档只改 bat + 表，不用再来改本脚本。
        $mp = [regex]::Match($blk, '(?m)^\s*set\s+PUSHMG=(.*?)\s*$')
        if ($mp.Success) { $pushMgOf[$r.Tag] = $mp.Groups[1].Value.Trim() }
        else { Bad ("build-test-sens.bat 档位 $($r.Tag) 缺 set PUSHMG=（摇晃降敏的期望值）") }
        $want = @{
""")

rep(r"""    if ($r.Tag -eq "base") {
        # 基线圈不带摇晃降敏：允许"符号不在"（回退 150）或显式 150；出现 300 就是配错了
        if ($txt -match "(?m)^CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=(150)\s*$" -or $txt -notmatch "(?m)^CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=") {
            Ok ("$($r.Sdkconf)：不带摇晃降敏（150 / 回退 150），符合基线圈")
        } else {
            Bad ("$($r.Sdkconf) 是基线圈却带上了降敏值（只能是 150 或没有这个符号）")
        }
    } else {
        # 新档都带摇晃降敏（细节值由 build-test-sens.bat 自检 4/4 + bin grep 保证）
        if ($txt -match "(?m)^CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=300\s*$") { Ok ("$($r.Sdkconf)：带摇晃降敏 PUSH_THRESHOLD_MG=300") } else { Bad ("$($r.Sdkconf) 没带摇晃降敏（CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=300）") }
    }
""",
r"""    # 摇晃降敏：期望值 = build-test-sens.bat 该档的 set PUSHMG=（第 2 步解析）
    $expPush = $pushMgOf[$r.Tag]
    if (-not $expPush) {
        Skip ("档位 $($r.Tag)：没解析到 set PUSHMG=，跳过摇晃降敏这一项")
    } elseif ($expPush -eq "150") {
        # 150 = 旧值/基线：允许"符号不在"（config.h 回退 150）或显式写 150
        if ($txt -match "(?m)^CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=150\s*$" -or $txt -notmatch "(?m)^CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=") {
            Ok ("$($r.Sdkconf)：摇晃阈值 150 / 回退 150（= 不降敏，与 build-test-sens.bat 的 PUSHMG=150 一致）")
        } else {
            Bad ("$($r.Sdkconf) 该档 PUSHMG=150，sdkconfig 里却写了别的值（只能是 150 或没有这个符号）")
        }
    } else {
        if ($txt -match ("(?m)^CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=" + [regex]::Escape($expPush) + "\s*$")) {
            Ok ("$($r.Sdkconf)：摇晃阈值 PUSH_THRESHOLD_MG=$expPush（与 build-test-sens.bat 的 PUSHMG 一致）")
        } else {
            Bad ("$($r.Sdkconf) 里没有 CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=$expPush（build-test-sens.bat 该档 PUSHMG=$expPush）")
        }
    }
""")

rep(r"""    $hit = @($rows | Where-Object { $_.Tag -eq $kv["tag"] })
    if ($hit.Count -ne 1) { Bad ("_tmp\touch-level.txt 的 tag=「" + $kv["tag"] + "」在真源里找不到") }
""",
r"""    $hit = @($rows | Where-Object { $_.Tag -eq $kv["tag"] })
    if ($kv["tag"] -eq "custom") {
        # 第 15 项的 4 号选项：阈值由用户当场填，真源表里没有这一档（也不该有）。
        # 只查输入本身自洽：阈值是合法范围内的小数，且 threshold_text / builddir 对得上。
        $tv = 0.0
        $isNum = [double]::TryParse($kv["threshold"], [ref]$tv)
        if (-not $isNum -or $tv -lt 0.005 -or $tv -gt 0.06) {
            Bad ("_tmp\touch-level.txt 是自定义档，但 threshold=「" + $kv["threshold"] + "」不是 0.005~0.06 的小数")
        } elseif ([math]::Abs([double]$kv["threshold_text"] - $tv) -gt 0.0005) {
            Bad ("_tmp\touch-level.txt 是自定义档，threshold 与 threshold_text 对不上：" + $kv["threshold"] + " vs " + $kv["threshold_text"])
        } elseif ($kv["builddir"] -ne "build-test-custom") {
            Bad ("_tmp\touch-level.txt 是自定义档，builddir 应是 build-test-custom，实际「" + $kv["builddir"] + "」")
        } else {
            Ok ("_tmp\touch-level.txt 是自定义档（第 15 项 4 号选项）：阈值 " + $kv["threshold"] + "，产物 build-test-custom\，不查真源表（自定义档本来就不在表里）")
        }
    }
    elseif ($hit.Count -ne 1) { Bad ("_tmp\touch-level.txt 的 tag=「" + $kv["tag"] + "」在真源里找不到") }
""")

assert t != o
io.open(P, "w", encoding="utf-8-sig", newline="").write(t)
b = io.open(P, "rb").read()
print("[ok] check-touch-levels.ps1；bom", b[:3] == b"\xef\xbb\xbf", "crlf", b.count(b"\r\n"), "lf", b.count(b"\n"))
