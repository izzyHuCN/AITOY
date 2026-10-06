# -*- coding: utf-8 -*-
# tools\check-profiles.ps1：支持第 10 列 bgm（on|off，可省=on）并对账
# 文件是 UTF-8 **带 BOM** + LF，必须原样写回。
P = r"C:\AITOY\tools\check-profiles.ps1"
raw = open(P, "rb").read()
assert raw[:3] == b"\xef\xbb\xbf", "expected BOM"
t = raw[3:].decode("utf-8")
assert "\r\n" not in t, "expected LF only"

def rep(old, new, cnt=1):
    global t
    c = t.count(old)
    assert c == cnt, "count=%d (want %d) for: %r" % (c, cnt, old[:90])
    t = t.replace(old, new)

# ---- 1) 文件头说明 ----
rep("#    1) 真源表格本身：表头在、每行 9 列、产品 tag 不重复且只含 [A-Za-z0-9_]、\n"
    "#       四个引脚取值都在枚举里、语言是 zh/en/es 之一、至少有一个引脚不是 default\n",
    "#    1) 真源表格本身：表头在、每行 9 列或 10 列（第 10 列 = bgm，可省，缺省 on）、\n"
    "#       产品 tag 不重复且只含 [A-Za-z0-9_]、四个引脚取值都在枚举里、\n"
    "#       语言是 zh/en/es 之一、至少有一个引脚不是 default、bgm 只能是 on/off\n")

rep("#    4) 生成器与真源一致：用 AITOY_PROFILE_PROBE=1 跑一遍 build-test-profile.bat\n"
    "#       （那条路只解析、不编译、不写任何文件），把它算出来的角色/语言/档位/\n"
    "#       四个引脚数值/真实映射串，与本脚本**自己按真源算的**逐项比对\n",
    "#    4) 生成器与真源一致：用 AITOY_PROFILE_PROBE=1 跑一遍 build-test-profile.bat\n"
    "#       （那条路只解析、不编译、不写任何文件），把它算出来的角色/语言/档位/\n"
    "#       四个引脚数值/真实映射串/第 5 个 pad 的 bgm，与本脚本**自己按真源算的**逐项比对\n"
    "#       （bgm 那一列生成器改用 PowerShell 读：cmd 的 for /f 在 936 代码页下会被中文\n"
    "#        备注的尾字节把 | 分隔符吃掉 —— 实测；所以这条对账更不能省）\n")

rep("#    6) 生成过的 sdkconfig.console-<tag>（在的话）里四个 CONFIG_ESP_SPOT_PAD_IOxx_FUNC\n"
    "#       与真源一致，且没有把老的 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING 打开\n"
    "#    7) 已编出来的 build-<tag>\\xiaozhi.bin（在的话）里 grep 得到真实映射串、\n"
    "#       该档位的阈值串与 sens level（bin 不在 = SKIP，没编过就没有可验的）\n",
    "#    6) 生成过的 sdkconfig.console-<tag>（在的话）里四个 CONFIG_ESP_SPOT_PAD_IOxx_FUNC\n"
    "#       与真源一致、没有把老的 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING 打开，\n"
    "#       且音乐点与 bgm 列一致（off 必须是 =0；on 必须是一个正数通道）\n"
    "#    7) 已编出来的 build-<tag>\\xiaozhi.bin（在的话）里 grep 得到真实映射串、\n"
    "#       该档位的阈值串、sens level，以及音乐点的开机串（bgm=IO<n> / bgm=none ...）\n"
    "#       （bin 不在 = SKIP，没编过就没有可验的）\n")

# ---- 2) 字段数：9 或 10 ----
rep('    if ($f.Count -ne 9) {\n'
    '        Bad ("产品档表第 $lineNo 行字段数不是 9（实际 $($f.Count)）：「$l」")\n'
    '        continue\n'
    '    }\n',
    '    if ($f.Count -ne 9 -and $f.Count -ne 10) {\n'
    '        Bad ("产品档表第 $lineNo 行字段数不是 9 或 10（实际 $($f.Count)）：「$l」")\n'
    '        continue\n'
    '    }\n')

# ---- 3) 行对象加 Bgm ----
rep('    $r = [pscustomobject]@{\n'
    '        Tag = $tag; Role = $f[1].Trim(); Lang = $f[2].Trim(); Level = $f[3].Trim()\n'
    '        Io3 = $null; Io9 = $null; Io13 = $null; Io14 = $null\n'
    '        Raw3 = $f[4].Trim(); Raw9 = $f[5].Trim(); Raw13 = $f[6].Trim(); Raw14 = $f[7].Trim()\n'
    '        Remark = $f[8].Trim()\n'
    '    }\n',
    '    # 第 10 列 bgm（可省，缺省 on）：on = 音乐点（第 5 个 pad）照旧；off = 关掉它。\n'
    '    $bgm = "on"\n'
    '    if ($f.Count -ge 10 -and $f[9].Trim() -ne "") { $bgm = $f[9].Trim() }\n'
    '    $r = [pscustomobject]@{\n'
    '        Tag = $tag; Role = $f[1].Trim(); Lang = $f[2].Trim(); Level = $f[3].Trim()\n'
    '        Io3 = $null; Io9 = $null; Io13 = $null; Io14 = $null\n'
    '        Raw3 = $f[4].Trim(); Raw9 = $f[5].Trim(); Raw13 = $f[6].Trim(); Raw14 = $f[7].Trim()\n'
    '        Remark = $f[8].Trim(); Bgm = $bgm\n'
    '    }\n')

