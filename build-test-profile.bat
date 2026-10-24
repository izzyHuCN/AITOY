@echo off
REM ===================================================================
REM  产品档固件（"一款产品一块板"）—— 按 tools\touch-profiles.txt 编一款产品
REM
REM      build-test-profile.bat santa            编 -^> build-santa\xiaozhi.bin
REM      build-test-profile.bat bear_teddy       编 -^> build-bear_teddy\xiaozhi.bin
REM      build-test-profile.bat santa flash          编 + 烧（串口自动识别）
REM      build-test-profile.bat bear_teddy flash COMx 编 + 烧（显式指定串口）
REM
REM  为什么有这一支：同一块板（同样四个触摸引脚 IO3/IO9/IO13/IO14）装进不同产品时，
REM  四个触点答的台词不一样（例：小熊 = 手/脚/肚子/头）。哪款产品用哪四个功能 + 用
REM  哪一档灵敏度，真源只有一份：C:\AITOY\tools\touch-profiles.txt。本脚本只读它。
REM
REM  它做三步（一步都不能少）：
REM    1) 读产品档真源里 ^<产品tag^> 那一行：
REM         产品tag / 角色slug / 语言 / 档位tag / IO3 / IO9 / IO13 / IO14 / bgm / filter / led / sleep
REM         （第 10 列 bgm 可省：on（缺省）= 音乐点照旧；off = 关掉音乐点）
REM         （第 11 列 filter 可省：off（缺省）= 不编触摸过滤；on = 编四层过滤,
REM           sdkconfig 写 CONFIG_ESP_SPOT_TOUCH_FILTER=y + _ACTIVE_DEBOUNCE=3）
REM         （第 12 列 led 可省：不写 = 11x1 板载单颗状态灯；非空 = ^<GPIO^>x^<颗数^>，
REM           如 45x12 = IO45 上挂 12 颗 WS2812 灯环 -^> sdkconfig 写 CONFIG_ESP_SPOT_LED_GPIO
REM           / _LED_COUNT，开机日志在 threshold 后面多 ", led=IO45 x12"）
REM         （第 13 列 sleep 可省：不写 = 继承档位 sdkconfig 的值（v1b 测试档 = 0 不睡）；
REM           写 ^<秒数^>（5~3600）→ 待机这么久进深睡；off → 显式写 0。
REM           sdkconfig 写 CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT；注意：深睡后**唤醒词叫不醒**
REM           （麦克风/算法停了），只能摇一摇/敲一下/按 KEY；开机日志
REM           "Deep sleep timer enabled, timeout=^<n^>s" 或
REM           "Deep sleep disabled (...=0) - test build"，自检 11 按它判）
REM    2) 生成 sdkconfig.console-^<产品tag^>：底子 = 该档位 tag 在
REM       tools\touch-levels.txt 那一行里的 sdkconfig（阈值/摇晃/音量的真值全继承，
REM       本脚本一个字都不自己填），再把 4 个引脚功能写进去
REM       （Kconfig: ESP_SPOT_PAD_IO3_FUNC / _IO9_ / _IO13_ / _IO14_，0~8），
REM       并显式写上 "# CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING is not set"：
REM       那个老开关只对"四个引脚都还留默认"的固件生效，产品档自己说清整套映射。
REM       bgm=off 时再显式写上 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0（第 5 个 pad 连
REM       通道都不注册 = 不自触发、不放 bgm、不打断别的播放）；bgm=on 时这一项
REM       **一个字节都不改**，照档位 sdkconfig 的原值编（今天 = 7 = IO7）；
REM       bgm=hold 时通道同 on，另外显式写 CONFIG_ESP_SPOT_BGM_HOLD_MS=1000：
REM       音乐点改成**长按 1 秒才放**（短按什么都不做）—— 播放声耦合的尖刺够不到时长。
REM    3) 编到 build-^<产品tag^>\ 然后自检 11 条，缺一条就非零退出
REM
REM  自检 11 条（缺一条就报错退出：不让人拿"看着像这款产品、其实没编进去"的 bin 去烧；
REM  第 5 个触点被静默编译掉那次、以及"看着像档3 其实是别的档"那次都是这么踩的）：
REM    1) ^<builddir^>\config\sdkconfig.h 里四个引脚功能 = 本产品档要的四个数
REM    2) ^<builddir^>\config\sdkconfig.h 里 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING 不是 1
REM       （产品档走的是"真实映射"那条分支，不是老测试映射那条）
REM    3) bin 里有**真实映射**那一行（格式定稿，四个引脚逐个连轮播条数一起整行比）：
REM          touch pads ready (profile): IO3=belly(4) IO9=head(2) IO13=hand(2) IO14=foot(2)
REM       —— 这是"这块板到底答哪几条 clip"的唯一判据，也是第 16 项验收的依据
REM    4) bin 里有该档位的阈值串 "touch sensitivity: threshold=^<档位表里的文本^>"
REM       与 "sens level ^<n^>"（阈值/档位号不自己填，从 touch-levels.txt 那一行取）
REM    5) bin 里有整行摇晃参数 "motion desense: push_threshold_mg=N push_min_hold_ms=N
REM       push_gyro_gate_dps=N shake_threshold_mg=N shake_min_peaks=N shake_cooldown_ms=N
REM        imu_push_cooldown_ms=N"（该档位的 7 个旋钮逐个验，某一个不对就报错）
REM    6) bin 里有 "audio volume:" 与 "volume default=^<n^> pin=^<0^|1^>"（第 1 层播放音量）
REM    7) 第 5 个 pad（音乐点）与本档第 10 列 bgm 一致：off 时 sdkconfig.h 里
REM       CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0 且 bin 里有 "bgm=none (BGM pad disabled
REM       by config)"；on / hold 时 sdkconfig.h 里是档位给的值（今天 7）且 bin 里有 "bgm=IO7"
REM    8) 触摸过滤与本档第 11 列 filter 一致：on 时 sdkconfig.h 里
REM       CONFIG_ESP_SPOT_TOUCH_FILTER=1 与 CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE=3，
REM       且 bin 里有整行 "touch filter: on (blank 300ms, debounce 3, cooldown 500ms,
REM       burst 250ms, latest-request)"；off 时反过来（两处都不许出现 —— 一行过滤代码都不许编进去）
REM    9) 音乐点触发方式与本档第 10 列一致：hold 时 sdkconfig.h 里
REM       "#define CONFIG_ESP_SPOT_BGM_HOLD_MS 1000" 且 bin 里有 ", bgm=hold1s"（长按档的
REM       开机日志后缀）；on / off 时反过来 —— sdkconfig.h 里是 0、bin 里不许有 ", bgm=hold"
REM       （长按那套代码一行都不许编进去，老档 bin 才逐字节不变）
REM   10) 灯环/状态灯与本档第 12 列 led 一致：非空时 sdkconfig.h 里
REM       "#define CONFIG_ESP_SPOT_LED_GPIO ^<n^>" 与 "#define CONFIG_ESP_SPOT_LED_COUNT ^<n^>"、
REM       bin 里有 ", led=IO^<n^> x^<n^>"；缺省时反过来 —— sdkconfig.h 里 11/1、
REM       bin 里没有 ", led=IO"（缺省档那一行一个字都不差，老档 bin 才逐字节不变）
REM   11) 深睡与本档第 13 列 sleep 一致：写 ^<n^> 时 sdkconfig.h 里
REM       "#define CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT ^<n^>" 且 bin 里没有
REM       "Deep sleep disabled (...=0) - test build" 那行；off 时反过来（=0 + 那行在）；
REM       不写这一列 = 不查（继承档位 sdkconfig 的值）
REM
REM  不带 flash = 只编译（一个字都不烧）。要烧就加 flash [COMx]：
REM  烧录这一步用项目现成的 idf.py（与 build-test-sens.bat 同一套写法，不自造 esptool
REM  命令行），并且**只在 flash 这条路**上查旧测试板保护闸：
REM    受保护 MAC = d0:cf:13:31:64:4c（用户插回来继续测的那块旧测试板）
REM    认不出板子 MAC -> 拒绝（绝不猜是哪一块）；是受保护那块 -> 拒绝。
REM    确实要动它：先 set "AITOY_ALLOW_PROTECTED=1" 再跑（显式点名才放行）。
REM  本脚本绝不 erase-flash：只覆盖 app 分区，设备里的配网与 NVS 原样留着。
REM
REM  退出码：0 成功 / 1 编译失败 / 2 自检没过 / 3 串口认不到（不烧）
REM          / 4 认不出板子 MAC（不烧）/ 5 受保护的那块旧测试板（不烧）
REM          / 6 产品档数据不对（不在表里 / 档位 tag 在 touch-levels.txt 里找不到 /
REM          引脚取值不认识 / 四个引脚全是 default / bgm 列不是 on|off /
REM          filter 列不是 on|off）
REM          / 7 产品 tag 不合法（没给参数）
REM ===================================================================
setlocal enabledelayedexpansion
set HERE=C:\AITOY
set XZ=%HERE%\esp-spot\example\xiaozhi_wakeword_up
set PROFILES=%HERE%\tools\touch-profiles.txt
set LEVELS=%HERE%\tools\touch-levels.txt
set PTAG=%~1
REM  第 4 个参数 = 语言（zh 缺省 / en / es）。为什么要有它：esp-sr 一个固件只认一种唤醒
REM  语言，而**产品档映射**是语言无关的。以前只有中文唤醒的产品档固件，英文包只能配
REM  通用固件 -> 四触点退回生产映射（用户 2026-10-06 报"四个触摸点语音和体验卡不一样"）。
REM  en/es 会把档位 sdkconfig 里 4 个 SR 语言键换成 EN multinet，其余一字不动：
REM      zh -> sdkconfig.console-<tag>    + build-<tag>
REM      en -> sdkconfig.console-en-<tag> + build-en-<tag>
set "PLANG=%~4"
if not defined PLANG set "PLANG=zh"
if /i "!PLANG!"=="es" set "PLANG=en"
if /i "!PLANG!"=="zh" goto :lang_ok
if /i "!PLANG!"=="en" goto :lang_ok
echo.
echo [ERROR] 语言参数只能是 zh / en / es（省略 = zh）：%4
echo         例：build-test-profile.bat bear_r33 flash COM8 en
exit /b 6
:lang_ok

