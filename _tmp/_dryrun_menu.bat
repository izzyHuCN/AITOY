@echo off
REM ===================================================================
REM  ESP-Spot 测试菜单（串口自动识别；显式端口优先）
REM
REM  2026-09-26 改版：把"135 套（45 角色 x 3 语）验收 / 音色一致性验证 / 音色矩阵同步 /
REM  服务器启动 / 资源包重建 / 交付件生成"都收进来当唯一入口。
REM  旧的第 9 项"圣诞人声"已下线（那套是旧 SAPI 音色，会听成"之前的音色"）。
REM
REM  编码约定：本文件必须 GBK + CRLF（cmd 按 GBK 读）；不要用 emoji（GBK 编不了），
REM  统一用 [OK] / [失败] / [提示] 这类标记。
REM
REM  2026-09-28 改版（只动**显示与输入映射**，内部数据/流程一个字没改）：
REM    1) 角色清单改成「一行一个 + 编号」：编号 = 组字母-产品号-变体号，a=圣诞组 / b=万圣组，
REM       同一基础角色共用产品号，例 a-1-1=santa、a-1-2=santa_r05、a-1-3=santa_r27。
REM       清单由 tools\list-roles.ps1 -Numbered 生成（编号表就在那个脚本里，以后加角色往表里补一行）。
REM    2) 角色输入「编号或英文名都认」：输 a-1-2 或 santa_r05 都指向同一个角色；
REM       编号由 :check_role 在清单里反查出 slug，后面的脚本收到的仍是原来的角色名。
REM    3) 第 6 项音色试听：默认把三轮（21 + 30 + 9 = 60 槽）顺序跑完，不再只跑 21 槽。
REM
REM  2026-09-28 追加：串口不再写死 —— 菜单抬头与所有"要烧录 / 要抓串口"的项都走
REM    tools\find-com-port.ps1（全项目唯一实现）当场识别，再把识别到的口传给下游
REM    （build-test.bat / flash-assets.bat / monitor-idf55.bat / prep-group.ps1 ...）。
REM    显式端口仍然优先：下游脚本的参数 / -Port 一给就不走自动识别。
REM    识别不到时**不猜**：只打中文提示 + 非零退出，绝不拿一个默认口去烧。
REM
REM  2026-09-28 追加第 15 项「玩偶触摸测试」：上壳前摸五个点用 —— 
REM    固件 build-test.bat（build-test\，中文唤醒 + 智控台 + 测试映射 IO13=hand / IO14=foot）
REM    资源包 santa-zh-assets.bin、云端绑定 ag_santa_zh，三项都复用现成脚本。
REM    测试映射是 Kconfig 开关 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING，默认关，四个生产变体不受影响。
REM ===================================================================
setlocal enabledelayedexpansion
title ESP-Spot 测试菜单
set HERE=%~dp0
cd /d "%HERE%"

REM 带参数启动 = 被主菜单 start 出来的子任务（不再进菜单）：见文件末尾的 :run_aud_voc
if /i "%~1"=="aud_voc_run" goto :run_aud_voc
if /i "%~1"=="shell_test_run" goto :run_shell_test

