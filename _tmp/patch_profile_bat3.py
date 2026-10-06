# -*- coding: utf-8 -*-
# 2026-10-03（二）给 build-test-profile.bat 加第 13 列 sleep（深睡秒数/off）+ 自检 11
# stdout = 打过补丁的 GBK 字节；脚本自己不写文件。所有替换必须先全部命中。
import sys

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

# 1) 头部列清单
rep("REM         产品tag / 角色slug / 语言 / 档位tag / IO3 / IO9 / IO13 / IO14 / bgm / filter / led",
    "REM         产品tag / 角色slug / 语言 / 档位tag / IO3 / IO9 / IO13 / IO14 / bgm / filter / led / sleep",
    "hdr-cols")

# 2) 头部第 13 列说明（接在 led 说明之后）
rep("""REM           / _LED_COUNT，开机日志在 threshold 后面多 ", led=IO45 x12"）""",
"""REM           / _LED_COUNT，开机日志在 threshold 后面多 ", led=IO45 x12"）
REM         （第 13 列 sleep 可省：不写 = 继承档位 sdkconfig 的值（v1b 测试档 = 0 不睡）；
REM           写 ^<秒数^>（5~3600）→ 待机这么久进深睡；off → 显式写 0。
REM           sdkconfig 写 CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT；注意：深睡后**唤醒词叫不醒**
REM           （麦克风/算法停了），只能摇一摇/敲一下/按 KEY；开机日志
REM           "Deep sleep timer enabled, timeout=^<n^>s" 或
REM           "Deep sleep disabled (...=0) - test build"，自检 11 按它判）""",
    "hdr-col13")

# 3) 自检条数 10 -> 11（两处）
rep("REM    3) 编到 build-^<产品tag^>\\ 然后自检 10 条，缺一条就非零退出",
    "REM    3) 编到 build-^<产品tag^>\\ 然后自检 11 条，缺一条就非零退出", "hdr-count-a")
rep("REM  自检 10 条（缺一条就报错退出：不让人拿\"看着像这款产品、其实没编进去\"的 bin 去烧；",
    "REM  自检 11 条（缺一条就报错退出：不让人拿\"看着像这款产品、其实没编进去\"的 bin 去烧；",
    "hdr-count-b")

# 4) 头部第 11 条自检说明（接在第 10 条之后）
rep("""REM       bin 里没有 ", led=IO"（缺省档那一行一个字都不差，老档 bin 才逐字节不变）""",
"""REM       bin 里没有 ", led=IO"（缺省档那一行一个字都不差，老档 bin 才逐字节不变）
REM   11) 深睡与本档第 13 列 sleep 一致：写 ^<n^> 时 sdkconfig.h 里
REM       "#define CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT ^<n^>" 且 bin 里没有
REM       "Deep sleep disabled (...=0) - test build" 那行；off 时反过来（=0 + 那行在）；
REM       不写这一列 = 不查（继承档位 sdkconfig 的值）""",
    "hdr-sc11")

# 5) 列读取注释头
rep("REM ---- 第 10/11/12 列（bgm / filter / led，都可省）：**这三列只能用 PowerShell 读，不能用 for /f** ----",
    "REM ---- 第 10/11/12/13 列（bgm / filter / led / sleep，都可省）：**这几列只能用 PowerShell 读，不能用 for /f** ----",
    "cmt-cols")

# 6) 读四列
rep("""for /f "usebackq tokens=1-3 delims=|" %%b in (`powershell -NoProfile -Command "$l=(Get-Content -LiteralPath '%PROFILES%' -Encoding UTF8 | Where-Object { $_ -like '%PTAG%|*' } | Select-Object -First 1); $f=$l -split '\\|'; if ($f.Count -ge 10 -and $f[9].Trim() -ne '') { $b=$f[9].Trim() } else { $b='on' }; if ($f.Count -ge 11 -and $f[10].Trim() -ne '') { $t=$f[10].Trim() } else { $t='off' }; if ($f.Count -ge 12 -and $f[11].Trim() -ne '') { $d=$f[11].Trim() } else { $d='' }; $b + '|' + $t + '|' + $d"`) do (
    set "P_BGM=%%b"
    set "P_FILTER=%%c"
    set "P_LED=%%d"
)""",
"""for /f "usebackq tokens=1-4 delims=|" %%b in (`powershell -NoProfile -Command "$l=(Get-Content -LiteralPath '%PROFILES%' -Encoding UTF8 | Where-Object { $_ -like '%PTAG%|*' } | Select-Object -First 1); $f=$l -split '\\|'; if ($f.Count -ge 10 -and $f[9].Trim() -ne '') { $b=$f[9].Trim() } else { $b='on' }; if ($f.Count -ge 11 -and $f[10].Trim() -ne '') { $t=$f[10].Trim() } else { $t='off' }; if ($f.Count -ge 12 -and $f[11].Trim() -ne '') { $d=$f[11].Trim() } else { $d='' }; if ($f.Count -ge 13 -and $f[12].Trim() -ne '') { $s=$f[12].Trim() } else { $s='' }; $b + '|' + $t + '|' + $d + '|' + $s"`) do (
    set "P_BGM=%%b"
    set "P_FILTER=%%c"
    set "P_LED=%%d"
    set "P_SLEEP=%%e"
)""",
    "read-4cols")

