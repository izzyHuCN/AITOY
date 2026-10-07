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
REM
REM  2026-09-29 追加第 16 项「玩偶触摸测试·自动验收」：第 15 项烧完之后的那张验收单 ——
REM    实现在 tools\touch-test-verify.ps1（唯一一份；本文件只管：认端口 -> 开新窗口 -> 调它），
REM    它自己会 抓 25s 开机日志(判 A1) + 打印动作表并抓 90s + 逐条判 A0~A6 并打证据行
REM    + 写验收记录到 christmas-assets\touch-test-verify-日期时间.md + 失败给可能原因。
REM    本项**只读**：抓串口 / 读日志 / SELECT 数据库 —— 不烧录、不改绑定、不碰固件与素材。
REM    编号加在末尾（16），1~15 与 0 的编号一个没动。
REM
REM  2026-09-29 追加「旧测试板保护闸」（只影响第 15 项，编号一个没动）：
REM    用户那台旧测试板（d0:cf:13:31:64:4c，DB dev_d0cf1331644c / 绑 ag_santa_zh）要插回来
REM    继续测，**不许被烧**。第 15 项会把板子刷成测试固件 —— 刷了就是生产固件被覆盖。
REM    所以在第 15 项烧之前先认板子 MAC（%HERE%tools\find-board-mac.ps1，全项目唯一实现）：
REM      认出是受保护那块  -> 拒绝并说清怎么办（子任务退出码 5）
REM      认不出板子 MAC    -> 也拒绝，绝不猜是哪一块（子任务退出码 4）
REM    显式放行（用户点名才放行）：先 set AITOY_ALLOW_PROTECTED=1 再启动本菜单。
REM    第 16 项是**只读**验收，不查这道闸（旧板插着也该能跑第 16 项验收）。
REM
REM  2026-09-29 追加「档位约定 + 第 15 项选档」（编号 1~16 与 0 一个没动）：
REM    真机反馈：隔毛绒摸不动（偏钝）+ 摇晃太容易触发。于是有了 v2(0.035) / v2s(0.020)
REM    两档（都带摇晃降敏），以及一份**唯一**的档位表 C:\AITOY\tools\touch-levels.txt：
REM      第 15 项按它选档（回车默认 1=v1），选择写到 C:\AITOY\_tmp\touch-level.txt；
REM      第 15 项 4 号选项 = 自定义阈值：当场填一个数 -> 生成 sdkconfig.console-test-custom
REM        -> 编到 build-test-custom\（底子 = v1 那份，只换触摸阈值 + 档位标号）；
REM      第 16 项读那个文件 + 与串口日志里 touch sensitivity: threshold= 的**数值**比对
REM        （容差 0.001；自定义档没有档位号可比，所以按数值判），并把 motion desense
REM        那行抄进验收记录；两边一致才算过；
REM      第 14 项读数前把「本次档 + 各档阈值」打出来（避免看错列下结论）；
REM      tools\check-touch-levels.ps1 保证这四处 + sdkconfig + 读数固件永远一致。
REM    第 15 项现在烧的是 build-test-sens.bat v1|v2|v2s|base|custom（不再固定 build-test\）；
REM    那份 build-test\ 的 bin 是留着做对比的旧物，一个字都不动。
REM
REM  2026-09-29 晚追加 v1「微调档」（编号 1 ~ 16 与 0 仍然一个没动）：
REM    真机反馈：上次调得太猛 —— 触点太灵（0.035/0.020 一碰就亮）+ 摇晃太钝。
REM    所以 v1 每项只动一小步：触摸 0.06->0.05，摇晃 0.15g->0.20g / 40->50ms /
REM    60->55dps / 冷却 1s->1.5s / 峰值 1.8g->2.0g（shake 峰数与冷却不动），
REM    并成为第 15 项的默认档。档位表里 base 的编号从 1 挪到 5（1 让给 v1，4 给自定义）。
REM
REM  2026-09-29 深夜追加 v1b「定稿档」（编号仍是 1 ~ 16 与 0，一个没动）：
REM    真机定稿口径：触摸 v1 的 0.050 "恰到好处"（一个字不动）；摇晃 v1 "又太钝了"，
REM    要"比一开始只低一点" -> 每项只往原始值靠一点点（0.18g/45ms/58dps/1.9g/3 峰/
REM    700ms/1.2s）；音量拉到最大 -> 第 1 层播放音量 100（开机压过 NVS 旧值）。
REM    档位表编号 7，**第 15 项的默认档改成它**（回车即选 v1b，不再回车选 v1）；
REM    第 15 项现在还会把音量写进 _tmp\touch-level.txt（第 16 项只记录、不判 PASS/FAIL）；
REM    4 号"自定义阈值"的底子也从 v1 换成 v1b（所以自定义档自带 v1b 的摇晃值 + 音量 100）。
REM
REM  2026-09-30 追加「产品档」（编号 1 ~ 16 与 0 仍然一个没动）：
REM    同一块板（同一套四个触摸引脚 IO3/IO9/IO13/IO14）装进不同产品里，四个触点答的台词
REM    不一样（例：小熊 = 手/脚/肚子/头）。真源只有一份 C:\AITOY\tools\touch-profiles.txt：
REM      产品档 = 产品tag + 角色slug + 语言 + 档位tag + 四个引脚各自的触摸功能。
REM    第 15 项开头先选**产品档**（回车 = santa 定稿档，行为与现网 build-test-v1b 一致），
REM    选择写到 C:\AITOY\_tmp\touch-profile.txt，然后照这份产品档做：
REM      固件 build-test-profile.bat <产品tag> flash（走**真实映射**那条分支，不是老测试开关）
REM      资源包 flash-assets.bat <角色slug> <语言>、云端绑定 ag_<角色>_<语言>
REM    第 16 项从 _tmp\touch-profile.txt 读**期望映射**与角色/语言（A1b/A3 不再写死
REM    hand/foot），验收记录里写明 角色/语言/映射/档位/音量；阈值仍按 _tmp\touch-level.txt
REM    比**数值**（A1d，容差 0.001）。
REM    tools\check-profiles.ps1 保证 产品档表 <-> 生成器 <-> 档位表 <-> 角色表 四处一致。
REM  2026-10-07 追加第 17 项「一键烧录（自动识别板子）」（编号 1~16 与 0 一个没动）：
REM    背景：插不同的板子容易烧录失败 —— 手工挑产品档/挑角色容易选错，而且不知道手里是哪一块。
REM    真源：C:\AITOY\tools\board-registry.csv（机器可读台账：mac,role,lang,profile,agent_code,
REM      protected,board_name,status,note），人读的仍是 测试板台账.md；两边由 -Check 比对。
REM    实现在 tools\auto-flash.ps1（唯一一份）：认口 -> 读板子 MAC -> 查台账 -> 闸门 -> 调
REM      tools\loadtest\prep-group.ps1 走原来的四步（固件 / 资源包 / 云端绑定 / 实测确认）->
REM      只认四个 ASCII 哨兵判成败。**查不到就直接拒绝，绝不猜**；受保护板照样拒绝
REM      （要放行得显式写 -ForceUnprotected 或 set AITOY_ALLOW_PROTECTED=1）。
REM    退出码：0=烧成 / 2=认不到串口 / 3=MAC 没登记 / 4=受保护板 / 5=烧录过程失败 / 6=脚本异常。
REM    本项只负责"按台账把板子烧成它该有的样子"：不改台账、不碰 1~16 项的任何逻辑。
REM =======================================================================
setlocal enabledelayedexpansion
title ESP-Spot 测试菜单
set HERE=%~dp0
cd /d "%HERE%"