:menu
del "%TEMP%\aitoy-roles.txt" >nul 2>nul
call :detect_port_quiet
set "MENUPORT=未识别，板子没插或深睡：先跑第 13 项里的 1 号端口体检"
if defined AITOY_PORT set "MENUPORT=!AITOY_PORT! 自动识别"
cls
echo ============================================================
echo    ESP-Spot 测试菜单              （串口 !MENUPORT!）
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
echo    6. 音色试听：火山候选       （三轮 21+30+9 = 60 槽顺序跑，约 30~45 分钟）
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
echo   --- 上壳前玩偶测试 ---
echo   15. 玩偶触摸测试              （santa·zh + 测试映射固件：烧 build-test + 圣诞包 + 绑 ag_santa_zh）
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
if "%choice%"=="15" goto :shell_test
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
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\list-roles.ps1" -Numbered > "%TEMP%\aitoy-roles.txt"
type "%TEMP%\aitoy-roles.txt"
echo   语言：zh / en / es
echo   线路：1 = 自建（智控台 8002，火山音色，推荐）
echo         2 = 小智官方（仅演示：平台音色，不与本地同源）
echo         3 = 只出试听（不烧板子，只生成该角色-语言的火山候选试听包）
echo.
echo   [说明] 角色的输入两种都认：编号（a-1-2）或英文名（santa_r05）。
call :show_example
echo   [会做什么] 新窗口里依次：刷固件（若与当前不同）- 刷资源包 - 把设备绑到这个角色 - 打印体验卡
echo              体验卡按 1 唤醒 / 2 四个触摸点 / 3 音乐点(IO7) / 4 云端对话 走一遍
echo.
:prep_role
set "prole="
set /p prole=角色（编号或英文名，0=返回主菜单）: 
if "!prole!"=="0" goto :menu
call :check_role "!prole!"
if errorlevel 1 goto :prep_badrole
set "prole=!ROLE_KEY!"
echo   已选：!ROLE_KEY! = !ROLE_ZH!
goto :prep_lang
:prep_badrole
echo.
echo   [提示] 认不出这个角色/编号：!prole!   可输编号（形如 a-1-2）或英文名（形如 santa_r05）
echo          请对照上面的清单重新输入（输 0 返回主菜单）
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
call :detect_port
set "PARG="
if defined AITOY_PORT set "PARG=-Port !AITOY_PORT!"
echo.
echo   [提示] 马上会在"新窗口"里执行：
echo          prep-group.ps1 -Role %prole% -Lang %plang% -Line %PLINE% !PARG!
echo      串口：!AITOY_PDESC!（不传 -Port 时 prep-group.ps1 自己也会自动识别）
echo      若要换固件，那一步要 3~5 分钟（窗口里会说明；期间板子会自己重启一次，属正常）。
echo.
pause

echo [DRYRUN] start prep-group.ps1 -Role %prole% -Lang %plang% -Line %PLINE% !PARG!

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
echo   音色试听：火山（豆包）候选 —— 三轮顺序跑（共 60 槽）
echo ============================================================
echo.
echo   第 4 轮 21 槽：santa / child / bear / reindeer / duck / pumpkin_pillow / pumpkin_monster
echo                  产物 → C:\AITOY\音色试听4_火山
echo   第 5 轮 30 槽：elf / hat / snowman / rabbit / cookie / skeleton / tree / beard + 6 个重找槽
echo                  产物 → C:\AITOY\音色试听5_火山
echo   第 6 轮 9 槽：gnome（小矮人）/ mouse（老鼠）/ kangaroo（袋鼠）三个新角色
echo                  产物 → C:\AITOY\音色试听6_火山
echo.
echo   每槽位一条 mp3（候选依次连播），共 294 条候选，联网调火山 TTS，约 30~45 分钟。
echo   同一时刻只跑一轮：三轮共用同一个临时目录，并行会互相删中间文件。
echo   跑完请在三个目录的 README.md 里逐条听，把结果发我。
echo   [提示] 第 6 轮另起目录名（脚本默认目录是第 4 轮的，会撞）；以前手工跑的
echo          「音色试听10_新角色9槽_20260928」不动，内容与第 6 轮相同。
echo.
pause
start "音色试听 火山候选 看这个窗口" cmd /c "%HERE%ESP-Spot测试菜单.bat aud_voc_run"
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
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\list-roles.ps1" -Numbered > "%TEMP%\aitoy-roles.txt"
type "%TEMP%\aitoy-roles.txt"
echo   语言：zh / en / es
echo   跑一轮云端对话，报表里看 云端音色/首字ms/后期处理 三列。
echo   [说明] 角色的输入两种都认：编号（a-1-2）或英文名（santa_r05）。
call :show_example
echo.
:volc_role
set "vrole="
set /p vrole=角色（编号或英文名，0=返回主菜单）: 
if "!vrole!"=="0" goto :menu
call :check_role "!vrole!"
if errorlevel 1 goto :volc_badrole
set "vrole=!ROLE_KEY!"
echo   已选：!ROLE_KEY! = !ROLE_ZH!
goto :volc_lang
:volc_badrole
echo.
echo   [提示] 认不出这个角色/编号：!vrole!   可输编号（形如 a-1-2）或英文名（形如 santa_r05）
echo          请对照上面的清单重新输入（输 0 返回主菜单）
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
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\list-roles.ps1" -Numbered > "%TEMP%\aitoy-roles.txt"
type "%TEMP%\aitoy-roles.txt"
echo   语言：zh / en / es   （英文包要配英文唤醒固件；跨语言请用第 1 项）
echo   烧完自动把云端绑定切到 ag^<角色^>_^<语言^>（缺这个智能体时只提示、不改绑定）
echo.
echo   [说明] 角色的输入两种都认：编号（a-1-2）或英文名（santa_r05）。
call :show_example
echo.
:pack_role
set "role="
set /p role=角色（编号或英文名，0=返回主菜单）: 
if "!role!"=="0" goto :menu
call :check_role "!role!"
if errorlevel 1 goto :pack_badrole
set "role=!ROLE_KEY!"
echo   已选：!ROLE_KEY! = !ROLE_ZH!
goto :pack_lang
:pack_badrole
echo.
echo   [提示] 认不出这个角色/编号：!role!   可输编号（形如 a-1-2）或英文名（形如 santa_r05）
echo          请对照上面的清单重新输入（输 0 返回主菜单）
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
call :detect_port
set "PARG="
if defined AITOY_PORT set "PARG=!AITOY_PORT!"
echo.
echo   即将执行：flash-assets.bat %role% %lang% !PARG!
echo   串口：!AITOY_PDESC!
echo         不写端口时 flash-assets.bat 自己也会自动识别，并在板子深睡时等它出现。
echo.
pause
start "烧资源包 %role%-%lang% 看这个窗口" cmd /c "%HERE%flash-assets.bat %role% %lang% !PARG! & echo. & pause"
goto :menu

