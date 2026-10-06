# -*- coding: utf-8 -*-
# Add the "layer-1 playback volume" cross-check to tools\check-touch-levels.ps1.
# The file is UTF-8 with BOM + CRLF; keep exactly that.
import sys

p = r'C:\AITOY\tools\check-touch-levels.ps1'
raw = open(p, 'rb').read()
bom = raw[:3] == b'\xef\xbb\xbf'
t = raw.decode('utf-8-sig')


def J(s):
    return s


pairs = []

# ---- 1) header: document the new check ----
pairs.append((
"""#    3) 每个档位的 sdkconfig 文件在、且 CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI /
#       _SENS_LEVEL 与表一致；摇晃降敏 CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG 与
#       build-test-sens.bat 该档的 set PUSHMG= 一致（v1=200 轻微 / v2v2s=300 /
#       base=150 —— "降多少敏"和"烧哪一档"必须是同一个数）""",
"""#    3) 每个档位的 sdkconfig 文件在、且 CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI /
#       _SENS_LEVEL 与表一致；摇晃降敏 CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG 与
#       build-test-sens.bat 该档的 set PUSHMG= 一致（v1b=180 / v1 loud=200 /
#       v2v2s=300 / base=150 —— "降多少敏"和"烧哪一档"必须是同一个数）；
#       第 1 层播放音量 CONFIG_ESP_SPOT_OUTPUT_VOLUME / _PIN（没符号 = config.h 回退
#       70 / pin=0）与 build-test-sens.bat 该档的 set VOLUME= / set VOLPIN= 一致
#       （v1b / loud = 100 / pin=1，其余 = 70 / pin=0）—— 不然"音量拉满档"可能其实
#       编的是 70，菜单第 15 项写进 _tmp\\touch-level.txt 的音量也会跟着假"""))

# ---- 2) collect the per-level volume in step 2 ----
pairs.append((
"""$pushMgOf = @{}          # tag -> build-test-sens.bat 该档的 set PUSHMG=（摇晃降敏的期望值）""",
"""$pushMgOf = @{}          # tag -> build-test-sens.bat 该档的 set PUSHMG=（摇晃降敏的期望值）
$volOf    = @{}          # tag -> build-test-sens.bat 该档的 set VOLUME=（第 1 层播放音量）
$volPinOf = @{}          # tag -> build-test-sens.bat 该档的 set VOLPIN=（0/1，是否压过 NVS）"""))

pairs.append((
"""        $mp = [regex]::Match($blk, '(?m)^\\s*set\\s+PUSHMG=(.*?)\\s*$')
        if ($mp.Success) { $pushMgOf[$r.Tag] = $mp.Groups[1].Value.Trim() }
        else { Bad ("build-test-sens.bat 档位 $($r.Tag) 缺 set PUSHMG=（摇晃降敏的期望值）") }""",
"""        $mp = [regex]::Match($blk, '(?m)^\\s*set\\s+PUSHMG=(.*?)\\s*$')
        if ($mp.Success) { $pushMgOf[$r.Tag] = $mp.Groups[1].Value.Trim() }
        else { Bad ("build-test-sens.bat 档位 $($r.Tag) 缺 set PUSHMG=（摇晃降敏的期望值）") }
        # 第 1 层播放音量同理：期望值住在 build-test-sens.bat，sdkconfig 要跟它一致（第 3 步验）
        $mv = [regex]::Match($blk, '(?m)^\\s*set\\s+VOLUME=(.*?)\\s*$')
        if ($mv.Success) { $volOf[$r.Tag] = $mv.Groups[1].Value.Trim() }
        else { Bad ("build-test-sens.bat 档位 $($r.Tag) 缺 set VOLUME=（第 1 层播放音量）") }
        $mvp = [regex]::Match($blk, '(?m)^\\s*set\\s+VOLPIN=(.*?)\\s*$')
        if ($mvp.Success) { $volPinOf[$r.Tag] = $mvp.Groups[1].Value.Trim() }
        else { Bad ("build-test-sens.bat 档位 $($r.Tag) 缺 set VOLPIN=（第 1 层音量是否压过 NVS）") }"""))