REM 带参数启动 = 被主菜单 start 出来的子任务（不再进菜单）：见文件末尾的 :run_aud_voc
if /i "%~1"=="aud_voc_run" goto :run_aud_voc
if /i "%~1"=="shell_test_run" goto :run_shell_test
if /i "%~1"=="touch_verify_run" goto :run_touch_verify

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
echo    3. 音色一致性验证           （150 套自动报表，约 10 分钟）
echo    4. 150 套交付验收            （逐套烧包+抓日志+自动核对，约 30 分钟）
echo    5. 只烧一套资源包           （约 1 分钟，不重编固件；烧完会自动把云端绑定切到对应智能体）
echo.
echo   --- 试听（火山音色 / BGM 音乐）---
echo    6. 音色试听：火山候选       （三轮 21+30+9 = 60 槽顺序跑，约 30~45 分钟）
echo    7. 音乐试听：BGM 候选       （打样曲目 + 来源与许可）
echo.
echo   --- 服务器 / 素材 ---
echo    8. 启动自建服务器           （Docker + 4 容器 + 健康检查）
echo    9. 重建 150 个资源包        （50 角色 x 3 语，含 BGM；改过台词/唤醒词/音乐后）
echo   10. 重建 150 套语音音频      （50 角色 x 3 语；火山音色；改过 voices.json 后，约 20 分钟）
echo   11. 生成交付音频包           （150 套 = 50 角色 x 3 语 + mp3 + zip）
echo   12. 音色矩阵：预览 / 同步     （改完 voices.json 后用）
echo.
echo   --- 工具 ---
echo   13. 端口体检 / 串口监视器
echo   14. 触摸读数                 （标定阈值用；会先标出本次档与各档阈值）
echo.
echo   --- 上壳前玩偶测试 ---
echo   15. 玩偶触摸测试              （先选产品档：回车=santa·zh，另有 bear_teddy 小熊；固件走真实映射 + 资源包 + 绑 ag_角色_语言；再选档 v1b定稿/v1/v2/v2s/基线/自定义）
echo   16. 玩偶触摸测试·自动验收      （一键抓开机+动作日志，自动判 A0~A6 并出验收记录）
echo   17. 一键烧录·自动认板          （插上板子就烧：认口/读 MAC/查台账/四步烧录；没登记的板直接拒绝）
echo   18. 打断优先级验收            （云端对话 > 触摸词 > BGM：抓 150 秒串口日志，按提示做 4 步手测；需先用第 15/17 项烧上 B4 固件）
echo   19. 灵敏度口径门禁            （只读核对：四个触点 v1b 0.050 / BGM 0.080 / 唤醒 0.18 / 上行 36dB / 云端 VAD；不插板也能跑）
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
if "%choice%"=="4" start "150 套交付验收" cmd /c "%HERE%doll-test-21.bat"
if "%choice%"=="5" goto :pack
if "%choice%"=="6" goto :aud_voc
if "%choice%"=="7" goto :aud_bgm
if "%choice%"=="8" start "启动自建服务器" cmd /c "cd /d %HERE%xiaozhi-server && docker compose -f docker-compose.full.yml up -d && docker compose -f docker-compose.full.yml ps & echo. & pause"
if "%choice%"=="9" start "重建资源包 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%doll-voice\build-all-packs.ps1 & echo. & pause"
if "%choice%"=="10" start "重建语音音频 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%doll-voice\regen-all-volc.ps1 & echo. & pause"
if "%choice%"=="11" start "生成交付音频包" cmd /c "%HERE%make-delivery-all.bat"
if "%choice%"=="12" goto :matrix
if "%choice%"=="13" goto :ports
if "%choice%"=="14" goto :touch_read
if "%choice%"=="15" goto :shell_test
if "%choice%"=="16" goto :touch_verify
if "%choice%"=="17" goto :auto_flash
if "%choice%"=="18" start "打断优先级验收" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\test-priority.ps1 & echo. & pause"
if "%choice%"=="19" start "灵敏度口径门禁" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\check-sensitivity.ps1 & echo. & pause"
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
echo    3 = 一致性预检（150 套，静态不接真机）
echo    0 = 返回主菜单
echo.
set /p m=输入数字: 
if "%m%"=="1" start "音色矩阵预览 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\loadtest\apply-voice-matrix.ps1 -WhatIf & echo. & pause"
if "%m%"=="2" start "音色矩阵同步 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\loadtest\apply-voice-matrix.ps1 & echo. & pause"
if "%m%"=="3" start "一致性预检 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\check-consistency.ps1 & if errorlevel 2 (echo. & echo [提示] 本机自建栈没起：先跑菜单第 8 项) else if errorlevel 1 (echo. & echo [失败] 有槽位不一致 —— 看上面的清单与报表) else (echo. & echo [OK] 150 套全部一致) & pause"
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
echo   [产品档] 产品角色（如 skeleton_r31 / broom_r35）会走 tools\touch-profiles.txt 的四触点映射：
echo            自建线会编/烧对应的产品档固件（build-test-profile.bat，zh/en/es 都有，首次约 3~5 分钟）；
echo            英文/西语走 build-en-^<产品tag^>（只换 4 个 SR 语言键；四触点/阈值/音量/音乐点一字不动）；
echo            没有产品档行的角色 = 通用固件（四触点=生产映射：IO3=鼻子 / IO9=帽子 / IO13=肚子 / IO14=脖子）。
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

start "准备一组 %prole%-%plang% 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\loadtest\prep-group.ps1 -Role %prole% -Lang %plang% -Line %PLINE% !PARG! & echo. & echo [提示] 按任意键关闭本窗口 & pause"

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
echo   玩偶触摸测试：按产品档烧固件+资源包+云端绑定（上壳前摸五个点）
echo ============================================================
echo.
echo   这一项依次做五件事（第 0 步先选**产品档**、再选档；串口：!AITOY_PDESC!）：
echo     0a. 选产品档（回车 = santa 定稿档；表 = tools\touch-profiles.txt 唯一真源）：
echo         每一行 = 一款产品：产品tag / 角色 / 语言 / 档位 / 四个引脚答什么（例：小熊=
echo         IO3 肚子 / IO9 头 / IO13 手 / IO14 脚）。选中的档写到 _tmp\touch-profile.txt，
echo         下面第 1~4 步（固件/资源包/绑定/身份卡）全部照它来；第 16 项按它验收。
echo         回车 = santa（圣诞老人·立式摆件，四个触点 = belly/hat/hand/foot，另加灯环 12 颗 @IO45）；不自动睡（开机后一直待命，省电用电池上的物理开关断电）。
echo     0b. 选档（回车 = 7 = v1b 定稿档）：
echo              7 = v1b 定稿：触摸 0.050（= v1，真机"恰到好处"，不动）+ 摇晃只比原始
echo                  低一点点（0.18g/45ms/58dps/1.9g/3 峰/700ms/1.2s）+ 播放音量 100
echo              1 = v1 0.050（上一版，摇晃偏钝）｜ 2 = v2 0.035（偏猛）｜ 3 = v2s 0.020
echo              5 = base 基线 0.060 ｜ 4 = 自定义阈值（当场填 0.005~0.060 的小数）
echo              6 = loud：触摸/摇晃与 v1 一模一样（阈值 0.050），只把**第 1 层播放音量**
echo                  从默认 70 拉到 100（开机压过 NVS 旧值）—— v1b 已经含了音量 100，
echo                  这一档留着只作对照。想更响只有这一条路（第 1 层 0~100）；
echo                  第 2 层（codec/功放模拟基准）与第 3 层（音频文件自身的 -18 LUFS）
echo                  一个字都没动，见下面的三条说明。
echo        档位表来自 tools\touch-levels.txt（唯一真源），选择写到 _tmp\touch-level.txt
echo     1. 编译并烧**产品档**固件（build-test-profile.bat ^<产品tag^> flash）—— 中文唤醒 +
echo        智控台 + **真实映射**（开机会打 touch pads ready (profile): IO3=... )
echo        触点答哪几条 clip 由产品档那一行说了算；santa 档 = IO13 手点 hand_1/2、
echo        IO14 脚点 foot_1/2、IO3 肚子点 belly_1..4、IO9 帽子点 hat_1（+ 灯环 12 颗 @IO45）
echo        （例：熊档 = IO3 肚子 belly_1..4 / IO9 头 head_1..2 / IO13 手 hand_1..2 / IO14 脚 foot_1..2）
echo     2. 烧 ^<角色^>-^<语言^>-assets.bin 到资源分区（约 1 分钟）
echo     3. 把云端绑定切到 ag_^<角色^>_^<语言^>
echo     4. 打印身份卡（本地 / 云端 / 唤醒词，全部来自产品档 + voices.json）
echo.
echo   [说明] v1b（定稿）= 触摸用 v1 的 0.050 + 摇晃"比一开始只低一点点" + 播放音量 100；
echo          v1 = 只比基线低一小步（0.06 -^> 0.05）+ 摇晃轻微降敏（0.15g -^> 0.20g ...）；
echo          v2/v2s 是上次调得太猛的那两份（0.035 / 0.020 + 成倍降敏），留作对照。
echo          选 4 自定义：当场填阈值，摇晃/音量沿用 v1b 那份 —— 只差一个变量，A/B 才比得清。
echo   [音量] 三层音量旋钮，本项只管第 1 层（0~100 那个数；v1b/loud/自定义 = 100 拉满）：
echo            第 1 层 = 播放音量电平（NVS audio/output_volume，开机日志 "audio volume:"）
echo            第 2 层 = codec/功放模拟基准（ES8311 pa 5.0V / dac 3.3V -^> -3.6dB 固定增益）
echo            第 3 层 = 音频文件自身的响度（-18 LUFS，doll-voice 那边，别单改）
echo   [说明] 每个档位编到自己的目录（build-test-v1b / -v1 / -v2 / -v2s / -v0 / -custom / -loud），
echo          四个生产目录 build / build-en / build-console / build-console-en 一个字节都不动。
echo   [说明] 唤醒词 = sheng dan lao ren，与生产同一套；测试映射只换 IO13/IO14 播哪条。
echo.
echo.
call :profile_pick
if errorlevel 1 goto :menu
call :level_pick
if errorlevel 1 goto :menu
call :gate_protected_mac
set "GATERC=%errorlevel%"
if "%GATERC%"=="5" goto :shell_test_gate_back
if "%GATERC%"=="4" goto :shell_test_gate_back
echo   准备好了就回车开始（Ctrl+C 取消）。
pause
start "玩偶触摸测试（按产品档）看这个窗口" cmd /c "%HERE%ESP-Spot测试菜单.bat shell_test_run"
goto :menu

