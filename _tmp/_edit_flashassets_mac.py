# -*- coding: utf-8 -*-
"""Byte-safe GBK edit of flash-assets.bat (task 1a: MAC autodetect)."""
import io, sys, os

P = r"C:\AITOY\flash-assets.bat"
d = open(P, "rb").read().decode("gbk")
assert d.count("\r\n") == d.count("\n"), "unexpected mixed line endings"
d = d.replace("\r\n", "\n")          # edit in LF, write back CRLF (bat must stay CRLF)
orig = d

def rep(old, new, cnt=1):
    global d
    assert d.count(old) == cnt, "expected %d hit(s), got %d for:\n%s" % (cnt, d.count(old), old[:120])
    d = d.replace(old, new, cnt)

# ---- A) header usage + note -----------------------------------------------
rep("""REM     flash-assets.bat <role> <lang> [COM port]
REM     flash-assets.bat bear zh                  端口自动识别
REM     flash-assets.bat pumpkin_monster es COM5  显式指定（优先于自动识别）
""",
"""REM     flash-assets.bat <role> <lang> [COM port] [MAC]
REM     flash-assets.bat bear zh                  端口与板子 MAC 都自动识别
REM     flash-assets.bat pumpkin_monster es COM5  端口显式指定（优先于自动识别）
REM     flash-assets.bat santa zh COM7 d0:cf:13:31:64:48   端口与 MAC 都显式指定
""")

rep("""REM  Exit codes: 0 = written (+binding aligned / hint printed),
""",
"""REM  2026-09-29 改：云端绑定的目标 MAC 不再写死。
REM  以前 DEVICE_MAC=d0:cf:13:31:64:4c（旧板）钉在这里，换一块板子以后那条 UPDATE
REM  改的是**旧板那一行**，新板一行动都不动 —— 表现是"包烧进去了、唤醒也对，但一说话
REM  云端不认"，比直接报错更难查。现在改成三级：
REM      ① 第 4 个参数显式给 MAC   -> 用它（规范化 + 校验，给错就报错停下）
REM      ② 没显式给                -> tools\\find-board-mac.ps1 当场从 USB 认（唯一实现）
REM      ③ 认不到                  -> 中文提示 + **跳过绑定**（资源包照烧，明确说"绑定未改"）
REM  认 MAC 在 :align 里做（那时板子刚写完、一定枚举着），不在开头做（那时它可能正深睡）。
REM
REM  Exit codes: 0 = written (+binding aligned / hint printed),
""")

# ---- B) DEVICE_MAC block ---------------------------------------------------
rep("""REM cloud binding target (self-hosted console line)
set DEVICE_MAC=d0:cf:13:31:64:4c
""",
"""REM 云端绑定目标板子 —— **不写死**：显式（第 4 个参数）优先 -> 否则当场从 USB 认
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
""")

rep("""set TMPBACK=%TEMP%\\aitoy-agent-back.tmp
""",
"""set TMPBACK=%TEMP%\\aitoy-agent-back.tmp
set TMPMAC=%TEMP%\\aitoy-dev-mac-cnt.tmp
""")

# ---- C) banner ------------------------------------------------------------
rep("""echo   分区: assets @ %OFFSET%  (串口 %PORTDESC%)
echo   烧完自动把云端绑定切到: %AGENT%
""",
"""echo   分区: assets @ %OFFSET%  (串口 %PORTDESC%)
echo   板子: %MACDESC%
echo   烧完自动把云端绑定切到: %AGENT%
""")

# ---- D) :align ------------------------------------------------------------
rep("""REM  不在本文件里再抄一份 —— 抄漏一处就是一次"唤不醒"的事故。
REM ===================================================================
:align
echo.
echo ------------------------------------------------------------
echo   自动对齐云端绑定（本地身份 与 云端人设 必须同一套）
echo ------------------------------------------------------------
set DISP=
""",
"""REM  不在本文件里再抄一份 —— 抄漏一处就是一次"唤不醒"的事故。
REM ===================================================================
:align
echo.
echo ------------------------------------------------------------
echo   自动对齐云端绑定（本地身份 与 云端人设 必须同一套）
echo ------------------------------------------------------------
set DISP=
""")

