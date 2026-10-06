# -*- coding: utf-8 -*-
"""bgm=hold 改动 —— tools\\check-profiles.ps1（UTF-8 带 BOM，LF），按行替换。"""

P = r"C:\AITOY\tools\check-profiles.ps1"
raw = open(P, "rb").read()
assert raw[:3] == b"\xef\xbb\xbf"
t = raw[3:].decode("utf-8")
assert "\r\n" not in t
lines = t.split("\n")

def replace_block(lines, old_text, new_text, what):
    old = old_text.split("\n")
    new = new_text.split("\n")
    n = len(old)
    hits = [i for i in range(len(lines) - n + 1) if lines[i:i + n] == old]
    assert len(hits) == 1, "expected 1 hit, got %d for %s (%r)" % (len(hits), what, old[0][:60])
    i = hits[0]
    lines[i:i + n] = new
    print("  replaced %-16s at line %d" % (what, i + 1))

# 1) header doc: column values
replace_block(lines, """#       bgm 只能是 on/off、filter 只能是 on/off""",
"""#       bgm 只能是 on（缺省）/off/hold、filter 只能是 on/off""", "doc values")

replace_block(lines, """#       音乐点与 bgm 列一致（off 必须是 =0；on 必须是一个正数通道），
#       触摸过滤与 filter 列一致（on = CONFIG_ESP_SPOT_TOUCH_FILTER=y +""",
"""#       音乐点与 bgm 列一致（off 必须是 =0；on/hold 必须是一个正数通道；hold 还要有
#       CONFIG_ESP_SPOT_BGM_HOLD_MS=2000），
#       触摸过滤与 filter 列一致（on = CONFIG_ESP_SPOT_TOUCH_FILTER=y +""", "doc sdkconfig")

replace_block(lines, """#       该档位的阈值串、sens level，以及音乐点的开机串（bgm=IO<n> / bgm=none ...）；
#       filter=on 还要有整行 "touch filter: on (blank 300ms, debounce 3, cooldown""",
"""#       该档位的阈值串、sens level，以及音乐点的开机串（bgm=IO<n> / bgm=none ...；
#       bgm=hold 另加 ", bgm=hold2s" —— 非 hold 的档不许有它）；
#       filter=on 还要有整行 "touch filter: on (blank 300ms, debounce 3, cooldown""", "doc bin")

# 2) column read + validation
replace_block(lines, """    # 第 10 列 bgm（可省，缺省 on）：on = 音乐点（第 5 个 pad）照旧；off = 关掉它。""",
"""    # 第 10 列 bgm（可省，缺省 on）：on = 音乐点（第 5 个 pad）照旧（点一下就放）；
    # off = 关掉它；hold = 音乐点长按 2 秒才放（生成器写 CONFIG_ESP_SPOT_BGM_HOLD_MS=2000）。""", "col read")

replace_block(lines, """    if ($r.Bgm -notin @("on", "off")) { Bad ("产品档 $($r.Tag)：第 10 列 bgm「$($r.Bgm)」不合法 —— 只能是 on（缺省，音乐点照旧）/ off（关掉音乐点）") }""",
"""    if ($r.Bgm -notin @("on", "off", "hold")) { Bad ("产品档 $($r.Tag)：第 10 列 bgm「$($r.Bgm)」不合法 —— 只能是 on（缺省，音乐点照旧）/ off（关掉音乐点）/ hold（长按 2 秒才放）") }""", "validation")

# 3) probe comparison
replace_block(lines, """            @("BGM",      $r.Bgm,                           "第 5 个 pad（音乐点）的 bgm 列"),""",
"""            @("BGM",      $r.Bgm,                           "第 5 个 pad（音乐点）的 bgm 列"),
            @("BGMHOLD",  $(if ($r.Bgm -eq "hold") { "2000" } else { "" }), "音乐点长按毫秒数（hold 档 = 2000，别的档为空）"),""", "probe")

