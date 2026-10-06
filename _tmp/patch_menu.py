# -*- coding: utf-8 -*-
import io
p = r'C:\AITOY\ESP-Spot测试菜单.bat'
t = io.open(p, encoding='gbk', newline='').read()
orig = t

def rep(old, new, label):
    global t
    assert old in t, 'ANCHOR NOT FOUND: ' + label
    assert t.count(old) == 1, 'ANCHOR NOT UNIQUE (%d): %s' % (t.count(old), label)
    t = t.replace(old, new)
    print('ok:', label)

# ---- 1) 抬头注释：补第 16 项 ----
rep(
"REM    测试映射是 Kconfig 开关 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING，默认关，四个生产变体不受影响。\r\nREM ===================================================================",
"REM    测试映射是 Kconfig 开关 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING，默认关，四个生产变体不受影响。\r\n"
"REM\r\n"
"REM  2026-09-29 追加第 16 项「玩偶触摸测试·自动验收」：第 15 项烧完之后的那张验收单 ——\r\n"
"REM    实现在 tools\touch-test-verify.ps1（唯一一份；本文件只管：认端口 -> 开新窗口 -> 调它），\r\n"
"REM    它自己会 抓 25s 开机日志(判 A1) + 打印动作表并抓 90s + 逐条判 A0~A6 并打证据行\r\n"
"REM    + 写验收记录到 christmas-assets\touch-test-verify-日期时间.md + 失败给可能原因。\r\n"
"REM    本项**只读**：抓串口 / 读日志 / SELECT 数据库 —— 不烧录、不改绑定、不碰固件与素材。\r\n"
"REM    编号加在末尾（16），1~15 与 0 的编号一个没动。\r\n"
"REM ===================================================================",
"抬头注释")

# ---- 2) 顶部子任务分发 ----
rep(
'if /i "%~1"=="shell_test_run" goto :run_shell_test\r\n',
'if /i "%~1"=="shell_test_run" goto :run_shell_test\r\n'
'if /i "%~1"=="touch_verify_run" goto :run_touch_verify\r\n',
"顶部子任务分发")

# ---- 3) 菜单项（第 15 项下面加第 16 项）----
rep(
'echo   15. 玩偶触摸测试              （santa·zh + 测试映射固件：烧 build-test + 圣诞包 + 绑 ag_santa_zh）\r\necho.\r\necho    0. 退出\r\n',
'echo   15. 玩偶触摸测试              （santa·zh + 测试映射固件：烧 build-test + 圣诞包 + 绑 ag_santa_zh）\r\n'
'echo   16. 玩偶触摸测试·自动验收      （一键抓开机+动作日志，自动判 A0~A6 并出验收记录）\r\n'
'echo.\r\necho    0. 退出\r\n',
"菜单项 16")

# ---- 4) 数字分发 ----
rep(
'if "%choice%"=="15" goto :shell_test\r\nif "%choice%"=="0" exit /b 0\r\n',
'if "%choice%"=="15" goto :shell_test\r\nif "%choice%"=="16" goto :touch_verify\r\nif "%choice%"=="0" exit /b 0\r\n',
"数字分发 16")

# ---- 5) 第 16 项的交互界面（接在第 15 项的界面之后）----
anchor15 = 'start "玩偶触摸测试 santa·zh 看这个窗口" cmd /c "%HERE%ESP-Spot测试菜单.bat shell_test_run"\r\ngoto :menu\r\n'
screen16 = (
"REM ==================================================================\r\n"
"REM  第 16 项「玩偶触摸测试·自动验收」的界面（只负责说清楚 + 开新窗口）\r\n"
"REM  真正的判据全在 tools\touch-test-verify.ps1 里；本文件不抄判据、不碰串口。\r\n"
"REM ==================================================================\r\n"
":touch_verify\r\n"
"cls\r\n"
"call :detect_port\r\n"
"echo ============================================================\r\n"
"echo   玩偶触摸测试·自动验收（第 15 项烧完之后的那张验收单）\r\n"
"echo ============================================================\r\n"
"echo.\r\n"
"echo   串口：!AITOY_PDESC!\r\n"
"echo.\r\n"
"echo   本项依次做（全程约 3 分钟，其中要你动手约 90 秒）：\r\n"
"echo     1. 认串口（认不到就停下来说清怎么办，绝不猜口）\r\n"
"echo     2. 抓 25 秒开机日志（会复位板子）：判资源包 16/16 clips + 3 bgm，\r\n"
"echo        并要求见到 TOUCH TEST MAPPING 与 touch pads ready (test mapping) 两行\r\n"
"echo     3. 打印动作表，然后开 90 秒抓取窗口（这段时间请你摸板子 / 说话）\r\n"
"echo     4. 逐条判 PASS / FAIL / 未观察到，每条都打原始日志行当证据；\r\n"
"echo        同时查同时间窗的 docker logs（判云端对话，以及本地台词有没有漏成 ASR）\r\n"
"echo     5. 验收记录写到 C:\AITOY\christmas-assets\touch-test-verify-日期时间.md\r\n"
"echo.\r\n"
"echo   [动作表] 90 秒里按顺序做（每条约 5 秒）：\r\n"
"echo     1 说「圣诞老人」          2 IO13 肚子点 摸两下\r\n"
"echo     3 IO14 脖子点 摸两下      4 IO3 鼻子点 短按 + 长按\r\n"
"echo     5 IO9 帽子点 摸一下       6 IO7 音乐点 摸一下\r\n"
"echo     7 摇一摇                  8 唤醒后说「讲个圣诞故事」\r\n"
"echo.\r\n"
"echo   [说明] 本项只读：不烧录、不改绑定、不碰固件与素材。\r\n"
"echo          固件 / 资源包 / 云端绑定要先由第 15 项烧好，本项只负责验。\r\n"
"echo          没做到的条目会写「未观察到」（不算失败）——照动作表重做一遍再跑本项。\r\n"
"echo.\r\n"
"echo   准备好了就回车开始（Ctrl+C 取消）。\r\n"
"pause\r\n"
"start \"玩偶触摸测试 自动验收 看这个窗口\" cmd /c \"%HERE%ESP-Spot测试菜单.bat touch_verify_run\"\r\n"
"goto :menu\r\n"
"\r\n"
)
rep(anchor15, anchor15 + "\r\n" + screen16, "第 16 项界面")

