@echo off
REM ===================================================================
REM  Flash ONE doll variant's assets pack (wake word + touch clips)
REM  AND align the cloud binding to the matching agent.
REM
REM     flash-assets.bat <role> <lang> [COM port]
REM     flash-assets.bat bear zh                  端口自动识别
REM     flash-assets.bat pumpkin_monster es COM5  显式指定（优先于自动识别）
REM
REM  The app is character independent, so switching doll = writing the
REM  8 MB assets partition at 0x800000 with packs\<role>-<lang>-assets.bin
REM  (see partitions\v2\16m.csv). Takes about a minute; no rebuild.
REM
REM  Why it also rebinds: the LOCAL identity (wake word / display name /
REM  touch voices) lives in this pack, the persona+timbre lives in the
REM  CLOUD agent. Flash elf-zh but stay bound to ag_tree_zh and the user
REM  talks to the Christmas tree while the doll only answers to
REM  "sheng dan jing ling" - it simply never wakes up.
REM  So after a write that esptool itself verified ("Hash of data
REM  verified"), we switch ai_device.agent_id to ag_<role>_<lang> and
REM  read it back (readback, not ROW_COUNT: when the value is already
REM  correct ROW_COUNT returns 0 and looks like a false failure).
REM  Targets THIS machine's docker DB (self-hosted console line). On the
REM  xiaozhi.me line the binding is changed in the web console instead.
REM
REM  Exit codes: 0 = written (+binding aligned / hint printed),
REM              2 = pack missing, 3 = no serial port in time,
REM              4 = esptool failed, 5 = write not verified
REM ===================================================================
setlocal enabledelayedexpansion
title 烧录资源包

set ROLE=%~1
set LANG=%~2
REM 端口：第 3 个参数 = 显式指定（优先）；没给 = 自动识别（唯一实现 tools\find-com-port.ps1）
REM   WANT = 显式要的那个口（空 = 没指定，交给探测脚本自己认）
REM   PORT = 本次真正要用的口，由下面的等待循环定下来
REM          （以前 %3 只出现在横幅里，真烧的时候用的是 list-ports.ps1 的输出 ——
REM            显式端口其实没生效，这次一并修掉）
set WANT=%~3
set PORT=%WANT%
set "PORTDESC=自动识别"
if not "%WANT%"=="" set "PORTDESC=%WANT%"
set PACK=C:\AITOY\doll-voice\packs\%ROLE%-%LANG%-assets.bin
REM how many 2-second waits for the port (150 = 5 minutes); tests set it low
set MAXTRIES=%PORT_WAIT_TRIES%
if "%MAXTRIES%"=="" set MAXTRIES=150
set OFFSET=0x800000
REM cloud binding target (self-hosted console line)
set DEVICE_MAC=d0:cf:13:31:64:4c
set DB=xiaozhi-esp32-server-db
set AGENT=ag_%ROLE%_%LANG%
set TMPOUT=C:\AITOY\_tmp\aitoy-flash.tmp
set TMPCNT=C:\AITOY\_tmp\aitoy-agent-cnt.tmp
set TMPBACK=C:\AITOY\_tmp\aitoy-agent-back.tmp

if "%ROLE%"=="" goto :usage
if "%LANG%"=="" goto :usage
if not exist "%PACK%" (
    echo [ERROR] 没有这个资源包: %PACK%
    echo         先生成: powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\doll-voice\build-pack.ps1 -Role %ROLE% -Lang %LANG%
    exit /b 2
)

echo ============================================================
echo   烧录资源包: %ROLE% / %LANG%
echo   文件: %PACK%
echo   分区: assets @ %OFFSET%  (串口 %PORTDESC%)
echo   烧完自动把云端绑定切到: %AGENT%
echo ============================================================

REM --- ESP-IDF 5.5 environment (same block as the other scripts) ---
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
REM [DRY] 已跳过 export.bat
if errorlevel 1 (
    echo [ERROR] ESP-IDF 5.5 环境激活失败
    exit /b 4
)

REM --- A leftover monitor keeps the port open and makes esptool fail ---
powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'python.exe' -and $_.CommandLine -match 'idf_monitor' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }" >nul 2>nul
ping -n 3 127.0.0.1 >nul

REM --- 等端口；板子会深睡、USB 口跟着消失，所以每一轮都当场重认一次 ---
REM     显式给了口 = 等那一个出现；没给 = 自动识别（唯一实现 tools\find-com-port.ps1）
REM     两个分支都只认"明确认出来的口"：拿不到就继续等，绝不拿别的口去烧
set /a TRIES=0
:waitport
set PORT=
if defined WANT (
    for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\_tmp\find-com-port.stub-empty.ps1" -Test %WANT%`) do set PORT=%%p
) else (
    for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\_tmp\find-com-port.stub-empty.ps1"`) do set PORT=%%p
)
if not defined PORT (
    set /a TRIES+=1
    if !TRIES! GEQ %MAXTRIES% goto :noport
    echo   等待串口 %PORTDESC%（板子在深睡就敲板子 / 按 KEY / 拔插电池）... !TRIES!/%MAXTRIES%
    ping -n 3 127.0.0.1 >nul
    goto :waitport
)
goto :port_ok

REM 为什么绕一个标签：cmd 对"嵌套两层的 exit /b"会丢掉退出码（实测返回 0），
REM   所以这里先跳到顶层标签，让 exit /b 3 在顶层执行 —— 退出码 3 才真的传得出去。
:noport
echo [ERROR] 等不到串口 %PORTDESC%（板子可能在深睡）。敲一下板子 / 按 KEY / 拔插电池后重试。
exit /b 3

