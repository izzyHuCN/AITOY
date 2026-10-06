# -*- coding: utf-8 -*-
# build-test-profile.bat: 支持产品档第 10 列 bgm（on 缺省 / off 关掉音乐点）
# 文件是 GBK + CRLF，必须原样写回。
P = r"C:\AITOY\build-test-profile.bat"
raw = open(P, "rb").read()
t = raw.decode("gbk").replace("\r\n", "\n")
n0 = len(t)

def rep(old, new, cnt=1):
    global t
    c = t.count(old)
    assert c == cnt, "count=%d (want %d) for: %r" % (c, cnt, old[:80])
    t = t.replace(old, new)

# ---- 1) 头部：第 1 步读的列 + bgm ----
rep("REM         产品tag / 角色slug / 语言 / 档位tag / IO3 / IO9 / IO13 / IO14\n",
    "REM         产品tag / 角色slug / 语言 / 档位tag / IO3 / IO9 / IO13 / IO14 / bgm\n"
    "REM         （第 10 列 bgm 可省：on（缺省）= 音乐点照旧；off = 关掉音乐点）\n")

# ---- 2) 头部：第 2 步 + 自检条数 6 -> 7 ----
rep("REM       那个老开关只对\"四个引脚都还留默认\"的固件生效，产品档自己说清整套映射。\n"
    "REM    3) 编到 build-^<产品tag^>\\ 然后自检 6 条，缺一条就非零退出\n",
    "REM       那个老开关只对\"四个引脚都还留默认\"的固件生效，产品档自己说清整套映射。\n"
    "REM       bgm=off 时再显式写上 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0（第 5 个 pad 连\n"
    "REM       通道都不注册 = 不自触发、不放 bgm、不打断别的播放）；bgm=on 时这一项\n"
    "REM       **一个字节都不改**，照档位 sdkconfig 的原值编（今天 = 7 = IO7）。\n"
    "REM    3) 编到 build-^<产品tag^>\\ 然后自检 7 条，缺一条就非零退出\n")

rep("REM  自检 6 条（缺一条就报错退出：不让人拿\"看着像这款产品、其实没编进去\"的 bin 去烧；\n",
    "REM  自检 7 条（缺一条就报错退出：不让人拿\"看着像这款产品、其实没编进去\"的 bin 去烧；\n")

rep("REM    6) bin 里有 \"audio volume:\" 与 \"volume default=^<n^> pin=^<0^|1^>\"（第 1 层播放音量）\n",
    "REM    6) bin 里有 \"audio volume:\" 与 \"volume default=^<n^> pin=^<0^|1^>\"（第 1 层播放音量）\n"
    "REM    7) 第 5 个 pad（音乐点）与本档第 10 列 bgm 一致：off 时 sdkconfig.h 里\n"
    "REM       CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0 且 bin 里有 \"bgm=none (BGM pad disabled\n"
    "REM       by config)\"；on 时 sdkconfig.h 里是档位给的值（今天 7）且 bin 里有 \"bgm=IO7\"\n")

rep("REM          引脚取值不认识 / 四个引脚全是 default）\n",
    "REM          引脚取值不认识 / 四个引脚全是 default / bgm 列不是 on|off）\n")

# ---- 3) 解析：读第 10 列 ----
rep('set "P_N=0"\n'
    'for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /v /b /c:"#" "%PROFILES%"`) do (\n'
    '    if /i "%%a"=="%PTAG%" (\n'
    '        set /a P_N+=1\n'
    '        set "P_TAG=%%a"\n'
    '        set "P_ROLE=%%b"\n'
    '        set "P_LANG=%%c"\n'
    '        set "P_LEVEL=%%d"\n'
    '        set "P_IO3=%%e"\n'
    '        set "P_IO9=%%f"\n'
    '        set "P_IO13=%%g"\n'
    '        set "P_IO14X=%%h"\n'
    '    )\n'
    ')\n',
    'set "P_N=0"\n'
    'set "P_BGMX="\n'
    'REM  tokens 取到第 10 列：第 9 列 = 备注（不解析）、第 10 列 = bgm（可省，缺省 on）。\n'
    'for /f "usebackq tokens=1-10 delims=|" %%a in (`findstr /v /b /c:"#" "%PROFILES%"`) do (\n'
    '    if /i "%%a"=="%PTAG%" (\n'
    '        set /a P_N+=1\n'
    '        set "P_TAG=%%a"\n'
    '        set "P_ROLE=%%b"\n'
    '        set "P_LANG=%%c"\n'
    '        set "P_LEVEL=%%d"\n'
    '        set "P_IO3=%%e"\n'
    '        set "P_IO9=%%f"\n'
    '        set "P_IO13=%%g"\n'
    '        set "P_IO14X=%%h"\n'
    '        set "P_BGMX=%%j"\n'
    '    )\n'
    ')\n')

