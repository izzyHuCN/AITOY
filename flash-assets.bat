@echo off
REM ===================================================================
REM  Flash ONE doll variant's assets pack (wake word + touch clips)
REM  AND align the cloud binding to the matching agent.
REM
REM     flash-assets.bat <role> <lang> [COM port] [MAC]
REM     flash-assets.bat bear zh                  端口与板子 MAC 都自动识别
REM     flash-assets.bat pumpkin_monster es COM5  端口显式指定（优先于自动识别）
REM     flash-assets.bat santa zh COM7 d0:cf:13:31:64:48   端口与 MAC 都显式指定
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
REM  2026-09-29 改：云端绑定的目标 MAC 不再写死。
REM  以前 DEVICE_MAC=d0:cf:13:31:64:4c（旧板）钉在这里，换一块板子以后那条 UPDATE
REM  改的是**旧板那一行**，新板一行动都不动 —— 表现是"包烧进去了、唤醒也对，但一说话
REM  云端不认"，比直接报错更难查。现在改成三级：
REM      ① 第 4 个参数显式给 MAC   -> 用它（规范化 + 校验，给错就报错停下）
REM      ② 没显式给                -> tools\find-board-mac.ps1 当场从 USB 认（唯一实现）
REM      ③ 认不到                  -> 中文提示 + **跳过绑定**（资源包照烧，明确说"绑定未改"）
REM  认 MAC 在 :align 里做（那时板子刚写完、一定枚举着），不在开头做（那时它可能正深睡）。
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
REM 云端绑定目标板子 —— **不写死**：显式（第 4 个参数）优先 -> 否则当场从 USB 认
REM   WANTMAC   = 显式要的那个 MAC（空 = 没指定，交给探测脚本当场认）
REM   DEVICE_MAC= 本次真正要用的 MAC，由下面的 :resolve_mac 定下来（认不到就是空）
REM   MACDESC   = 给人看的一句话（自动识别 / xxxx 显式指定）
set WANTMAC=%~4
set DEVICE_MAC=
set "MACDESC=自动识别（从 USB 读）"
if not "%WANTMAC%"=="" set "MACDESC=%WANTMAC%（显式指定）"
REM 认 MAC 的重试次数（每次等 2 秒）；板子刚烧完，正常第一次就认到；测试可把它设小
set MACMAX=%MAC_WAIT_TRIES%
if "%MACMAX%"=="" set MACMAX=5
set DB=xiaozhi-esp32-server-db
set AGENT=ag_%ROLE%_%LANG%
set TMPOUT=%TEMP%\aitoy-flash-%RANDOM%-%RANDOM%.tmp
set TMPCNT=%TEMP%\aitoy-agent-cnt.tmp
set TMPBACK=%TEMP%\aitoy-agent-back.tmp
set TMPMAC=%TEMP%\aitoy-dev-mac-cnt.tmp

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
echo   板子: %MACDESC%
echo   烧完自动把云端绑定切到: %AGENT%
echo ============================================================