:shell_test_gate_back
echo.
echo   [提示] 没开新窗口、没烧任何东西 —— 原因与下一步见上面那几行。
echo.
pause
goto :menu

REM ==================================================================
REM  第 16 项「玩偶触摸测试·自动验收」的界面（只负责说清楚 + 开新窗口）
REM  真正的判据全在 tools\touch-test-verify.ps1 里；本文件不抄判据、不碰串口。
REM ==================================================================
:touch_verify
cls
call :detect_port
echo ============================================================
echo   玩偶触摸测试·自动验收（第 15 项烧完之后的那张验收单）
echo ============================================================
echo.
echo   串口：!AITOY_PDESC!
echo.
call :level_load
if defined LVTAG (
    call :level_volume
    echo   本次档位（第 15 项记录）：!LVTAG!  阈值 !LVTH!  sens level !LVSENS!
    echo   本次音量（第 15 项记录）：!LVVOL! / 100（第 1 层；pin=!LVVOLPIN!。只记录、不参与 PASS/FAIL）
) else (
    call :level_row v1b
    call :level_volume
    echo   本次档位：第 15 项还没记录（没有 _tmp\touch-level.txt）—— 验收脚本按默认 v1b 判定。
    echo             默认 v1b 的音量：!LVVOL! / 100（第 1 层）
)
call :profile_load
if defined PVTAG (
    call :profile_map
    echo   本次产品档（第 15 项记录）：!PVTAG!   角色 !PVROLE! / 语言 !PVLANG!
    echo   期望映射（验收脚本按它判 A1b/A3）：!PVMAP!
) else (
    echo   本次产品档：第 15 项还没记录（没有 _tmp\touch-profile.txt）—— 验收脚本按 santa 产品档判。
)
echo   验收脚本会把上面这个**阈值数值**与串口日志里 touch sensitivity: threshold= 的数值比对
echo   （容差 0.001；自定义档没有档位号可比，所以按数值判），并把 motion desense 与
echo   audio volume（第 1 层播放音量 0~100 的实测值）那两行抄进记录（A1d，只记录、不参与 PASS/FAIL）。
echo.
echo   本项依次做（全程约 3 分钟，其中要你动手约 90 秒）：
echo     1. 认串口（认不到就停下来说清怎么办，绝不猜口）
echo     1.5 判阈值（A1d）：串口日志里 touch sensitivity: threshold= 的数值 = 上面记录的阈值（容差 0.001）
echo     2. 抓 25 秒开机日志（会复位板子）：判资源包 16/16 clips + 3 bgm，
echo        并要求见到**产品档那一行**（touch pads ready ^(profile^): IO3=... ...）；四触点正好=老映射(nose/hat/hand/foot)的档才另认那两行
echo     3. 打印动作表，然后开 90 秒抓取窗口（这段时间请你摸板子 / 说话）
echo     4. 逐条判 PASS / FAIL / 未观察到，每条都打原始日志行当证据；
echo        同时查同时间窗的 docker logs（判云端对话，以及本地台词有没有漏成 ASR）
echo     5. 验收记录写到 C:\AITOY\christmas-assets\touch-test-verify-日期时间.md
echo.
echo   [动作表] 90 秒里按顺序做（每条约 5 秒）：
if defined PVTAG (
echo     （四个触点按**上面的产品档**来 —— 不同产品答的台词不一样；
echo       本档 !PVTAG! = IO13 !PVIO13! / IO14 !PVIO14! / IO3 !PVIO3! / IO9 !PVIO9!）
echo     1 说唤醒词（角色 !PVROLE!，唤醒词见身份卡）   2 IO13 摸两下 -^> !PVIO13!
echo     3 IO14 摸两下 -^> !PVIO14!          4 IO3 短按 + 长按 -^> !PVIO3!
echo     5 IO9 摸一下 -^> !PVIO9!            6 IO7 音乐点 摸一下（bgm_1..3 随机）
echo     7 摇一摇（现在会唤醒：IMU push/shake -^> 上行）   8 唤醒后说一句话（角色 !PVROLE!）
) else (
echo     （本项还没记录产品档 —— 按 santa 档的动作表；第 15 项选完产品档后这里会换成那一档）
echo       santa 档 = IO13 手 hand / IO14 脚 foot / IO3 肚子 belly / IO9 帽子 hat）
echo     1 说唤醒词（santa 档 =「圣诞老人」）   2 IO13 摸两下
echo     3 IO14 摸两下              4 IO3 短按 + 长按
echo     5 IO9 摸一下               6 IO7 音乐点 摸一下
echo     7 摇一摇                   8 唤醒后说一句话（santa 档 =「讲个圣诞故事」）
)
echo.
echo   注意：本批产品档第 13 列 sleep=off（**不自动睡**，开机后一直待命）—— 不会自己睡。
echo         若将来某档写了秒数（如 120）：静置到点会睡（串口静默、灯灭），摇/敲/按 KEY 叫醒
echo         （唤醒词在深睡中叫不醒）后再继续验收。
echo   [说明] 本项只读：不烧录、不改绑定、不碰固件与素材。
echo          固件 / 资源包 / 云端绑定要先由第 15 项烧好，本项只负责验。
echo          没做到的条目会写「未观察到」（不算失败）——照动作表重做一遍再跑本项。
echo.
echo   准备好了就回车开始（Ctrl+C 取消）。
pause
start "玩偶触摸测试 自动验收 看这个窗口" cmd /c "%HERE%ESP-Spot测试菜单.bat touch_verify_run"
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