# ---- 4) bgm 取值合法性 ----
rep('    if ($r.Lang -notin @("zh", "en", "es")) { Bad ("产品档 $($r.Tag)：语言「$($r.Lang)」不在 zh/en/es 里") }\n',
    '    if ($r.Lang -notin @("zh", "en", "es")) { Bad ("产品档 $($r.Tag)：语言「$($r.Lang)」不在 zh/en/es 里") }\n'
    '    if ($r.Bgm -notin @("on", "off")) { Bad ("产品档 $($r.Tag)：第 10 列 bgm「$($r.Bgm)」不合法 —— 只能是 on（缺省，音乐点照旧）/ off（关掉音乐点）") }\n')

# ---- 5) 探针逐项比对：加 BGM ----
rep('            @("MAP",      $wantMap,                         "真实映射串")\n',
    '            @("MAP",      $wantMap,                         "真实映射串"),\n'
    '            @("BGM",      $r.Bgm,                           "第 5 个 pad（音乐点）的 bgm 列")\n')

rep('            Ok ("产品档 $($r.Tag)：生成器解析与真源一致（$($r.Role)/$($r.Lang)/$($r.Level) 引脚 $wantNum）")\n',
    '            Ok ("产品档 $($r.Tag)：生成器解析与真源一致（$($r.Role)/$($r.Lang)/$($r.Level) 引脚 $wantNum / bgm $($r.Bgm)）")\n')

# ---- 6) 生成的 sdkconfig：音乐点那行 ----
rep('        if ($txt -match "(?m)^CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING=y\\s*$") {\n'
    '            Bad ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里把老测试映射开关打开了（它只属于旧测试档）")\n'
    '            $pinOk = $false\n'
    '        }\n',
    '        if ($txt -match "(?m)^CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING=y\\s*$") {\n'
    '            Bad ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里把老测试映射开关打开了（它只属于旧测试档）")\n'
    '            $pinOk = $false\n'
    '        }\n'
    '        if ($r.Bgm -eq "off") {\n'
    '            if ($txt -match "(?m)^CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0\\s*$") {\n'
    '                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里音乐点已关（CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0）")\n'
    '            } else {\n'
    '                Bad ("产品档 $($r.Tag)：第 10 列 bgm=off，但 sdkconfig.console-$($r.Tag) 里没有 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0（第 5 个 pad 没关掉）")\n'
    '                $pinOk = $false\n'
    '            }\n'
    '        } else {\n'
    '            if ($txt -match "(?m)^CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=([1-9][0-9]*)\\s*$") {\n'
    '                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里音乐点开着（CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=$($Matches[1]) = IO$($Matches[1])）")\n'
    '            } else {\n'
    '                Bad ("产品档 $($r.Tag)：第 10 列 bgm=on，但 sdkconfig.console-$($r.Tag) 里没有 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=<正数>（音乐点被关/写错）")\n'
    '                $pinOk = $false\n'
    '            }\n'
    '        }\n')

# ---- 7) bin：音乐点开机串 ----
rep('            $okMap = $btxt.Contains($m)\n'
    '            $okThr = $btxt.Contains("touch sensitivity: threshold=" + $lv.Text)\n'
    '            $okSens = $btxt.Contains("sens level " + $lv.Sens)\n'
    '            if ($okMap -and $okThr -and $okSens) {\n'
    '                Ok ("产品档 $($r.Tag)：build-$($r.Tag)\\xiaozhi.bin 里有真实映射串、threshold=$($lv.Text) 与 sens level $($lv.Sens)")\n'
    '            } else {\n'
    '                $miss = @()\n'
    '                if (-not $okMap) { $miss += "真实映射串" }\n'
    '                if (-not $okThr) { $miss += "threshold=$($lv.Text)" }\n'
    '                if (-not $okSens) { $miss += "sens level $($lv.Sens)" }\n'
    '                Bad ("产品档 $($r.Tag)：build-$($r.Tag)\\xiaozhi.bin 里 grep 不到 " + ($miss -join " / ") + "（这份 bin 不是这一档）")\n'
    '            }\n',
    '            $okMap = $btxt.Contains($m)\n'
    '            $okThr = $btxt.Contains("touch sensitivity: threshold=" + $lv.Text)\n'
    '            $okSens = $btxt.Contains("sens level " + $lv.Sens)\n'
    '            # 第 5 个 pad：off = 开机日志那行必须是 bgm=none (BGM pad disabled by config)；\n'
    '            #           on  = 必须是 bgm=IO<正整数>（通道号就是 IO 号）。\n'
    '            if ($r.Bgm -eq "off") { $okBgm = $btxt.Contains("bgm=none (BGM pad disabled by config)") }\n'
    '            else { $okBgm = ($btxt -match " bgm=IO[0-9]") }\n'
    '            if ($okMap -and $okThr -and $okSens -and $okBgm) {\n'
    '                Ok ("产品档 $($r.Tag)：build-$($r.Tag)\\xiaozhi.bin 里有真实映射串、threshold=$($lv.Text)、sens level $($lv.Sens) 与音乐点串（bgm=$($r.Bgm)）")\n'
    '            } else {\n'
    '                $miss = @()\n'
    '                if (-not $okMap) { $miss += "真实映射串" }\n'
    '                if (-not $okThr) { $miss += "threshold=$($lv.Text)" }\n'
    '                if (-not $okSens) { $miss += "sens level $($lv.Sens)" }\n'
    '                if (-not $okBgm) { $miss += "音乐点串（bgm=$($r.Bgm)）" }\n'
    '                Bad ("产品档 $($r.Tag)：build-$($r.Tag)\\xiaozhi.bin 里 grep 不到 " + ($miss -join " / ") + "（这份 bin 不是这一档）")\n'
    '            }\n')

open(P, "wb").write(b"\xef\xbb\xbf" + t.encode("utf-8"))
print("OK wrote", P)
