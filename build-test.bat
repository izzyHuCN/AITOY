@echo off
REM ===================================================================
REM  玩偶触摸测试固件（测试映射）—— 上玩偶前摸五个点用
REM
REM     build-test.bat          只编译，产物 build-test\xiaozhi.bin
REM     build-test.bat flash [COMx]    编译 + 烧录；不写 COMx = 自动识别串口
REM                   （测试菜单第 15 项就走这条，端口由菜单识别后传下来）
REM
REM  映射（引脚沿用现有五个，不新增 GPIO；唤醒词与其它行为一律不变）：
REM     IO13 肚子点  -> hand_1 / hand_2    点一下换下一条（轮播）
REM     IO14 脖子点  -> foot_1 / foot_2    点一下换下一条（轮播）
REM     IO3  鼻子点  -> 短按 nose_1 / 长按 nose_long   与生产一致
REM     IO9  帽子点  -> hat_1                          与生产一致
REM     IO7  音乐点  -> bgm_1..3 随机                  与生产一致
REM
REM  为什么单开一套配置和目录：四个生产变体一个字不动 ——
REM     sdkconfig / sdkconfig.en / sdkconfig.console / sdkconfig.console-en
REM  里都没有 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING，这个开关默认关，代码把
REM  "没这个符号" 也当关，所以四个生产变体的行为与以前完全一致。
REM     sdkconfig.console-test = sdkconfig.console + CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING=y
REM     build-test             = 中文唤醒 + 智控台线路 + 触摸测试映射
REM
REM  编完自检两条（怕开关静默失效 —— 第 5 个触点就踩过这个坑）：
REM     1) build-test\config\sdkconfig.h 里有 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING 1
REM     2) build-test\xiaozhi.bin 里有测试分支的日志串 "TOUCH TEST MAPPING"
REM  缺一条就报错退出：不让人拿一份 "看着像测试固件、其实还是生产映射" 的 bin 去烧板子。
REM
REM  配套资源包：doll-voice\packs\santa-zh-assets.bin（菜单第 15 项会自动烧它并绑 ag_santa_zh）
REM
REM  2026-09-29 追加「旧测试板保护闸」：flash 之前先认板子 MAC（tools\find-board-mac.ps1，
REM  全项目唯一实现），认出是受保护的那块旧测试板（d0:cf:13:31:64:4c）就拒绝并说清怎么办。
REM  为什么：菜单第 15 项会走本脚本把板子刷成**测试固件**，而用户那台旧测试板要插回来
REM  继续测 —— 被刷了就是生产固件被覆盖。认不出板子 MAC 也一样拒绝（退出码 4），绝不猜。
REM  显式放行（用户点名才放行）：先 set AITOY_ALLOW_PROTECTED=1 再跑本脚本。
REM  退出码：0 成功 / 1 编译或烧录失败 / 2 自检没过 / 3 没识别到串口 / 4 认不出板子 MAC / 5 受保护
REM ===================================================================
setlocal
set XZ=C:\AITOY\esp-spot\example\xiaozhi_wakeword_up
set SDKCONF=%XZ%\sdkconfig.console-test
set BUILDDIR=%XZ%\build-test
set VARIANT=中文唤醒 + 智控台线路 + 触摸测试映射 IO13=hand IO14=foot