if not defined PTAG goto :usage
if not exist "%PROFILES%" (
    echo [ERROR] 产品档真源不在：%PROFILES%
    echo         这张表是"一款产品一块板"的唯一真源，缺了就不编 —— 绝不猜。
    exit /b 6
)
if not exist "%LEVELS%" (
    echo [ERROR] 档位真源不在：%LEVELS%
    exit /b 6
)

REM ---- 1) 在产品档真源里找 ^<产品tag^> 那一行（只比对，不用输入去拼命令行）----
set "P_N=0"
for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /v /b /c:"#" "%PROFILES%"`) do (
    if /i "%%a"=="%PTAG%" (
        set /a P_N+=1
        set "P_TAG=%%a"
        set "P_ROLE=%%b"
        set "P_LANG=%%c"
        set "P_LEVEL=%%d"
        set "P_IO3=%%e"
        set "P_IO9=%%f"
        set "P_IO13=%%g"
        set "P_IO14X=%%h"
    )
)
REM 第 8 列（IO14）后面还跟着第 9 列备注，cmd 的最后一个 token 会把余下的都吞进来
REM （"foot|圣诞小熊·泰迪款（...）"），所以再按 | 切一刀只取第一段。
set "P_IO14="
for /f "tokens=1 delims=|" %%z in ("!P_IO14X!") do set "P_IO14=%%z"

REM ---- 第 10/11/12/13 列（bgm / filter / led / sleep，都可省）：**这几列只能用 PowerShell 读，不能用 for /f** ----
REM  为什么（2026-10-02 实测）：本表是 UTF-8，而 cmd 的 for /f 按控制台代码页 936 解码。
REM  备注里中文的 UTF-8 尾字节常常是 0x81~0xFE（= GBK 的前导字节），它会把紧跟其后的
REM  分隔符 |（0x7C，正好是 GBK 的合法尾字节）当成双字节字的第二个字节**吃掉**：
REM      cookie_r25|...|（音乐点待接线修好后启用）|off
REM  在 for /f 眼里只有 9 列、%%j 是空的（第 10 列根本不存在）—— 接着猜就会把 off 当 on。
REM  （同理，备注在 for /f 里本来就是乱码，所以它从来不参与解析。）
REM  PowerShell 用 -Encoding UTF8 读同一份文件是准的，按下标取（不用 $f[-1]：加了第 11/12
REM  列以后"最后一列"就不是 bgm 了），缺列 = on / off / 空（三列都是纯 ASCII）。
REM  输出一行 "<bgm>|<filter>|<led>"，下面用 for /f 按 | 切成三个变量。
set "P_BGM="
set "P_FILTER="
set "P_LED="
set "P_SLEEP="
for /f "usebackq tokens=1-4 delims=|" %%b in (`powershell -NoProfile -Command "$l=(Get-Content -LiteralPath '%PROFILES%' -Encoding UTF8 | Where-Object { $_ -like '%PTAG%|*' } | Select-Object -First 1); $f=$l -split '\|'; if ($f.Count -ge 10 -and $f[9].Trim() -ne '') { $b=$f[9].Trim() } else { $b='on' }; if ($f.Count -ge 11 -and $f[10].Trim() -ne '') { $t=$f[10].Trim() } else { $t='off' }; if ($f.Count -ge 12 -and $f[11].Trim() -ne '') { $d=$f[11].Trim() } else { $d='-' }; if ($f.Count -ge 13 -and $f[12].Trim() -ne '') { $s=$f[12].Trim() } else { $s='-' }; $b + '|' + $t + '|' + $d + '|' + $s"`) do (
    set "P_BGM=%%b"
    set "P_FILTER=%%c"
    set "P_LED=%%d"
    set "P_SLEEP=%%e"
)
REM  注意：cmd 的 for /f 把**连续分隔符当一个**（空 token 会被吃掉），所以 PS 那侧
REM  对"没写"的可选列一律输出哨兵 "-"（合法取值里不会出现它）—— 四个位置才永远对齐。
REM  下面三行把哨兵翻回"这一列没写"。
if "!P_FILTER!"=="-" set "P_FILTER=off"
if "!P_LED!"=="-" set "P_LED="
if "!P_SLEEP!"=="-" set "P_SLEEP="
if not defined P_BGM (
    echo.
    echo [ERROR] 读不出产品档 !P_TAG! 的第 10 列 bgm（powershell 那条路没回话）。
    echo         这一列**不猜**：修好 PowerShell，或把 %PROFILES% 那一行写成 9 列（= on）。
    exit /b 6
)
if not defined P_FILTER (
    echo.
    echo [ERROR] 读不出产品档 !P_TAG! 的第 11 列 filter（powershell 那条路没回话）。
    echo         这一列**不猜**：修好 PowerShell，或把 %PROFILES% 那一行写成 10 列（= off）。
    exit /b 6
)
set "P_BGMOK="
if /i "!P_BGM!"=="on"   set "P_BGMOK=1"
if /i "!P_BGM!"=="off"  set "P_BGMOK=1"
if /i "!P_BGM!"=="hold" set "P_BGMOK=1"
if not defined P_BGMOK goto :bad_bgm
set "P_FILTEROK="
if /i "!P_FILTER!"=="on"  set "P_FILTEROK=1"
if /i "!P_FILTER!"=="off" set "P_FILTEROK=1"
if not defined P_FILTEROK goto :bad_filter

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

if not "!P_N!"=="1" (
    echo.
    echo [ERROR] 产品档 tag 不在真源里（或重名）：%PROFILES% 里匹配 !P_N! 行
    echo         表里现有的产品档（第一列就是 tag）：
    for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /v /b /c:"#" "%PROFILES%"`) do (
        if not "%%a"=="product_tag" echo            %%a      角色 %%b / 语言 %%c / 档位 %%d / IO3=%%e IO9=%%f IO13=%%g
    )
    exit /b 6
)

