# -*- coding: utf-8 -*-
"""bgm=hold 改动 —— build-test-profile.bat（GBK，CRLF），按行列表替换。"""

B = r"C:\AITOY\build-test-profile.bat"
raw = open(B, "rb").read()
b = raw.decode("gbk")
assert b.count("\n") == b.count("\r\n")
lines = b.split("\r\n")

def replace_block(lines, old_text, new_text, what):
    old = old_text.split("\n")
    new = new_text.split("\n")
    n = len(old)
    hits = [i for i in range(len(lines) - n + 1) if lines[i:i + n] == old]
    assert len(hits) == 1, "expected 1 hit, got %d for %s (%r)" % (len(hits), what, old[0][:60])
    i = hits[0]
    lines[i:i + n] = new
    print("  replaced %-18s at line %d" % (what, i + 1))

# 1) header doc
replace_block(lines, """REM       bgm=off 时再显式写上 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0（第 5 个 pad 连
REM       通道都不注册 = 不自触发、不放 bgm、不打断别的播放）；bgm=on 时这一项
REM       **一个字节都不改**，照档位 sdkconfig 的原值编（今天 = 7 = IO7）。
REM    3) 编到 build-^<产品tag^>\\ 然后自检 8 条，缺一条就非零退出""",
"""REM       bgm=off 时再显式写上 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0（第 5 个 pad 连
REM       通道都不注册 = 不自触发、不放 bgm、不打断别的播放）；bgm=on 时这一项
REM       **一个字节都不改**，照档位 sdkconfig 的原值编（今天 = 7 = IO7）；
REM       bgm=hold 时通道同 on，另外显式写 CONFIG_ESP_SPOT_BGM_HOLD_MS=2000：
REM       音乐点改成**长按 2 秒才放**（短按什么都不做）—— 播放声耦合的尖刺够不到时长。
REM    3) 编到 build-^<产品tag^>\\ 然后自检 9 条，缺一条就非零退出""", "header a")

replace_block(lines, """REM  自检 8 条（缺一条就报错退出：不让人拿"看着像这款产品、其实没编进去"的 bin 去烧；""",
"""REM  自检 9 条（缺一条就报错退出：不让人拿"看着像这款产品、其实没编进去"的 bin 去烧；""", "header b")

replace_block(lines, """REM    7) 第 5 个 pad（音乐点）与本档第 10 列 bgm 一致：off 时 sdkconfig.h 里
REM       CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0 且 bin 里有 "bgm=none (BGM pad disabled
REM       by config)"；on 时 sdkconfig.h 里是档位给的值（今天 7）且 bin 里有 "bgm=IO7\"""",
"""REM    7) 第 5 个 pad（音乐点）与本档第 10 列 bgm 一致：off 时 sdkconfig.h 里
REM       CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0 且 bin 里有 "bgm=none (BGM pad disabled
REM       by config)"；on / hold 时 sdkconfig.h 里是档位给的值（今天 7）且 bin 里有 "bgm=IO7\"""", "item7")

replace_block(lines, """REM       burst 250ms, playing-guard)"；off 时反过来（两处都不许出现 —— 一行过滤代码都不许编进去）
REM
REM  不带 flash = 只编译（一个字都不烧）。要烧就加 flash [COMx]：""",
"""REM       burst 250ms, playing-guard)"；off 时反过来（两处都不许出现 —— 一行过滤代码都不许编进去）
REM    9) 音乐点触发方式与本档第 10 列一致：hold 时 sdkconfig.h 里
REM       "#define CONFIG_ESP_SPOT_BGM_HOLD_MS 2000" 且 bin 里有 ", bgm=hold2s"（长按档的
REM       开机日志后缀）；on / off 时反过来 —— sdkconfig.h 里是 0、bin 里不许有 ", bgm=hold"
REM       （长按那套代码一行都不许编进去，老档 bin 才逐字节不变）
REM
REM  不带 flash = 只编译（一个字都不烧）。要烧就加 flash [COMx]：""", "item9")

# 2) validation
replace_block(lines, """set "P_BGMOK="
if /i "!P_BGM!"=="on"  set "P_BGMOK=1"
if /i "!P_BGM!"=="off" set "P_BGMOK=1\"""",
"""set "P_BGMOK="
if /i "!P_BGM!"=="on"   set "P_BGMOK=1"
if /i "!P_BGM!"=="off"  set "P_BGMOK=1"
if /i "!P_BGM!"=="hold" set "P_BGMOK=1\"""", "validate")

