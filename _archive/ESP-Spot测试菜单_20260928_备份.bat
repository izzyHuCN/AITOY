@echo off
REM ===================================================================
REM  ESP-Spot 测试菜单（板子固定 COM5）
REM
REM  2026-09-26 改版：把"135 套（45 角色 x 3 语）验收 / 音色一致性验证 / 音色矩阵同步 /
REM  服务器启动 / 资源包重建 / 交付件生成"都收进来当唯一入口。
REM  旧的第 9 项"圣诞人声"已下线（那套是旧 SAPI 音色，会听成"之前的音色"）。
REM
REM  编码约定：本文件必须 GBK + CRLF（cmd 按 GBK 读）；不要用 emoji（GBK 编不了），
REM  统一用 [OK] / [失败] / [提示] 这类标记。
REM ===================================================================
setlocal enabledelayedexpansion
title ESP-Spot 测试菜单
set HERE=%~dp0
cd /d "%HERE%"

:menu
del "%TEMP%\aitoy-roles.txt" >nul 2>nul
cls
echo ============================================================
echo    ESP-Spot 测试菜单              （串口固定 COM5）
echo ============================================================
echo.
echo   --- 体验 / 验收（最常用）---
echo    1. 一键准备 + 全套体验  推荐 （选角色+语言：刷固件/资源包/绑定，再按卡摸一遍）
echo    2. 火山线路体检             （单套跑一轮：引擎/音色/首字延迟/后期状态）
echo    3. 音色一致性验证           （135 套自动报表，约 10 分钟）
echo    4. 135 套交付验收            （逐套烧包+抓日志+自动核对，约 30 分钟）
echo    5. 只烧一套资源包           （约 1 分钟，不重编固件；烧完会自动把云端绑定切到对应智能体）
echo.
echo   --- 试听（火山音色 / BGM 音乐）---
echo    6. 音色试听：火山候选       （生成 21 槽位试听包 + 打开文件夹，约 10 分钟）
echo    7. 音乐试听：BGM 候选       （打样曲目 + 来源与许可）
echo.
echo   --- 服务器 / 素材 ---
echo    8. 启动自建服务器           （Docker + 4 容器 + 健康检查）
echo    9. 重建 135 个资源包        （45 角色 x 3 语，含 BGM；改过台词/唤醒词/音乐后）
echo   10. 重建 135 套语音音频      （45 角色 x 3 语；火山音色；改过 voices.json 后，约 20 分钟）
echo   11. 生成交付音频包           （135 套 = 45 角色 x 3 语 + mp3 + zip）
echo   12. 音色矩阵：预览 / 同步     （改完 voices.json 后用）
echo.
echo   --- 工具 ---
echo   13. 端口体检 / 串口监视器
echo   14. 触摸读数                 （标定阈值用；接新触摸点后必做）
echo.
echo    0. 退出
echo.
echo ------------------------------------------------------------
echo   选一项后会开新窗口跑；本菜单保持打开。监视器里按 Ctrl+] 退出。
echo ------------------------------------------------------------
echo.
set /p choice=请输入数字后回车: 

if "%choice%"=="1" goto :prep
if "%choice%"=="2" goto :volc_check
if "%choice%"=="3" start "音色一致性验证 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\loadtest\sweep_variants.ps1 -Variants en,es,zh -Clip boot.ogg & if errorlevel 1 (echo. & echo [失败] 有变体没通过 —— 看上面的 FAIL 行与报表) else (echo. & echo [OK] 跑完了，报表在 christmas-assets\cloud-sweep-日期.csv) & pause"
if "%choice%"=="4" start "135 套交付验收" cmd /c "%HERE%doll-test-21.bat"
if "%choice%"=="5" goto :pack
if "%choice%"=="6" goto :aud_voc
if "%choice%"=="7" goto :aud_bgm
if "%choice%"=="8" start "启动自建服务器" cmd /c "%HERE%start-server.bat"
if "%choice%"=="9" start "重建资源包 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%doll-voice\build-all-packs.ps1 & echo. & pause"
if "%choice%"=="10" start "重建语音音频 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%doll-voice\regen-all-volc.ps1 & echo. & pause"
if "%choice%"=="11" start "生成交付音频包" cmd /c "%HERE%make-delivery-all.bat"
if "%choice%"=="12" goto :matrix
if "%choice%"=="13" goto :ports
if "%choice%"=="14" start "触摸读数" cmd /c "%HERE%run-test.bat 55 %HERE%esp-spot\example\simple_touch"
if "%choice%"=="0" exit /b 0
goto :menu