REM --- ESP-IDF 5.5 environment (same block as the other scripts) ---
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
if not defined PROCESSOR_ARCHITECTURE set PROCESSOR_ARCHITECTURE=AMD64
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat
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
    for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-com-port.ps1" -Test %WANT%`) do set PORT=%%p
) else (
    for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-com-port.ps1"`) do set PORT=%%p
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
"C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe" -m esptool --chip esp32s3 -p !PORT! write_flash %OFFSET% "%PACK%" > "%TMPOUT%" 2>&1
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
echo [OK] PACK_FLASHED %ROLE%/%LANG%
call :align
if not "!ALIGNRC!"=="0" exit /b !ALIGNRC!
echo      接下来：等待重启日志，或直接开始验收（doll-test-21.bat）
exit /b 0

REM ===================================================================
REM  :align —— 烧完包把云端绑定切到 ag_<角色>_<语言>（本地身份与云端人设必须同源）
REM  身份卡里的中文显示名/唤醒词从 doll-voice\voices.json 读（唯一真源），
REM  不在本文件里再抄一份 —— 抄漏一处就是一次"唤不醒"的事故。
REM ===================================================================
:align
set "ALIGNRC=5"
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

REM 先认这次要改哪一行（板子 MAC）：显式优先 -> 自动识别。认不到就只跳过绑定 ——
REM 包已经烧好了，不该因为认不出 MAC 就把这次烧录判成失败。
call :resolve_mac
if not defined DEVICE_MAC goto :align_nomac
echo   板子 MAC：!DEVICE_MAC!   （!MACDESC!）

REM 先确认云端真有这个智能体：没有就别写绑定（写进去 = 设备指向不存在的 agent，
REM 表现是"连得上但没人应答"，比不绑定更难查）
docker exec %DB% mysql -uroot -pREDACTED -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "SELECT COUNT(*) FROM ai_agent WHERE id='%AGENT%'" > "%TMPCNT%" 2>nul
set AGCNT=
for /f "usebackq tokens=*" %%c in ("%TMPCNT%") do set AGCNT=%%c
del "%TMPCNT%" >nul 2>nul

REM 再确认 ai_device 里有**这块板子**的行：新板第一次上电联网时云端才会给它建行。
REM 没这一行时 UPDATE 影响 0 行、回读是空的，会打出一句很误导的"绑定没生效" —— 先判掉。
docker exec %DB% mysql -uroot -pREDACTED -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "SELECT COUNT(*) FROM ai_device WHERE mac_address='!DEVICE_MAC!'" > "%TMPMAC%" 2>nul
set DEVCNT=
for /f "usebackq tokens=*" %%c in ("%TMPMAC%") do set DEVCNT=%%c
del "%TMPMAC%" >nul 2>nul

if "!AGCNT!"=="1" (
    if "!DEVCNT!"=="1" (
    docker exec %DB% mysql -uroot -pREDACTED -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "UPDATE ai_device SET agent_id='%AGENT%' WHERE mac_address='!DEVICE_MAC!'" >nul 2>nul
    REM 回读校验（不用 ROW_COUNT：本来就绑对时它返回 0，会假失败）
    docker exec %DB% mysql -uroot -pREDACTED -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "SELECT agent_id FROM ai_device WHERE mac_address='!DEVICE_MAC!'" > "%TMPBACK%" 2>nul
    set BACK=
    for /f "usebackq tokens=*" %%v in ("%TMPBACK%") do set BACK=%%v
    del "%TMPBACK%" >nul 2>nul
    if /i "!BACK!"=="%AGENT%" (
        set "ALIGNRC=0"
        echo   [OK] 云端绑定 = %AGENT%（已回读确认）
        echo        身份卡：本地=%DISP%·%LANG% ｜ 云端=%AGENT% ｜ 唤醒词=%WAKE%
        echo        提示：唤醒一次即生效；若听感不对先跑菜单第 13 项 -^> 7 对齐自检。
    ) else (
        echo   [失败] 云端绑定没生效：回读 = "!BACK!"（应为 %AGENT%）
        echo          这个 MAC 是否在 ai_device 表里：!DEVICE_MAC!
        echo          手工修（把 %AGENT% 换成本地那套）：docker exec %DB% mysql -uroot -pREDACTED -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "UPDATE ai_device SET agent_id='%AGENT%' WHERE mac_address='!DEVICE_MAC!'"
    )
    ) else (
        echo   [提示] ai_device 里还没有这块板子（MAC !DEVICE_MAC!）—— 本次不改绑定。
        echo          新板要先上电联网跑一次，云端才会自动给它建行；建完重跑本脚本即可。
        echo          查已有设备：docker exec %DB% mysql -uroot -pREDACTED -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "SELECT id,mac_address,agent_id FROM ai_device"
    )
) else (
    if "!AGCNT!"=="0" (
        echo   [提示] 云端缺 %AGENT%：先跑菜单第 1 项或第 12 项（音色矩阵同步）建出这个智能体；
        echo          本次不改绑定 —— 设备与云端都不会指向不存在的 agent，不会出现新的错配。
    ) else (
        echo   [提示] 读不到云端数据库（Docker 没起？先跑菜单第 8 项）—— 本次不改绑定。
        echo          手工修：docker exec %DB% mysql -uroot -pREDACTED -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "UPDATE ai_device SET agent_id='%AGENT%' WHERE mac_address='!DEVICE_MAC!'"
    )
)
goto :eof

REM ===================================================================
REM  :resolve_mac —— 定下这次要改 ai_device 的哪一行（唯一实现 tools\find-board-mac.ps1）
REM  出参 DEVICE_MAC：认得出来 = 小写冒号分隔的 MAC（与 ai_device.mac_address 同格式）；
REM                    认不出来 = 空（调用方跳过绑定，并说清"绑定未改"）。
REM  认 MAC 放在这里（:align，板子刚写完）而不是脚本开头：开头板子可能正深睡、USB 口
REM  整个消失，那时认不到会白白跳过绑定。
REM  显式给了 MAC 还认不到 = 参数写错了 -> 探测脚本会打中文提示（-Mac 校验不过），
REM  这里只把重试跑完，不另外编理由。
REM ===================================================================
:resolve_mac
set DEVICE_MAC=
set /a MTRIES=0
:mac_try
if defined WANTMAC (
    REM 显式给的 MAC 不吞 stderr：给错了要让探测脚本自己把那句中文校验提示打出来
    for /f "usebackq tokens=*" %%m in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-board-mac.ps1" -Mac %WANTMAC%`) do set DEVICE_MAC=%%m
) else (
    for /f "usebackq tokens=*" %%m in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-board-mac.ps1" 2^>nul`) do set DEVICE_MAC=%%m
)
if defined DEVICE_MAC goto :resolve_mac_done
set /a MTRIES+=1
if !MTRIES! GEQ %MACMAX% goto :resolve_mac_done
ping -n 3 127.0.0.1 >nul
goto :mac_try
:resolve_mac_done
goto :eof

REM ===================================================================
REM  :align_nomac —— 认不出板子 MAC：只跳过绑定，**不改任何一行**（资源包已经烧好了）
REM  为什么单独一个标签：这段要打多行中文提示，塞进 if 块里可读性太差。
REM ===================================================================
:align_nomac
echo.
echo   [提示] 没识别到板子 MAC —— **本次绑定未改**（资源包已经烧进去了，不影响使用）。
echo          MAC 是从 USB 上读的（ESP32-S3 原生 USB 的序列号就是 MAC）。读不到常见原因：
echo            1) 板子刚写完正在重启，USB 口还没重新枚举出来 -^> 等两秒重跑本脚本；
echo            2) 板子在深睡 / USB 线是纯充电线 -^> 敲一下板子或按 KEY，再跑菜单第 13 项 -^> 1 体检；
echo            3) 同时插了两块板子（认不出该用哪块）-^> 拔掉一块，或显式指定：
echo               flash-assets.bat %ROLE% %LANG% [COM口] d0:cf:13:31:64:48
echo          云端绑定要手工切的话：docker exec %DB% mysql -uroot -pREDACTED -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "UPDATE ai_device SET agent_id='%AGENT%' WHERE mac_address='<板子MAC>'"
goto :eof

:usage
echo 用法: flash-assets.bat ^<角色^> ^<语言^> [COM口] [板子MAC]
echo   角色: 见 powershell -NoProfile -File C:\AITOY\tools\list-roles.ps1（15 个，如 santa / elf / tree）
echo   语言: zh en es
echo   端口: 不写 = 自动识别；写了就用你给的（优先）
echo   板子MAC: 不写 = 自动识别（tools\find-board-mac.ps1 从 USB 读）；
echo            写了就用你给的（优先）。**认不到时跳过绑定、只烧包**，并明确说"绑定未改"。
echo   例:   flash-assets.bat bear zh                                  （端口与 MAC 都自动识别）
echo          flash-assets.bat santa zh COM7                           （端口显式，MAC 自动）
echo          flash-assets.bat santa zh COM7 d0:cf:13:31:64:48        （端口与 MAC 都显式）
echo   烧完会自动把云端绑定切到 ag^<角色^>_^<语言^>（缺该智能体 / 缺该设备行时只提示、不改绑定）
exit /b 2