# 3) bgm doc block
replace_block(lines, """REM ---- 第 5 个 pad（音乐点）：第 10 列 bgm = on（缺省）/ off ----
REM   on  = 继承档位 sdkconfig 的 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL，**一个字节都不改**：
REM         老产品档（不写第 10 列的行）行为与加这一列之前逐字节一样。
REM   off = 生成 sdkconfig 时显式写 0：第 5 个 pad 连通道都不注册（不自触发、不放
REM         bgm、不打断别的播放），开机日志打 "bgm=none (BGM pad disabled by config)"。""",
"""REM ---- 第 5 个 pad（音乐点）：第 10 列 bgm = on（缺省）/ off / hold ----
REM   on   = 继承档位 sdkconfig 的 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL，**一个字节都不改**：
REM          老产品档（不写第 10 列的行）行为与加这一列之前逐字节一样。
REM   off  = 生成 sdkconfig 时显式写 0：第 5 个 pad 连通道都不注册（不自触发、不放
REM          bgm、不打断别的播放），开机日志打 "bgm=none (BGM pad disabled by config)"。
REM   hold = 通道同 on（继承档位值），另外写 CONFIG_ESP_SPOT_BGM_HOLD_MS=2000：音乐点
REM          改成**长按 2 秒才放**（短按什么都不做，只留一条 DEBUG 日志桩）—— 播放声
REM          耦合的毫秒级尖刺结构上到不了 2000ms，不会再掐断触摸词/云端对话；长按照旧
REM          （AbortSpeaking + StopListening + PlayRandomBgm）。开机日志在 "(threshold ...)"
REM          后面多 ", bgm=hold2s"（生成器自检 9 与 check-profiles.ps1 都按它判）。""", "bgm doc")

# 4) hold vars
replace_block(lines, """if /i "!P_BGM!"=="on" if "!BGM_EFF!"=="0" echo    [提示] 档位 sdkconfig 里音乐点本来就是 0 —— 这一档 bgm=on 也等于关。""",
"""if /i "!P_BGM!"=="on" if "!BGM_EFF!"=="0" echo    [提示] 档位 sdkconfig 里音乐点本来就是 0 —— 这一档 bgm=on 也等于关。
REM  长按档（hold）：通道同 on，额外把 CONFIG_ESP_SPOT_BGM_HOLD_MS 与开机日志后缀定下来。
REM  2000 = 用户口径（按住 2 秒才放）；改这个数要三处一起改：本行 / touch-profiles.txt 的
REM  第 10 列说明 / tools\\check-profiles.ps1 的 hold 检查（都按 2000 判）。
set "BGM_HOLD_MS="
set "BGM_HOLD_TAG="
if /i "!P_BGM!"=="hold" (
    set "BGM_HOLD_MS=2000"
    set "BGM_HOLD_TAG=, bgm=hold2s"
    if "!BGM_EFF!"=="0" echo    [提示] 档位 sdkconfig 里音乐点本来就是 0 —— 这一档 bgm=hold 也等于关（长按也不会有东西放）。
)""", "hold vars")

# 5) banner
replace_block(lines, """echo === 音乐点（第 5 个 pad）：本档 bgm=!P_BGM! -^>!BGM_TAG! ===""",
"""echo === 音乐点（第 5 个 pad）：本档 bgm=!P_BGM! -^>!BGM_TAG!!BGM_HOLD_TAG! ===""", "banner")

# 6) step c doc
replace_block(lines, """REM    c) 只在 bgm=off 时丢掉档位里的那行 BGM 并追加 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0
REM       （bgm=on 时这一项一个字节都不动 —— 老行的输出与加这一列之前逐字节一样）""",
"""REM    c) 只在 bgm=off 时丢掉档位里的那行 BGM 并追加 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0
REM       （bgm=on 时这一项一个字节都不动 —— 老行的输出与加这一列之前逐字节一样）；
REM       只有 bgm=hold 时追加 CONFIG_ESP_SPOT_BGM_HOLD_MS=2000（长按档）""", "step c doc")

# 7) drop lists
replace_block(lines, """    findstr /v /b /c:"CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING" /c:"CONFIG_ESP_SPOT_PAD_IO3_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO9_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO13_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO14_FUNC" /c:"CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL" /c:"# CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL" /c:"CONFIG_ESP_SPOT_TOUCH_FILTER" /c:"# CONFIG_ESP_SPOT_TOUCH_FILTER" /c:"CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE" "%SDKSRC%" > "%SDKDST%\"""",
"""    findstr /v /b /c:"CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING" /c:"CONFIG_ESP_SPOT_PAD_IO3_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO9_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO13_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO14_FUNC" /c:"CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL" /c:"# CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL" /c:"CONFIG_ESP_SPOT_BGM_HOLD_MS" /c:"# CONFIG_ESP_SPOT_BGM_HOLD_MS" /c:"CONFIG_ESP_SPOT_TOUCH_FILTER" /c:"# CONFIG_ESP_SPOT_TOUCH_FILTER" /c:"CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE" "%SDKSRC%" > "%SDKDST%\"""", "drop off")