REM ---- 2) 档位 tag 必须真的在 touch-levels.txt 里（阈值/摇晃/音量的真值住那）----
set "L_N=0"
for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /r "^[0-9]" "%LEVELS%"`) do (
    if /i "%%b"=="!P_LEVEL!" (
        set /a L_N+=1
        set "L_MENU=%%a"
        set "L_TAG=%%b"
        set "L_THRESH=%%c"
        set "L_TEXT=%%d"
        set "L_SENS=%%e"
        set "L_BUILDDIR=%%f"
        set "L_SDKCONF=%%g"
    )
)
if not "!L_N!"=="1" (
    echo.
    echo [ERROR] 产品档的档位 tag 在 %LEVELS% 里找不到（或重名）：!P_LEVEL! -> !L_N! 行
    echo         表里现有的档位（第 2 列就是 tag）：
    for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /r "^[0-9]" "%LEVELS%"`) do echo            %%a 号  %%b
    exit /b 6
)
set "SDKSRC=%XZ%\%L_SDKCONF%"
if not exist "!SDKSRC!" (
    echo [ERROR] 档位 !L_TAG! 的 sdkconfig 不在：!SDKSRC!
    echo         档位真源说它应该在，说明那个文件被挪走/改名了 —— 先修好再编。
    exit /b 6
)

REM ---- 3) 四个引脚的取值 -> 数值 + 名字 + 轮播条数（表见 Kconfig 的 help）----
call :pinmap 3  "!P_IO3!"  N3  NAME3  CNT3
if errorlevel 1 goto :bad_pin
call :pinmap 9  "!P_IO9!"  N9  NAME9  CNT9
if errorlevel 1 goto :bad_pin
call :pinmap 13 "!P_IO13!" N13 NAME13 CNT13
if errorlevel 1 goto :bad_pin
call :pinmap 14 "!P_IO14!" N14 NAME14 CNT14
if errorlevel 1 goto :bad_pin

REM 四个引脚全是 default = 今天生产映射那一档：那不是"产品档"，日志也不会走
REM (profile) 那条分支（自检 3 会白等）。这里直接拦住，并指条明路。
if "!N3!!N9!!N13!!N14!"=="0000" (
    echo.
    echo [ERROR] 产品档 !P_TAG! 的四个引脚全是 default：这就是今天的生产映射（nose/hat/belly/neck），
    echo         不是"一款产品一块板"。生产固件用 build-console.bat cn^|en；产品档至少要有
    echo         一个引脚显式写 hand/foot/belly/head/nose/hat/neck/off。
    echo         改 %PROFILES% 里 !P_TAG! 那一行。
    exit /b 6
)

REM ---- 第 5 个 pad（音乐点）：第 10 列 bgm = on（缺省）/ off / hold ----
REM   on   = 继承档位 sdkconfig 的 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL，**一个字节都不改**：
REM          老产品档（不写第 10 列的行）行为与加这一列之前逐字节一样。
REM   off  = 生成 sdkconfig 时显式写 0：第 5 个 pad 连通道都不注册（不自触发、不放
REM          bgm、不打断别的播放），开机日志打 "bgm=none (BGM pad disabled by config)"。
REM   hold = 通道同 on（继承档位值），另外写 CONFIG_ESP_SPOT_BGM_HOLD_MS=1000：音乐点
REM          改成**长按 1 秒才放**（短按什么都不做，只留一条 DEBUG 日志桩）—— 播放声
REM          耦合的毫秒级尖刺结构上到不了 2000ms，不会再掐断触摸词/云端对话；长按照旧
REM          （AbortSpeaking + StopListening + PlayRandomBgm）。开机日志在 "(threshold ...)"
REM          后面多 ", bgm=hold1s"（生成器自检 9 与 check-profiles.ps1 都按它判）。
set "BGM_BASE="
for /f "usebackq tokens=1,2 delims==" %%a in ("%SDKSRC%") do (
    if /i "%%a"=="CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL" set "BGM_BASE=%%b"
)
if not defined BGM_BASE (
    REM  档位 sdkconfig 里没这一项：编的时候走 Kconfig 默认 7 = IO7
    set "BGM_BASE=7"
)
set "BGM_EFF=!BGM_BASE!"
if /i "!P_BGM!"=="off" set "BGM_EFF=0"
set "BGM_TAG= bgm=IO!BGM_EFF!"
if "!BGM_EFF!"=="0" set "BGM_TAG= bgm=none (BGM pad disabled by config)"
if /i "!P_BGM!"=="on" if "!BGM_EFF!"=="0" echo    [提示] 档位 sdkconfig 里音乐点本来就是 0 —— 这一档 bgm=on 也等于关。
REM  长按档（hold）：通道同 on，额外把 CONFIG_ESP_SPOT_BGM_HOLD_MS 与开机日志后缀定下来。
REM  2000 = 用户口径（按住 2 秒才放）；改这个数要三处一起改：本行 / touch-profiles.txt 的
REM  第 10 列说明 / tools\check-profiles.ps1 的 hold 检查（都按 2000 判）。
set "BGM_HOLD_MS="
set "BGM_HOLD_TAG="
if /i "!P_BGM!"=="hold" (
    set "BGM_HOLD_MS=1000"
    set "BGM_HOLD_TAG=, bgm=hold1s"
    if "!BGM_EFF!"=="0" echo    [提示] 档位 sdkconfig 里音乐点本来就是 0 —— 这一档 bgm=hold 也等于关（长按也不会有东西放）。
)

set "MAPSTR=touch pads ready (profile): IO3=!NAME3!(!CNT3!) IO9=!NAME9!(!CNT9!) IO13=!NAME13!(!CNT13!) IO14=!NAME14!(!CNT14!)"

REM ---- 旧测试板保护闸：只在 flash 这条路查（纯编译不查，省一次 USB 探测）----
if /i not "%~2"=="flash" goto :gate_done
set "PROTECTED_MAC=d0:cf:13:31:64:4c"
set "GATE_MAC="
for /f "usebackq tokens=*" %%m in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-board-mac.ps1"`) do set "GATE_MAC=%%m"
if not defined GATE_MAC (
    echo.
    echo [拒绝] 认不出这块板子的 MAC —— 按用户要求不烧【绝不猜是哪一块】。
    echo        上面那行提示说了原因与下一步（USB 插好 / 不是纯充电线 / 同时只插一块板）；
    echo        也可以先跑 测试菜单第 13 项 -^> 1 端口体检 看一眼。
    exit /b 4
)
if /i not "!GATE_MAC!"=="!PROTECTED_MAC!" goto :gate_ok
if /i "%AITOY_ALLOW_PROTECTED: =%"=="1" (
    echo [提示] AITOY_ALLOW_PROTECTED=1：按你的要求动受保护的那块旧测试板 !PROTECTED_MAC!
    goto :gate_done
)
echo.
echo [拒绝] 当前插着的是你的**旧测试板**（!PROTECTED_MAC!）—— 按你的要求不烧、不改。
echo        这块是你插回来继续测的那台；烧产品档固件会把它的固件覆盖掉。
echo        要测别的板子：拔掉它，插上要测的那块，重跑本项。
echo        确实要动它：先 set "AITOY_ALLOW_PROTECTED=1" 再跑本脚本（显式点名才放行）。
exit /b 5
:gate_ok
echo   保护闸：当前板子 MAC = !GATE_MAC!（不是受保护那块 !PROTECTED_MAC!）—— 可以继续
:gate_done

REM ---- 探针：tools\check-profiles.ps1 用 AITOY_PROFILE_PROBE=1 跑本脚本，只让它把
REM  解析结果打出来就退出（这一行在写任何文件之前）—— 于是"生成器怎么解析这张表"
REM  变成可对账的东西，而不是靠对账脚本自己再实现一遍解析。
if defined AITOY_PROFILE_PROBE goto :probe_done

echo.
echo === 产品档 !P_TAG!：角色 !P_ROLE! / 表里语言 !P_LANG! / 本次固件语言 !PLANG!（!LANGTAG!） / 档位 !L_TAG!（阈值 !L_THRESH!，sens level !L_SENS!）===
echo === 触摸映射：IO3=!NAME3!(!CNT3!) IO9=!NAME9!(!CNT9!) IO13=!NAME13!(!CNT13!) IO14=!NAME14!(!CNT14!) ===
echo === 音乐点（第 5 个 pad）：本档 bgm=!P_BGM! -^>!BGM_TAG!!BGM_HOLD_TAG! ===
REM  ^^ 这里（以及下面两处）的 ^> 是必须的：cmd 会把裸 > 当重定向，echo 里写 "-> sdkconfig ..."
REM  会**静默**建一个名为 sdkconfig 的垃圾文件、并把整行吞掉（2026-10-02 实测：工程根目录里
REM  因此躺着一个 101 字节的假 sdkconfig，那两行 banner 也从来没打出来过）。
echo === 触摸过滤（四层）：本档 filter=!P_FILTER! ===
echo === 灯环/状态灯（第 12 列 led）：本档 led=!P_LED!（缺省 = 11x1 板载单颗状态灯）===
echo === 深睡（第 13 列 sleep）：本档 !P_SLEEP!（缺省 = 继承档位 sdkconfig；off = 显式 0 不睡）===