:shell_test
cls
call :detect_port
echo ============================================================
echo   玩偶触摸测试：santa·zh + 测试映射固件（上壳前摸五个点）
echo ============================================================
echo.
echo   这一项依次做四件事（串口：!AITOY_PDESC!）：
echo     1. 编译并烧 build-test\xiaozhi.bin —— 中文唤醒 + 智控台 + 触摸测试映射
echo          IO13 肚子点  -^> hand_1 / hand_2   ^(点一下换下一条^)
echo          IO14 脖子点  -^> foot_1 / foot_2   ^(点一下换下一条^)
echo          IO3 鼻子点 ^(短按/长按^) / IO9 帽子点 / IO7 音乐点 —— 与生产一致
echo     2. 烧 santa-zh-assets.bin 到资源分区（约 1 分钟）
echo     3. 把云端绑定切到 ag_santa_zh
echo     4. 打印身份卡（本地=圣诞老人·zh ｜ 云端=ag_santa_zh ｜ 唤醒词=sheng dan lao ren）
echo.
echo   [说明] 固件只在 build-test 目录里编，build / build-en / build-console /
echo          build-console-en 四个生产目录一个字节都不动；唤醒词与其他行为不变。
echo   [说明] 唤醒词 = sheng dan lao ren，与生产同一套；测试映射只换 IO13/IO14 播哪条。
echo.
echo   准备好了就回车开始（Ctrl+C 取消）。
pause
start "玩偶触摸测试 santa·zh 看这个窗口" cmd /c "%HERE%ESP-Spot测试菜单.bat shell_test_run"
goto :menu