:matrix
cls
echo ============================================================
echo   音色矩阵（voices.json -^> 智控台数据库）
echo ============================================================
echo.
echo    1 = 预览差异（-WhatIf，不动数据库）
echo    2 = 同步到云端（改库 + 清缓存 + 重启容器）
echo    3 = 一致性预检（135 套，静态不接真机）
echo    0 = 返回主菜单
echo.
set /p m=输入数字: 
if "%m%"=="1" start "音色矩阵预览 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\loadtest\apply-voice-matrix.ps1 -WhatIf & echo. & pause"
if "%m%"=="2" start "音色矩阵同步 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\loadtest\apply-voice-matrix.ps1 & echo. & pause"
if "%m%"=="3" start "一致性预检 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\check-consistency.ps1 & if errorlevel 2 (echo. & echo [提示] 本机自建栈没起：先跑菜单第 8 项) else if errorlevel 1 (echo. & echo [失败] 有槽位不一致 —— 看上面的清单与报表) else (echo. & echo [OK] 135 套全部一致) & pause"
goto :menu

:prep
cls
echo ============================================================
echo   一键准备 + 全套体验：刷固件 + 刷资源包 + 云端绑定 + 体验卡
echo ============================================================
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\list-roles.ps1" > "%TEMP%\aitoy-roles.txt"
type "%TEMP%\aitoy-roles.txt"
echo   语言：zh / en / es
echo   线路：1 = 自建（智控台 8002，火山音色，推荐）
echo         2 = 小智官方（仅演示：平台音色，不与本地同源）
echo         3 = 只出试听（不烧板子，只生成该角色-语言的火山候选试听包）
echo.
echo   [说明] 括号里是中文名，要输的是括号外的英文词，例如 pumpkin_pillow = 万圣幽灵
echo   [会做什么] 新窗口里依次：刷固件（若与当前不同）- 刷资源包 - 把设备绑到这个角色 - 打印体验卡
echo              体验卡按 1 唤醒 / 2 四个触摸点 / 3 音乐点(IO7) / 4 云端对话 走一遍
echo.
:prep_role
set "prole="
set /p prole=角色（清单见上，如 beard。0=返回主菜单）: 
if "!prole!"=="0" goto :menu
call :check_role "!prole!"
if errorlevel 1 goto :prep_badrole
goto :prep_lang
:prep_badrole
echo.
echo   [提示] 角色名不对：!prole!   请对照上面的清单重新输入（输 0 返回主菜单）
echo.
goto :prep_role
:prep_lang
set "plang="
set /p plang=语言（zh / en / es）: 
if "!plang!"=="0" goto :menu
call :check_lang "!plang!"
if errorlevel 1 goto :prep_badlang
goto :prep_line
:prep_badlang
echo.
echo   [提示] 语言只能是 zh / en / es，请重新输入（输 0 返回主菜单）
echo.
goto :prep_lang
:prep_line
set /p pline=线路（1 自建 / 2 小智 / 3 只出试听 不烧板子）: 
set PLINE=console
if "%pline%"=="2" set PLINE=official
if "%pline%"=="3" goto :prep_audition
echo.
echo   [提示] 马上会在"新窗口"里执行：
echo          prep-group.ps1 -Role %prole% -Lang %plang% -Line %PLINE%
echo      若要换固件，那一步要 3~5 分钟（窗口里会说明；期间板子会自己重启一次，属正常）。
echo.
pause

start "准备一组 %prole%-%plang% 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\loadtest\prep-group.ps1 -Role %prole% -Lang %plang% -Line %PLINE% & echo. & echo [提示] 按任意键关闭本窗口 & pause"

echo.
echo   [OK] 已在新窗口开始执行 —— 请看标题为「准备一组 %prole%-%plang%」的那个窗口：
echo        它逐步显示 烧固件 / 烧资源包 / 云端绑定 / 验收卡，
echo        最后停在 [OK] 全部完成  或  [失败] 有步骤没成功（附原因）。
echo        全程日志存在 C:\AITOY\tools\loadtest\logs\prep-*.log
echo.
pause
goto :menu