REM ===================================================================
REM  旧测试板保护闸（2026-09-29）：烧之前先认板子 MAC，认出受保护那块就不烧。
REM  只认板子、不认端口 —— 端口认错顶多烧不进去，板子认错就是把不该动的板子刷了。
REM  认板子的实现只走一处：C:\AITOY\tools\find-board-mac.ps1（stdout 只有一行 MAC，
REM  中文提示走 stderr；认不到就非零退出，所以这里 GATE_MAC 为空 = 拒绝，绝不猜）。
REM  只在 "flash" 这条路查：不带参数的纯编译（build-test.bat）不查，省一次 USB 探测。
REM ===================================================================
if /i not "%~1"=="flash" goto :gate_done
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
if /i not "%GATE_MAC%"=="%PROTECTED_MAC%" goto :gate_ok
if /i "%AITOY_ALLOW_PROTECTED: =%"=="1" (
    echo [提示] AITOY_ALLOW_PROTECTED=1：按你的要求动受保护的那块旧测试板 %PROTECTED_MAC%
    goto :gate_done
)
echo.
echo [拒绝] 当前插着的是你的**旧测试板**（%PROTECTED_MAC%）—— 按你的要求不烧、不改。
echo        这块是你插回来继续测的那台；烧测试固件会把它的生产固件覆盖掉。
echo        要测别的板子：拔掉它，插上要测的那块，重跑本项。
echo        确实要动它：先 set "AITOY_ALLOW_PROTECTED=1" 再跑本脚本（带引号写，显式点名才放行）。
exit /b 5
:gate_ok
echo   保护闸：当前板子 MAC = %GATE_MAC%（不是受保护那块 %PROTECTED_MAC%）—— 可以继续
:gate_done

set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat
if errorlevel 1 ( echo [ERROR] IDF 5.5 env failed & exit /b 1 )

powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'python.exe' -and $_.CommandLine -match 'idf_monitor' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }" >nul 2>nul
ping -n 3 127.0.0.1 >nul

cd /d %XZ%
echo === %VARIANT% ===
echo === -DSDKCONFIG=%SDKCONF% -B %BUILDDIR% ===
idf.py -DSDKCONFIG="%SDKCONF%" -B "%BUILDDIR%" build
if errorlevel 1 ( echo [ERROR] build failed & exit /b 1 )

echo.
echo === 自检 1/2：配置里的测试开关 ===
findstr /x /c:"#define CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING 1" "%BUILDDIR%\config\sdkconfig.h" >nul
if errorlevel 1 (
    echo [ERROR] 测试开关没生效：%BUILDDIR%\config\sdkconfig.h 里找不到 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING 1
    echo         看 %SDKCONF% 里那一行 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING=y 是否还在
    exit /b 2
)
echo        OK: CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING=1

echo === 自检 2/2：bin 里的测试分支 ===
findstr /m /c:"TOUCH TEST MAPPING" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] build-test\xiaozhi.bin 里没有测试分支串 "TOUCH TEST MAPPING"
    echo         这份 bin 的 IO13/IO14 还是生产映射 belly/neck，别拿去验 hand/foot
    exit /b 2
)
echo        OK: bin 里有 "TOUCH TEST MAPPING" 分支

for %%A in ("%BUILDDIR%\xiaozhi.bin") do echo [OK] 产物: %%~fA  大小 %%~zA 字节

if /i "%~1"=="flash" goto :do_flash
exit /b 0

REM ===================================================================
REM  烧录：端口 = 第 2 个参数（显式优先）；没给就自动识别
REM  识别只走一处实现：C:\AITOY\tools\find-com-port.ps1
REM    stdout = 只有一行端口名，所以 for /f 抓到的就是端口本身，不用剥前缀
REM    找不到时它把中文提示写在 stderr 上，stdout 一行都不输出
REM    PORT 为空就是"不猜"：说清怎么办 + 非零退出，绝不拿默认口去烧
REM ===================================================================
:do_flash
set "PORT=%~2"
if not defined PORT (
    for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-com-port.ps1"`) do set "PORT=%%p"
)
if not defined PORT (
    echo.
    echo [ERROR] 没识别到串口，不烧了【不猜端口】—— 请按上面的提示先让板子出现在系统里
    echo         也可以显式指定：build-test.bat flash COMx
    exit /b 3
)
echo === flashing build-test to %PORT% ===
idf.py -DSDKCONFIG="%SDKCONF%" -B "%BUILDDIR%" -p %PORT% flash
if errorlevel 1 ( echo [ERROR] flash failed & exit /b 1 )
echo [OK] 已烧录：%VARIANT%   串口 %PORT%
echo      开机日志应有：TOUCH TEST MAPPING 这行 ^(IO13 -^> hand_1/hand_2, IO14 -^> foot_1/foot_2^)
echo      接着烧资源包 + 绑云端：菜单第 15 项会自动做；也可手工 flash-assets.bat santa zh %PORT%
exit /b 0