replace_block(lines, """    findstr /v /b /c:"CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING" /c:"CONFIG_ESP_SPOT_PAD_IO3_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO9_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO13_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO14_FUNC" /c:"CONFIG_ESP_SPOT_TOUCH_FILTER" /c:"# CONFIG_ESP_SPOT_TOUCH_FILTER" /c:"CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE" "%SDKSRC%" > "%SDKDST%\"""",
"""    findstr /v /b /c:"CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING" /c:"CONFIG_ESP_SPOT_PAD_IO3_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO9_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO13_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO14_FUNC" /c:"CONFIG_ESP_SPOT_BGM_HOLD_MS" /c:"# CONFIG_ESP_SPOT_BGM_HOLD_MS" /c:"CONFIG_ESP_SPOT_TOUCH_FILTER" /c:"# CONFIG_ESP_SPOT_TOUCH_FILTER" /c:"CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE" "%SDKSRC%" > "%SDKDST%\"""", "drop on")

# 8) append hold line
replace_block(lines, """if /i "!P_BGM!"=="off" >>"%SDKDST%" echo CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0""",
"""if /i "!P_BGM!"=="off" >>"%SDKDST%" echo CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0
REM  第 10 列 bgm=hold：显式写长按时长（毫秒）。Kconfig 缺符号 = 0 = 点一下就放，
REM  所以 on/off 两档一个字节都不写 —— 老档 bin 才逐字节不变。
if /i "!P_BGM!"=="hold" >>"%SDKDST%" echo CONFIG_ESP_SPOT_BGM_HOLD_MS=!BGM_HOLD_MS!""", "append hold")

# 9) gen OK line
replace_block(lines, """echo        OK: 生成 %SDKDST%（底子 %L_SDKCONF% + 4 个引脚功能 + 关掉老测试映射开关 + 音乐点 bgm=!P_BGM! -^> !BGM_EFF! + 触摸过滤 filter=!P_FILTER!）""",
"""echo        OK: 生成 %SDKDST%（底子 %L_SDKCONF% + 4 个引脚功能 + 关掉老测试映射开关 + 音乐点 bgm=!P_BGM! -^> !BGM_EFF!!BGM_HOLD_TAG! + 触摸过滤 filter=!P_FILTER!）""", "gen ok")

# 10) sc7 OK message
replace_block(lines, """    echo        OK: 音乐点开着（bgm=on）：sdkconfig.h 里 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=!BGM_EFF!""",
"""    echo        OK: 音乐点开着（bgm=!P_BGM!）：sdkconfig.h 里 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=!BGM_EFF!""", "sc7 ok")

# 11) new self-check 9
replace_block(lines, """:sc8_done

for %%A in ("%BUILDDIR%\\xiaozhi.bin") do set BINSZ=%%~zA""",
""":sc8_done

echo === 自检 9/9：音乐点触发方式（本档第 10 列 bgm=!P_BGM!；hold = 长按 2 秒才放）===
REM  hold：sdkconfig.h 里必须是 "#define CONFIG_ESP_SPOT_BGM_HOLD_MS 2000"（config.h 的
REM        音乐点长按段按它给音乐点单独的 button_config），bin 里必须有开机日志后缀
REM        ", bgm=hold2s"；on / off：反过来 —— sdkconfig.h 里是 0（Kconfig 默认），
REM        bin 里不许出现 ", bgm=hold"（长按那套代码一行都不许编进去）。
if /i "!P_BGM!"=="hold" (
    findstr /x /c:"#define CONFIG_ESP_SPOT_BGM_HOLD_MS !BGM_HOLD_MS!" "%BUILDDIR%\\config\\sdkconfig.h" >nul
    if errorlevel 1 goto :sc9_fail
    findstr /m /c:"!BGM_HOLD_TAG!" "%BUILDDIR%\\xiaozhi.bin" >nul
    if errorlevel 1 goto :sc9_fail
    echo        OK: 音乐点长按档（bgm=hold）：sdkconfig.h 里 CONFIG_ESP_SPOT_BGM_HOLD_MS=!BGM_HOLD_MS!，
    echo            bin 里有 "!BGM_HOLD_TAG!"（短按什么都不做；长按 2 秒照旧放歌 + 接管）
) else (
    findstr /x /c:"#define CONFIG_ESP_SPOT_BGM_HOLD_MS 0" "%BUILDDIR%\\config\\sdkconfig.h" >nul
    if errorlevel 1 goto :sc9_fail
    findstr /m /c:", bgm=hold" "%BUILDDIR%\\xiaozhi.bin" >nul
    if not errorlevel 1 goto :sc9_fail
    echo        OK: 音乐点不是长按档（bgm=!P_BGM!）：sdkconfig.h 里 CONFIG_ESP_SPOT_BGM_HOLD_MS=0，
    echo            bin 里没有 ", bgm=hold"（长按那套代码一行都没编）
)
goto :sc9_done

:sc9_fail
echo [ERROR] 音乐点触发方式与本档 bgm=!P_BGM! 不一致：
echo         hold   期望 sdkconfig.h 里 "#define CONFIG_ESP_SPOT_BGM_HOLD_MS !BGM_HOLD_MS!"、
echo                bin 里有 "!BGM_HOLD_TAG!"
echo         on/off 期望 sdkconfig.h 里 "#define CONFIG_ESP_SPOT_BGM_HOLD_MS 0"、
echo                bin 里没有 ", bgm=hold"
echo         看 %SDKDST% / main\\Kconfig.projbuild 的 ESP_SPOT_BGM_HOLD_MS /
echo         main\\boards\\esp-spot\\config.h 的"音乐点长按（bgm=hold）"那一段。
exit /b 2
:sc9_done

for %%A in ("%BUILDDIR%\\xiaozhi.bin") do set BINSZ=%%~zA""", "sc9")