:prep_audition
cls
echo ============================================================
echo   只出试听：%prole%-%plang% 的火山音色候选（不烧板子）
echo ============================================================
echo.
pause
start "试听 %prole%-%plang% 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%doll-voice\make-voice-audition-volc.ps1 -Only %prole%-%plang% -Out C:\AITOY\音色试听4_%prole%-%plang% -Force & echo. & echo [提示] 做完请看该文件夹里的 README 与 候选对照.csv & pause"
goto :menu

:aud_voc
cls
echo ============================================================
echo   音色试听：火山（豆包）候选
echo ============================================================
echo.
echo   生成 21 个槽位的试听包（每槽位一条 mp3，候选依次连播）。
echo   新角色（rNN 系列）的试听在 -Round 5（30 槽）/ -Round 6（9 槽）表里，默认不跑。
echo   产物 C:\AITOY\音色试听4_火山\   生成约 10 分钟（联网调火山 TTS）。
echo   生成完请按同目录 README.md 的说明逐条听，把结果发我。
echo.
pause
start "音色试听 火山候选 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%doll-voice\make-voice-audition-volc.ps1 -Force & echo. & pause"
start "" explorer "%HERE%音色试听4_火山"
goto :menu

:aud_bgm
cls
echo ============================================================
echo   音乐试听：BGM（触摸背景音乐；规格见交接文档 3.4 节）
echo ============================================================
echo.
echo   已定稿：7 个角色 x 3 首（16 kHz/24 kbps，共 1.83 MB），在 doll-voice 里各角色的 bgm 子目录；
echo   想直接听就用交付件里的 mp3 试听副本：交付素材_方案一_中文音频 里各角色的 bgm\mp3 子目录。
echo   待选素材（30 秒截取版 + 来源与许可）在 BGM素材 目录下。
echo.
start "" explorer "%HERE%BGM素材"
start "" explorer "%HERE%交付素材_方案一_中文音频"
goto :menu

:volc_check
cls
echo ============================================================
echo   火山线路体检（单套：确认云端就是火山音色、延迟正常）
echo ============================================================
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\list-roles.ps1" > "%TEMP%\aitoy-roles.txt"
type "%TEMP%\aitoy-roles.txt"
echo   语言：zh / en / es
echo   跑一轮云端对话，报表里看 云端音色/首字ms/后期处理 三列。
echo.
:volc_role
set "vrole="
set /p vrole=角色（清单见上，如 beard。0=返回主菜单）: 
if "!vrole!"=="0" goto :menu
call :check_role "!vrole!"
if errorlevel 1 goto :volc_badrole
goto :volc_lang
:volc_badrole
echo.
echo   [提示] 角色名不对：!vrole!   请对照上面的清单重新输入（输 0 返回主菜单）
echo.
goto :volc_role
:volc_lang
set "vlang="
set /p vlang=语言（zh / en / es）: 
if "!vlang!"=="0" goto :menu
call :check_lang "!vlang!"
if errorlevel 1 goto :volc_badlang
goto :volc_go
:volc_badlang
echo.
echo   [提示] 语言只能是 zh / en / es，请重新输入（输 0 返回主菜单）
echo.
goto :volc_lang
:volc_go
echo.
echo   即将执行：sweep_variants.ps1 -Variants %vlang% -OnlyRoles %vrole% -Clip boot.ogg
pause
start "火山线路体检 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\loadtest\sweep_variants.ps1 -Variants %vlang% -OnlyRoles %vrole% -Clip boot.ogg & echo. & pause"
goto :menu