REM ==================================================================
REM  旧测试板保护闸（第 15 项烧之前用；第 13/16 项等只读项不查）
REM   受保护 = 用户那台旧测试板 d0:cf:13:31:64:4c：他要插回来继续测，
REM   烧测试固件会把它的生产固件覆盖掉 —— 所以烧之前先认板子 MAC。
REM   出参（exit /b）：0 = 可以继续；5 = 这块就是受保护的那块（拒绝）；4 = 认不出板子
REM   认板子的实现只走一处：tools\find-board-mac.ps1（stdout 只有一行 MAC；
REM   认不到时它一个字都不输出 + 非零退出，所以这里为空 = 拒绝，绝不猜）。
REM   要显式放行（用户点名）：先 set AITOY_ALLOW_PROTECTED=1 再启动本菜单。
REM ==================================================================
:gate_protected_mac
set "PROTECTED_MAC=d0:cf:13:31:64:4c"
set "GATE_MAC="
for /f "usebackq tokens=*" %%m in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\find-board-mac.ps1"`) do set "GATE_MAC=%%m"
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
set "ALLOWFLAG=!AITOY_ALLOW_PROTECTED!"
if defined AITOY_ALLOW_PROTECTED set "ALLOWFLAG=!AITOY_ALLOW_PROTECTED: =!"
if /i "!ALLOWFLAG!"=="1" (
    echo   [提示] AITOY_ALLOW_PROTECTED=1：按你的要求动受保护的那块旧测试板 !PROTECTED_MAC!
    exit /b 0
)
echo.
echo   [拒绝] 当前插着的是你的**旧测试板**（!PROTECTED_MAC!）—— 按你的要求不烧、不改。
echo          这块是你插回来继续测的那台；第 15 项会把它刷成测试固件（覆盖生产固件）。
echo          要测别的板子：拔掉它，插上要测的那块，重跑第 15 项。
echo          确实要动它：先 set "AITOY_ALLOW_PROTECTED=1" 再启动本菜单（带引号写，显式点名才放行）。
exit /b 5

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
REM  产品档约定（2026-09-30）：真源只有一份 C:\AITOY\tools\touch-profiles.txt
REM    第 15 项 -> :profile_pick（打印真源表 + 选产品档 + 写 _tmp\touch-profile.txt）
REM    第 15 项子任务 / 第 16 项读它 -> :profile_load；:profile_row <tag> 按 tag 取一行
REM    保证一致的是 tools\check-profiles.ps1（改产品档后跑它，不一致会响）
REM  本文件不抄产品档表：哪款产品答哪四个功能只住在 touch-profiles.txt 里。
REM ==================================================================
:profile_row
rem  按产品 tag（如 bear_teddy）从真源取一行 -> PV* 变量。
rem  找不到 / 文件不在 -> PV* 全空（调用方自己决定，绝不猜一个默认档）。
set "PVTAG="
set "PVROLE="
set "PVLANG="
set "PVLEVEL="
set "PVIO3="
set "PVIO9="
set "PVIO13="
set "PVIO14="
set "PVIO14X="
if not exist "%HERE%tools\touch-profiles.txt" exit /b 0
for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /v /b /c:"#" "%HERE%tools\touch-profiles.txt"`) do (
    if not "%%a"=="product_tag" (
        if /i "%%a"=="%~1" (
            set "PVTAG=%%a"
            set "PVROLE=%%b"
            set "PVLANG=%%c"
            set "PVLEVEL=%%d"
            set "PVIO3=%%e"
            set "PVIO9=%%f"
            set "PVIO13=%%g"
            set "PVIO14X=%%h"
        )
    )
)
rem  第 8 列后面还跟着第 9 列备注，cmd 的最后一个 token 会把余下的都吞进来，再按 | 切一刀。
set "PVIO14="
for /f "tokens=1 delims=|" %%z in ("!PVIO14X!") do set "PVIO14=%%z"
set "PVIO14X="
exit /b 0

:profile_load
rem  读 C:\AITOY\_tmp\touch-profile.txt（第 15 项写的本次产品档）-> PV* 变量
rem  文件不在 / 读不到 -> PV* 全空（调用方自己决定；那条路会退回默认 santa 档）
set "PVTAG="
set "PVROLE="
set "PVLANG="
set "PVLEVEL="
set "PVIO3="
set "PVIO9="
set "PVIO13="
set "PVIO14="
set "PVMAP="
if not exist "C:\AITOY\_tmp\touch-profile.txt" exit /b 0
for /f "usebackq tokens=1,* delims==" %%a in ("C:\AITOY\_tmp\touch-profile.txt") do (
    if /i "%%a"=="product_tag" set "PVTAG=%%b"
    if /i "%%a"=="role" set "PVROLE=%%b"
    if /i "%%a"=="lang" set "PVLANG=%%b"
    if /i "%%a"=="level_tag" set "PVLEVEL=%%b"
    if /i "%%a"=="io3" set "PVIO3=%%b"
    if /i "%%a"=="io9" set "PVIO9=%%b"
    if /i "%%a"=="io13" set "PVIO13=%%b"
    if /i "%%a"=="io14" set "PVIO14=%%b"
    if /i "%%a"=="map" set "PVMAP=%%b"
)
exit /b 0

:pincnt
rem  功能名 -> 轮播条数（与 main\Kconfig.projbuild + config.h 的 DOLL_PAD_FN_CNT_* 一一对应；
rem  nose 的 2 = 短按 nose_1.ogg + 长按 nose_long.ogg）。出参 = %2。
set "PC=0"
if /i "%~1"=="hand" set "PC=2"
if /i "%~1"=="foot" set "PC=2"
if /i "%~1"=="belly" set "PC=4"
if /i "%~1"=="head" set "PC=2"
if /i "%~1"=="nose" set "PC=2"
if /i "%~1"=="hat" set "PC=1"
if /i "%~1"=="neck" set "PC=1"
if /i "%~1"=="off" set "PC=0"
set "%~2=%PC%"
exit /b 0

:profile_map
rem  按 PV* 拼出**期望映射**那一行（与 build-test-profile.bat / config.h 同一句格式）-> PVMAP
set "PVMAP="
if not defined PVTAG exit /b 0
call :pincnt "!PVIO3!" PC3
call :pincnt "!PVIO9!" PC9
call :pincnt "!PVIO13!" PC13
call :pincnt "!PVIO14!" PC14
set "PVMAP=touch pads ready (profile): IO3=!PVIO3!(!PC3!) IO9=!PVIO9!(!PC9!) IO13=!PVIO13!(!PC13!) IO14=!PVIO14!(!PC14!)"
exit /b 0

:profile_pick
rem  第 15 项的选产品档：打印真源表 -> set /p -> 落盘 _tmp\touch-profile.txt。
rem  回车 = santa（定稿档：四个触点与现网 build-test-v1b 完全一致）；认不得的 tag -> 提示后按 santa。
rem  选完顺便把该产品档的档位（level_tag）在档位表里查一次，供 :level_pick / :level_applyprofile 用。
set "PVFILE=C:\AITOY\_tmp\touch-profile.txt"
if not exist "%HERE%tools\touch-profiles.txt" (
    echo   [失败] 产品档真源不在：%HERE%tools\touch-profiles.txt —— 修好它再跑第 15 项。
    exit /b 1
)
echo ------------------------------------------------------------
echo   选产品档（回车 = santa 圣诞老人·定稿档；表 = tools\touch-profiles.txt 唯一真源）
echo ------------------------------------------------------------
for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /v /b /c:"#" "%HERE%tools\touch-profiles.txt"`) do (
    if not "%%a"=="product_tag" echo     %%a   角色 %%b / 语言 %%c / 档位 %%d / IO3=%%e IO9=%%f IO13=%%g
)
set "PVTAGIN="
set /p PVTAGIN=请输入产品档名后回车（直接回车=santa 定稿档）: 
if not defined PVTAGIN set "PVTAGIN=santa"
call :profile_row "!PVTAGIN!"
if not defined PVTAG (
    echo   [提示] "!PVTAGIN!" 不在产品档表里 —— 按默认 santa 处理。
    call :profile_row santa
)
if not defined PVTAG (
    echo   [失败] 产品档表读不到 / 默认 santa 也取不到 —— 修好 tools\touch-profiles.txt 再跑第 15 项。
    exit /b 1
)
call :level_row "!PVLEVEL!"
if not defined LVTAG (
    echo   [失败] 产品档 !PVTAG! 引用的档位 "!PVLEVEL!" 在 tools\touch-levels.txt 里找不到 —— 先修产品档那一行。
    exit /b 1
)
set "PVDEFSEL=!LVSEL!"
call :profile_map
echo   本次产品档：!PVTAG!   角色 !PVROLE! / 语言 !PVLANG!   档位 !PVLEVEL!
echo   四个触点（功能名，真的答哪几条 clip 由开机日志定）：IO3=!PVIO3!  IO9=!PVIO9!  IO13=!PVIO13!  IO14=!PVIO14!
echo   期望映射：!PVMAP!
if not exist "C:\AITOY\_tmp\" mkdir "C:\AITOY\_tmp" >nul 2>nul
> "!PVFILE!" echo # written by ESP-Spot test menu item 15 - the product profile in use. ASCII only.
>>"!PVFILE!" echo product_tag=!PVTAG!
>>"!PVFILE!" echo role=!PVROLE!
>>"!PVFILE!" echo lang=!PVLANG!
>>"!PVFILE!" echo level_tag=!PVLEVEL!
>>"!PVFILE!" echo io3=!PVIO3!
>>"!PVFILE!" echo io9=!PVIO9!
>>"!PVFILE!" echo io13=!PVIO13!
>>"!PVFILE!" echo io14=!PVIO14!
>>"!PVFILE!" echo map=!PVMAP!
for /f "usebackq tokens=*" %%t in (`powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-dd HH:mm:ss'"`) do >>"!PVFILE!" echo when=%%t
echo   产品档已记录：!PVFILE!（第 16 项按它读**期望映射**与角色/语言）
exit /b 0