# 7) P_SLEEP 初始化
rep('set "P_LED="',
    'set "P_LED="\nset "P_SLEEP="',
    "init-psleep")

# 8) 第 13 列解析 + 校验（插在 LED 解析块之后）
rep("""    if errorlevel 1 goto :bad_led
    set "LED_TAG=, led=IO!LED_GPIO! x!LED_NUM!"
)

if not "!P_N!"=="1" (""",
"""    if errorlevel 1 goto :bad_led
    set "LED_TAG=, led=IO!LED_GPIO! x!LED_NUM!"
)

REM ---- 第 13 列（sleep，可省）：待机超时进深睡（秒）；off = 显式 0（不睡） ----
REM  缺省（不写这一列）= 不写 CONFIG，继承档位 sdkconfig 的值（v1b 测试档 = 0）。
set "SLEEP_EFF="
if defined P_SLEEP (
    if /i "!P_SLEEP!"=="off" (
        set "SLEEP_EFF=0"
    ) else (
        powershell -NoProfile -Command "$n=0; if ([int]::TryParse('!P_SLEEP!',[ref]$n) -and $n -ge 5 -and $n -le 3600) { exit 0 } else { exit 1 }"
        if errorlevel 1 goto :bad_sleep
        set "SLEEP_EFF=!P_SLEEP!"
    )
)

if not "!P_N!"=="1" (""",
    "sleep-parse")

# 9) findstr /v 剥离列表加深睡两行（bgm=off / else 两条都要加）
rep('''/c:"CONFIG_ESP_SPOT_LED_COUNT" /c:"# CONFIG_ESP_SPOT_LED_COUNT" "%SDKSRC%" > "%SDKDST%"''',
    '''/c:"CONFIG_ESP_SPOT_LED_COUNT" /c:"# CONFIG_ESP_SPOT_LED_COUNT" /c:"CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT" /c:"# CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT" "%SDKSRC%" > "%SDKDST%"''',
    "findstr-strip", expect=2)

# 10) 写 CONFIG（led 段之后）
rep("""if defined P_LED (
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_LED_GPIO=!LED_GPIO!
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_LED_COUNT=!LED_NUM!
)""",
"""if defined P_LED (
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_LED_GPIO=!LED_GPIO!
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_LED_COUNT=!LED_NUM!
)
REM  第 13 列 sleep：显式写深睡超时（秒）；缺省档不写（继承档位值）。
if defined P_SLEEP (
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=!SLEEP_EFF!
)""",
    "write-config")

# 11) 生成 OK 行
rep(" + 灯环 led=!P_LED!）",
    " + 灯环 led=!P_LED! + 深睡 sleep=!P_SLEEP!）",
    "ok-line")

# 12) 横幅加深睡行
rep("echo === 灯环/状态灯（第 12 列 led）：本档 led=!P_LED!（缺省 = 11x1 板载单颗状态灯）===",
    """echo === 灯环/状态灯（第 12 列 led）：本档 led=!P_LED!（缺省 = 11x1 板载单颗状态灯）===
echo === 深睡（第 13 列 sleep）：本档 !P_SLEEP!（缺省 = 继承档位 sdkconfig；off = 显式 0 不睡）===""",
    "banner")

