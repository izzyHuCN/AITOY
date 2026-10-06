# -*- coding: utf-8 -*-
# build-test-profile.bat 第二阶段：把结尾的"不烧录"改成"要么只编、要么编+烧"，并加 :do_flash
p = r'C:\AITOY\build-test-profile.bat'
t = open(p, 'rb').read().decode('gbk')
lines = t.split('\r\n')


def must(cond, msg):
    if not cond:
        raise SystemExit('ASSERT FAIL: ' + msg)


i340 = None
for i, l in enumerate(lines):
    if l == r'echo      本脚本不烧录。要烧：测试菜单第 15 项（或批量烧录台），资源包/绑角色用':
        i340 = i
        break
must(i340 is not None, 'line340')
must(lines[i340 + 1] == r'echo      flash-assets.bat !P_ROLE! !P_LANG! ^<COMx^>', 'line341')
must(lines[i340 + 2] == 'exit /b 0', 'line342')

tail = [
    r'if /i "%~2"=="flash" goto :do_flash',
    r'echo      只编译（没烧）。要烧：本脚本加 flash（build-test-profile.bat !P_TAG! flash COMx），',
    r'echo      或测试菜单第 15 项选了这个产品档；资源包/绑角色用',
    r'echo      flash-assets.bat !P_ROLE! !P_LANG! ^<COMx^>',
    r'exit /b 0',
    r'',
    r'REM ===================================================================',
    r'REM  :do_flash —— 编完 + 自检全过之后才走这里：烧 app 分区（**不 erase-flash**）。',
    r'REM  串口：显式 COMx 优先 -> 否则 find-com-port.ps1 自动识别 -> 都认不到就退出（绝不猜口）。',
    r'REM  保护闸已经在前面查过（认不出板子 MAC / 是受保护那块都不会走到这里）。',
    r'REM ===================================================================',
    r':do_flash',
    r'set "PORT=%~3"',
    r'if not defined PORT (',
    r'    for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-com-port.ps1"`) do set "PORT=%%p"',
    r')',
    r'if not defined PORT (',
    r'    echo.',
    r'    echo [ERROR] 没识别到串口，不烧了【不猜端口】—— 请按上面的提示先让板子出现在系统里',
    r'    echo         也可以显式指定：build-test-profile.bat !P_TAG! flash COMx',
    r'    exit /b 3',
    r')',
    r'cd /d %XZ%',
    r'echo === flashing 产品档 !P_TAG! to !PORT! ===',
    r'idf.py -DSDKCONFIG="%SDKDST%" -B "%BUILDDIR%" -p !PORT! flash',
    r'if errorlevel 1 ( echo [ERROR] flash failed & exit /b 1 )',
    r'echo [OK] 已烧录：产品档 !P_TAG!（角色 !P_ROLE! / 语言 !P_LANG! / 档位 !L_TAG!）   串口 !PORT!',
    r'echo      开机日志应有：!MAPSTR! bgm=IO7 (threshold !L_THRESH!)',
    r'echo                     touch sensitivity: threshold=!L_TEXT! milli=... ^(sens level !L_SENS!^)',
    r'echo                     audio volume: !DM_VOL! / 100 ... volume default=!DM_VOL! pin=!DM_PIN!',
    r'echo      接着烧资源包 + 绑云端：flash-assets.bat !P_ROLE! !P_LANG! !PORT!',
    r'echo      第 16 项验收会按产品档的**真实映射**与**阈值数值**判（容差 0.001）。',
    r'exit /b 0',
]
lines[i340:i340 + 3] = tail

# usage 也补上 flash 与新的退出码
iu = None
for i, l in enumerate(lines):
    if l == r'echo [用法] build-test-profile.bat ^<产品tag^>':
        iu = i
        break
must(iu is not None, 'usage')
must(lines[iu + 6] == r'echo        本脚本只编译（不烧录），产物 build-^<产品tag^>\xiaozhi.bin，并自检 6 条。', 'usage-line6')
must(lines[iu + 7] == r'echo        对账工具：tools\check-profiles.ps1（表 ^<-^> 生成器 ^<-^> 档位表 ^<-^> 角色表）。', 'usage-line7')
lines[iu + 6:iu + 8] = [
    r'echo        只编译：build-test-profile.bat ^<产品tag^>',
    r'echo        编 + 烧：build-test-profile.bat ^<产品tag^> flash ^[COMx^]',
    r'echo        （产物 build-^<产品tag^>\xiaozhi.bin，自检 6 条；flash 那一步不 erase-flash）',
    r'echo        对账工具：tools\check-profiles.ps1（表 ^<-^> 生成器 ^<-^> 档位表 ^<-^> 角色表）。',
]

open(p, 'wb').write(('\r\n'.join(lines)).encode('gbk'))
print('phase3 OK, lines =', len(lines))