# ---- 3) check the sdkconfig volume against the bat ----
pairs.append((
"""    } else {
        if ($txt -match ("(?m)^CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=" + [regex]::Escape($expPush) + "\\s*$")) {
            Ok ("$($r.Sdkconf)：摇晃阈值 PUSH_THRESHOLD_MG=$expPush（与 build-test-sens.bat 的 PUSHMG 一致）")
        } else {
            Bad ("$($r.Sdkconf) 里没有 CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=$expPush（build-test-sens.bat 该档 PUSHMG=$expPush）")
        }
    }
}""",
"""    } else {
        if ($txt -match ("(?m)^CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=" + [regex]::Escape($expPush) + "\\s*$")) {
            Ok ("$($r.Sdkconf)：摇晃阈值 PUSH_THRESHOLD_MG=$expPush（与 build-test-sens.bat 的 PUSHMG 一致）")
        } else {
            Bad ("$($r.Sdkconf) 里没有 CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=$expPush（build-test-sens.bat 该档 PUSHMG=$expPush）")
        }
    }
    # 第 1 层播放音量：期望值 = build-test-sens.bat 该档的 set VOLUME= / set VOLPIN=（第 2 步解析）。
    # 70 = 现值/生产缺省：允许"符号不在"（config.h 回退 70）或显式写 70 —— 与生产四份一致。
    $expVol = $volOf[$r.Tag]
    $expPin = $volPinOf[$r.Tag]
    if (-not $expVol -or -not $expPin) {
        Skip ("档位 $($r.Tag)：没解析到 set VOLUME= / set VOLPIN=，跳过播放音量这一项")
    } else {
        $mvol = [regex]::Match($txt, "(?m)^CONFIG_ESP_SPOT_OUTPUT_VOLUME=(\\d+)\\s*$")
        $pinCfg = $(if ($txt -match "(?m)^CONFIG_ESP_SPOT_OUTPUT_VOLUME_PIN=y\\s*$") { "1" } else { "0" })
        $realVol = $(if ($mvol.Success) { $mvol.Groups[1].Value } else { "70" })
        $volSrc = $(if ($mvol.Success) { "CONFIG_ESP_SPOT_OUTPUT_VOLUME=" + $realVol } else { "没有这个符号 -> 走 config.h 回退 70" })
        if ($realVol -ne $expVol) {
            Bad ("$($r.Sdkconf)：第 1 层播放音量对不上 —— build-test-sens.bat 该档 set VOLUME=$expVol，sdkconfig 里是 $volSrc")
        } elseif ($pinCfg -ne $expPin) {
            Bad ("$($r.Sdkconf)：第 1 层播放音量 PIN 对不上 —— build-test-sens.bat 该档 set VOLPIN=$expPin，sdkconfig 里 pin=$pinCfg")
        } elseif ($realVol -eq "70") {
            Ok ("$($r.Sdkconf)：第 1 层播放音量 70 / pin=$expPin（= 生产现值；$volSrc）")
        } else {
            Ok ("$($r.Sdkconf)：第 1 层播放音量 $realVol / pin=$expPin（= 第 1 层拉满 + 开机压过 NVS 旧值；与 build-test-sens.bat 一致）")
        }
    }
}"""))

# ---- 4) step 7: also sanity-check the volume recorded by item 15 ----
pairs.append((
"""        $r = $hit[0]
        $same = ($kv["threshold"] -eq $r.Thresh) -and ($kv["sens_level"] -eq [string]$r.Sens) -and ($kv["builddir"] -eq $r.Builddir)
        if ($same) { Ok ("_tmp\\touch-level.txt（第 15 项选的档）与真源一致：tag=$($r.Tag) threshold=$($r.Thresh) sens=$($r.Sens)") }
        else { Bad ("_tmp\\touch-level.txt 与真源不一致：文件里 threshold=$($kv["threshold"]) sens=$($kv["sens_level"]) builddir=$($kv["builddir"])，真源 tag=$($r.Tag) threshold=$($r.Thresh) sens=$($r.Sens) builddir=$($r.Builddir)") }""",
"""        $r = $hit[0]
        $same = ($kv["threshold"] -eq $r.Thresh) -and ($kv["sens_level"] -eq [string]$r.Sens) -and ($kv["builddir"] -eq $r.Builddir)
        if ($same) { Ok ("_tmp\\touch-level.txt（第 15 项选的档）与真源一致：tag=$($r.Tag) threshold=$($r.Thresh) sens=$($r.Sens)") }
        else { Bad ("_tmp\\touch-level.txt 与真源不一致：文件里 threshold=$($kv["threshold"]) sens=$($kv["sens_level"]) builddir=$($kv["builddir"])，真源 tag=$($r.Tag) threshold=$($r.Thresh) sens=$($r.Sens) builddir=$($r.Builddir)") }
        # 第 15 项顺手记下来的第 1 层播放音量也要跟该档 sdkconfig 对得上（第 16 项验收记录会用它）
        if ($kv["volume"]) {
            $sp = Join-Path $Root ("esp-spot\\example\\xiaozhi_wakeword_up\\" + $r.Sdkconf)
            if (Test-Path -LiteralPath $sp) {
                $stxt = [System.IO.File]::ReadAllText($sp)
                $sm = [regex]::Match($stxt, "(?m)^CONFIG_ESP_SPOT_OUTPUT_VOLUME=(\\d+)\\s*$")
                $svol = $(if ($sm.Success) { $sm.Groups[1].Value } else { "70" })
                if ($kv["volume"] -ne $svol) {
                    Bad ("_tmp\\touch-level.txt 里 volume=$($kv["volume"])，但 $($r.Sdkconf) 是 $svol —— 重跑菜单第 15 项选档（它会重写这两个数）")
                } else {
                    Ok ("_tmp\\touch-level.txt 里 volume=$svol（与 $($r.Sdkconf) 一致；第 16 项只记录、不判 PASS/FAIL）")
                }
            }
        } else {
            Skip "_tmp\\touch-level.txt 里没有 volume=（第 15 项是老版本写的？重跑一次第 15 项就会带上）"
        }"""))

for i, (a, b) in enumerate(pairs, 1):
    a2, b2 = J(a), J(b)
    n = t.count(a2)
    if n != 1:
        print('FAIL pair %d count=%d : %r' % (i, n, a2[:80]))
        sys.exit(1)
    t = t.replace(a2, b2)

out = t.encode('utf-8')
if bom:
    out = b'\xef\xbb\xbf' + out
open(p, 'wb').write(out)
print('check-touch-levels.ps1 OK, pairs: %d, BOM kept: %s' % (len(pairs), bom))