REM ---- 4) 生成 sdkconfig.console-^<产品tag^> ----
REM  底子 = 该档位的 sdkconfig，逐字照抄（阈值/摇晃/音量/语言/唤醒全继承），只做四件事：
REM    a) 丢掉老的 4 个引脚功能行与老的测试映射行（重复生成时不会越写越多）
REM    b) 追加 4 个引脚功能 + 显式关掉老测试开关
REM    c) 只在 bgm=off 时丢掉档位里的那行 BGM 并追加 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0
REM       （bgm=on 时这一项一个字节都不动 —— 老行的输出与加这一列之前逐字节一样）；
REM       只有 bgm=hold 时追加 CONFIG_ESP_SPOT_BGM_HOLD_MS=1000（长按档）
REM    d) 只在 filter=on 时追加 CONFIG_ESP_SPOT_TOUCH_FILTER=y +
REM       CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE=3（filter=off 时两行都不写 =
REM       Kconfig 默认，一行过滤代码都不编 —— 老档 bin 逐字节一样）
REM  idf.py 第一次编的时候会把这份文件按 Kconfig 顺序重排（符号一个不少），
REM  所以下面自检 1 是去 build\config\sdkconfig.h 里验，不是验这份文本。
set "LANGTAG=中文唤醒"
if /i "!PLANG!"=="en" (
    set "SDKDST=%XZ%\sdkconfig.console-en-%PTAG%"
    set "BUILDDIR=%XZ%\build-en-%PTAG%"
    set "LANGTAG=英文唤醒（SR 走 EN multinet）"
) else (
    set "SDKDST=%XZ%\sdkconfig.console-%PTAG%"
    set "BUILDDIR=%XZ%\build-%PTAG%"
)
if /i "!P_BGM!"=="off" (
    REM  bgm=off：把档位 sdkconfig 里的 BGM 行（=7 或 is not set）一起丢掉，下面再写 0。
    findstr /v /b /c:"CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING" /c:"CONFIG_ESP_SPOT_PAD_IO3_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO9_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO13_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO14_FUNC" /c:"CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL" /c:"# CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL" /c:"CONFIG_ESP_SPOT_BGM_HOLD_MS" /c:"# CONFIG_ESP_SPOT_BGM_HOLD_MS" /c:"CONFIG_ESP_SPOT_TOUCH_FILTER" /c:"# CONFIG_ESP_SPOT_TOUCH_FILTER" /c:"CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE" /c:"CONFIG_ESP_SPOT_LED_GPIO" /c:"# CONFIG_ESP_SPOT_LED_GPIO" /c:"CONFIG_ESP_SPOT_LED_COUNT" /c:"# CONFIG_ESP_SPOT_LED_COUNT" /c:"CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT" /c:"# CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT" "%SDKSRC%" > "%SDKDST%"
) else (
    findstr /v /b /c:"CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING" /c:"CONFIG_ESP_SPOT_PAD_IO3_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO9_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO13_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO14_FUNC" /c:"CONFIG_ESP_SPOT_BGM_HOLD_MS" /c:"# CONFIG_ESP_SPOT_BGM_HOLD_MS" /c:"CONFIG_ESP_SPOT_TOUCH_FILTER" /c:"# CONFIG_ESP_SPOT_TOUCH_FILTER" /c:"CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE" /c:"CONFIG_ESP_SPOT_LED_GPIO" /c:"# CONFIG_ESP_SPOT_LED_GPIO" /c:"CONFIG_ESP_SPOT_LED_COUNT" /c:"# CONFIG_ESP_SPOT_LED_COUNT" /c:"CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT" /c:"# CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT" "%SDKSRC%" > "%SDKDST%"
)
if errorlevel 1 (
    echo [ERROR] 生成 sdkconfig 失败：findstr 读 %SDKSRC% 出错
    exit /b 6
)
REM  en 档：把档位 sdkconfig 里 4 个 SR 语言键整组丢掉（下面按 EN 重新写）——
REM  档位 sdkconfig 的底子是中文唤醒档，不丢就会留下 CN multinet。
if /i "!PLANG!"=="en" (
    findstr /v /b /c:"CONFIG_SR_MN_CN_MULTINET7_QUANT" /c:"# CONFIG_SR_MN_CN_MULTINET7_QUANT" /c:"CONFIG_SR_MN_CN_NONE" /c:"# CONFIG_SR_MN_CN_NONE" /c:"CONFIG_SR_MN_EN_NONE" /c:"# CONFIG_SR_MN_EN_NONE" /c:"CONFIG_SR_MN_EN_MULTINET7_QUANT" /c:"# CONFIG_SR_MN_EN_MULTINET7_QUANT" "%SDKDST%" > "%SDKDST%.tmp"
    if errorlevel 1 (
        echo [ERROR] 生成英文档 sdkconfig 失败：findstr 过滤 SR 语言键出错
        exit /b 6
    )
    move /y "%SDKDST%.tmp" "%SDKDST%" >nul
)
>>"%SDKDST%" echo # CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING is not set
>>"%SDKDST%" echo CONFIG_ESP_SPOT_PAD_IO3_FUNC=!N3!
>>"%SDKDST%" echo CONFIG_ESP_SPOT_PAD_IO9_FUNC=!N9!
>>"%SDKDST%" echo CONFIG_ESP_SPOT_PAD_IO13_FUNC=!N13!
>>"%SDKDST%" echo CONFIG_ESP_SPOT_PAD_IO14_FUNC=!N14!
if /i "!P_BGM!"=="off" >>"%SDKDST%" echo CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0
REM  第 10 列 bgm=hold：显式写长按时长（毫秒）。Kconfig 缺符号 = 0 = 点一下就放，
REM  所以 on/off 两档一个字节都不写 —— 老档 bin 才逐字节不变。
if /i "!P_BGM!"=="hold" >>"%SDKDST%" echo CONFIG_ESP_SPOT_BGM_HOLD_MS=!BGM_HOLD_MS!
REM  第 11 列 filter=on：显式写过滤开关 + 毛刺过滤的次数（3）。filter=off（缺省）时
REM  两行都不写 -> 编的时候走 Kconfig 默认（过滤关、debounce=1），代码一行不编，
REM  bin 与本列存在之前逐字节一样。见 config.h 的"触摸过滤（四层）"。
if /i "!P_FILTER!"=="on" (
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_TOUCH_FILTER=y
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE=3
)
REM  第 12 列 led：显式写灯环的数据脚与颗数（只在这一列非空时写 —— 缺省档两行都不写，
REM  编的时候走 Kconfig 默认 11/1，老档 bin 逐字节不变）。
if defined P_LED (
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_LED_GPIO=!LED_GPIO!
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_LED_COUNT=!LED_NUM!
)
REM  第 13 列 sleep：显式写深睡超时（秒）；缺省档不写（继承档位值）。
if defined P_SLEEP (
    >>"%SDKDST%" echo CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=!SLEEP_EFF!
)
REM  en 档：写 EN multinet（与 sdkconfig.console-en 的 4 行逐字一致）
if /i "!PLANG!"=="en" (
    >>"%SDKDST%" echo # CONFIG_SR_MN_CN_MULTINET7_QUANT is not set
    >>"%SDKDST%" echo CONFIG_SR_MN_CN_NONE=y
    >>"%SDKDST%" echo # CONFIG_SR_MN_EN_NONE is not set
    >>"%SDKDST%" echo CONFIG_SR_MN_EN_MULTINET7_QUANT=y
)
echo        OK: 生成 %SDKDST%（底子 %L_SDKCONF% + 4 个引脚功能 + 关掉老测试映射开关 + 音乐点 bgm=!P_BGM! -^> !BGM_EFF!!BGM_HOLD_TAG! + 触摸过滤 filter=!P_FILTER! + 灯环 led=!P_LED! + 深睡 sleep=!P_SLEEP!）