rep("""if not "%HAVECFG%"=="1" (
    echo   [提示] 读不到 %ROLE%-%LANG% 的身份信息（doll-voice\\voices.json）—— 跳过自动绑定。
    echo          先跑 powershell -NoProfile -File C:\\AITOY\\tools\\list-roles.ps1 看清角色与语言。
    goto :eof
)

REM 先确认云端真有这个智能体""",
"""if not "%HAVECFG%"=="1" (
    echo   [提示] 读不到 %ROLE%-%LANG% 的身份信息（doll-voice\\voices.json）—— 跳过自动绑定。
    echo          先跑 powershell -NoProfile -File C:\\AITOY\\tools\\list-roles.ps1 看清角色与语言。
    goto :eof
)

REM 先认这次要改哪一行（板子 MAC）：显式优先 -> 自动识别。认不到就只跳过绑定 ——
REM 包已经烧好了，不该因为认不出 MAC 就把这次烧录判成失败。
call :resolve_mac
if not defined DEVICE_MAC goto :align_nomac
echo   板子 MAC：!DEVICE_MAC!   （!MACDESC!）

REM 先确认云端真有这个智能体""")

rep("""if "!AGCNT!"=="1" (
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
) else (""",
"""REM 再确认 ai_device 里有**这块板子**的行：新板第一次上电联网时云端才会给它建行。
REM 没这一行时 UPDATE 影响 0 行、回读是空的，会打出一句很误导的"绑定没生效" —— 先判掉。
docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "SELECT COUNT(*) FROM ai_device WHERE mac_address='!DEVICE_MAC!'" > "%TMPMAC%" 2>nul
set DEVCNT=
for /f "usebackq tokens=*" %%c in ("%TMPMAC%") do set DEVCNT=%%c
del "%TMPMAC%" >nul 2>nul

if "!AGCNT!"=="1" (
    if "!DEVCNT!"=="1" (
    docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "UPDATE ai_device SET agent_id='%AGENT%' WHERE mac_address='!DEVICE_MAC!'" >nul 2>nul
    REM 回读校验（不用 ROW_COUNT：本来就绑对时它返回 0，会假失败）
    docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "SELECT agent_id FROM ai_device WHERE mac_address='!DEVICE_MAC!'" > "%TMPBACK%" 2>nul
    set BACK=
    for /f "usebackq tokens=*" %%v in ("%TMPBACK%") do set BACK=%%v
    del "%TMPBACK%" >nul 2>nul
    if /i "!BACK!"=="%AGENT%" (
        echo   [OK] 云端绑定 = %AGENT%（已回读确认）
        echo        身份卡：本地=%DISP%·%LANG% ｜ 云端=%AGENT% ｜ 唤醒词=%WAKE%
        echo        提示：唤醒一次即生效；若听感不对先跑菜单第 13 项 -^> 7 对齐自检。
    ) else (
        echo   [失败] 云端绑定没生效：回读 = "!BACK!"（应为 %AGENT%）
        echo          这个 MAC 是否在 ai_device 表里：!DEVICE_MAC!
        echo          手工修（把 %AGENT% 换成本地那套）：docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "UPDATE ai_device SET agent_id='%AGENT%' WHERE mac_address='!DEVICE_MAC!'"
    )
    ) else (
        echo   [提示] ai_device 里还没有这块板子（MAC !DEVICE_MAC!）—— 本次不改绑定。
        echo          新板要先上电联网跑一次，云端才会自动给它建行；建完重跑本脚本即可。
        echo          查已有设备：docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "SELECT id,mac_address,agent_id FROM ai_device"
    )
) else (""")

