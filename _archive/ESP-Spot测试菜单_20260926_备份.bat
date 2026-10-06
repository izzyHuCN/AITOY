@echo off
REM ===================================================================
REM  ESP-Spot 测试菜单（板子固定 COM5）
REM
REM  2026-09-26 改版：把"21 套验收 / 音色一致性验证 / 音色矩阵同步 /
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
cls
echo ============================================================
echo    ESP-Spot 测试菜单              （串口固定 COM5）
echo ============================================================
echo.
echo   --- 硬件基础（不需要服务器）---
echo    1. 深度睡眠唤醒测试        （敲板子唤醒）
echo    2. 手势识别测试            （点击/摇晃/推拉/翻转/旋转）
echo    3. 触摸测试                （摸板子下边缘 4 个点）
echo    4. 音频播放测试            （触摸播 MP3 + 点亮灯环）
echo    5. 灯环测试                （扭转板子调亮度/颜色）
echo.
echo   --- 语音包 / 固件（自建线）---
echo    6. 一键准备一组  推荐      （刷固件+资源包+云端绑定，并打验收卡）
echo    7. 只烧一套资源包          （约 1 分钟，不重编固件）
echo    8. 自建 AI 对话演示        （烧 build-console 固件，智控台 8002）
echo    9. 小智 AI 对话演示        （官方平台，仅演示用）
echo.
echo   --- 验收 / 一致性 / 同步 ---
echo   10. 21 套交付验收           （逐套烧包+抓日志+自动核对，约 30 分钟）
echo   11. 云端音色一致性验证       （21 套自动报表，约 10 分钟）
echo   12. 音色矩阵：预览差异       （-WhatIf，不动数据库）
echo   13. 音色矩阵：同步到云端     （改完 voices.json 后用）
echo.
echo   --- 服务器 / 素材 ---
echo   14. 启动自建服务器           （Docker + 4 容器 + 健康检查）
echo   15. 重建 21 个资源包         （改过台词/唤醒词后）
echo   16. 重建 21 套语音音频       （改过音色后，约 20 分钟）
echo   17. 生成交付音频包           （方案一 三语 + zip）
echo   18. 端口体检 / 串口监视器
echo.
echo   --- 试听（火山音色 / BGM 音乐）---
echo   19. 音色试听：火山候选     （生成 21 槽位试听包 + 打开文件夹，约 10 分钟）
echo   20. 音乐试听：BGM 候选     （打开音乐候选文件夹；先做圣诞小孩打样）
echo.
echo   --- 火山线路 / BGM 验收 ---
echo   21. 火山线路体检           （单套跑一轮：引擎/音色/首字延迟/后期状态）
echo   22. BGM 打样验收           （第 5 个触摸点 IO7 的验收卡 + 打开素材）
echo.
echo    0. 退出
echo.
echo ------------------------------------------------------------
echo   选一项后会开新窗口跑；本菜单保持打开。监视器里按 Ctrl+] 退出。
echo ------------------------------------------------------------
echo.
set /p choice=请输入数字后回车: 

if "%choice%"=="1" start "深睡唤醒测试" cmd /c "%HERE%run-test.bat 61 %HERE%esp-spot\example\any_wake_deepsleep"
if "%choice%"=="2" start "手势测试"     cmd /c "%HERE%run-test.bat 61 %HERE%bmi220_demo"
if "%choice%"=="3" start "触摸测试"     cmd /c "%HERE%run-test.bat 55 %HERE%esp-spot\example\simple_touch"
if "%choice%"=="4" start "音频测试"     cmd /c "%HERE%run-test.bat 55 %HERE%esp-spot\example\adf\touch_play_mp3"
if "%choice%"=="5" start "灯环测试"     cmd /c "%HERE%run-test.bat 61 %HERE%esp-spot\example\espnow_ctrl_demo\gesture_ctrl_led_strip\rotate_ctrl"

if "%choice%"=="6" goto :prep
if "%choice%"=="7" goto :pack
if "%choice%"=="8" start "自建 AI 演示" cmd /c "%HERE%run-doll-ai.bat 2"
if "%choice%"=="9" start "小智 AI 演示" cmd /c "%HERE%run-doll-ai.bat 1"

if "%choice%"=="10" start "21 套交付验收" cmd /c "%HERE%doll-test-21.bat"
if "%choice%"=="11" start "音色一致性验证 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\loadtest\sweep_variants.ps1 -Variants en,es,zh -Clip boot.ogg & if errorlevel 1 (echo. & echo [失败] 有变体没通过 —— 看上面的 FAIL 行与报表) else (echo. & echo [OK] 跑完了，报表在 christmas-assets\cloud-sweep-日期.csv) & pause"
if "%choice%"=="12" start "音色矩阵预览 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\loadtest\apply-voice-matrix.ps1 -WhatIf & echo. & pause"
if "%choice%"=="13" start "音色矩阵同步 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\loadtest\apply-voice-matrix.ps1 & echo. & pause"