:ports
cls
call :detect_port
echo ============================================================
echo   端口体检 / 串口监视器
echo ============================================================
echo.
echo   当前串口：!AITOY_PDESC!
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
set "SPARG="
if defined AITOY_PORT set "SPARG=-Port !AITOY_PORT!"
if "%p%"=="3" start "串口监视器" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\serial-monitor.ps1 !SPARG! & echo. & pause"
if "%p%"=="4" start "串口监视器(带复位)" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\serial-monitor.ps1 -Reset !SPARG! & echo. & pause"
if "%p%"=="5" start "IDF 监视器" cmd /c "%HERE%monitor-idf55.bat %HERE%esp-spot\example\xiaozhi_wakeword_up !AITOY_PORT!"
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
rem  用法：call :check_role "编号或英文名"   例：call :check_role "a-1-2"  或  "santa_r05"
rem  出参：ROLE_KEY = 清单里的 slug（后面的脚本只认它）、ROLE_ZH = 中文名
rem  返回：exit /b 0 通过 / 1 清单里没有 / 2 格式不对（两者调用方都当"重新输入"处理）
rem  清单文件 = list-roles.ps1 -Numbered 的输出，一行一个角色，形如
rem      a-1-2   santa_r05        圣诞老人·立式摆件      [SKU]
rem  所以这里是「首列反查」：编号和英文名都落在首列/第二列上，同一个 for /f 就能一起处理。
rem  先卡字符集：只放行 [A-Za-z0-9_-]（挡住括号、通配符、% 和 ! 这类会破坏 cmd 解析的字符）。
set "ROLE_IN=%~1"
set "ROLE_KEY="
set "ROLE_ZH="
if "!ROLE_IN!"=="" exit /b 2
echo(!ROLE_IN!| findstr /r /c:"^[A-Za-z0-9_-][A-Za-z0-9_-]*$" >nul
if errorlevel 1 exit /b 2
if not exist "%TEMP%\aitoy-roles.txt" goto :check_role_nolist
for /f "tokens=1,2,3" %%A in ('findstr /r /i /c:"^ *!ROLE_IN! " "%TEMP%\aitoy-roles.txt"') do (
    set "ROLE_KEY=%%B"
    set "ROLE_ZH=%%C"
)
if "!ROLE_KEY!"=="" exit /b 1
exit /b 0
:check_role_nolist
set "ROLE_KEY=!ROLE_IN!"
echo   [提示] 读不到角色清单（临时文件没写成）—— 这里先不拦，交给后面的脚本自己报错
exit /b 0

:show_example
rem  在角色提示上面打一行**从清单里现取**的示例（编号 = 英文名 = 中文名），
rem  这样示例永远跟着编号表走，不会和 list-roles.ps1 里的编号脱节。
set "EXLINE="
for /f "tokens=1,2,3" %%A in ('findstr /r /c:"^ *[ab]-[0-9]" "%TEMP%\aitoy-roles.txt"') do (
    if not defined EXLINE set "EXLINE=%%A = %%B（%%C）"
)
if defined EXLINE (
    echo   [输入] 编号或英文名都行，例：!EXLINE!
) else (
    echo   [输入] 编号（如 a-1-2）或英文名（如 santa_r05）都行
)
exit /b 0

:check_lang
rem  用法：call :check_lang "zh/en/es"  （通过 exit /b 0 / 其它 exit /b 1）
set "LANG_IN=%~1"
if /i "!LANG_IN!"=="zh" exit /b 0
if /i "!LANG_IN!"=="en" exit /b 0
if /i "!LANG_IN!"=="es" exit /b 0
exit /b 1

:detect_port
rem  识别要用的串口（全项目唯一实现在 tools\find-com-port.ps1）
rem   出参 AITOY_PORT  = 端口名；识别不到就是空 —— 这时调用方不要猜：
rem                       要么不带参数传给下游（下游自己会再认 / 等板子出现），要么提示后退出
rem   出参 AITOY_PDESC = 给人看的一句话（COM7 自动识别 / 未识别，板子没插或深睡...）
rem  find-com-port.ps1 的契约：stdout 只有一行端口名（找不到时一行都没有），
rem  中文提示走 stderr、退出码非 0 —— 所以这里只抓 stdout，抓不到就是没认出来
set "AITOY_PORT="
for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\find-com-port.ps1"`) do set "AITOY_PORT=%%p"
set "AITOY_PDESC=未识别，板子没插或深睡：先跑第 13 项里的 1 号端口体检"
if defined AITOY_PORT set "AITOY_PDESC=!AITOY_PORT! 自动识别"
exit /b 0

:detect_port_quiet
rem  给菜单抬头用：认不到时不往屏幕上甩中文提示（抬头自己会写未识别）
set "AITOY_PORT="
for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\find-com-port.ps1" 2^>nul`) do set "AITOY_PORT=%%p"
set "AITOY_PDESC=未识别，板子没插或深睡：先跑第 13 项里的 1 号端口体检"
if defined AITOY_PORT set "AITOY_PDESC=!AITOY_PORT! 自动识别"
exit /b 0

REM ==================================================================
REM  第 6 项的子任务（主菜单 start 出来的窗口）：
REM  三轮**顺序**跑 —— make-voice-audition-volc.ps1 一次只认一轮（-Round 4/5/6），
REM  而且三轮共用同一个临时目录 %TEMP%\aitoy-audition-volc，并行会互相删中间文件，
REM  所以这里串起来跑，一轮失败就停下来（不接着跑下一轮）。
REM  产物目录：第 4 轮默认 音色试听4_火山、第 5 轮默认 音色试听5_火山、
REM  第 6 轮显式给 音色试听6_火山（脚本对第 6 轮的默认目录是第 4 轮的，会撞）。
REM ==================================================================
:run_aud_voc
title 音色试听 火山候选（三轮：21+30+9 槽）
cls
echo ============================================================
echo   音色试听：火山（豆包）候选 —— 三轮顺序跑（共 60 槽）
echo ============================================================
echo.
echo   [1/3] 第 4 轮 21 槽：santa / child / bear / reindeer / duck / pumpkin_pillow / pumpkin_monster
echo         产物 → C:\AITOY\音色试听4_火山
echo   [2/3] 第 5 轮 30 槽：elf / hat / snowman / rabbit / cookie / skeleton / tree / beard + 6 个重找槽
echo         产物 → C:\AITOY\音色试听5_火山
echo   [3/3] 第 6 轮 9 槽：gnome（小矮人）/ mouse（老鼠）/ kangaroo（袋鼠）
echo         产物 → C:\AITOY\音色试听6_火山
echo.
echo   共 294 条候选，联网调火山 TTS，约 30~45 分钟；中途别关窗口。
echo   每轮跑完会打印 [1/3] 完成 这类提示；某一轮失败就停在那里（不接着跑下一轮）。
echo.
pause
echo.
echo ------------------------------------------------------------
echo   [1/3] 第 4 轮 21 槽 ... 开始（约 10 分钟）
echo ------------------------------------------------------------
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%doll-voice\make-voice-audition-volc.ps1" -Force
if errorlevel 1 (set "FAIL_ROUND=第 4 轮（21 槽）" & goto :aud_voc_fail)
echo.
echo   [1/3] 第 4 轮完成 → C:\AITOY\音色试听4_火山
echo.
echo ------------------------------------------------------------
echo   [2/3] 第 5 轮 30 槽 ... 开始（约 15~20 分钟）
echo ------------------------------------------------------------
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%doll-voice\make-voice-audition-volc.ps1" -Round 5 -Force
if errorlevel 1 (set "FAIL_ROUND=第 5 轮（30 槽）" & goto :aud_voc_fail)
echo.
echo   [2/3] 第 5 轮完成 → C:\AITOY\音色试听5_火山
echo.
echo ------------------------------------------------------------
echo   [3/3] 第 6 轮 9 槽 ... 开始（约 5~8 分钟）
echo ------------------------------------------------------------
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%doll-voice\make-voice-audition-volc.ps1" -Round 6 -Out "C:\AITOY\音色试听6_火山" -KeepCandidates -Force
if errorlevel 1 (set "FAIL_ROUND=第 6 轮（9 槽）" & goto :aud_voc_fail)
echo.
echo   [3/3] 第 6 轮完成 → C:\AITOY\音色试听6_火山
echo.
echo ============================================================
echo   [OK] 三轮都跑完了（21 + 30 + 9 = 60 槽）
echo ============================================================
echo   请按各目录 README.md 的说明逐条听，把结果发我。
echo.
start "" explorer "C:\AITOY\音色试听4_火山"
start "" explorer "C:\AITOY\音色试听5_火山"
start "" explorer "C:\AITOY\音色试听6_火山"
pause
exit /b 0

:aud_voc_fail
echo.
echo   [失败] !FAIL_ROUND! 没跑完 —— 原因看上面最后几行。
echo          常见原因：本机自建栈没起（菜单第 8 项）/ 拿不到火山 Key / 网络断 / 目录被占用。
echo          修好后重跑本项即可（会从头跑三轮，配方一个字没动）。
echo.
pause
exit /b 1

REM ==================================================================
REM  第 15 项的子任务（主菜单 start 出来的窗口）：
REM    1) build-test.bat flash <口> —— 编 + 烧测试映射固件（口由 :detect_port 给）
REM    2) flash-assets.bat santa zh <口> —— 写 santa-zh 资源包 + 云端绑定切到 ag_santa_zh
REM    3) tools\doll-identity.ps1 —— 打印身份卡（本地/云端/唤醒词，唯一真源 voices.json）
REM  三步全是现成脚本：本文件不自造 esptool 命令行，也不碰 erase-flash。
REM  端口：先 :detect_port 认一次；认不到就不传参数（下游自己会再认 / 等板子出现），
REM        绝不在这里编一个默认口传下去。
REM ==================================================================
:run_shell_test
title 玩偶触摸测试 santa·zh（build-test）
cls
call :detect_port
echo ============================================================
echo   玩偶触摸测试：santa·zh + 测试映射固件
echo ============================================================
echo.
echo   串口：!AITOY_PDESC!
echo.
echo ------------------------------------------------------------
echo   [1/4] 编译并烧测试固件 build-test\xiaozhi.bin
echo ------------------------------------------------------------
call "%HERE%_dryrun_buildtest.bat" flash !AITOY_PORT!
if errorlevel 1 goto :shell_test_fail
echo.
echo ------------------------------------------------------------
echo   [2/4] 烧资源包 santa-zh    [3/4] 云端绑定 ag_santa_zh
echo ------------------------------------------------------------
call "%HERE%_dryrun_flash.bat" santa zh !AITOY_PORT!
if errorlevel 1 goto :shell_test_fail
echo.
echo ------------------------------------------------------------
echo   [4/4] 身份卡
echo ------------------------------------------------------------
set "CARD="
for /f "usebackq tokens=1,* delims==" %%a in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\doll-identity.ps1" -DollRole santa -DollLang zh`) do (
    if /i "%%a"=="CARD" set "CARD=%%b"
)
if defined CARD echo   [OK] 身份卡：!CARD!
if not defined CARD echo   [提示] 读不到身份卡 —— 手工跑 tools\doll-identity.ps1 -DollRole santa -DollLang zh 看原因
echo   测试映射：hand=IO13 肚子点 ｜ foot=IO14 脖子点 ｜ nose=IO3 鼻子点^(短按/长按^) ｜ hat=IO9 帽子点 ｜ bgm=IO7 音乐点
echo   期望开机日志：TOUCH TEST MAPPING ^(belly pad IO13 -^> hand_1/hand_2, neck pad IO14 -^> foot_1/foot_2^)
echo   摸点顺序（唤醒词 sheng dan lao ren）：
echo     IO13 点两下 hand_1/hand_2 - IO14 点两下 foot_1/foot_2 - IO3 点一下 nose_1、长按 nose_long
echo     IO9 点一下 hat_1 - IO7 点一下音乐（bgm_1..3 随机）
echo.
echo   [OK] 四步都跑完了：固件=build-test，资源包=santa-zh，云端=ag_santa_zh
echo        接下来把板子塞进玩偶里，按上面的顺序摸五个点；
echo        串口日志里每摸一下会打一行 touch: hand N / touch: foot N。
pause
exit /b 0

:shell_test_fail
echo.
echo   [失败] 上面某一步没成功 —— 原因看那一步最后几行；修好后重跑第 15 项即可。
echo          常见原因：板子在深睡（敲一下板子 / 按 KEY / 拔插电池）、串口被监视器占着、串口不在。
echo          想单独重来某一步：build-test.bat flash [COMx] 或 flash-assets.bat santa zh [COMx]
echo          COMx 不写就自动识别；认不到就别猜，先跑第 13 项 -^> 1 端口体检。
pause
exit /b 1