rep("""        echo   [提示] 读不到云端数据库（Docker 没起？先跑菜单第 8 项）—— 本次不改绑定。
        echo          手工修：docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "UPDATE ai_device SET agent_id='%AGENT%' WHERE mac_address='%DEVICE_MAC%'"
    )
)
goto :eof
""",
"""        echo   [提示] 读不到云端数据库（Docker 没起？先跑菜单第 8 项）—— 本次不改绑定。
        echo          手工修：docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "UPDATE ai_device SET agent_id='%AGENT%' WHERE mac_address='!DEVICE_MAC!'"
    )
)
goto :eof

REM ===================================================================
REM  :resolve_mac —— 定下这次要改 ai_device 的哪一行（唯一实现 tools\\find-board-mac.ps1）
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
    for /f "usebackq tokens=*" %%m in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\\AITOY\\tools\\find-board-mac.ps1" -Mac %WANTMAC% 2^>nul`) do set DEVICE_MAC=%%m
) else (
    for /f "usebackq tokens=*" %%m in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\\AITOY\\tools\\find-board-mac.ps1" 2^>nul`) do set DEVICE_MAC=%%m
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
echo            1) 板子刚写完正在重启，USB 口还没重新枚举出来 -> 等两秒重跑本脚本；
echo            2) 板子在深睡 / USB 线是纯充电线 -> 敲一下板子或按 KEY，再跑菜单第 13 项 -^> 1 体检；
echo            3) 同时插了两块板子（认不出该用哪块）-^> 拔掉一块，或显式指定：
echo               flash-assets.bat %ROLE% %LANG% [COM口] d0:cf:13:31:64:48
echo          云端绑定要手工切的话：docker exec %DB% mysql -uroot -pxiaozhi_db_pw -N -B --default-character-set=utf8mb4 xiaozhi_esp32_server -e "UPDATE ai_device SET agent_id='%AGENT%' WHERE mac_address='^<板子MAC^>'"
goto :eof
""")

# ---- E) usage -------------------------------------------------------------
rep("""echo 用法: flash-assets.bat ^<角色^> ^<语言^> [COM口]
echo   角色: 见 powershell -NoProfile -File C:\\AITOY\\tools\\list-roles.ps1（15 个，如 santa / elf / tree）
echo   语言: zh en es
echo   例:   flash-assets.bat bear zh            （端口自动识别）
echo          flash-assets.bat santa zh COM7     （显式指定，优先）
echo   烧完会自动把云端绑定切到 ag^<角色^>_^<语言^>（缺该智能体时只提示、不改绑定）
""",
"""echo 用法: flash-assets.bat ^<角色^> ^<语言^> [COM口] [板子MAC]
echo   角色: 见 powershell -NoProfile -File C:\\AITOY\\tools\\list-roles.ps1（15 个，如 santa / elf / tree）
echo   语言: zh en es
echo   端口: 不写 = 自动识别；写了就用你给的（优先）
echo   板子MAC: 不写 = 自动识别（tools\\find-board-mac.ps1 从 USB 读）；
echo            写了就用你给的（优先）。**认不到时跳过绑定、只烧包**，并明确说"绑定未改"。
echo   例:   flash-assets.bat bear zh                                  （端口与 MAC 都自动识别）
echo          flash-assets.bat santa zh COM7                           （端口显式，MAC 自动）
echo          flash-assets.bat santa zh COM7 d0:cf:13:31:64:48        （端口与 MAC 都显式）
echo   烧完会自动把云端绑定切到 ag^<角色^>_^<语言^>（缺该智能体 / 缺该设备行时只提示、不改绑定）
""")

assert d != orig
open(P, "wb").write(d.replace("\n", "\r\n").encode("gbk"))
print("OK: flash-assets.bat rewritten (gbk + crlf). lines=%d" % len(d.split("\n")))