# 12) footer
replace_block(lines, """echo      开机日志应有：!MAPSTR!!BGM_TAG! (threshold !L_THRESH!)
echo      音乐点（第 5 个 pad）：!BGM_TAG!  （本档第 10 列 bgm=!P_BGM! -^> sdkconfig 值 !BGM_EFF!）""",
"""echo      开机日志应有：!MAPSTR!!BGM_TAG! (threshold !L_THRESH!)!BGM_HOLD_TAG!
echo      音乐点（第 5 个 pad）：!BGM_TAG!  （本档第 10 列 bgm=!P_BGM! -^> sdkconfig 值 !BGM_EFF!!BGM_HOLD_TAG!）""", "footer")

replace_block(lines, """if /i "!P_FILTER!"=="off" echo      触摸过滤（第 11 列 filter=off，缺省）：没编进去 —— 行为与本列存在之前逐字节一样""",
"""if /i "!P_FILTER!"=="off" echo      触摸过滤（第 11 列 filter=off，缺省）：没编进去 —— 行为与本列存在之前逐字节一样
if /i "!P_BGM!"=="hold" echo      音乐点长按（第 10 列 bgm=hold）：短按无效、长按 !BGM_HOLD_MS!ms 才放（开机日志后缀 "!BGM_HOLD_TAG!"）""", "footer2")

replace_block(lines, """echo      触摸过滤（第 11 列）：filter=!P_FILTER!
echo      开机日志应有：!MAPSTR!!BGM_TAG! (threshold !L_THRESH!)""",
"""echo      触摸过滤（第 11 列）：filter=!P_FILTER!
echo      音乐点（第 10 列）：bgm=!P_BGM!!BGM_HOLD_TAG!
echo      开机日志应有：!MAPSTR!!BGM_TAG! (threshold !L_THRESH!)!BGM_HOLD_TAG!""", "flash footer")

# 13) bad_bgm
replace_block(lines, """echo [ERROR] 产品档 !P_TAG! 的第 10 列 bgm 取值不认识：「!P_BGM!」
echo         只能是 on（缺省，音乐点照旧）/ off（关掉音乐点，sdkconfig 写 0）""",
"""echo [ERROR] 产品档 !P_TAG! 的第 10 列 bgm 取值不认识：「!P_BGM!」
echo         只能是 on（缺省，音乐点照旧：点一下就放）/ off（关掉音乐点，sdkconfig 写 0）
echo         / hold（音乐点改成**长按 2 秒才放**，sdkconfig 写 CONFIG_ESP_SPOT_BGM_HOLD_MS=2000）""", "bad_bgm")

# 14) usage
replace_block(lines, """echo        第 10 列 bgm（可省，缺省 on）：off = 关掉音乐点（sdkconfig 写 0，第 5 个 pad 不注册）""",
"""echo        第 10 列 bgm（可省，缺省 on）：off = 关掉音乐点（sdkconfig 写 0，第 5 个 pad 不注册）；
echo        hold = 音乐点长按 2 秒才放（短按无效；sdkconfig 写 CONFIG_ESP_SPOT_BGM_HOLD_MS=2000）""", "usage")

# 15) probe output
replace_block(lines, """echo BGM=!P_BGM!
echo BGMEFF=!BGM_EFF!
echo FILTER=!P_FILTER!""",
"""echo BGM=!P_BGM!
echo BGMEFF=!BGM_EFF!
echo BGMHOLD=!BGM_HOLD_MS!
echo FILTER=!P_FILTER!""", "probe")

open(B, "wb").write("\r\n".join(lines).encode("gbk"))
print("bat OK")