rep('set "P_IO14="\n'
    'for /f "tokens=1 delims=|" %%z in ("!P_IO14X!") do set "P_IO14=%%z"\n',
    'set "P_IO14="\n'
    'for /f "tokens=1 delims=|" %%z in ("!P_IO14X!") do set "P_IO14=%%z"\n'
    '\n'
    'REM 第 10 列 bgm（可省）：只有 on / off 两个取值；没写 = on（老行行为一个字节都不动）。\n'
    'set "P_BGM=!P_BGMX!"\n'
    'if not defined P_BGM set "P_BGM=on"\n'
    'set "P_BGMOK="\n'
    'if /i "!P_BGM!"=="on"  set "P_BGMOK=1"\n'
    'if /i "!P_BGM!"=="off" set "P_BGMOK=1"\n'
    'if not defined P_BGMOK goto :bad_bgm\n')

# ---- 4) BGM 值解析（放在探针之前，探针也报它）----
rep('set "MAPSTR=touch pads ready (profile):',
    'REM ---- 第 5 个 pad（音乐点）：第 10 列 bgm = on（缺省）/ off ----\n'
    'REM   on  = 继承档位 sdkconfig 的 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL，**一个字节都不改**：\n'
    'REM         老产品档（不写第 10 列的行）行为与加这一列之前逐字节一样。\n'
    'REM   off = 生成 sdkconfig 时显式写 0：第 5 个 pad 连通道都不注册（不自触发、不放\n'
    'REM         bgm、不打断别的播放），开机日志打 "bgm=none (BGM pad disabled by config)"。\n'
    'set "BGM_BASE="\n'
    'for /f "usebackq tokens=1,2 delims==" %%a in ("%SDKSRC%") do (\n'
    '    if /i "%%a"=="CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL" set "BGM_BASE=%%b"\n'
    ')\n'
    'if not defined BGM_BASE (\n'
    '    REM  档位 sdkconfig 里没这一项：编的时候走 Kconfig 默认 7 = IO7\n'
    '    set "BGM_BASE=7"\n'
    ')\n'
    'set "BGM_EFF=!BGM_BASE!"\n'
    'if /i "!P_BGM!"=="off" set "BGM_EFF=0"\n'
    'set "BGM_TAG= bgm=IO!BGM_EFF!"\n'
    'if "!BGM_EFF!"=="0" set "BGM_TAG= bgm=none (BGM pad disabled by config)"\n'
    'if /i "!P_BGM!"=="on" if "!BGM_EFF!"=="0" echo    [提示] 档位 sdkconfig 里音乐点本来就是 0 —— 这一档 bgm=on 也等于关。\n'
    '\n'
    'set "MAPSTR=touch pads ready (profile):')

# ---- 5) 开机横幅：把音乐点状态打出来 ----
rep('echo === 触摸映射：IO3=!NAME3!(!CNT3!) IO9=!NAME9!(!CNT9!) IO13=!NAME13!(!CNT13!) IO14=!NAME14!(!CNT14!) ===\n',
    'echo === 触摸映射：IO3=!NAME3!(!CNT3!) IO9=!NAME9!(!CNT9!) IO13=!NAME13!(!CNT13!) IO14=!NAME14!(!CNT14!) ===\n'
    'echo === 音乐点（第 5 个 pad）：本档 bgm=!P_BGM! ->!BGM_TAG! ===\n')