:port_ok
echo   串口: !PORT!  —— 开始写入资源分区（约 1 分钟，不要拔线）
REM 输出存文件再整段打出来：为了能拿 esptool 自己的 "Hash of data verified" 当判据
echo [DRY] esptool -p !PORT! write_flash %OFFSET% "%PACK%"   （真烧录已换成 echo）
set ESPCODE=%errorlevel%
type "%TMPOUT%"
findstr /c:"Hash of data verified" "%TMPOUT%" >nul
if errorlevel 1 (
    echo.
    echo [ERROR] 这次不算烧成功：esptool 输出里没有 "Hash of data verified"（exit %ESPCODE%）
    echo         常见原因：监视器占着串口（本脚本已自动清理）、板子睡过去了、USB 线接触不良。
    echo         重跑本脚本即可；云端绑定这次不动。
    del "%TMPOUT%" >nul 2>nul
    exit /b 5
)
if not "%ESPCODE%"=="0" (
    echo.
    echo [ERROR] esptool 退出码 %ESPCODE%（数据没写完）。重跑一次；还不行就换线/换口。
    echo         云端绑定这次不动。
    del "%TMPOUT%" >nul 2>nul
    exit /b 4
)

del "%TMPOUT%" >nul 2>nul
echo.
echo [OK] 资源包已写入 %ROLE% / %LANG%
call :align
echo      接下来：等待重启日志，或直接开始验收（doll-test-21.bat）
exit /b 0

REM ===================================================================
REM  :align —— 烧完包把云端绑定切到 ag_<角色>_<语言>（本地身份与云端人设必须同源）
REM  身份卡里的中文显示名/唤醒词从 doll-voice\voices.json 读（唯一真源），
REM  不在本文件里再抄一份 —— 抄漏一处就是一次"唤不醒"的事故。
REM ===================================================================
:align
echo.
echo ------------------------------------------------------------
echo   自动对齐云端绑定（本地身份 与 云端人设 必须同一套）
echo ------------------------------------------------------------
set DISP=
set WAKE=
set HAVECFG=0
for /f "usebackq tokens=1,* delims==" %%a in (`powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\doll-identity.ps1 -DollRole %ROLE% -DollLang %LANG%`) do (
    if /i "%%a"=="OK" set HAVECFG=%%b
    if /i "%%a"=="DISPLAY" set DISP=%%b
    if /i "%%a"=="WAKE" set WAKE=%%b
)
if not "%HAVECFG%"=="1" (
    echo   [提示] 读不到 %ROLE%-%LANG% 的身份信息（doll-voice\voices.json）—— 跳过自动绑定。
    echo          先跑 powershell -NoProfile -File C:\AITOY\tools\list-roles.ps1 看清角色与语言。
    goto :eof
)

REM 先确认云端真有这个智能体：没有就别写绑定（写进去 = 设备指向不存在的 agent，
REM 表现是"连得上但没人应答"，比不绑定更难查）
docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "SELECT COUNT(*) FROM ai_agent WHERE id='%AGENT%'" > "%TMPCNT%" 2>nul
set AGCNT=
for /f "usebackq tokens=*" %%c in ("%TMPCNT%") do set AGCNT=%%c
del "%TMPCNT%" >nul 2>nul

if "!AGCNT!"=="1" (
    docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "UPDATE ai_device SET agent_id='%AGENT%' WHERE mac_address='%DEVICE_MAC%'" >nul 2>nul
    REM 回读校验（不用 ROW_COUNT：本来就绑对时它返回 0，会假失败）
    docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "SELECT agent_id FROM ai_device WHERE mac_address='%DEVICE_MAC%'" > "%TMPBACK%" 2>nul
    set BACK=
    for /f "usebackq tokens=*" %%v in ("%TMPBACK%") do set BACK=%%v
    del "%TMPBACK%" >nul 2>nul
    if /i "!BACK!"=="%AGENT%" (
        echo   [OK] 云端绑定 = %AGENT%（已回读确认）
        echo        身份卡：本地=%DISP%·%LANG% ｜ 云端=%AGENT% ｜ 唤醒词=%WAKE%
        echo        提示：唤醒一次即生效；若听感不对先跑菜单第 13 项 -^> 7 对齐自检。
    ) else (
        echo   [失败] 云端绑定没生效：回读 = "!BACK!"（应为 %AGENT%）
        echo          检查这个 MAC 是否在 ai_device 表里：%DEVICE_MAC%
        echo          手工修（把 %AGENT% 换成本地那套）：docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "UPDATE ai_device SET agent_id='%AGENT%' WHERE mac_address='%DEVICE_MAC%'"
    )
) else (
    if "!AGCNT!"=="0" (
        echo   [提示] 云端缺 %AGENT%：先跑菜单第 1 项或第 12 项（音色矩阵同步）建出这个智能体；
        echo          本次不改绑定 —— 设备与云端都不会指向不存在的 agent，不会出现新的错配。
    ) else (
        echo   [提示] 读不到云端数据库（Docker 没起？先跑菜单第 8 项）—— 本次不改绑定。
        echo          手工修：docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "UPDATE ai_device SET agent_id='%AGENT%' WHERE mac_address='%DEVICE_MAC%'"
    )
)
goto :eof

:usage
echo 用法: flash-assets.bat ^<角色^> ^<语言^> [COM口]
echo   角色: 见 powershell -NoProfile -File C:\AITOY\tools\list-roles.ps1（15 个，如 santa / elf / tree）
echo   语言: zh en es
echo   例:   flash-assets.bat bear zh            （端口自动识别）
echo          flash-assets.bat santa zh COM7     （显式指定，优先）
echo   烧完会自动把云端绑定切到 ag^<角色^>_^<语言^>（缺该智能体时只提示、不改绑定）
exit /b 2
