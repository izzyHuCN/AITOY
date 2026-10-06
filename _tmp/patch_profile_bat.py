# -*- coding: utf-8 -*-
# 2026-10-03 给 build-test-profile.bat 加第 12 列 led（灯环/状态灯）+ 自检 10
# 用法：python patch_profile_bat.py > <_tmp 里的输出文件>   （stdout = 打过补丁的 GBK 字节）
# 脚本本身不写任何文件；所有替换必须先全部命中，否则非零退出、不输出。
import os
import sys

TARGET = r"C:\AITOY\build-test-profile.bat"
if not os.path.isfile(TARGET):
    sys.exit("target missing")

with open(r"C:\AITOY\build-test-profile.bat", "r", encoding="gbk", newline="") as f:
    txt = f.read()

def rep(old, new, label, expect=1):
    global txt
    o = old.replace("\n", "\r\n")
    n = new.replace("\n", "\r\n")
    c = txt.count(o)
    if c != expect:
        sys.exit("FAIL[%s]: found %d, expected %d" % (label, c, expect))
    txt = txt.replace(o, n)
    print("OK[%s]" % label, file=sys.stderr)

# 1) 头部：列清单加 led
rep("REM         产品tag / 角色slug / 语言 / 档位tag / IO3 / IO9 / IO13 / IO14 / bgm / filter",
    "REM         产品tag / 角色slug / 语言 / 档位tag / IO3 / IO9 / IO13 / IO14 / bgm / filter / led",
    "hdr-cols")

# 2) 头部：第 12 列说明
rep("""REM         （第 11 列 filter 可省：off（缺省）= 不编触摸过滤；on = 编四层过滤,
REM           sdkconfig 写 CONFIG_ESP_SPOT_TOUCH_FILTER=y + _ACTIVE_DEBOUNCE=3）""",
"""REM         （第 11 列 filter 可省：off（缺省）= 不编触摸过滤；on = 编四层过滤,
REM           sdkconfig 写 CONFIG_ESP_SPOT_TOUCH_FILTER=y + _ACTIVE_DEBOUNCE=3）
REM         （第 12 列 led 可省：不写 = 11x1 板载单颗状态灯；非空 = ^<GPIO^>x^<颗数^>，
REM           如 45x12 = IO45 上挂 12 颗 WS2812 灯环 -^> sdkconfig 写 CONFIG_ESP_SPOT_LED_GPIO
REM           / _LED_COUNT，开机日志在 threshold 后面多 ", led=IO45 x12"）""",
    "hdr-col12")

# 3) 头部：自检条数 9 -> 10（两处）
rep("REM    3) 编到 build-^<产品tag^>\\ 然后自检 9 条，缺一条就非零退出",
    "REM    3) 编到 build-^<产品tag^>\\ 然后自检 10 条，缺一条就非零退出", "hdr-count-a")
rep("REM  自检 9 条（缺一条就报错退出：不让人拿\"看着像这款产品、其实没编进去\"的 bin 去烧；",
    "REM  自检 10 条（缺一条就报错退出：不让人拿\"看着像这款产品、其实没编进去\"的 bin 去烧；",
    "hdr-count-b")

# 4) 头部：加第 10 条自检说明
rep("""REM    9) 音乐点触发方式与本档第 10 列一致：hold 时 sdkconfig.h 里
REM       "#define CONFIG_ESP_SPOT_BGM_HOLD_MS 2000" 且 bin 里有 ", bgm=hold2s"（长按档的
REM       开机日志后缀）；on / off 时反过来 —— sdkconfig.h 里是 0、bin 里不许有 ", bgm=hold"
REM       （长按那套代码一行都不许编进去，老档 bin 才逐字节不变）""",
"""REM    9) 音乐点触发方式与本档第 10 列一致：hold 时 sdkconfig.h 里
REM       "#define CONFIG_ESP_SPOT_BGM_HOLD_MS 2000" 且 bin 里有 ", bgm=hold2s"（长按档的
REM       开机日志后缀）；on / off 时反过来 —— sdkconfig.h 里是 0、bin 里不许有 ", bgm=hold"
REM       （长按那套代码一行都不许编进去，老档 bin 才逐字节不变）
REM   10) 灯环/状态灯与本档第 12 列 led 一致：非空时 sdkconfig.h 里
REM       "#define CONFIG_ESP_SPOT_LED_GPIO ^<n^>" 与 "#define CONFIG_ESP_SPOT_LED_COUNT ^<n^>"、
REM       bin 里有 ", led=IO^<n^> x^<n^>"；缺省时反过来 —— sdkconfig.h 里 11/1、
REM       bin 里没有 ", led=IO"（缺省档那一行一个字都不差，老档 bin 才逐字节不变）""",
    "hdr-sc10")