set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat
if errorlevel 1 ( echo [ERROR] IDF 5.5 env failed & exit /b 1 )

REM 串口监视器占着 build 目录会锁文件（与 build-test-sens.bat 同一套处理）
powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'python.exe' -and $_.CommandLine -match 'idf_monitor' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }" >nul 2>nul
ping -n 3 127.0.0.1 >nul

cd /d %XZ%
echo === idf.py -DSDKCONFIG=%SDKDST% -B %BUILDDIR% build ===
"C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe" "%IDF_PATH%\tools\idf.py" -DSDKCONFIG="%SDKDST%" -B "%BUILDDIR%" build
if errorlevel 1 ( echo [ERROR] build failed & exit /b 1 )

echo.
echo === 自检 1/6：配置里四个引脚的功能 ===
findstr /x /c:"#define CONFIG_ESP_SPOT_PAD_IO3_FUNC !N3!" "%BUILDDIR%\config\sdkconfig.h" >nul
if errorlevel 1 goto :sc1_fail
findstr /x /c:"#define CONFIG_ESP_SPOT_PAD_IO9_FUNC !N9!" "%BUILDDIR%\config\sdkconfig.h" >nul
if errorlevel 1 goto :sc1_fail
findstr /x /c:"#define CONFIG_ESP_SPOT_PAD_IO13_FUNC !N13!" "%BUILDDIR%\config\sdkconfig.h" >nul
if errorlevel 1 goto :sc1_fail
findstr /x /c:"#define CONFIG_ESP_SPOT_PAD_IO14_FUNC !N14!" "%BUILDDIR%\config\sdkconfig.h" >nul
if errorlevel 1 goto :sc1_fail
echo        OK: IO3=!N3! IO9=!N9! IO13=!N13! IO14=!N14! 都进了 sdkconfig.h
if /i "!PLANG!"=="en" (
    findstr /x /c:"#define CONFIG_SR_MN_EN_MULTINET7_QUANT 1" "%BUILDDIR%\config\sdkconfig.h" >nul
    if errorlevel 1 goto :sc_lang_fail
    findstr /x /c:"#define CONFIG_SR_MN_CN_NONE 1" "%BUILDDIR%\config\sdkconfig.h" >nul
    if errorlevel 1 goto :sc_lang_fail
    echo        OK: 英文唤醒已编进 sdkconfig.h（CONFIG_SR_MN_EN_MULTINET7_QUANT=1 + CONFIG_SR_MN_CN_NONE=1）
)
goto :sc2

:sc1_fail
echo [ERROR] 四个引脚功能没编进去：%BUILDDIR%\config\sdkconfig.h 里找不到
echo         #define CONFIG_ESP_SPOT_PAD_IO3_FUNC !N3! / IO9 !N9! / IO13 !N13! / IO14 !N14!
echo         看 %SDKDST% 里那 4 行 CONFIG_ESP_SPOT_PAD_IOxx_FUNC 是否还在、值对不对；
echo         也看 config.h 里"只写了一半就 #error"那道守卫有没有报（报了就不会编过）。
exit /b 2

:sc_lang_fail
echo [ERROR] 英文唤醒没编进去：%BUILDDIR%\config\sdkconfig.h 里找不到
echo         #define CONFIG_SR_MN_EN_MULTINET7_QUANT 1 与 #define CONFIG_SR_MN_CN_NONE 1
echo         看 %SDKDST% 末尾那 4 行 SR 键（en 档必须写 EN、不留 CN），以及上面那次
echo         findstr 过滤动作有没有报错。
exit /b 2

:sc2
echo === 自检 2/6：老测试映射开关必须是关的（产品档走真实映射那条分支）===
findstr /x /c:"#define CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING 1" "%BUILDDIR%\config\sdkconfig.h" >nul
if not errorlevel 1 (
    echo [ERROR] %BUILDDIR%\config\sdkconfig.h 里 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING 是 1
    echo         产品档不该带这个老开关（它是"IO13 当 hand、IO14 当 foot"那个全局测试档）。
    echo         看 %SDKDST% 里那行 "# CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING is not set" 是否还在。
    exit /b 2
)
echo        OK: sdkconfig.h 里没有 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING 1

echo === 自检 3/6：bin 里的真实映射（整行，含每个引脚的轮播条数）===
findstr /m /c:"!MAPSTR!" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有整行：
    echo         !MAPSTR!
    echo         这份 bin 的触摸映射不是本产品档要的（或少了/多了某个引脚）。别拿去烧。
    echo         看 main\boards\esp-spot\config.h 的 DOLL_PAD_TABLE 与 DOLL_PAD_LOG_ROW。
    exit /b 2
)
echo        OK: bin 里有 "!MAPSTR!"

echo === 自检 4/6：bin 里的阈值串（档位 !L_TAG!：threshold=!L_TEXT! / sens level !L_SENS!）===
findstr /m /c:"touch sensitivity: threshold=!L_TEXT!" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有 "touch sensitivity: threshold=!L_TEXT!"
    echo         这份 bin 的阈值不是档位 !L_TAG! 的 !L_THRESH!，别拿去烧。
    exit /b 2
)
findstr /m /c:"sens level !L_SENS!" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有 "sens level !L_SENS!"
    exit /b 2
)
echo        OK: bin 里有 "touch sensitivity: threshold=!L_TEXT!" 与 "sens level !L_SENS!"

echo === 自检 5/6：bin 里的摇晃参数（该档位的 7 个旋钮整行比对）===
REM  期望值不写死在本脚本里：从该档位的 sdkconfig 里读（没符号就是 config.h 的回退值，
REM  与 tools\check-touch-levels.ps1 同一套口径）—— 阈值由档位说了算，本脚本只搬运。
set "DM_PUSH=150"
set "DM_HOLD=40"
set "DM_GYRO=60"
set "DM_SHAKE=1800"
set "DM_PEAKS=3"
set "DM_CD=600"
set "DM_IMU=1000"
for /f "usebackq tokens=1,2 delims==" %%a in ("%SDKSRC%") do (
    if /i "%%a"=="CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG" set "DM_PUSH=%%b"
    if /i "%%a"=="CONFIG_ESP_SPOT_PUSH_MIN_HOLD_MS" set "DM_HOLD=%%b"
    if /i "%%a"=="CONFIG_ESP_SPOT_PUSH_GYRO_GATE_DPS" set "DM_GYRO=%%b"
    if /i "%%a"=="CONFIG_ESP_SPOT_SHAKE_THRESHOLD_MG" set "DM_SHAKE=%%b"
    if /i "%%a"=="CONFIG_ESP_SPOT_SHAKE_MIN_PEAKS" set "DM_PEAKS=%%b"
    if /i "%%a"=="CONFIG_ESP_SPOT_SHAKE_COOLDOWN_MS" set "DM_CD=%%b"
    if /i "%%a"=="CONFIG_ESP_SPOT_IMU_PUSH_COOLDOWN_MS" set "DM_IMU=%%b"
)
set "DESENSE=push_threshold_mg=!DM_PUSH! push_min_hold_ms=!DM_HOLD! push_gyro_gate_dps=!DM_GYRO! shake_threshold_mg=!DM_SHAKE! shake_min_peaks=!DM_PEAKS! shake_cooldown_ms=!DM_CD! imu_push_cooldown_ms=!DM_IMU!"
findstr /m /c:"motion desense: !DESENSE!" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有整行 "motion desense: !DESENSE!"
    echo         本产品档的档位 !L_TAG! 要求的 7 个摇晃参数没编进去（或某一个数不对）。
    echo         看 %SDKSRC% 里那 7 个 CONFIG_ESP_SPOT_*（缺符号就是 config.h 的回退值）。
    exit /b 2
)
echo        OK: bin 里有整行 "motion desense: !DESENSE!"