if "%choice%"=="14" start "启动自建服务器" cmd /c "%HERE%start-server.bat"
if "%choice%"=="15" start "重建资源包"     cmd /c "%HERE%doll-voice\build-all-packs.bat"
if "%choice%"=="16" start "重建语音音频"   cmd /c "%HERE%doll-voice\make-all-packs.bat"
if "%choice%"=="17" start "生成交付音频包" cmd /c "%HERE%make-delivery-all.bat"
if "%choice%"=="18" goto :ports
if "%choice%"=="19" goto :aud_voc
if "%choice%"=="20" goto :aud_bgm
if "%choice%"=="21" goto :volc_check
if "%choice%"=="22" goto :bgm_check

if "%choice%"=="0" exit /b 0
goto :menu

:prep
cls
echo ============================================================
echo   一键准备一组：刷固件 + 刷资源包 + 云端绑定 + 打验收卡
echo ============================================================
echo.
echo   角色：santa(圣诞老人) child(圣诞小孩) bear(圣诞小熊) reindeer(圣诞麋鹿)
echo         duck(圣诞鸭子) pumpkin_pillow(万圣幽灵) pumpkin_monster(南瓜怪)
echo   语言：zh / en / es
echo   线路：1 = 自建（智控台 8002，推荐）   2 = 小智官方（仅演示）
echo.
echo   [说明] 括号里是中文名，要输的是括号外的英文词，例如 pumpkin_pillow = 万圣幽灵
echo.
set /p prole=角色: 
set /p plang=语言（zh / en / es）: 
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
echo   音乐试听：BGM 候选（触摸背景音乐，交接文档第 9 节）
echo ============================================================
echo.
echo   打样角色=圣诞小孩：30 秒截取版在  圣诞小孩候选\clip\ 子目录（15~60 秒、已掠前奏、带淡入淡出）
echo   完整版在同目录；来源与许可见 素材清单.csv / README.md。
echo   定稿后我再铺开其余 6 个角色。
echo.
start "" explorer "%HERE%BGM素材"
goto :menu

:volc_check
cls
echo ============================================================
echo   火山线路体检（单套：确认云端就是火山音色、延迟正常）
echo ============================================================
echo.
echo   角色：santa(圣诞老人) child(圣诞小孩) bear(圣诞小熊) reindeer(圣诞麋鹿)
echo         duck(圣诞鸭子) pumpkin_pillow(万圣幽灵) pumpkin_monster(南瓜怪)
echo   语言：zh / en / es
echo   跑一轮云端对话，报表里看 云端音色/首字ms/后期处理 三列。
echo.
set /p vrole=角色: 
set /p vlang=语言（zh / en / es）: 
echo.
echo   即将执行：sweep_variants.ps1 -Variants %vlang% -OnlyRoles %vrole% -Clip boot.ogg
pause
start "火山线路体检 看这个窗口" cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\loadtest\sweep_variants.ps1 -Variants %vlang% -OnlyRoles %vrole% -Clip boot.ogg & echo. & pause"
goto :menu

:bgm_check
cls
echo ============================================================
echo   BGM 打样验收（第 5 个触摸点 = IO7）
echo ============================================================
echo.
echo   [注意] 还没接线时别烧带 BGM 通道的固件：悬空引脚可能自触发、随机放音乐。
echo          先接线，或把 Kconfig 里 ESP_SPOT_BGM_TOUCH_CHANNEL 设成 0 再编。
echo.
echo   步骤：
echo     1) 第 5 个触摸点接 IO7（飞线小于 5cm、与其他线分开走）
echo     2) 菜单第 6 项一键准备一组（烧固件 + 烧资源包，BGM 就在资源包里）
echo     3) 摸那个点 10 次：三首是否都出现 / 有没有连着播同一首 / 音量与台词是否打架
echo     4) 其余 4 个触摸点各摸 2 次，确认没被改坏
echo.
echo   打开 BGM 素材文件夹（含逐首来源与许可）...
start "" explorer "%HERE%BGM素材"
goto :menu

:pack
cls
echo ============================================================
echo   只烧一套资源包（不重编固件，约 1 分钟）
echo ============================================================
echo.
echo   角色：santa(圣诞老人) child(圣诞小孩) bear(圣诞小熊) reindeer(圣诞麋鹿)
echo         duck(圣诞鸭子) pumpkin_pillow(万圣幽灵) pumpkin_monster(南瓜怪)
echo   语言：zh / en / es   （英文包要配英文唤醒固件；跨语言请用第 6 项）
echo.
echo   [说明] 输括号外的英文词，例如 pumpkin_pillow = 万圣幽灵
echo.
set /p role=角色: 
set /p lang=语言: 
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
echo    3 = 串口监视器（Ctrl+] 退出）          monitor-idf55.bat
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
if "%p%"=="3" start "串口监视器" cmd /c "%HERE%monitor-idf55.bat"
goto :menu