# 5) 第 10/11 -> 10/11/12 注释头
rep("REM ---- 第 10/11 列（bgm / filter，都可省）：**这两列只能用 PowerShell 读，不能用 for /f** ----",
    "REM ---- 第 10/11/12 列（bgm / filter / led，都可省）：**这三列只能用 PowerShell 读，不能用 for /f** ----",
    "cmt-cols")

# 6) 读列注释
rep("""REM  PowerShell 用 -Encoding UTF8 读同一份文件是准的，按下标取（不用 $f[-1]：加了第 11
REM  列以后"最后一列"就不是 bgm 了），缺列 = on / off（两列都是纯 ASCII）。
REM  输出一行 "<bgm>|<filter>"，下面用 for /f 按 | 切成两个变量。""",
"""REM  PowerShell 用 -Encoding UTF8 读同一份文件是准的，按下标取（不用 $f[-1]：加了第 11/12
REM  列以后"最后一列"就不是 bgm 了），缺列 = on / off / 空（三列都是纯 ASCII）。
REM  输出一行 "<bgm>|<filter>|<led>"，下面用 for /f 按 | 切成三个变量。""",
    "cmt-reader")

# 7) 读三列
rep("""for /f "usebackq tokens=1,2 delims=|" %%b in (`powershell -NoProfile -Command "$l=(Get-Content -LiteralPath '%PROFILES%' -Encoding UTF8 | Where-Object { $_ -like '%PTAG%|*' } | Select-Object -First 1); $f=$l -split '\\|'; if ($f.Count -ge 10 -and $f[9].Trim() -ne '') { $b=$f[9].Trim() } else { $b='on' }; if ($f.Count -ge 11 -and $f[10].Trim() -ne '') { $t=$f[10].Trim() } else { $t='off' }; $b + '|' + $t"`) do (
    set "P_BGM=%%b"
    set "P_FILTER=%%c"
)""",
"""for /f "usebackq tokens=1,3 delims=|" %%b in (`powershell -NoProfile -Command "$l=(Get-Content -LiteralPath '%PROFILES%' -Encoding UTF8 | Where-Object { $_ -like '%PTAG%|*' } | Select-Object -First 1); $f=$l -split '\\|'; if ($f.Count -ge 10 -and $f[9].Trim() -ne '') { $b=$f[9].Trim() } else { $b='on' }; if ($f.Count -ge 11 -and $f[10].Trim() -ne '') { $t=$f[10].Trim() } else { $t='off' }; if ($f.Count -ge 12 -and $f[11].Trim() -ne '') { $d=$f[11].Trim() } else { $d='' }; $b + '|' + $t + '|' + $d"`) do (
    set "P_BGM=%%b"
    set "P_FILTER=%%c"
    set "P_LED=%%d"
)""",
    "read-3cols")

# 8) P_LED 初始化
rep('set "P_BGM="\nset "P_FILTER="',
    'set "P_BGM="\nset "P_FILTER="\nset "P_LED="',
    "init-plled")

# 9) 第 12 列解析 + 校验 + LED_TAG（插在 filter 校验之后）
rep("""if not defined P_FILTEROK goto :bad_filter

if not "!P_N!"=="1" (""",
"""if not defined P_FILTEROK goto :bad_filter

REM ---- 第 12 列（led，可省）：状态灯 / 灯环（WS2812 链）的数据脚与颗数 ----
REM  格式 ^<GPIO^>x^<颗数^>（如 45x12 = IO45 上挂 12 颗环）。缺省（这一列不写）= 一个
REM  CONFIG 都不写 = Kconfig 默认 11/1 板载单颗状态灯（与加这一列之前逐字节一样）；
REM  非空时写 CONFIG_ESP_SPOT_LED_GPIO / CONFIG_ESP_SPOT_LED_COUNT，开机日志在
REM  threshold 后面多 ", led=IO^<引脚^> x^<颗数^>"（config.h 的灯环段 / 自检 10）。
set "LED_GPIO="
set "LED_NUM="
set "LED_TAG="
if defined P_LED (
    for /f "tokens=1,2 delims=x" %%u in ("!P_LED!") do (
        set "LED_GPIO=%%u"
        set "LED_NUM=%%v"
    )
    if not defined LED_GPIO goto :bad_led
    if not defined LED_NUM goto :bad_led
    powershell -NoProfile -Command "$g=0;$c=0; if ([int]::TryParse('!LED_GPIO!',[ref]$g) -and [int]::TryParse('!LED_NUM!',[ref]$c) -and $g -ge 0 -and $g -le 48 -and $c -ge 1 -and $c -le 16) { exit 0 } else { exit 1 }"
    if errorlevel 1 goto :bad_led
    set "LED_TAG=, led=IO!LED_GPIO! x!LED_NUM!"
)

if not "!P_N!"=="1" (""",
    "led-parse")

