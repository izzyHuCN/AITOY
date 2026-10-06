# 给 ESP-Spot测试菜单.bat 加「旧测试板保护闸」—— 文本替换，保持 GBK + CRLF，编号一个不动。
# 锚点全部断言：匹配不上就报错停下（不写半个文件）。
p = r'C:\AITOY\ESP-Spot测试菜单.bat'
raw = open(p, 'rb').read()
t = raw.decode('gbk')
assert (t.count('\n') - t.count('\r\n')) == 0, 'not CRLF'
t = t.replace('\r\n', '\n')

# ---- 1) 文件头加一段说明（紧跟 2026-09-29 第 16 项那段之后）-------------------------------
A = """REM    编号加在末尾（16），1~15 与 0 的编号一个没动。
REM ==================================================================="""
B = """REM    编号加在末尾（16），1~15 与 0 的编号一个没动。
REM
REM  2026-09-29 追加「旧测试板保护闸」（只影响第 15 项，编号一个没动）：
REM    用户那台旧测试板（d0:cf:13:31:64:4c，DB dev_d0cf1331644c / 绑 ag_santa_zh）要插回来
REM    继续测，**不许被烧**。第 15 项会把板子刷成测试固件 —— 刷了就是生产固件被覆盖。
REM    所以在第 15 项烧之前先认板子 MAC（%HERE%tools\\find-board-mac.ps1，全项目唯一实现）：
REM      认出是受保护那块  -> 拒绝并说清怎么办（子任务退出码 5）
REM      认不出板子 MAC    -> 也拒绝，绝不猜是哪一块（子任务退出码 4）
REM    显式放行（用户点名才放行）：先 set AITOY_ALLOW_PROTECTED=1 再启动本菜单。
REM    第 16 项是**只读**验收，不查这道闸（旧板插着也该能跑第 16 项验收）。
REM ======================================================================="""
assert t.count(A) == 1, 'header anchor'
t = t.replace(A, B, 1)

# ---- 2) 保护闸子程序（放在 :detect_port 之前；子程序只被 call，不挡主流程）----------------
A = """:detect_port
rem  识别要用的串口（全项目唯一实现在 tools\\find-com-port.ps1）"""
B = """REM ==================================================================
REM  旧测试板保护闸（第 15 项烧之前用；第 13/16 项等只读项不查）
REM   受保护 = 用户那台旧测试板 d0:cf:13:31:64:4c：他要插回来继续测，
REM   烧测试固件会把它的生产固件覆盖掉 —— 所以烧之前先认板子 MAC。
REM   出参（exit /b）：0 = 可以继续；5 = 这块就是受保护的那块（拒绝）；4 = 认不出板子
REM   认板子的实现只走一处：tools\\find-board-mac.ps1（stdout 只有一行 MAC；
REM   认不到时它一个字都不输出 + 非零退出，所以这里为空 = 拒绝，绝不猜）。
REM   要显式放行（用户点名）：先 set AITOY_ALLOW_PROTECTED=1 再启动本菜单。
REM ==================================================================
:gate_protected_mac
set "PROTECTED_MAC=d0:cf:13:31:64:4c"
set "GATE_MAC="
for /f "usebackq tokens=*" %%m in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\\find-board-mac.ps1"`) do set "GATE_MAC=%%m"
if not defined GATE_MAC (
    echo.
    echo   [拒绝] 认不出现在插着的是哪块板子 —— 按你的要求不烧【绝不猜是哪一块】。
    echo          上面那行提示说了原因与下一步（USB 插好 / 不是纯充电线 / 同时只插一块板）；
    echo          也可以先跑 第 13 项 -^> 1 端口体检 看一眼。
    exit /b 4
)
if /i not "!GATE_MAC!"=="!PROTECTED_MAC!" (
    echo   保护闸：当前板子 MAC = !GATE_MAC!（不是受保护那块 !PROTECTED_MAC!）—— 继续
    exit /b 0
)
if /i "!AITOY_ALLOW_PROTECTED!"=="1" (
    echo   [提示] AITOY_ALLOW_PROTECTED=1：按你的要求动受保护的那块旧测试板 !PROTECTED_MAC!
    exit /b 0
)
echo.
echo   [拒绝] 当前插着的是你的**旧测试板**（!PROTECTED_MAC!）—— 按你的要求不烧、不改。
echo          这块是你插回来继续测的那台；第 15 项会把它刷成测试固件（覆盖生产固件）。
echo          要测别的板子：拔掉它，插上要测的那块，重跑第 15 项。
echo          确实要动它：先 set AITOY_ALLOW_PROTECTED=1 再启动本菜单（显式点名才放行）。
exit /b 5

:detect_port
rem  识别要用的串口（全项目唯一实现在 tools\\find-com-port.ps1）"""
assert t.count(A) == 1, 'subroutine anchor'
t = t.replace(A, B, 1)