:level_applyprofile
rem  产品档的档位 > 刚选的档位：第 15 项烧的是**产品档固件**，档位住在产品档那一行里。
rem  例外：产品档的四个触点正好是 nose/hat/hand/foot（= 老**测试映射**）时，老测试映射固件
rem  （build-test-sens.bat <档>）的那套映射与它**逐字相同**，所以那条老路照旧可用（档位 A/B 不丢）。
rem  2026-10-03：判定从"标签 == santa"改成**按四触点**（santa 档改 belly 后不再等于老映射，
rem  按标签放行会错放 —— 与下面 :profile_allows_custom 同一套写法）。
if not defined PVLEVEL exit /b 0
if /i "!LVTAG!"=="!PVLEVEL!" exit /b 0
if /i "!PVIO3!"=="nose" if /i "!PVIO9!"=="hat" if /i "!PVIO13!"=="hand" if /i "!PVIO14!"=="foot" exit /b 0
echo   [提示] 产品档 !PVTAG! 的档位真源是 !PVLEVEL!（见 tools\touch-profiles.txt），刚选的是 !LVTAG!。
echo          本项按**产品档**的 !PVLEVEL! 编（要换档位就改产品档那一行，改完跑 tools\check-profiles.ps1）。
call :level_row "!PVLEVEL!"
if not defined LVTAG (
    echo   [失败] 产品档 !PVTAG! 引用的档位 "!PVLEVEL!" 在 tools\touch-levels.txt 里找不到 —— 先修那一行。
    exit /b 1
)
exit /b 0

:profile_allows_custom
rem  4 号"自定义阈值"走的是 build-test-sens.bat（= 老**测试映射**固件：IO3=nose IO9=hat
rem  IO13=hand IO14=foot）。只有产品档的四个触点与它逐字相同时，这个选项才验得对。
if not defined PVTAG exit /b 0
if /i "!PVIO3!"=="nose" if /i "!PVIO9!"=="hat" if /i "!PVIO13!"=="hand" if /i "!PVIO14!"=="foot" exit /b 0
exit /b 1

REM ==================================================================
REM  档位约定（2026-09-29）：真源只有一份 C:\AITOY\tools\touch-levels.txt
REM    第 15 项 -> :level_pick（打印真源表 + 选档 + 写 _tmp\touch-level.txt）
REM    第 15/16/14 项读它 -> :level_load（读 _tmp\touch-level.txt）/ :level_row <tag>
REM    保证一致的是 tools\check-touch-levels.ps1（改档位后跑它，不一致会响）
REM  本文件不抄档位表：档位那几个数只住在 touch-levels.txt 里。
REM ==================================================================
:level_row
rem  按 tag（例如 v2）或按编号（例如 2）从真源取一行 -> LV* 变量
rem  找不到就 LV* 全空（调用方自己决定怎么办，绝不猜一个默认档）
set "LVSEL="
set "LVTAG="
set "LVTH="
set "LVTX="
set "LVSENS="
set "LVDIR="
set "LVSDK="
set "LVTITLE="
set "LVVOL="
set "LVVOLPIN="
set "LVVOLWHY="
if not exist "%HERE%tools\touch-levels.txt" exit /b 0
for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /r "^[0-9]" "%HERE%tools\touch-levels.txt"`) do (
    set "LVMATCH="
    if "%%a"=="%~1" set "LVMATCH=1"
    if /i "%%b"=="%~1" set "LVMATCH=1"
    if defined LVMATCH (
        set "LVSEL=%%a"
        set "LVTAG=%%b"
        set "LVTH=%%c"
        set "LVTX=%%d"
        set "LVSENS=%%e"
        set "LVDIR=%%f"
        set "LVSDK=%%g"
        set "LVTITLE=%%h"
    )
)
exit /b 0

:level_load
rem  读 C:\AITOY\_tmp\touch-level.txt（第 15 项写的本次档位）-> LV* 变量
rem  文件不在 / 读不到 -> LV* 全空（调用方自己决定；第 15/16/14 项那条路会退回默认 v1）
set "LVSEL="
set "LVTAG="
set "LVTH="
set "LVTX="
set "LVSENS="
set "LVDIR="
set "LVSDK="
set "LVTITLE="
set "LVVOL="
set "LVVOLPIN="
set "LVVOLWHY="
if not exist "C:\AITOY\_tmp\touch-level.txt" exit /b 0
for /f "usebackq tokens=1,* delims==" %%a in ("C:\AITOY\_tmp\touch-level.txt") do (
    if /i "%%a"=="sel" set "LVSEL=%%b"
    if /i "%%a"=="tag" set "LVTAG=%%b"
    if /i "%%a"=="threshold" set "LVTH=%%b"
    if /i "%%a"=="threshold_text" set "LVTX=%%b"
    if /i "%%a"=="sens_level" set "LVSENS=%%b"
    if /i "%%a"=="builddir" set "LVDIR=%%b"
    if /i "%%a"=="sdkconfig" set "LVSDK=%%b"
    if /i "%%a"=="title" set "LVTITLE=%%b"
    if /i "%%a"=="volume" set "LVVOL=%%b"
    if /i "%%a"=="volume_pin" set "LVVOLPIN=%%b"
)
exit /b 0

:level_volume
rem  取"这一档的**播放音量**"（三层音量里的第 1 层，0~100 那个数）。
rem  读的就是它那份 sdkconfig —— 真正被编进固件的是那个文件：
rem    CONFIG_ESP_SPOT_OUTPUT_VOLUME=NN  -> LVVOL=NN
rem    没有这个符号                      -> LVVOL=70（config.h 的 fallback = 生产现值）
rem    CONFIG_ESP_SPOT_OUTPUT_VOLUME_PIN=y -> LVVOLPIN=1（开机压过 NVS 旧值）
rem  档位表的字段固定是 8 个，音量不进表；本子程序与 build-test-sens.bat 该档的
rem  set VOLUME= 由 tools\check-touch-levels.ps1 逐档对账（"拉满档其实没拉满"要拦住）。
set "LVVOL="
set "LVVOLPIN="
set "LVVOLWHY="
if not defined LVSDK exit /b 0
set "LVVOLFILE=%HERE%esp-spot\example\xiaozhi_wakeword_up\!LVSDK!"
if not exist "!LVVOLFILE!" (
    set "LVVOLWHY=该档的 sdkconfig 不在：!LVVOLFILE!"
    exit /b 0
)
set "LVVOL=70"
for /f "usebackq tokens=1,* delims==" %%a in (`findstr /b /c:"CONFIG_ESP_SPOT_OUTPUT_VOLUME=" "!LVVOLFILE!"`) do set "LVVOL=%%b"
set "LVVOLPIN=0"
findstr /b /c:"CONFIG_ESP_SPOT_OUTPUT_VOLUME_PIN=y" "!LVVOLFILE!" >nul 2>nul
if not errorlevel 1 set "LVVOLPIN=1"
exit /b 0

:level_pick
rem  第 15 项的选档：打印真源表 -> set /p -> 落盘 _tmp\touch-level.txt
rem  1/2/3/5/6/7 = 真源表里的档（7 = v1b 定稿档）；4 = 自定义阈值（当场填数 ->
rem  生成 sdkconfig.console-test-custom）。表里没有的编号 -> 提示后按默认 7 = v1b
rem  （默认档只在这里写一次）。选完顺便把该档的**播放音量**（第 1 层）也读出来、
rem  一起写进 _tmp\touch-level.txt —— 第 16 项验收记录要用它（只记录、不判 PASS/FAIL）。
set "LVFILE=C:\AITOY\_tmp\touch-level.txt"
set "CUSTOMBASE=%HERE%esp-spot\example\xiaozhi_wakeword_up\sdkconfig.console-test-v1b"
set "CUSTOMSDK=%HERE%esp-spot\example\xiaozhi_wakeword_up\sdkconfig.console-test-custom"
echo ------------------------------------------------------------
echo   选档（回车 = 7 = v1b 定稿档，本次真机定稿；表 = tools\touch-levels.txt 唯一真源）
echo ------------------------------------------------------------
for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /r "^[0-9]" "%HERE%tools\touch-levels.txt"`) do echo     %%a 号  %%b   阈值 %%c   sens level %%e   产物 %%f\
echo     4 = 自定义阈值（输入 0.030~0.060 之间的小数，例如 0.05）
set /p LVSEL=请输入档位编号后回车（7/1/2/3/5/6，4=自定义，直接回车=7=v1b 定稿）: 
if not defined LVSEL set "LVSEL=7"
if "!LVSEL!"=="" set "LVSEL=7"
if "!LVSEL!"=="4" (
    call :profile_allows_custom
    if errorlevel 1 (
        echo   [提示] 4 号「自定义阈值」走的是 build-test-sens.bat＝老**测试映射**固件
        echo          ^(IO3=nose IO9=hat IO13=hand IO14=foot^)，与产品档 !PVTAG!
        echo          ^(IO3=!PVIO3! IO9=!PVIO9! IO13=!PVIO13! IO14=!PVIO14!^) 不是同一套映射 ——
        echo          拿它去验这个产品档会验错，所以本次不填自定义阈值，按产品档的档位 !PVLEVEL! 编。
        echo          要给这个产品档换阈值：改它那一行的档位 tag（或改那档的 sdkconfig）。
        set "LVSEL=!PVDEFSEL!"
        call :level_row "!PVDEFSEL!"
    )
)
if "!LVSEL!"=="4" goto :level_custom
call :level_row !LVSEL!
if not defined LVTAG (
    echo   [提示] "!LVSEL!" 不在档位表里 —— 按默认 7 = v1b 定稿档处理。
    set "LVSEL=7"
    call :level_row 7
)
if not defined LVTAG (
    echo   [失败] 档位表 tools\touch-levels.txt 读不到 / 默认档也取不到 —— 修好它再跑第 15 项。
    exit /b 1
)
rem  产品档优先：本项烧的是产品档固件，它的档位在产品档那一行里（santa 档例外，见子程序）。
call :level_applyprofile
if errorlevel 1 exit /b 1
call :level_volume
echo   本次档位：!LVSEL! 号 = !LVTAG!   阈值 !LVTH!   sens level !LVSENS!   产物 !LVDIR!\
echo   播放音量：!LVVOL! / 100（第 1 层；pin=!LVVOLPIN!。2/3 层见上面说明，本项不动）
if defined LVVOLWHY echo   [提示] !LVVOLWHY!
if not exist "C:\AITOY\_tmp\" mkdir "C:\AITOY\_tmp" >nul 2>nul
> "!LVFILE!" echo # written by ESP-Spot test menu item 15 - the touch level in use. ASCII only.
>>"!LVFILE!" echo sel=!LVSEL!
>>"!LVFILE!" echo tag=!LVTAG!
>>"!LVFILE!" echo threshold=!LVTH!
>>"!LVFILE!" echo threshold_text=!LVTX!
>>"!LVFILE!" echo sens_level=!LVSENS!
>>"!LVFILE!" echo builddir=!LVDIR!
>>"!LVFILE!" echo sdkconfig=!LVSDK!
>>"!LVFILE!" echo title=!LVTITLE!
>>"!LVFILE!" echo volume=!LVVOL!
>>"!LVFILE!" echo volume_pin=!LVVOLPIN!
>>"!LVFILE!" echo burner=build-test-sens.bat !LVTAG!
>>"!LVFILE!" echo product_tag=!PVTAG!
>>"!LVFILE!" echo role=!PVROLE!
>>"!LVFILE!" echo lang=!PVLANG!
>>"!LVFILE!" echo io3=!PVIO3!
>>"!LVFILE!" echo io9=!PVIO9!
>>"!LVFILE!" echo io13=!PVIO13!
>>"!LVFILE!" echo io14=!PVIO14!
>>"!LVFILE!" echo map=!PVMAP!
for /f "usebackq tokens=*" %%t in (`powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-dd HH:mm:ss'"`) do >>"!LVFILE!" echo when=%%t
echo   档位已记录：!LVFILE!（第 16 项验收读它的**阈值数值**与音量，与串口日志里的同一行比对）
echo   音量也记进去了：volume=!LVVOL! volume_pin=!LVVOLPIN!（第 1 层 0~100；第 16 项只记录、不参与 PASS/FAIL）
exit /b 0