:pack
cls
echo ============================================================
echo   只烧一套资源包（不重编固件，约 1 分钟）
echo ============================================================
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\list-roles.ps1" > "%TEMP%\aitoy-roles.txt"
type "%TEMP%\aitoy-roles.txt"
echo   语言：zh / en / es   （英文包要配英文唤醒固件；跨语言请用第 1 项）
echo   烧完自动把云端绑定切到 ag^<角色^>_^<语言^>（缺这个智能体时只提示、不改绑定）
echo.
echo   [说明] 输括号外的英文词，例如 pumpkin_pillow = 万圣幽灵
echo.
:pack_role
set "role="
set /p role=角色（清单见上，如 beard。0=返回主菜单）: 
if "!role!"=="0" goto :menu
call :check_role "!role!"
if errorlevel 1 goto :pack_badrole
goto :pack_lang
:pack_badrole
echo.
echo   [提示] 角色名不对：!role!   请对照上面的清单重新输入（输 0 返回主菜单）
echo.
goto :pack_role
:pack_lang
set "lang="
set /p lang=语言（zh / en / es）: 
if "!lang!"=="0" goto :menu
call :check_lang "!lang!"
if errorlevel 1 goto :pack_badlang
goto :pack_go
:pack_badlang
echo.
echo   [提示] 语言只能是 zh / en / es，请重新输入（输 0 返回主菜单）
echo.
goto :pack_lang
:pack_go
echo.
echo   即将执行：flash-assets.bat %role% %lang%
echo.
pause
start "烧资源包 %role%-%lang% 看这个窗口" cmd /c "%HERE%flash-assets.bat %role% %lang% & echo. & pause"
goto :menu

:ports
cls
echo ============================================================
echo   端口体检 / 串口监视器
echo ============================================================
echo.
echo    1 = 端口体检（板子在不在、是否深睡）   check-com-port.ps1
echo    2 = 列出串口                          list-ports.ps1
echo    3 = 串口监视器（秒开、自动存日志）      tools\serial-monitor.ps1
echo    4 = 串口监视器 + 复位（看开机日志）     tools\serial-monitor.ps1 -Reset
echo    5 = IDF 监视器（慢，需工程目录）        monitor-idf55.bat
echo    6 = 释放串口（烧录报 run_serial_tool 失败时用）tools\free-serial-port.ps1
echo    7 = 对齐自检（本地身份/云端绑定/固件语言 三向核对） tools\check-alignment.ps1
echo    0 = 返回主菜单
echo.
set /p p=输入数字: 
if "%p%"=="1" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%check-com-port.ps1"
    echo.
    pause
)
if "%p%"=="2" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%list-ports.ps1"
    echo.
    pause
)
if "%p%"=="3" start "串口监视器" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\serial-monitor.ps1 & echo. & pause"
if "%p%"=="4" start "串口监视器(带复位)" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\serial-monitor.ps1 -Reset & echo. & pause"
if "%p%"=="5" start "IDF 监视器" cmd /c "%HERE%monitor-idf55.bat %HERE%esp-spot\example\xiaozhi_wakeword_up COM5"
if "%p%"=="6" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\free-serial-port.ps1"
    echo.
    pause
)
if "%p%"=="7" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\check-alignment.ps1"
    echo.
    pause
)
goto :menu

:check_role
rem  用法：call :check_role "角色名"  （通过 exit /b 0 / 不在清单 exit /b 1 / 格式不对 exit /b 2）
rem  清单文件 = 上面 list-roles.ps1 的输出，形如 santa(圣诞老人), child(圣诞小孩) ...
rem  判定用 findstr，注意两个坑：正则里的 [a-z] 不区分大小写、纯子串会放过 ar 这种半个名字，
rem  所以这里用「区分大小写的字面串 名字(」+「词边界 \<名字\>」两道卡。
set "ROLE_IN=%~1"
if "!ROLE_IN!"=="" exit /b 2
if not exist "%TEMP%\aitoy-roles.txt" goto :check_role_nolist
echo(!ROLE_IN!| findstr /c:"(" >nul
if not errorlevel 1 exit /b 2
findstr /c:"!ROLE_IN!(" "%TEMP%\aitoy-roles.txt" >nul
if errorlevel 1 exit /b 1
findstr /r /c:"\<!ROLE_IN!\>" "%TEMP%\aitoy-roles.txt" >nul
if errorlevel 1 exit /b 1
exit /b 0
:check_role_nolist
echo   [提示] 读不到角色清单（临时文件没写成）—— 这里先不拦，交给后面的脚本自己报错
exit /b 0

:check_lang
rem  用法：call :check_lang "zh/en/es"  （通过 exit /b 0 / 其它 exit /b 1）
set "LANG_IN=%~1"
if /i "!LANG_IN!"=="zh" exit /b 0
if /i "!LANG_IN!"=="en" exit /b 0
if /i "!LANG_IN!"=="es" exit /b 0
exit /b 1