# ---- 3) 第 15 项的界面（:shell_test）：描述之后、回车之前先查闸 ---------------------------
A = """echo   准备好了就回车开始（Ctrl+C 取消）。
pause
start "玩偶触摸测试 santa·zh 看这个窗口" cmd /c "%HERE%ESP-Spot测试菜单.bat shell_test_run"
goto :menu"""
B = """echo.
call :gate_protected_mac
set "GATERC=%errorlevel%"
if "%GATERC%"=="5" goto :shell_test_gate_back
if "%GATERC%"=="4" goto :shell_test_gate_back
echo   准备好了就回车开始（Ctrl+C 取消）。
pause
start "玩偶触摸测试 santa·zh 看这个窗口" cmd /c "%HERE%ESP-Spot测试菜单.bat shell_test_run"
goto :menu

:shell_test_gate_back
echo.
echo   [提示] 没开新窗口、没烧任何东西 —— 原因与下一步见上面那几行。
echo.
pause
goto :menu"""
assert t.count(A) == 1, 'shell_test anchor'
t = t.replace(A, B, 1)

# ---- 4) 第 15 项的子任务（:run_shell_test）：烧之前查闸 -----------------------------------
A = """echo ------------------------------------------------------------
echo   [1/4] 编译并烧测试固件 build-test\\xiaozhi.bin
echo ------------------------------------------------------------
call "%HERE%build-test.bat" flash !AITOY_PORT!"""
B = """echo ------------------------------------------------------------
echo   [1/4] 编译并烧测试固件 build-test\\xiaozhi.bin
echo ------------------------------------------------------------
REM 旧测试板保护闸：先认板子 MAC 再决定烧不烧（认不出 / 是受保护那块都拒绝）
call :gate_protected_mac
set "GATERC=%errorlevel%"
if "%GATERC%"=="5" goto :shell_test_protected
if "%GATERC%"=="4" goto :shell_test_nomac
call "%HERE%build-test.bat" flash !AITOY_PORT!"""
assert t.count(A) == 1, 'run_shell_test anchor'
t = t.replace(A, B, 1)

# ---- 5) 两个拒绝出口（放在 :shell_test_fail 之后，主流程已经 exit /b 走了）----------------
A = """:shell_test_fail
echo.
echo   [失败] 上面某一步没成功 —— 原因看那一步最后几行；修好后重跑第 15 项即可。
echo          常见原因：板子在深睡（敲一下板子 / 按 KEY / 拔插电池）、串口被监视器占着、串口不在。
echo          想单独重来某一步：build-test.bat flash [COMx] 或 flash-assets.bat santa zh [COMx]
echo          COMx 不写就自动识别；认不到就别猜，先跑第 13 项 -^> 1 端口体检。
pause
exit /b 1"""
B = A + """

REM ==================================================================
REM  第 15 项被保护闸拦下时的两个出口（2026-09-29）：
REM    5 = 插着的是受保护的那块旧测试板；4 = 认不出板子 MAC
REM  两个都是"一个字都没烧"就退出；原因与下一步由 :gate_protected_mac 自己打在屏幕上。
REM ==================================================================
:shell_test_protected
echo.
echo   [拒绝] 一个字都没烧、一个字都没改 —— 上面说了原因与下一步。
echo          要测别的板子：拔掉旧测试板、插上要测的那块，重跑第 15 项。
echo          确实要动它：先 set AITOY_ALLOW_PROTECTED=1 再启动本菜单，重跑第 15 项。
echo.
pause
exit /b 5

:shell_test_nomac
echo.
echo   [拒绝] 认不出板子 MAC，一个字都没烧（绝不猜是哪一块）—— 上面那行提示说了原因。
echo          也可以先跑 第 13 项 -^> 1 端口体检 看一眼；或显式跑 build-test.bat flash COMx。
echo.
pause
exit /b 4"""
assert t.count(A) == 1, 'fail label anchor'
t = t.replace(A, B, 1)

open(p, 'wb').write(t.replace('\n', '\r\n').encode('gbk'))
b = open(p, 'rb').read()
print('menu patched: GBK strict OK bytes=%d CRLF=%d bareLF=%d' % (len(b), b.count(b'\r\n'), b.count(b'\n')-b.count(b'\r\n')))