echo === 自检 6/6：bin 里的播放音量（audio volume 行 + 默认值字面量）===
set "DM_VOL=70"
set "DM_PIN=0"
for /f "usebackq tokens=1,2 delims==" %%a in ("%SDKSRC%") do (
    if /i "%%a"=="CONFIG_ESP_SPOT_OUTPUT_VOLUME" set "DM_VOL=%%b"
)
findstr /r /c:"^CONFIG_ESP_SPOT_OUTPUT_VOLUME_PIN=y" "%SDKSRC%" >nul
if not errorlevel 1 set "DM_PIN=1"
findstr /m /c:"audio volume:" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有 "audio volume:" 这行（第 1 层音量的开机日志）
    exit /b 2
)
findstr /m /c:"volume default=!DM_VOL! pin=!DM_PIN!" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有 "volume default=!DM_VOL! pin=!DM_PIN!"
    echo         本档位 !L_TAG! 的第 1 层播放音量没编进去。看 %SDKSRC% 里
    echo         CONFIG_ESP_SPOT_OUTPUT_VOLUME / CONFIG_ESP_SPOT_OUTPUT_VOLUME_PIN。
    exit /b 2
)
echo        OK: bin 里有 "audio volume:" 与 "volume default=!DM_VOL! pin=!DM_PIN!"

echo === 自检 7/7：第 5 个 pad（音乐点）的状态（本档第 10 列 bgm=!P_BGM!）===
findstr /x /c:"#define CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL !BGM_EFF!" "%BUILDDIR%\config\sdkconfig.h" >nul
if errorlevel 1 goto :sc7_fail
findstr /m /c:"!BGM_TAG!" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 goto :sc7_fail
if /i "!P_BGM!"=="off" (
    echo        OK: 音乐点已关（bgm=off）：sdkconfig.h 里 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0，
    echo            第 5 个 pad 连通道都不注册（不自触发 / 不放 bgm / 不打断别的播放）
) else (
    echo        OK: 音乐点开着（bgm=!P_BGM!）：sdkconfig.h 里 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=!BGM_EFF!
)
echo            bin 里有 "!BGM_TAG!"（开机日志那一行就是它）
goto :sc7_done

:sc7_fail
echo [ERROR] 第 5 个 pad（音乐点）与本档 bgm=!P_BGM! 不一致：
echo         期望 sdkconfig.h 里 "#define CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL !BGM_EFF!"、
echo         bin 里有 "!BGM_TAG!"
echo         看 %SDKDST% 里那一行 / main\boards\esp-spot\config.h 的 #error 守卫有没有报。
exit /b 2
:sc7_done

echo === 自检 8/8：触摸过滤（四层，本档第 11 列 filter=!P_FILTER!）===
REM  filter=on：sdkconfig.h 里开关与毛刺过滤次数都要在，bin 里要有过滤启动日志那一行
REM             （整行字面量，与 config.h 的 DOLL_TOUCH_FILTER_TAG 一字不差）；
REM             再单独查一次 ", latest-request"（第 4 层：播放期屏蔽；防它被静默摘掉）。
REM  filter=off：反过来——sdkconfig.h 里不许出现开关（= 一行过滤代码都不编），
REM             bin 里也不许出现 "touch filter: on (" 这半行。
set "FILTER_TAG=touch filter: on (blank 300ms, debounce 3, cooldown 500ms, latest-request)"
if /i "!P_FILTER!"=="on" (
    findstr /x /c:"#define CONFIG_ESP_SPOT_TOUCH_FILTER 1" "%BUILDDIR%\config\sdkconfig.h" >nul
    if errorlevel 1 goto :sc8_fail
    findstr /x /c:"#define CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE 3" "%BUILDDIR%\config\sdkconfig.h" >nul
    if errorlevel 1 goto :sc8_fail
    findstr /m /c:"!FILTER_TAG!" "%BUILDDIR%\xiaozhi.bin" >nul
    if errorlevel 1 goto :sc8_fail
    findstr /m /c:", latest-request" "%BUILDDIR%\xiaozhi.bin" >nul
    if errorlevel 1 goto :sc8_fail
    echo        OK: 过滤已编进去（filter=on）：sdkconfig.h 里 ESP_SPOT_TOUCH_FILTER=1 /
    echo            ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE=3，bin 里有 "!FILTER_TAG!"
) else (
    findstr /x /c:"#define CONFIG_ESP_SPOT_TOUCH_FILTER 1" "%BUILDDIR%\config\sdkconfig.h" >nul
    if not errorlevel 1 goto :sc8_fail
    findstr /m /c:"touch filter: on (" "%BUILDDIR%\xiaozhi.bin" >nul
    if not errorlevel 1 goto :sc8_fail
    echo        OK: 过滤没编进去（filter=off，缺省）：sdkconfig.h 里没有
    echo            CONFIG_ESP_SPOT_TOUCH_FILTER，bin 里也没有 "touch filter: on ("
)
goto :sc8_done

:sc8_fail
echo [ERROR] 触摸过滤与本档 filter=!P_FILTER! 不一致：
echo         filter=on  期望 sdkconfig.h 里 "#define CONFIG_ESP_SPOT_TOUCH_FILTER 1" 与
echo                    "#define CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE 3"、
echo                    bin 里有整行 "!FILTER_TAG!"
echo         filter=off 期望 sdkconfig.h 里**没有** CONFIG_ESP_SPOT_TOUCH_FILTER、
echo                    bin 里**没有** "touch filter: on ("
echo         看 %SDKDST% 里那两行 / main\Kconfig.projbuild 的 ESP_SPOT_TOUCH_FILTER 与
echo         ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE / main\boards\esp-spot\config.h 的过滤段
echo         与那条 #error 守卫。
exit /b 2
:sc8_done