# 13) 自检 11（插在 :sc10_done 之后）
rep(""":sc10_done

for %%A in ("%BUILDDIR%\\xiaozhi.bin") do set BINSZ=%%~zA""",
""":sc10_done

echo === 自检 11/11：深睡（本档第 13 列 sleep=!P_SLEEP!；空 = 继承档位值）===
REM  写 ^<n^>：sdkconfig.h 里 "#define CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT ^<n^>"，
REM           bin 里不许再有 "Deep sleep disabled (...=0) - test build" 那行（那条
REM           字面量只活在 =0 的分支里，见 esp_spot_board_push.cc 的 InitializePowerSaveTimer）；
REM  off（=0）：反过来 —— sdkconfig.h 里 0，bin 里那行必须在；
REM  空（缺省）：不写 CONFIG，也就不查（继承档位 sdkconfig 的值）。
if defined P_SLEEP (
    findstr /x /c:"#define CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT !SLEEP_EFF!" "%BUILDDIR%\\config\\sdkconfig.h" >nul
    if errorlevel 1 goto :sc11_fail
    if "!SLEEP_EFF!"=="0" (
        findstr /m /c:"Deep sleep disabled (CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0) - test build" "%BUILDDIR%\\xiaozhi.bin" >nul
        if errorlevel 1 goto :sc11_fail
        echo        OK: 深睡关着（sleep=off，显式 0）：sdkconfig.h 里 =0，
        echo            bin 里有 "Deep sleep disabled (...=0) - test build"
    ) else (
        findstr /m /c:"Deep sleep disabled (CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0) - test build" "%BUILDDIR%\\xiaozhi.bin" >nul
        if not errorlevel 1 goto :sc11_fail
        echo        OK: 深睡开着（sleep=!P_SLEEP!）：sdkconfig.h 里 =!SLEEP_EFF!，
        echo            bin 里没有 "Deep sleep disabled" 那行 —— 开机日志应为
        echo            "Deep sleep timer enabled, timeout=!SLEEP_EFF!s"（摇/敲/按 KEY 唤醒）
    )
) else (
    echo        … 本档没写第 13 列：不写 CONFIG，继承档位 sdkconfig 的值
)
goto :sc11_done

:sc11_fail
echo [ERROR] 深睡与本档第 13 列 sleep=!P_SLEEP! 不一致：
echo         sleep=^<n^> 期望 sdkconfig.h 里 "#define CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT ^<n^>"、
echo                      bin 里没有 "Deep sleep disabled (...=0) - test build"
echo         sleep=off 期望 sdkconfig.h 里 0、bin 里有那行
echo         看 %SDKDST% / main\\Kconfig.projbuild 的 ESP_SPOT_DEEP_SLEEP_TIMEOUT /
echo         main\\boards\\esp-spot\\esp_spot_board_push.cc 的 InitializePowerSaveTimer。
exit /b 2
:sc11_done

for %%A in ("%BUILDDIR%\\xiaozhi.bin") do set BINSZ=%%~zA""",
    "sc11")

# 14) :bad_sleep 标签（插在 :bad_led 之前）
rep(""":bad_led
echo.""",
""":bad_sleep
echo.
echo [ERROR] 产品档 !P_TAG! 的第 13 列 sleep 取值不认识：「!P_SLEEP!」
echo         只能是 ^<秒数^>（5~3600，如 120）或 off（= 显式写 0，不睡）；
echo         这一列也可以不写（缺省 = 继承档位 sdkconfig 的值）。
echo         改 %PROFILES% 里 !P_TAG! 那一行。
exit /b 6

:bad_led
echo.""",
    "bad-sleep")

# 15) 用法文本：加第 13 列说明 + 自检 11 条
rep("echo        （产物 build-^<产品tag^>\\xiaozhi.bin，自检 10 条；flash 那一步不 erase-flash）",
"""echo        第 13 列 sleep（可省）：待机 ^<秒数^> 没动作进深睡（如 120 = 2 分钟）；
echo        off = 显式不睡；不写 = 继承档位值。注意：深睡后唤醒词叫不醒，只能摇/敲/按 KEY；
echo        开机日志 "Deep sleep timer enabled, timeout=120s" 或 "Deep sleep disabled (...=0)"
echo        （产物 build-^<产品tag^>\\xiaozhi.bin，自检 11 条；flash 那一步不 erase-flash）""",
    "usage")

# 16) 成功横幅：加深睡行
rep("""if not defined P_LED echo      灯环/状态灯（第 12 列 led 缺省）：11x1 板载单颗，开机日志不变""",
"""if not defined P_LED echo      灯环/状态灯（第 12 列 led 缺省）：11x1 板载单颗，开机日志不变
if defined P_SLEEP echo      深睡（第 13 列 sleep=!P_SLEEP!）：CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=!SLEEP_EFF!（摇/敲/按 KEY 唤醒；唤醒词叫不醒）
if not defined P_SLEEP echo      深睡（第 13 列 sleep 缺省）：不写 CONFIG，继承档位 sdkconfig 的值""",
    "ok-banner")

# 17) 探针输出
rep("""echo LED=!P_LED!
exit /b 0""",
"""echo LED=!P_LED!
echo SLEEP=!P_SLEEP!
exit /b 0""",
    "probe")

sys.stdout.buffer.write(txt.encode("gbk"))
print("OK: 17 replacements", file=sys.stderr)