# ---- 6) 生成 sdkconfig：off 时丢 BGM 行 ----
rep('REM  底子 = 该档位的 sdkconfig，逐字照抄（阈值/摇晃/音量/语言/唤醒全继承），只做两件事：\n'
    'REM    a) 丢掉老的 4 个引脚功能行与老的测试映射行（重复生成时不会越写越多）\n'
    'REM    b) 追加 4 个引脚功能 + 显式关掉老测试开关\n',
    'REM  底子 = 该档位的 sdkconfig，逐字照抄（阈值/摇晃/音量/语言/唤醒全继承），只做三件事：\n'
    'REM    a) 丢掉老的 4 个引脚功能行与老的测试映射行（重复生成时不会越写越多）\n'
    'REM    b) 追加 4 个引脚功能 + 显式关掉老测试开关\n'
    'REM    c) 只在 bgm=off 时丢掉档位里的那行 BGM 并追加 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0\n'
    'REM       （bgm=on 时这一项一个字节都不动 —— 老行的输出与加这一列之前逐字节一样）\n')

rep('findstr /v /b /c:"CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING" /c:"CONFIG_ESP_SPOT_PAD_IO3_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO9_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO13_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO14_FUNC" "%SDKSRC%" > "%SDKDST%"\n'
    'if errorlevel 1 (\n',
    'if /i "!P_BGM!"=="off" (\n'
    '    REM  bgm=off：把档位 sdkconfig 里的 BGM 行（=7 或 is not set）一起丢掉，下面再写 0。\n'
    '    findstr /v /b /c:"CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING" /c:"CONFIG_ESP_SPOT_PAD_IO3_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO9_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO13_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO14_FUNC" /c:"CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL" /c:"# CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL" "%SDKSRC%" > "%SDKDST%"\n'
    ') else (\n'
    '    findstr /v /b /c:"CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING" /c:"CONFIG_ESP_SPOT_PAD_IO3_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO9_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO13_FUNC" /c:"CONFIG_ESP_SPOT_PAD_IO14_FUNC" "%SDKSRC%" > "%SDKDST%"\n'
    ')\n'
    'if errorlevel 1 (\n')

rep('>>"%SDKDST%" echo CONFIG_ESP_SPOT_PAD_IO14_FUNC=!N14!\n'
    'echo        OK: 生成 %SDKDST%（底子 %L_SDKCONF% + 4 个引脚功能 + 关掉老测试映射开关）\n',
    '>>"%SDKDST%" echo CONFIG_ESP_SPOT_PAD_IO14_FUNC=!N14!\n'
    'if /i "!P_BGM!"=="off" >>"%SDKDST%" echo CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0\n'
    'echo        OK: 生成 %SDKDST%（底子 %L_SDKCONF% + 4 个引脚功能 + 关掉老测试映射开关 + 音乐点 bgm=!P_BGM! -> !BGM_EFF!）\n')

# ---- 7) 自检 7/7：音乐点状态 ----
rep('for %%A in ("%BUILDDIR%\\xiaozhi.bin") do set BINSZ=%%~zA\n',
    'echo === 自检 7/7：第 5 个 pad（音乐点）的状态（本档第 10 列 bgm=!P_BGM!）===\n'
    'findstr /x /c:"#define CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL !BGM_EFF!" "%BUILDDIR%\\config\\sdkconfig.h" >nul\n'
    'if errorlevel 1 goto :sc7_fail\n'
    'findstr /m /c:"!BGM_TAG!" "%BUILDDIR%\\xiaozhi.bin" >nul\n'
    'if errorlevel 1 goto :sc7_fail\n'
    'if /i "!P_BGM!"=="off" (\n'
    '    echo        OK: 音乐点已关（bgm=off）：sdkconfig.h 里 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0，\n'
    '    echo            第 5 个 pad 连通道都不注册（不自触发 / 不放 bgm / 不打断别的播放）\n'
    ') else (\n'
    '    echo        OK: 音乐点开着（bgm=on）：sdkconfig.h 里 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=!BGM_EFF!\n'
    ')\n'
    'echo            bin 里有 "!BGM_TAG!"（开机日志那一行就是它）\n'
    'goto :sc7_done\n'
    '\n'
    ':sc7_fail\n'
    'echo [ERROR] 第 5 个 pad（音乐点）与本档 bgm=!P_BGM! 不一致：\n'
    'echo         期望 sdkconfig.h 里 "#define CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL !BGM_EFF!"、\n'
    'echo         bin 里有 "!BGM_TAG!"\n'
    'echo         看 %SDKDST% 里那一行 / main\\boards\\esp-spot\\config.h 的 #error 守卫有没有报。\n'
    'exit /b 2\n'
    ':sc7_done\n'
    '\n'
    'for %%A in ("%BUILDDIR%\\xiaozhi.bin") do set BINSZ=%%~zA\n')

