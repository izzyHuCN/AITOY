# 给 build-test.bat 加「旧测试板保护闸」—— 只做一次文本替换，保持 GBK + CRLF。
# 锚点全部断言：匹配不上就报错停下（不写半个文件）。
import io, sys

p = r'C:\AITOY\build-test.bat'
raw = open(p, 'rb').read()
txt = raw.decode('gbk')
assert '\r\n' in txt and (txt.count('\n') - txt.count('\r\n')) == 0, 'not CRLF'
t = txt.replace('\r\n', '\n')

HEAD_ANCHOR = """REM  配套资源包：doll-voice\\packs\\santa-zh-assets.bin（菜单第 15 项会自动烧它并绑 ag_santa_zh）
REM ===================================================================
setlocal"""
HEAD_NEW = """REM  配套资源包：doll-voice\\packs\\santa-zh-assets.bin（菜单第 15 项会自动烧它并绑 ag_santa_zh）
REM
REM  2026-09-29 追加「旧测试板保护闸」：flash 之前先认板子 MAC（tools\\find-board-mac.ps1，
REM  全项目唯一实现），认出是受保护的那块旧测试板（d0:cf:13:31:64:4c）就拒绝并说清怎么办。
REM  为什么：菜单第 15 项会走本脚本把板子刷成**测试固件**，而用户那台旧测试板要插回来
REM  继续测 —— 被刷了就是生产固件被覆盖。认不出板子 MAC 也一样拒绝（退出码 4），绝不猜。
REM  显式放行（用户点名才放行）：先 set AITOY_ALLOW_PROTECTED=1 再跑本脚本。
REM  退出码：0 成功 / 1 编译或烧录失败 / 2 自检没过 / 3 没识别到串口 / 4 认不出板子 MAC / 5 受保护
REM ===================================================================
setlocal"""
assert t.count(HEAD_ANCHOR) == 1, 'header anchor'
t = t.replace(HEAD_ANCHOR, HEAD_NEW, 1)

GATE_ANCHOR = """set VARIANT=中文唤醒 + 智控台线路 + 触摸测试映射 IO13=hand IO14=foot

set MSYSTEM="""
GATE_NEW = """set VARIANT=中文唤醒 + 智控台线路 + 触摸测试映射 IO13=hand IO14=foot

REM ===================================================================
REM  旧测试板保护闸（2026-09-29）：烧之前先认板子 MAC，认出受保护那块就不烧。
REM  只认板子、不认端口 —— 端口认错顶多烧不进去，板子认错就是把不该动的板子刷了。
REM  认板子的实现只走一处：C:\\AITOY\\tools\\find-board-mac.ps1（stdout 只有一行 MAC，
REM  中文提示走 stderr；认不到就非零退出，所以这里 GATE_MAC 为空 = 拒绝，绝不猜）。
REM  只在 "flash" 这条路查：只编译不烧（build-test.bat 不带参数）时也查会白等一次 USB。
REM ===================================================================
if /i not "%~1"=="flash" goto :gate_done
set "PROTECTED_MAC=d0:cf:13:31:64:4c"
set "GATE_MAC="
for /f "usebackq tokens=*" %%m in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\\AITOY\\tools\\find-board-mac.ps1"`) do set "GATE_MAC=%%m"
if not defined GATE_MAC (
    echo.
    echo [拒绝] 认不出这块板子的 MAC —— 按用户要求不烧【绝不猜是哪一块】。
    echo        上面那行提示说了原因与下一步（USB 插好 / 不是纯充电线 / 同时只插一块板）；
    echo        也可以先跑 测试菜单第 13 项 -^> 1 端口体检 看一眼。
    exit /b 4
)
if /i not "%GATE_MAC%"=="%PROTECTED_MAC%" goto :gate_ok
if /i "%AITOY_ALLOW_PROTECTED%"=="1" (
    echo [提示] AITOY_ALLOW_PROTECTED=1：按你的要求动受保护的那块旧测试板 %PROTECTED_MAC%
    goto :gate_done
)
echo.
echo [拒绝] 当前插着的是你的**旧测试板**（%PROTECTED_MAC%）—— 按你的要求不烧、不改。
echo        这块是你插回来继续测的那台；烧测试固件会把它的生产固件覆盖掉。
echo        要测别的板子：拔掉它，插上要测的那块，重跑本项。
echo        确实要动它：先 set AITOY_ALLOW_PROTECTED=1 再跑本脚本（显式点名才放行）。
exit /b 5
:gate_ok
echo   保护闸：当前板子 MAC = %GATE_MAC%（不是受保护那块 %PROTECTED_MAC%）—— 可以继续
:gate_done

set MSYSTEM="""
assert t.count(GATE_ANCHOR) == 1, 'gate anchor'
t = t.replace(GATE_ANCHOR, GATE_NEW, 1)

open(p, 'wb').write(t.replace('\n', '\r\n').encode('gbk'))
print('build-test.bat patched')