# 10) findstr /v 剥离列表加 LED 两行（bgm=off / else 两条都要加）
rep('''/c:"CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE" "%SDKSRC%" > "%SDKDST%"''',
    '''/c:"CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE" /c:"CONFIG_ESP_SPOT_LED_GPIO" /c:"# CONFIG_ESP_SPOT_LED_GPIO" /c:"CONFIG_ESP_SPOT_LED_COUNT" /c:"# CONFIG_ESP_SPOT_LED_COUNT" "%SDKSRC%" > "%SDKDST%"''',
    "findstr-strip", expect=2)

# 11) 写 CONFIG（filter 段之后）
rep("""if /i "!P_FILTER!"=="on" (
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_TOUCH_FILTER=y
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE=3
)""",
"""if /i "!P_FILTER!"=="on" (
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_TOUCH_FILTER=y
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE=3
)
REM  第 12 列 led：显式写灯环的数据脚与颗数（只在这一列非空时写 —— 缺省档两行都不写，
REM  编的时候走 Kconfig 默认 11/1，老档 bin 逐字节不变）。
if defined P_LED (
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_LED_GPIO=!LED_GPIO!
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_LED_COUNT=!LED_NUM!
)""",
    "write-config")

# 12) 生成 OK 行加 led
rep(" + 触摸过滤 filter=!P_FILTER!）",
    " + 触摸过滤 filter=!P_FILTER! + 灯环 led=!P_LED!）",
    "ok-line")

# 13) 横幅加灯环行
rep("echo === 触摸过滤（四层）：本档 filter=!P_FILTER! ===",
    """echo === 触摸过滤（四层）：本档 filter=!P_FILTER! ===
echo === 灯环/状态灯（第 12 列 led）：本档 led=!P_LED!（缺省 = 11x1 板载单颗状态灯）===""",
    "banner")

# 14) 自检 10（插在 :sc9_done 之后）
rep("""exit /b 2
:sc9_done

for %%A in ("%BUILDDIR%\\xiaozhi.bin") do set BINSZ=%%~zA""",
"""exit /b 2
:sc9_done

echo === 自检 10/10：灯环/状态灯（本档第 12 列 led=!P_LED!；空 = 板载单颗 11x1）===
REM  led 非空：sdkconfig.h 里 "#define CONFIG_ESP_SPOT_LED_GPIO ^<n^>" 与
REM           "#define CONFIG_ESP_SPOT_LED_COUNT ^<n^>" 都要在，bin 里要有开机日志后缀
REM           ", led=IO^<n^> x^<n^>"（config.h 的 DOLL_LED_TAG，整行编译期字面量）；
REM  led 空：反过来 —— sdkconfig.h 里是 11/1（Kconfig 默认），bin 里不许有 ", led=IO"
REM           （缺省档那一行一个字都不差，老档 bin 才逐字节不变）。
if defined P_LED (
    findstr /x /c:"#define CONFIG_ESP_SPOT_LED_GPIO !LED_GPIO!" "%BUILDDIR%\\config\\sdkconfig.h" >nul
    if errorlevel 1 goto :sc10_fail
    findstr /x /c:"#define CONFIG_ESP_SPOT_LED_COUNT !LED_NUM!" "%BUILDDIR%\\config\\sdkconfig.h" >nul
    if errorlevel 1 goto :sc10_fail
    findstr /m /c:", led=IO!LED_GPIO! x!LED_NUM!" "%BUILDDIR%\\xiaozhi.bin" >nul
    if errorlevel 1 goto :sc10_fail
    echo        OK: 灯环已编进去（led=!P_LED!）：sdkconfig.h 里 ESP_SPOT_LED_GPIO=!LED_GPIO! /
    echo            ESP_SPOT_LED_COUNT=!LED_NUM!，bin 里有 ", led=IO!LED_GPIO! x!LED_NUM!"
) else (
    findstr /x /c:"#define CONFIG_ESP_SPOT_LED_GPIO 11" "%BUILDDIR%\\config\\sdkconfig.h" >nul
    if errorlevel 1 goto :sc10_fail
    findstr /x /c:"#define CONFIG_ESP_SPOT_LED_COUNT 1" "%BUILDDIR%\\config\\sdkconfig.h" >nul
    if errorlevel 1 goto :sc10_fail
    findstr /m /c:", led=IO" "%BUILDDIR%\\xiaozhi.bin" >nul
    if not errorlevel 1 goto :sc10_fail
    echo        OK: 状态灯是缺省档（11x1 板载单颗）：sdkconfig.h 里 ESP_SPOT_LED_GPIO=11 /
    echo            ESP_SPOT_LED_COUNT=1，bin 里没有 ", led=IO"（那一行一个字都没变）
)
goto :sc10_done

:sc10_fail
echo [ERROR] 灯环/状态灯与本档第 12 列 led=!P_LED! 不一致：
echo         led 非空 期望 sdkconfig.h 里 "#define CONFIG_ESP_SPOT_LED_GPIO !LED_GPIO!" 与
echo                  "#define CONFIG_ESP_SPOT_LED_COUNT !LED_NUM!"、bin 里有 ", led=IO!LED_GPIO! x!LED_NUM!"
echo         led 空   期望 sdkconfig.h 里 11/1（Kconfig 默认）、bin 里没有 ", led=IO"
echo         看 %SDKDST% / main\\Kconfig.projbuild 的 Plush doll status LED / ring /
echo         main\\boards\\esp-spot\\config.h 的灯环段。
exit /b 2
:sc10_done

for %%A in ("%BUILDDIR%\\xiaozhi.bin") do set BINSZ=%%~zA""",
    "sc10")

