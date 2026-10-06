# -*- coding: utf-8 -*-
"""build-test-sens.bat：加 custom 档（第 15 项 4 号选项 -> build-test-custom\\）。
   GBK + CRLF。custom 的阈值/标号从 _tmp\\touch-level.txt 读（菜单写的）。
   custom 的自检不走"阈值文本"（自定义值在 config.h 的字面量表里可能是 <unlisted>），
   改走同一个 TAG 里的整数 milli=<值> —— 那就是"这份 bin 里到底是几"的硬证据。"""
import io

P = r"C:\AITOY\build-test-sens.bat"
CR = "\r\n"
def L(s): return s.replace("\n", CR)
t = io.open(P, "r", encoding="gbk", newline="").read()
o = t
def rep(a, b):
    global t
    a, b = L(a), L(b)
    assert t.count(a) == 1, "anchor x%d: %r" % (t.count(a), a[:70])
    t = t.replace(a, b)

# ---------- 1) 文件头：说明 custom 档 ----------
rep(r"""REM    [对比] v2s -> 0.020  同上，只把阈值再压低（更灵）
""",
r"""REM    [对比] v2s -> 0.020  同上，只把阈值再压低（更灵）
REM
REM    custom：阈值由用户在菜单第 15 项 4 号选项**当场填**（0.005~0.060 的小数）。
REM            第 15 项负责生成 sdkconfig.console-test-custom（底子 = v1 那份）并把填的
REM            数写进 _tmp\touch-level.txt；本脚本的 custom 档只读那两个文件、只编译。
REM            产物 build-test-custom\，档位标号 sens level 8。
""")

# ---------- 2) custom 档位块 ----------
rep(r"""if /i "%LEVEL%"=="v2" (
""",
r"""REM  ---- custom 档（第 15 项 4 号选项填的数）--------------------------
REM  真值不在本脚本里：阈值/标号由第 15 项写在 C:\AITOY\_tmp\touch-level.txt，
REM  sdkconfig 由第 15 项生成（sdkconfig.console-test-custom，底子 v1）。
REM  这里只做三件事：读那两个值 -> 校验文件在 -> 编。缺一样就报错退出，绝不猜。
if /i "%LEVEL%"=="custom" (
    set MILLI=
    set PAT=
    set SENSLEVEL=8
    set PUSHMG=200
    set CUSTOMCHK=1
    set DIR=build-test-custom
    set SDKCONF=%XZ%\sdkconfig.console-test-custom
    set VARIANT=档custom 阈值=第 15 项 4 号选项填的数 + 摇晃沿用 v1 的轻微降敏
    if not exist "C:\AITOY\_tmp\touch-level.txt" (
        echo [ERROR] 自定义档没有阈值记录：C:\AITOY\_tmp\touch-level.txt 不在
        echo         先跑菜单第 15 项 -> 选 4 填一个 0.005~0.060 的小数（它会写这个文件并生成 sdkconfig）
        exit /b 6
    )
    for /f "usebackq tokens=1,* delims==" %%a in ("C:\AITOY\_tmp\touch-level.txt") do (
        if /i "%%a"=="threshold_milli" set MILLI=%%b
        if /i "%%a"=="threshold" set PAT=%%b
    )
    if not defined MILLI (
        echo [ERROR] _tmp\touch-level.txt 里没有 threshold_milli= —— 文件被改过？
        echo         重跑菜单第 15 项 -> 4 重新填一次（它会重写这个文件）
        exit /b 6
    )
    if not exist "%SDKCONF%" (
        echo [ERROR] 自定义档的 sdkconfig 不在：%SDKCONF%
        echo         先跑菜单第 15 项 -> 4 填阈值（那一步会生成它）；本脚本只负责编译
        exit /b 6
    )
    goto :level_ok
)

if /i "%LEVEL%"=="v2" (
""")

# ---------- 3) 自检 2/4：custom 走 milli= ----------
rep(r"""echo        OK: bin 里有 "touch sensitivity: threshold=%PAT%" 与 "sens level %SENSLEVEL%"
""",
r"""echo        OK: bin 里有 "touch sensitivity: threshold=%PAT%" 与 "sens level %SENSLEVEL%"
goto :selfcheck2_done

:selfcheck2_custom
REM  自定义档：阈值文本在 config.h 的字面量表里可能是 "<unlisted>"（0.045 这种没有字面量），
REM  所以验"这份 bin 里到底是几"要看同一个 TAG 里的整数 milli=<值>（0.045 -> milli=45）——
REM  它是编译期字面量、一定躺在 bin 里，而且只有 CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI
REM  真的是这个数才会出现。
findstr /m /c:"milli=%MILLI% " "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有 "milli=%MILLI% " —— 这份 bin 的阈值不是本档要的
    echo         看 _tmp\touch-level.txt 的 threshold_milli=%MILLI% 与 %SDKCONF% 是否一致；
    echo         改过数就重跑菜单第 15 项 -> 4（重新生成 sdkconfig + 重新编译），别拿旧 bin 去烧
    exit /b 2
)
findstr /m /c:"touch sensitivity: threshold=" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有 "touch sensitivity: threshold=" 这串
    exit /b 2
)
echo        OK: bin 里有 "milli=%MILLI% "（自定义档按整数验；阈值文本可能是 "<unlisted>"）
:selfcheck2_done
""")

# 自检 2/4 的开头：custom 先跳走（在 "自检 2/4" 标题与第一条 findstr 之间）
rep(r"""echo === 自检 2/4：bin 里的灵敏度启动串 ===
findstr /m /c:"touch sensitivity: threshold=%PAT%" "%BUILDDIR%\xiaozhi.bin" >nul
""",
r"""echo === 自检 2/4：bin 里的灵敏度启动串 ===
if defined CUSTOMCHK goto :selfcheck2_custom
findstr /m /c:"touch sensitivity: threshold=%PAT%" "%BUILDDIR%\xiaozhi.bin" >nul
""")

# ---------- 4) 烧录后的话术：custom 单独一句 ----------
rep(r"""echo      开机日志应有：touch sensitivity: threshold=%PAT% ^(sens level %SENSLEVEL%^)
echo                     与 motion desense: push_threshold_mg=%PUSHMG% ...
""",
r"""if defined CUSTOMCHK (
    echo      开机日志应有：touch sensitivity: threshold=^(本值的字面量，或 <unlisted>^) milli=%MILLI% ^(sens level %SENSLEVEL%^)
    echo                     ^(自定义档的数值证据是 milli=%MILLI%^；同一行后面还有 %.3f 的真实值^)
) else (
    echo      开机日志应有：touch sensitivity: threshold=%PAT% milli=%MILLI% ^(sens level %SENSLEVEL%^)
)
echo                     与 motion desense: push_threshold_mg=%PUSHMG% ...
""")

# ---------- 5) 用法提示里加 custom ----------
rep(r"""echo        只编译不烧录：build-test-sens.bat v1
""",
r"""echo        custom = 阈值由菜单第 15 项 4 号选项填（本脚本读 _tmp\touch-level.txt）
echo        只编译不烧录：build-test-sens.bat v1
""")
rep(r"""echo [用法] build-test-sens.bat v1^|v2^|v2s^|base^|2^|3^|4 [flash [COMx]]
""",
r"""echo [用法] build-test-sens.bat v1^|v2^|v2s^|base^|custom^|2^|3^|4 [flash [COMx]]
""")

assert t != o
io.open(P, "w", encoding="gbk", newline="").write(t)
print("[ok] build-test-sens.bat 已加 custom 档；GBK 字节数", len(t.encode("gbk")))