echo === 自检 9/9：音乐点触发方式（本档第 10 列 bgm=!P_BGM!；hold = 长按 1 秒才放）===
REM  hold：sdkconfig.h 里必须是 "#define CONFIG_ESP_SPOT_BGM_HOLD_MS 1000"（config.h 的
REM        音乐点长按段按它给音乐点单独的 button_config），bin 里必须有开机日志后缀
REM        ", bgm=hold1s"；on / off：反过来 —— sdkconfig.h 里是 0（Kconfig 默认），
REM        bin 里不许出现 ", bgm=hold"（长按那套代码一行都不许编进去）。
if /i "!P_BGM!"=="hold" (
    findstr /x /c:"#define CONFIG_ESP_SPOT_BGM_HOLD_MS !BGM_HOLD_MS!" "%BUILDDIR%\config\sdkconfig.h" >nul
    if errorlevel 1 goto :sc9_fail
    findstr /m /c:"!BGM_HOLD_TAG!" "%BUILDDIR%\xiaozhi.bin" >nul
    if errorlevel 1 goto :sc9_fail
    echo        OK: 音乐点长按档（bgm=hold）：sdkconfig.h 里 CONFIG_ESP_SPOT_BGM_HOLD_MS=!BGM_HOLD_MS!，
    echo            bin 里有 "!BGM_HOLD_TAG!"（短按什么都不做；长按 1 秒照旧放歌 + 接管）
) else (
    findstr /x /c:"#define CONFIG_ESP_SPOT_BGM_HOLD_MS 0" "%BUILDDIR%\config\sdkconfig.h" >nul
    if errorlevel 1 goto :sc9_fail
    findstr /m /c:", bgm=hold" "%BUILDDIR%\xiaozhi.bin" >nul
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
echo         看 %SDKDST% / main\Kconfig.projbuild 的 ESP_SPOT_BGM_HOLD_MS /
echo         main\boards\esp-spot\config.h 的"音乐点长按（bgm=hold）"那一段。
exit /b 2
:sc9_done

echo === 自检 10/10：灯环/状态灯（本档第 12 列 led=!P_LED!；空 = 板载单颗 11x1）===
REM  led 非空：sdkconfig.h 里 "#define CONFIG_ESP_SPOT_LED_GPIO ^<n^>" 与
REM           "#define CONFIG_ESP_SPOT_LED_COUNT ^<n^>" 都要在，bin 里要有开机日志后缀
REM           ", led=IO^<n^> x^<n^>"（config.h 的 DOLL_LED_TAG，整行编译期字面量）；
REM  led 空：反过来 —— sdkconfig.h 里是 11/1（Kconfig 默认），bin 里不许有 ", led=IO"
REM           （缺省档那一行一个字都不差，老档 bin 才逐字节不变）。
if defined P_LED (
    findstr /x /c:"#define CONFIG_ESP_SPOT_LED_GPIO !LED_GPIO!" "%BUILDDIR%\config\sdkconfig.h" >nul
    if errorlevel 1 goto :sc10_fail
    findstr /x /c:"#define CONFIG_ESP_SPOT_LED_COUNT !LED_NUM!" "%BUILDDIR%\config\sdkconfig.h" >nul
    if errorlevel 1 goto :sc10_fail
    findstr /m /c:", led=IO!LED_GPIO! x!LED_NUM!" "%BUILDDIR%\xiaozhi.bin" >nul
    if errorlevel 1 goto :sc10_fail
    echo        OK: 灯环已编进去（led=!P_LED!）：sdkconfig.h 里 ESP_SPOT_LED_GPIO=!LED_GPIO! /
    echo            ESP_SPOT_LED_COUNT=!LED_NUM!，bin 里有 ", led=IO!LED_GPIO! x!LED_NUM!"
) else (
    findstr /x /c:"#define CONFIG_ESP_SPOT_LED_GPIO 11" "%BUILDDIR%\config\sdkconfig.h" >nul
    if errorlevel 1 goto :sc10_fail
    findstr /x /c:"#define CONFIG_ESP_SPOT_LED_COUNT 1" "%BUILDDIR%\config\sdkconfig.h" >nul
    if errorlevel 1 goto :sc10_fail
    findstr /m /c:", led=IO" "%BUILDDIR%\xiaozhi.bin" >nul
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
echo         看 %SDKDST% / main\Kconfig.projbuild 的 Plush doll status LED / ring /
echo         main\boards\esp-spot\config.h 的灯环段。
exit /b 2
:sc10_done

echo === 自检 11/11：深睡（本档第 13 列 sleep=!P_SLEEP!；空 = 继承档位值）===
REM  写 ^<n^>：sdkconfig.h 里 "#define CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT ^<n^>"，
REM           bin 里不许再有 "Deep sleep disabled (...=0) - test build" 那行（那条
REM           字面量只活在 =0 的分支里，见 esp_spot_board_push.cc 的 InitializePowerSaveTimer）；
REM  off（=0）：反过来 —— sdkconfig.h 里 0，bin 里那行必须在；
REM  空（缺省）：不写 CONFIG，也就不查（继承档位 sdkconfig 的值）。
if defined P_SLEEP (
    findstr /x /c:"#define CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT !SLEEP_EFF!" "%BUILDDIR%\config\sdkconfig.h" >nul
    if errorlevel 1 goto :sc11_fail
    if "!SLEEP_EFF!"=="0" (
        findstr /m /c:"Deep sleep disabled (CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0) - test build" "%BUILDDIR%\xiaozhi.bin" >nul
        if errorlevel 1 goto :sc11_fail
        echo        OK: 深睡关着（sleep=off，显式 0）：sdkconfig.h 里 =0，
        echo            bin 里有 "Deep sleep disabled (...=0) - test build"
    ) else (
        findstr /m /c:"Deep sleep disabled (CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0) - test build" "%BUILDDIR%\xiaozhi.bin" >nul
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
echo         看 %SDKDST% / main\Kconfig.projbuild 的 ESP_SPOT_DEEP_SLEEP_TIMEOUT /
echo         main\boards\esp-spot\esp_spot_board_push.cc 的 InitializePowerSaveTimer。
exit /b 2
:sc11_done

for %%A in ("%BUILDDIR%\xiaozhi.bin") do set BINSZ=%%~zA
set /a FREEB=4128768 - BINSZ
set /a FREEPCT=FREEB*100/4128768
echo.
echo [OK] 产品档 !P_TAG!（角色 !P_ROLE! / 本次固件语言 !PLANG! / 档位 !L_TAG!）
echo      产物: %BUILDDIR%\xiaozhi.bin   大小 %BINSZ% 字节
echo      app 分区 0x3f0000 = 4128768 字节，余 %FREEB% 字节 （%FREEPCT%%%）
echo      开机日志应有：!MAPSTR!!BGM_TAG! (threshold !L_THRESH!)!BGM_HOLD_TAG!!LED_TAG!
echo      音乐点（第 5 个 pad）：!BGM_TAG!  （本档第 10 列 bgm=!P_BGM! -^> sdkconfig 值 !BGM_EFF!!BGM_HOLD_TAG!）
if /i "!P_FILTER!"=="on" echo      触摸过滤（第 11 列 filter=on）：touch filter: on (blank 300ms, debounce 3, cooldown 500ms, latest-request)
if /i "!P_FILTER!"=="off" echo      触摸过滤（第 11 列 filter=off，缺省）：没编进去 —— 行为与本列存在之前逐字节一样
if defined P_LED echo      灯环/状态灯（第 12 列 led=!P_LED!）：开机日志后缀 ", led=IO!LED_GPIO! x!LED_NUM!"
if not defined P_LED echo      灯环/状态灯（第 12 列 led 缺省）：11x1 板载单颗，开机日志不变
if defined P_SLEEP echo      深睡（第 13 列 sleep=!P_SLEEP!）：CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=!SLEEP_EFF!（摇/敲/按 KEY 唤醒；唤醒词叫不醒）
if not defined P_SLEEP echo      深睡（第 13 列 sleep 缺省）：不写 CONFIG，继承档位 sdkconfig 的值
if /i "!P_BGM!"=="hold" echo      音乐点长按（第 10 列 bgm=hold）：短按无效、长按 !BGM_HOLD_MS!ms 才放（开机日志后缀 "!BGM_HOLD_TAG!"）
if /i "%~2"=="flash" goto :do_flash
echo      只编译（没烧）。要烧：本脚本加 flash（build-test-profile.bat !P_TAG! flash COMx），
echo      或测试菜单第 15 项选了这个产品档；资源包/绑角色用
echo      flash-assets.bat !P_ROLE! !P_LANG! ^<COMx^>
exit /b 0

REM ===================================================================
REM  :do_flash —— 编完 + 自检全过之后才走这里：烧 app 分区（**不 erase-flash**）。
REM  串口：显式 COMx 优先 -> 否则 find-com-port.ps1 自动识别 -> 都认不到就退出（绝不猜口）。
REM  保护闸已经在前面查过（认不出板子 MAC / 是受保护那块都不会走到这里）。
REM ===================================================================
:do_flash
set "PORT=%~3"
if not defined PORT (
    for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-com-port.ps1"`) do set "PORT=%%p"
)
if not defined PORT (
    echo.
    echo [ERROR] 没识别到串口，不烧了【不猜端口】—— 请按上面的提示先让板子出现在系统里
    echo         也可以显式指定：build-test-profile.bat !P_TAG! flash COMx
    exit /b 3
)
cd /d %XZ%
echo === flashing 产品档 !P_TAG! to !PORT! ===
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\flash-app-safe.ps1" -Port !PORT! -App "%BUILDDIR%\xiaozhi.bin"
if errorlevel 1 ( echo [ERROR] flash failed & exit /b 1 )
echo [OK] 已烧录：产品档 !P_TAG!（角色 !P_ROLE! / 本次固件语言 !PLANG! / 档位 !L_TAG!）   串口 !PORT!
echo      触摸过滤（第 11 列）：filter=!P_FILTER!
echo      音乐点（第 10 列）：bgm=!P_BGM!!BGM_HOLD_TAG!
echo      灯环/状态灯（第 12 列）：led=!P_LED!
echo      开机日志应有：!MAPSTR!!BGM_TAG! (threshold !L_THRESH!)!BGM_HOLD_TAG!!LED_TAG!
echo                     touch sensitivity: threshold=!L_TEXT! milli=... ^(sens level !L_SENS!^)
echo                     audio volume: !DM_VOL! / 100 ... volume default=!DM_VOL! pin=!DM_PIN!
echo      接着烧资源包 + 绑云端：flash-assets.bat !P_ROLE! !P_LANG! !PORT!
echo      第 16 项验收会按产品档的**真实映射**与**阈值数值**判（容差 0.001）。
exit /b 0
:bad_bgm
echo.
echo [ERROR] 产品档 !P_TAG! 的第 10 列 bgm 取值不认识：「!P_BGM!」
echo         只能是 on（缺省，音乐点照旧：点一下就放）/ off（关掉音乐点，sdkconfig 写 0）
echo         / hold（音乐点改成**长按 1 秒才放**，sdkconfig 写 CONFIG_ESP_SPOT_BGM_HOLD_MS=1000）
echo         改 %PROFILES% 里 !P_TAG! 那一行。
exit /b 6

:bad_filter
echo.
echo [ERROR] 产品档 !P_TAG! 的第 11 列 filter 取值不认识：「!P_FILTER!」
echo         只能是 on（打开四层触摸过滤，sdkconfig 写 FILTER=y + DEBOUNCE=3）/
echo         off（缺省，什么都不写 = 一行过滤代码都不编）
echo         改 %PROFILES% 里 !P_TAG! 那一行。
exit /b 6

:bad_sleep
echo.
echo [ERROR] 产品档 !P_TAG! 的第 13 列 sleep 取值不认识：「!P_SLEEP!」
echo         只能是 ^<秒数^>（5~3600，如 120）或 off（= 显式写 0，不睡）；
echo         这一列也可以不写（缺省 = 继承档位 sdkconfig 的值）。
echo         改 %PROFILES% 里 !P_TAG! 那一行。
exit /b 6

:bad_led
echo.
echo [ERROR] 产品档 !P_TAG! 的第 12 列 led 取值不认识：「!P_LED!」
echo         格式 ^<GPIO^>x^<颗数^>，例如 45x12（IO45 上挂 12 颗 WS2812 环）；
echo         GPIO 0~48、颗数 1~16。这一列也可以不写（缺省 = 11x1 板载单颗状态灯）。
echo         改 %PROFILES% 里 !P_TAG! 那一行。
exit /b 6

:bad_pin
echo.
echo [ERROR] 产品档 !P_TAG! 的引脚取值不认识：IO3=!P_IO3! IO9=!P_IO9! IO13=!P_IO13! IO14=!P_IO14!
echo         只能是 default / hand / foot / belly / head / nose / hat / neck / off
echo         （= Kconfig ESP_SPOT_PAD_IOxx_FUNC 的 0~8；见 main\Kconfig.projbuild）。
echo         改 %PROFILES% 里 !P_TAG! 那一行。
exit /b 6

:usage
echo.
echo [用法] build-test-profile.bat ^<产品tag^>
echo        产品tag 取自 %PROFILES% 的第一列，例如：
for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /v /b /c:"#" "%PROFILES%"`) do (
    if not "%%a"=="product_tag" echo            build-test-profile.bat %%a      角色 %%b / 语言 %%c / 档位 %%d / IO3=%%e IO9=%%f IO13=%%g
)
echo.
echo        只编译：build-test-profile.bat ^<产品tag^>
echo        编 + 烧：build-test-profile.bat ^<产品tag^> flash [COMx]
echo        第 10 列 bgm（可省，缺省 on）：off = 关掉音乐点（sdkconfig 写 0，第 5 个 pad 不注册）；
echo        hold = 音乐点长按 1 秒才放（短按无效；sdkconfig 写 CONFIG_ESP_SPOT_BGM_HOLD_MS=1000）
echo        第 11 列 filter（可省，缺省 off）：on = 四层触摸过滤（电源瞬变消隐 / 连续 3 次
echo        采样才算按下 / 每触点冷却 500ms + 250ms 内两个不同 pad 判噪声 /
        本地 clip 播放期间屏蔽触摸（讲完再听）），
echo        sdkconfig 写 CONFIG_ESP_SPOT_TOUCH_FILTER=y + _ACTIVE_DEBOUNCE=3
echo        第 12 列 led（可省，缺省 = 11x1 板载单颗状态灯）：状态灯/灯环的数据脚与颗数，
echo        写 ^<GPIO^>x^<颗数^>（如 45x12 = IO45 上挂 12 颗环；sdkconfig 写
echo        CONFIG_ESP_SPOT_LED_GPIO / _LED_COUNT，开机日志多 ", led=IO45 x12"）
echo        第 13 列 sleep（可省）：待机 ^<秒数^> 没动作进深睡（如 120 = 2 分钟）；
echo        off = 显式不睡；不写 = 继承档位值。注意：深睡后唤醒词叫不醒，只能摇/敲/按 KEY；
echo        开机日志 "Deep sleep timer enabled, timeout=120s" 或 "Deep sleep disabled (...=0)"
echo        （产物 build-^<产品tag^>\xiaozhi.bin，自检 11 条；flash 那一步不 erase-flash）
echo        对账工具：tools\check-profiles.ps1（表 ^<-^> 生成器 ^<-^> 档位表 ^<-^> 角色表）。
exit /b 7

REM ===================================================================
REM  :pinmap ^<IO号^> ^<取值^> ^<数值变量^> ^<名字变量^> ^<条数变量^>
REM
REM  把产品档表里的功能名折成三样东西：
REM     数值 = 写进 sdkconfig 的 CONFIG_ESP_SPOT_PAD_IOxx_FUNC（与 Kconfig 的枚举一致）
REM     名字 = 开机日志里那个名字（config.h 的 DOLL_PAD_FN_NAME_^<id^>）
REM     条数 = 轮播条数（config.h 的 DOLL_PAD_FN_CNT_^<id^>；nose 的 2 = 短按+长按两片）
REM  default（=0）是**按引脚**折的，所以要把 IO 号一起传进来 —— 它等于"这个引脚今天
REM  在生产映射里的功能"（IO3 nose / IO9 hat / IO13 belly / IO14 neck），与 config.h
REM  的 DOLL_PAD_IOxx_DEFAULT 一一对应，改那边就要改这里。
REM  不认识就 exit /b 1（调用处 goto :bad_pin）。
REM ===================================================================
:pinmap
set "PM_NUM="
set "PM_NAME="
set "PM_CNT="
if /i "%~2"=="default" (
    if "%~1"=="3"  ( set "PM_NUM=0" & set "PM_NAME=nose"  & set "PM_CNT=2" )
    if "%~1"=="9"  ( set "PM_NUM=0" & set "PM_NAME=hat"   & set "PM_CNT=1" )
    if "%~1"=="13" ( set "PM_NUM=0" & set "PM_NAME=belly" & set "PM_CNT=4" )
    if "%~1"=="14" ( set "PM_NUM=0" & set "PM_NAME=neck"  & set "PM_CNT=1" )
    goto :pinmap_fin
)
if /i "%~2"=="hand"  ( set "PM_NUM=1" & set "PM_NAME=hand"  & set "PM_CNT=2" & goto :pinmap_fin )
if /i "%~2"=="foot"  ( set "PM_NUM=2" & set "PM_NAME=foot"  & set "PM_CNT=2" & goto :pinmap_fin )
if /i "%~2"=="belly" ( set "PM_NUM=3" & set "PM_NAME=belly" & set "PM_CNT=4" & goto :pinmap_fin )
if /i "%~2"=="head"  ( set "PM_NUM=4" & set "PM_NAME=head"  & set "PM_CNT=2" & goto :pinmap_fin )
if /i "%~2"=="nose"  ( set "PM_NUM=5" & set "PM_NAME=nose"  & set "PM_CNT=2" & goto :pinmap_fin )
if /i "%~2"=="hat"   ( set "PM_NUM=6" & set "PM_NAME=hat"   & set "PM_CNT=1" & goto :pinmap_fin )
if /i "%~2"=="neck"  ( set "PM_NUM=7" & set "PM_NAME=neck"  & set "PM_CNT=1" & goto :pinmap_fin )
if /i "%~2"=="off"   ( set "PM_NUM=8" & set "PM_NAME=off"   & set "PM_CNT=0" & goto :pinmap_fin )
exit /b 1
:pinmap_fin
if not defined PM_NUM exit /b 1
set "%~3=%PM_NUM%"
set "%~4=%PM_NAME%"
set "%~5=%PM_CNT%"
exit /b 0

:probe_done
REM  探针输出（键=值，一行一个；对账脚本按下标取）。注意这里**不编译、不写任何文件**。
echo PTAG=!P_TAG!
echo ROLE=!P_ROLE!
echo LANG=!P_LANG!
echo LTAG=!L_TAG!
echo LTHRESH=!L_THRESH!
echo LTEXT=!L_TEXT!
echo LSENS=!L_SENS!
echo LSDKCONF=!L_SDKCONF!
echo LBIN=!L_BUILDDIR!
echo NUM=!N3!,!N9!,!N13!,!N14!
echo MAP=!MAPSTR!
echo BGM=!P_BGM!
echo BGMEFF=!BGM_EFF!
echo BGMHOLD=!BGM_HOLD_MS!
echo FILTER=!P_FILTER!
echo LED=!P_LED!
echo SLEEP=!P_SLEEP!
exit /b 0