# ---- 8) 收尾两处：开机日志应有 + 音乐点一行 ----
rep('echo      app 分区 0x3f0000 = 4128768 字节，余 %FREEB% 字节 （%FREEPCT%%%）\n'
    'echo      开机日志应有：!MAPSTR! bgm=IO7 (threshold !L_THRESH!)\n'
    'if /i "%~2"=="flash" goto :do_flash\n',
    'echo      app 分区 0x3f0000 = 4128768 字节，余 %FREEB% 字节 （%FREEPCT%%%）\n'
    'echo      开机日志应有：!MAPSTR!!BGM_TAG! (threshold !L_THRESH!)\n'
    'echo      音乐点（第 5 个 pad）：!BGM_TAG!  （本档第 10 列 bgm=!P_BGM! -> sdkconfig 值 !BGM_EFF!）\n'
    'if /i "%~2"=="flash" goto :do_flash\n')

rep('echo [OK] 已烧录：产品档 !P_TAG!（角色 !P_ROLE! / 语言 !P_LANG! / 档位 !L_TAG!）   串口 !PORT!\n'
    'echo      开机日志应有：!MAPSTR! bgm=IO7 (threshold !L_THRESH!)\n',
    'echo [OK] 已烧录：产品档 !P_TAG!（角色 !P_ROLE! / 语言 !P_LANG! / 档位 !L_TAG!）   串口 !PORT!\n'
    'echo      开机日志应有：!MAPSTR!!BGM_TAG! (threshold !L_THRESH!)\n')

# ---- 9) 用法 ----
rep('echo        编 + 烧：build-test-profile.bat ^<产品tag^> flash [COMx]\n',
    'echo        编 + 烧：build-test-profile.bat ^<产品tag^> flash [COMx]\n'
    'echo        第 10 列 bgm（可省，缺省 on）：off = 关掉音乐点（sdkconfig 写 0，第 5 个 pad 不注册）\n')
rep('echo        （产物 build-^<产品tag^>\\xiaozhi.bin，自检 6 条；flash 那一步不 erase-flash）\n',
    'echo        （产物 build-^<产品tag^>\\xiaozhi.bin，自检 7 条；flash 那一步不 erase-flash）\n')

# ---- 10) :bad_bgm 标签 ----
rep('\n:bad_pin\n',
    ':bad_bgm\n'
    'echo.\n'
    'echo [ERROR] 产品档 !P_TAG! 的第 10 列 bgm 取值不认识：「!P_BGM!」\n'
    'echo         只能是 on（缺省，音乐点照旧）/ off（关掉音乐点，sdkconfig 写 0）\n'
    'echo         改 %PROFILES% 里 !P_TAG! 那一行。\n'
    'exit /b 6\n'
    '\n'
    ':bad_pin\n')

# ---- 11) 探针输出 bgm ----
rep('echo MAP=!MAPSTR!\n',
    'echo MAP=!MAPSTR!\n'
    'echo BGM=!P_BGM!\n'
    'echo BGMEFF=!BGM_EFF!\n')

open(P, "wb").write(t.replace("\n", "\r\n").encode("gbk"))
print("OK wrote", P, "len %d -> %d" % (n0, len(t)))