# 15) :bad_led 标签（插在 :bad_pin 之前）
rep(""":bad_pin
echo.
echo [ERROR] 产品档 !P_TAG! 的引脚取值不认识：IO3=!P_IO3! IO9=!P_IO9! IO13=!P_IO13! IO14=!P_IO14!""",
""":bad_led
echo.
echo [ERROR] 产品档 !P_TAG! 的第 12 列 led 取值不认识：「!P_LED!」
echo         格式 ^<GPIO^>x^<颗数^>，例如 45x12（IO45 上挂 12 颗 WS2812 环）；
echo         GPIO 0~48、颗数 1~16。这一列也可以不写（缺省 = 11x1 板载单颗状态灯）。
echo         改 %PROFILES% 里 !P_TAG! 那一行。
exit /b 6

:bad_pin
echo.
echo [ERROR] 产品档 !P_TAG! 的引脚取值不认识：IO3=!P_IO3! IO9=!P_IO9! IO13=!P_IO13! IO14=!P_IO14!""",
    "bad-led")

# 16) 用法文本：加第 12 列说明 + 自检 10 条
rep("echo        （产物 build-^<产品tag^>\\xiaozhi.bin，自检 8 条；flash 那一步不 erase-flash）",
"""echo        第 12 列 led（可省，缺省 = 11x1 板载单颗状态灯）：状态灯/灯环的数据脚与颗数，
echo        写 ^<GPIO^>x^<颗数^>（如 45x12 = IO45 上挂 12 颗环；sdkconfig 写
echo        CONFIG_ESP_SPOT_LED_GPIO / _LED_COUNT，开机日志多 ", led=IO45 x12"）
echo        （产物 build-^<产品tag^>\\xiaozhi.bin，自检 10 条；flash 那一步不 erase-flash）""",
    "usage")

# 17) 成功横幅：加 led 行
rep("if /i \"!P_FILTER!\"==\"off\" echo      触摸过滤（第 11 列 filter=off，缺省）：没编进去 —— 行为与本列存在之前逐字节一样",
"""if /i "!P_FILTER!"=="off" echo      触摸过滤（第 11 列 filter=off，缺省）：没编进去 —— 行为与本列存在之前逐字节一样
if defined P_LED echo      灯环/状态灯（第 12 列 led=!P_LED!）：开机日志后缀 ", led=IO!LED_GPIO! x!LED_NUM!"
if not defined P_LED echo      灯环/状态灯（第 12 列 led 缺省）：11x1 板载单颗，开机日志不变""",
    "ok-banner")

# 18) 开机日志应有：两处（编译完 / 烧完）都加 !LED_TAG!
rep("echo      开机日志应有：!MAPSTR!!BGM_TAG! (threshold !L_THRESH!)!BGM_HOLD_TAG!",
    "echo      开机日志应有：!MAPSTR!!BGM_TAG! (threshold !L_THRESH!)!BGM_HOLD_TAG!!LED_TAG!",
    "expect-log", expect=2)

# 19) 烧完横幅加灯环行
rep("echo      音乐点（第 10 列）：bgm=!P_BGM!!BGM_HOLD_TAG!",
    """echo      音乐点（第 10 列）：bgm=!P_BGM!!BGM_HOLD_TAG!
echo      灯环/状态灯（第 12 列）：led=!P_LED!""",
    "flash-banner")

# 20) 探针输出加 LED
rep("""echo FILTER=!P_FILTER!
exit /b 0""",
"""echo FILTER=!P_FILTER!
echo LED=!P_LED!
exit /b 0""",
    "probe")

sys.stdout.buffer.write(txt.encode("gbk"))
print("OK: 20 replacements, %d bytes" % len(txt.encode("gbk")), file=sys.stderr)