# ---- 6) 第 16 项的子任务（贴在文件末尾）----
tail = (
"\r\n"
"REM ==================================================================\r\n"
"REM  第 16 项的子任务（主菜单 start 出来的窗口）：\r\n"
"REM    就一件事 —— 认一次端口，然后把端口显式传给 tools\touch-test-verify.ps1。\r\n"
"REM    认不到就不传参数（脚本自己还会再认一次；它认不到会中文提示 + 非零退出 3，绝不猜口）。\r\n"
"REM    退出码原样传出去：0=全 PASS / 1=有 FAIL / 2=无 FAIL 但有未观察到 / 3=串口认不到 / 4=脚本异常。\r\n"
"REM ==================================================================\r\n"
":run_touch_verify\r\n"
"title 玩偶触摸测试·自动验收（A0~A6）\r\n"
"cls\r\n"
"call :detect_port\r\n"
"echo ============================================================\r\n"
"echo   玩偶触摸测试·自动验收\r\n"
"echo ============================================================\r\n"
"echo.\r\n"
"if defined AITOY_PORT (\r\n"
"    echo   串口：!AITOY_PORT! 自动识别\r\n"
") else (\r\n"
"    echo   串口：没识别到 —— 下面的脚本会再认一次；还认不到它会说清怎么办并停下\r\n"
")\r\n"
"echo.\r\n"
"REM  端口：认到了就显式传给它；认不到就不传（脚本自己再认，认不到非零退出 —— 绝不猜口）\r\n"
"set \"TVARG=\"\r\n"
"if defined AITOY_PORT set \"TVARG=-Port !AITOY_PORT!\"\r\n"
"powershell -NoProfile -ExecutionPolicy Bypass -File \"%HERE%tools\touch-test-verify.ps1\" !TVARG!\r\n"
"set TVRC=%errorlevel%\r\n"
"echo.\r\n"
"echo ------------------------------------------------------------\r\n"
"if \"%TVRC%\"==\"0\" echo   [OK] 全部 PASS —— 这一套上壳前验收通过（验收记录里逐条都有证据行）。\r\n"
"if \"%TVRC%\"==\"1\" echo   [失败] 有 FAIL 项 —— 看上面的 [FAIL] 行与末尾的「可能原因」，修好后重跑本项。\r\n"
"if \"%TVRC%\"==\"2\" echo   [提示] 没有 FAIL，但有条目「未观察到」——多是动作没做到位，照动作表重做一遍再跑本项。\r\n"
"if \"%TVRC%\"==\"3\" echo   [失败] 串口认不到 / 打不开 —— 敲一下板子、按 KEY、检查 USB 线，再跑本项。\r\n"
"if \"%TVRC%\"==\"4\" echo   [失败] 脚本没跑完（异常）—— 看上面最后几行。\r\n"
"echo   验收记录：C:\AITOY\christmas-assets\touch-test-verify-*.md（最新那份就是本次的）\r\n"
"echo ------------------------------------------------------------\r\n"
"pause\r\n"
"exit /b %TVRC%\r\n"
)
t = t.rstrip("\r\n") + "\r\n" + tail
print('ok: 第 16 项子任务')

assert t != orig
io.open(p, 'w', encoding='gbk', newline='').write(t)
print('written bytes =', len(t.encode('gbk')))