:level_custom
rem  第 15 项 4 号选项：自定义阈值（当场填数）。这样以后微调不用再改代码。
rem  流程：填数 -> 校验（0.005~0.060 的小数）-> 生成 sdkconfig.console-test-custom
rem        -> 写 _tmp\touch-level.txt -> 回到第 15 项主流程，照原流程编译 + 烧录。
rem  底子 = sdkconfig.console-test-v1b（2026-09-29 深夜起）：只换触摸阈值与档位标号，
rem  摇晃沿用 v1b 的"只比原始低一点点"那套、音量也沿用 v1b 的 100（第 1 层拉满），
rem  这样它与 v1b 只差一个变量（阈值），A/B 才比得清。
rem  校验不过 => 中文提示 + 回到选档，不生成、不编译、不烧（绝不拿没验过的数去编）。
set "CUSTOMRAW="
set /p CUSTOMRAW=请输入自定义阈值（0.030~0.060 之间的小数，例如 0.05）: 
set "CVST="
set "CMILLI="
set "CTEXT="
for /f "usebackq tokens=1-3 delims=|" %%a in (`powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=$env:CUSTOMRAW; $v=0.0; if([string]::IsNullOrWhiteSpace($s)){ Write-Output 'BAD|notnum|' } elseif(-not [double]::TryParse($s,[ref]$v)){ Write-Output 'BAD|notnum|' } elseif($v -lt 0.005 -or $v -gt 0.06){ Write-Output 'BAD|range|' } else { $m=[int][math]::Round($v*1000); Write-Output ('OK|'+$m+'|'+([double]$m/1000).ToString('0.000')) }"`) do (
    set "CVST=%%a"
    set "CMILLI=%%b"
    set "CTEXT=%%c"
)
if not "!CVST!"=="OK" (
    echo.
    echo   [提示] 输入「!CUSTOMRAW!」不是 0.005~0.060 之间的小数 —— 不编译、不烧录，回到选档。
    echo          合法例子：0.05（= v1 那个值）/ 0.045 / 0.055；小数点是英文句点。
    echo          下限 0.005 很灵、容易误触发；上限 0.060 = 生产基线。
    echo.
    set "LVSEL="
    goto :level_pick
)
echo   自定义阈值：!CTEXT!（milli=!CMILLI!）
echo   正在生成 sdkconfig.console-test-custom（底子 sdkconfig.console-test-v1b，只改触摸阈值 + 档位标号）...
set "GENRC="
for /f "usebackq tokens=*" %%r in (`powershell -NoProfile -ExecutionPolicy Bypass -Command "$src='%CUSTOMBASE%'; $dst='%CUSTOMSDK%'; $m=!CMILLI!; $out=New-Object System.Collections.ArrayList; $n=0; foreach($l in [System.IO.File]::ReadAllLines($src)){ if($l.StartsWith('CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI=')){ [void]$out.Add('CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI='+$m); $n=$n+1 } elseif($l.StartsWith('CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL=')){ [void]$out.Add('CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL=8') } else { [void]$out.Add($l) } }; if($n -eq 0){ [void]$out.Add('CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI='+$m) }; [System.IO.File]::WriteAllText($dst, (($out -join [Environment]::NewLine) + [Environment]::NewLine), (New-Object System.Text.UTF8Encoding($false))); if($n -eq 0){ Write-Output 'OK-APPENDED' } else { Write-Output 'OK' }"`) do set "GENRC=%%r"
if "!GENRC!"=="OK" goto :level_custom_ok
if "!GENRC!"=="OK-APPENDED" goto :level_custom_ok
echo   [失败] sdkconfig 没生成成（回读 !GENRC!）—— 看 %CUSTOMBASE% 在不在；不编译、不烧。
exit /b 1
:level_custom_ok
echo   [OK] 已生成：%CUSTOMSDK%（CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI=!CMILLI!，SENS_LEVEL=8）
set "LVSEL=4"
set "LVTAG=custom"
set "LVTH=!CTEXT!"
set "LVTX=!CTEXT!"
set "LVSENS=8"
set "LVDIR=build-test-custom"
set "LVSDK=sdkconfig.console-test-custom"
set "LVTITLE=custom threshold typed in item 15 (v1b sdkconfig, touch threshold replaced)"
call :level_volume
if not exist "C:\AITOY\_tmp\" mkdir "C:\AITOY\_tmp" >nul 2>nul
> "!LVFILE!" echo # written by ESP-Spot test menu item 15 - the touch level in use. ASCII only.
>>"!LVFILE!" echo # tag=custom = the threshold was typed by the user (choice 4), not from the table.
>>"!LVFILE!" echo sel=!LVSEL!
>>"!LVFILE!" echo tag=!LVTAG!
>>"!LVFILE!" echo threshold=!LVTH!
>>"!LVFILE!" echo threshold_text=!LVTX!
>>"!LVFILE!" echo threshold_milli=!CMILLI!
>>"!LVFILE!" echo sens_level=!LVSENS!
>>"!LVFILE!" echo builddir=!LVDIR!
>>"!LVFILE!" echo sdkconfig=!LVSDK!
>>"!LVFILE!" echo title=!LVTITLE!
>>"!LVFILE!" echo volume=!LVVOL!
>>"!LVFILE!" echo volume_pin=!LVVOLPIN!
>>"!LVFILE!" echo burner=build-test-sens.bat custom
for /f "usebackq tokens=*" %%t in (`powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-dd HH:mm:ss'"`) do >>"!LVFILE!" echo when=%%t
echo   自定义档已记录：!LVFILE!（阈值 !CTEXT!；第 16 项按这个**数值**验收，容差 0.001）
echo   音量也记进去了：volume=!LVVOL! volume_pin=!LVVOLPIN!（底子 = v1b 那份，第 1 层拉满）
echo   产物目录 build-test-custom\ —— 下一步照原流程编译 + 烧录。
exit /b 0