# 4) sdkconfig checks
replace_block(lines, """            if ($txt -match "(?m)^CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=([1-9][0-9]*)\\s*$") {
                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里音乐点开着（CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=$($Matches[1]) = IO$($Matches[1])）")
            } else {
                Bad ("产品档 $($r.Tag)：第 10 列 bgm=on，但 sdkconfig.console-$($r.Tag) 里没有 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=<正数>（音乐点被关/写错）")
                $pinOk = $false
            }
        }""",
"""            if ($txt -match "(?m)^CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=([1-9][0-9]*)\\s*$") {
                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里音乐点开着（CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=$($Matches[1]) = IO$($Matches[1])）")
            } else {
                Bad ("产品档 $($r.Tag)：第 10 列 bgm=on/hold，但 sdkconfig.console-$($r.Tag) 里没有 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=<正数>（音乐点被关/写错）")
                $pinOk = $false
            }
        }
        # 第 10 列 bgm=hold：sdkconfig 里必须有 CONFIG_ESP_SPOT_BGM_HOLD_MS=2000（音乐点
        # 长按 2 秒才放）；on/off 反过来 —— 不许有非 0 的值（长按代码一行都不编）。
        if ($r.Bgm -eq "hold") {
            if ($txt -match "(?m)^CONFIG_ESP_SPOT_BGM_HOLD_MS=2000\\s*$") {
                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里音乐点是长按档（CONFIG_ESP_SPOT_BGM_HOLD_MS=2000）")
            } else {
                Bad ("产品档 $($r.Tag)：第 10 列 bgm=hold，但 sdkconfig.console-$($r.Tag) 里没有 CONFIG_ESP_SPOT_BGM_HOLD_MS=2000（长按没打开）")
                $pinOk = $false
            }
        } else {
            if ($txt -match "(?m)^CONFIG_ESP_SPOT_BGM_HOLD_MS=([1-9][0-9]*)\\s*$") {
                Bad ("产品档 $($r.Tag)：第 10 列 bgm=$($r.Bgm)，但 sdkconfig.console-$($r.Tag) 里写着 CONFIG_ESP_SPOT_BGM_HOLD_MS=$($Matches[1])（长按被打开了）")
                $pinOk = $false
            } else {
                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里音乐点不是长按档（bgm=$($r.Bgm)）")
            }
        }""", "sdkconfig")

# 5) bin checks
replace_block(lines, """            if ($r.Bgm -eq "off") { $okBgm = $btxt.Contains("bgm=none (BGM pad disabled by config)") }
            else { $okBgm = ($btxt -match " bgm=IO[0-9]") }""",
"""            if ($r.Bgm -eq "off") { $okBgm = $btxt.Contains("bgm=none (BGM pad disabled by config)") }
            else { $okBgm = ($btxt -match " bgm=IO[0-9]") }
            # 第 10 列 bgm=hold：bin 里要有开机日志后缀 ", bgm=hold2s"（长按档的证据）；
            # 非 hold 反过来 —— 不许有这半行（一行长按代码都没编，老档 bin 才逐字节不变）。
            if ($r.Bgm -eq "hold") { $okHold = $btxt.Contains(", bgm=hold2s") }
            else { $okHold = -not $btxt.Contains(", bgm=hold") }""", "bin check")

replace_block(lines, """            if ($okMap -and $okThr -and $okSens -and $okBgm -and $okFilter) {
                Ok ("产品档 $($r.Tag)：build-$($r.Tag)\\xiaozhi.bin 里有真实映射串、threshold=$($lv.Text)、sens level $($lv.Sens)、音乐点串（bgm=$($r.Bgm)）与触摸过滤串（filter=$($r.Filter)）")
            } else {
                $miss = @()
                if (-not $okMap) { $miss += "真实映射串" }
                if (-not $okThr) { $miss += "threshold=$($lv.Text)" }
                if (-not $okSens) { $miss += "sens level $($lv.Sens)" }
                if (-not $okBgm) { $miss += "音乐点串（bgm=$($r.Bgm)）" }
                if (-not $okFilter) { $miss += "触摸过滤（filter=$($r.Filter)）" }""",
"""            if ($okMap -and $okThr -and $okSens -and $okBgm -and $okFilter -and $okHold) {
                Ok ("产品档 $($r.Tag)：build-$($r.Tag)\\xiaozhi.bin 里有真实映射串、threshold=$($lv.Text)、sens level $($lv.Sens)、音乐点串（bgm=$($r.Bgm)）、音乐点长按串与触摸过滤串（filter=$($r.Filter)）")
            } else {
                $miss = @()
                if (-not $okMap) { $miss += "真实映射串" }
                if (-not $okThr) { $miss += "threshold=$($lv.Text)" }
                if (-not $okSens) { $miss += "sens level $($lv.Sens)" }
                if (-not $okBgm) { $miss += "音乐点串（bgm=$($r.Bgm)）" }
                if (-not $okHold) { $miss += "音乐点长按串（bgm=$($r.Bgm)）" }
                if (-not $okFilter) { $miss += "触摸过滤（filter=$($r.Filter)）" }""", "bin ok/bad")

open(P, "wb").write(b"\xef\xbb\xbf" + "\n".join(lines).encode("utf-8"))
print("checker OK")