REM ==================================================================
REM  第 14 项「触摸读数」：先把「本次档 + 各档阈值」打出来再开读数窗口 ——
REM  读数表里那几列是固定候选阈值，看错列就会得出相反结论（本次就是为此改的）。
REM  读数固件的入口 = flash-idf55.bat + monitor-idf55.bat（两个现成包装器，端口自动识别）；
REM  以前这里写的 run-test.bat 全盘都不存在 —— 2026-10-07 B8/G8 改掉。
REM ==================================================================
:touch_read
cls
call :detect_port
call :level_load
echo ============================================================
echo   触摸读数（simple_touch：5 通道实时值 + 候选阈值同屏判定）
echo ============================================================
echo.
echo   串口：!AITOY_PDESC!
echo.
echo   读数表每 10 秒重打一次表头，那几列是**固定**的候选阈值：
echo     L1=0.060   L2=0.050   L3=0.035   L4=0.015   L5=0.008   L6=0.020
echo   要盯的是「阈值跟你这一档相同」的那一列：
if defined LVTAG (
    echo     本次档位（第 15 项记录）= !LVTAG!  阈值 !LVTH!  sens level !LVSENS!
    echo     -^> 请只看阈值 !LVTX! 那一列，别的列只当对照
    echo        ^(自定义档填的数不在上面 6 列里时，就近拿 L2=0.050 那一列比大小^)
    echo     本档音量（第 1 层）= !LVVOL! / 100（读数固件与娃娃无关，这里只作记录）
) else (
    echo     第 15 项还没记录档位（没有 _tmp\touch-level.txt）—— 先跑第 15 项选档，
    echo     或按默认 v1b = 0.050 只看 L2 那一列。
)
echo.
echo   全部档位（真源 tools\touch-levels.txt，改档位只改那一个文件）：
for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /r "^[0-9]" "%HERE%tools\touch-levels.txt"`) do echo     %%a 号  %%b   阈值 %%c   sens level %%e
echo.
echo   [提醒] 读数固件没有 Wi-Fi / 喇叭，比娃娃实际环境干净；这里不乱触发只是最好情况。
echo   [提醒] 本项会**覆盖板子上的固件**（烧进读数固件）；测完重跑第 15 项烧回娃娃固件。
echo   [提醒] 读数表这版是 6 列：L2=0.050 是 v1b/v1（定稿）、L3=0.035 是 v2、L6=0.020 是 v2s。
echo.
echo   准备好了就回车开始读数（Ctrl+C 取消）。
pause
start "触摸读数" cmd /c "%HERE%flash-idf55.bat %HERE%esp-spot\example\simple_touch !AITOY_PORT! && %HERE%monitor-idf55.bat %HERE%esp-spot\example\simple_touch !AITOY_PORT! & echo. & pause"
goto :menu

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
title 玩偶触摸测试（第 15 项：产品档 + 选中的档位）
cls
call :detect_port
call :level_load
if not defined LVTAG (
    echo   [提示] 没有 _tmp\touch-level.txt（第 15 项没选档？）—— 按默认 7 = v1b 处理。
    call :level_row v1b
)
call :level_volume
call :profile_load
if not defined PVTAG (
    echo   [提示] 没有 _tmp\touch-profile.txt（第 15 项没选产品档？）—— 按默认 santa 处理。
    call :profile_row santa
)
REM  2026-10-06 起可选：这一套要验哪个语言？产品档映射与语言无关，但**固件唤醒语言必须与
REM  包语言一致**（英文/西语包 = en 档固件）：zh -^> build-^<tag^>；en/es -^> build-en-^<tag^>。
REM  选了非 zh 就同步改 _tmp\touch-profile.txt 的 lang —— 第 16 项按它判期望语言与云端绑定，
REM  不改就会出现"烧的是 en、验收按 zh 判"的错配。
set "PVFWLANG=zh"
set "PWL="
set /p PWL=  语言（回车=!PVLANG! / en / es）: 
if /i "!PWL!"=="en" (set "PVLANG=en" & set "PVFWLANG=en")
if /i "!PWL!"=="es" (set "PVLANG=es" & set "PVFWLANG=en")
if /i "!PWL!"=="zh" set "PVLANG=zh"
if not "!PWL!"=="" powershell -NoProfile -Command "$p='C:\AITOY\_tmp\touch-profile.txt'; if (Test-Path -LiteralPath $p) { $l=Get-Content -LiteralPath $p; $l=$l ^| ForEach-Object { if ($_ -like 'lang=*') { 'lang=!PVLANG!' } elseif ($_ -like 'when=*') { 'when=' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') } else { $_ } }; Set-Content -LiteralPath $p -Value $l -Encoding ASCII }"
call :profile_map
echo ============================================================
echo   玩偶触摸测试：按产品档烧 固件 + 资源包 + 云端绑定
echo ============================================================
echo.
echo   串口：!AITOY_PDESC!
echo   产品档：!PVTAG!   角色 !PVROLE! / 语言 !PVLANG!   档位 !PVLEVEL!
echo   固件唤醒语言：!PVFWLANG!（zh = build-!PVTAG!\ ；en = build-en-!PVTAG!\）
echo   期望映射：!PVMAP!
echo   档位：!LVTAG!（第 !LVSEL! 号）  阈值 !LVTH!  sens level !LVSENS!  产物 !LVDIR!\
echo   播放音量：!LVVOL! / 100（第 1 层；pin=!LVVOLPIN!）
echo   记录：C:\AITOY\_tmp\touch-profile.txt（产品档）+ _tmp\touch-level.txt（档位）
echo         —— 第 16 项按这两份验收
echo.
echo ------------------------------------------------------------
echo   [1/4] 编译并烧产品档固件（!PVFWLANG! 唤醒）
echo         build-test-profile.bat !PVTAG! flash !AITOY_PORT! !PVFWLANG!
echo ------------------------------------------------------------
REM 旧测试板保护闸：先认板子 MAC 再决定烧不烧（认不出 / 是受保护那块都拒绝）
call :gate_protected_mac
set "GATERC=%errorlevel%"
if "%GATERC%"=="5" goto :shell_test_protected
if "%GATERC%"=="4" goto :shell_test_nomac
call "%HERE%build-test-profile.bat" !PVTAG! flash !AITOY_PORT! !PVFWLANG!
if errorlevel 1 goto :shell_test_fail
echo.
echo ------------------------------------------------------------
echo   [2/4] 烧资源包 !PVROLE!-!PVLANG!    [3/4] 云端绑定 ag_!PVROLE!_!PVLANG!
echo         flash-assets.bat !PVROLE! !PVLANG! !AITOY_PORT! !GATE_MAC!
echo         （第 4 个参数 = 保护闸刚认到的那块板子 !GATE_MAC! —— 绑定就改这一行）
echo ------------------------------------------------------------
REM  板子 MAC 显式传下去：第 3/4 步那条 UPDATE 认的是 !GATE_MAC!（保护闸刚认的），
REM  不写就由 flash-assets.bat 自己再认一次 —— 两个都对，但显式等于把"改哪一行"钉死。
call "%HERE%flash-assets.bat" !PVROLE! !PVLANG! !AITOY_PORT! !GATE_MAC!
if errorlevel 1 goto :shell_test_fail
echo.
echo ------------------------------------------------------------
echo   [4/4] 身份卡
echo ------------------------------------------------------------
set "CARD="
for /f "usebackq tokens=1,* delims==" %%a in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\doll-identity.ps1" -DollRole !PVROLE! -DollLang !PVLANG!`) do (
    if /i "%%a"=="CARD" set "CARD=%%b"
)
if defined CARD echo   [OK] 身份卡：!CARD!
if not defined CARD echo   [提示] 读不到身份卡 —— 手工跑 tools\doll-identity.ps1 -DollRole !PVROLE! -DollLang !PVLANG! 看原因
echo   本产品档的四个触点：IO3=!PVIO3! ｜ IO9=!PVIO9! ｜ IO13=!PVIO13! ｜ IO14=!PVIO14! ｜ bgm=IO7 音乐点
echo   期望开机日志：!PVMAP!
echo                 touch sensitivity: threshold=!LVTX! milli=... ^(sens level !LVSENS!^)
echo                 （第 12 列 led 非空的档，映射行末尾还有 ", led=IO45 x12" 后缀 —— 第 16 项 A1e 按它判）
echo                 （第 13 列 sleep 非空的档另有 "Deep sleep timer enabled, timeout=120s" —— 第 16 项 A1f 按它判）
echo                 （老测试映射固件那两行 TOUCH TEST MAPPING 只有四触点=老映射的档才等价 ——
echo                  产品档固件打的是上面那行真实映射，第 16 项按产品档判 A1b）
if "!LVVOL!"=="100" (
    echo                 audio volume: 100 / 100 ^(codec gain -3.6dB, source ...^) volume default=100 pin=1
    echo                   ^(本档第 1 层播放音量 = 100 拉满，且开机压过设备里记着的旧值；
    echo                    v1b / loud / 自定义档都是这样 —— 第 16 项会把这一行抄进验收记录，
    echo                    只记录、不参与 PASS/FAIL^)
) else (
    echo                 audio volume: !LVVOL! / 100 ^(codec gain -3.6dB, source ...^) volume default=!LVVOL! pin=!LVVOLPIN!
    echo                   ^(本档第 1 层播放音量 = !LVVOL!，没有压 NVS：设备里若存过别的值就以存的为准^)
)
echo                 -^> 第 16 项按**阈值数值** !LVTH! 比对（容差 0.001）：文本若是 ^<unlisted^> 也算过，
echo                    因为比的是数不是文本（自定义档填的数不一定是表里那 6 个之一）
echo                 motion desense: push_threshold_mg=... ^(v1b=180 ｜ v1=loud=200 ｜ v2/v2s=300 ｜ base/旧三档=150^)
echo   摸点顺序（唤醒词来自产品档的角色，本档 = !PVROLE! !PVLANG!）：
echo     IO3=!PVIO3! ｜ IO9=!PVIO9! ｜ IO13=!PVIO13! ｜ IO14=!PVIO14! 各摸一下
echo     IO7 点一下音乐（bgm_1..3 随机）—— 具体期望哪几条 clip 见第 16 项的验收记录
echo.
echo   [OK] 四步都跑完了：固件=build-!PVTAG!（档位 !LVTAG! 阈值 !LVTH!），资源包=!PVROLE!-!PVLANG!，云端=ag_!PVROLE!_!PVLANG!
echo        接下来把板子塞进玩偶里，按上面的顺序摸四个触点（音量想核对就看第 16 项记录里的 audio volume 行）；
echo        串口日志里每摸一下会打一行 touch: ^<功能名^> N（例：touch: belly 1 / touch: hand 2）。
pause
exit /b 0

:shell_test_fail
echo.
echo   [失败] 上面某一步没成功 —— 原因看那一步最后几行；修好后重跑第 15 项即可。
echo          常见原因：板子在深睡（敲一下板子 / 按 KEY / 拔插电池）、串口被监视器占着、串口不在。
echo          想单独重来某一步：build-test-profile.bat !PVTAG! flash [COMx] 或 flash-assets.bat !PVROLE! !PVLANG! [COMx]
echo          COMx 不写就自动识别；认不到就别猜，先跑第 13 项 -^> 1 端口体检。
pause
exit /b 1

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
exit /b 4

REM ==================================================================
REM  第 17 项：一键烧录（自动识别板子）—— 主菜单 start 出来的窗口
REM    就一件事 —— 认口 / 认板 / 查台账，然后调 tools\auto-flash.ps1。
REM    认不到口、MAC 没登记、受保护板 都会给中文原因 + 非零退出码，绝不猜、绝不烧错。
REM    默认先干跑（-DryRun：只认口认板查表，一个字都不烧），要真烧再输 1。
REM ==================================================================
:auto_flash
title 一键烧录（自动识别板子）
cls
echo ============================================================
echo   一键烧录（自动识别板子）
echo ============================================================
echo.
echo   规则：板子 MAC 在台账 tools\board-registry.csv 里登记过，就自动烧它登记的那一份
echo         （固件 + 资源包 + 云端绑定 ag_角色_语言，全按台账走）；没登记的直接拒绝。
echo   受保护板（台架板 64:4c）默认拒绝，要烧得显式加 -ForceUnprotected。
echo.
echo   先干跑看一眼（不烧，只认口 / 认板 / 查台账）？直接回车 = 干跑；输入 1 = 真烧。
echo.
set "AFMODE="
set /p "AFMODE=  [回车=干跑 / 1=真烧]: "
if "%AFMODE%"=="1" goto :auto_flash_real
start "一键烧录·干跑（不烧）" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\auto-flash.ps1 -DryRun & echo. & pause"
goto :menu
:auto_flash_real
start "一键烧录·真烧" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\auto-flash.ps1 & echo. & pause"
goto :menu

REM ==================================================================
REM  第 16 项的子任务（主菜单 start 出来的窗口）：
REM    就一件事 —— 认一次端口，然后把端口显式传给 tools\touch-test-verify.ps1。
REM    认不到就不传参数（脚本自己还会再认一次；它认不到会中文提示 + 非零退出 3，绝不猜口）。
REM    退出码原样传出去：0=全 PASS / 1=有 FAIL / 2=无 FAIL 但有未观察到 / 3=串口认不到 / 4=脚本异常。
REM    A1d（2026-09-29 晚）：不再比「档位号」，改比**阈值数值**（期望值取自 _tmp\touch-level.txt，
REM    容差 0.001）—— 自定义档没有档位号，按号比会误判；同时把 motion desense 那行抄进验收记录。
REM ==================================================================
:run_touch_verify
title 玩偶触摸测试·自动验收（A0~A6）
cls
call :detect_port
echo ============================================================
echo   玩偶触摸测试·自动验收
echo ============================================================
echo.
if defined AITOY_PORT (
    echo   串口：!AITOY_PORT! 自动识别
) else (
    echo   串口：没识别到 —— 下面的脚本会再认一次；还认不到它会说清怎么办并停下
)
call :level_load
if defined LVTAG (
    echo   档位：!LVTAG!（第 !LVSEL! 号）  阈值 !LVTH!  sens level !LVSENS!
) else (
    echo   档位：没有 _tmp\touch-level.txt —— 先跑第 15 项选档；脚本会按默认 v1b 判（阈值 0.050）。
)
call :profile_load
if defined PVTAG (
    call :profile_map
    echo   产品档：!PVTAG!   角色 !PVROLE! / 语言 !PVLANG!
    echo   期望映射：!PVMAP!
) else (
    echo   产品档：没有 _tmp\touch-profile.txt —— 先跑第 15 项选产品档；脚本会按默认 santa 档判。
)
echo.
REM  端口：认到了就显式传给它；认不到就不传（脚本自己再认，认不到非零退出 —— 绝不猜口）
set "TVARG="
if defined AITOY_PORT set "TVARG=-Port !AITOY_PORT!"
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\touch-test-verify.ps1" !TVARG!
set TVRC=%errorlevel%
echo.
echo ------------------------------------------------------------
if "%TVRC%"=="0" echo   [OK] 全部 PASS —— 这一套上壳前验收通过（验收记录里逐条都有证据行）。
if "%TVRC%"=="1" echo   [失败] 有 FAIL 项 —— 看上面的 [FAIL] 行与末尾的「可能原因」，修好后重跑本项。
if "%TVRC%"=="2" echo   [提示] 没有 FAIL，但有条目「未观察到」——多是动作没做到位，照动作表重做一遍再跑本项。
if "%TVRC%"=="3" echo   [失败] 串口认不到 / 打不开 —— 敲一下板子、按 KEY、检查 USB 线，再跑本项。
if "%TVRC%"=="4" echo   [失败] 脚本没跑完（异常）—— 看上面最后几行。
echo   验收记录：C:\AITOY\christmas-assets\touch-test-verify-*.md（最新那份就是本次的）
echo ------------------------------------------------------------
pause
exit /b %TVRC%
