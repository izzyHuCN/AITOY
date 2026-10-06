# -*- coding: utf-8 -*-
"""build-test-sens.bat 加 v1 档（GBK + CRLF，原样保留其它内容）"""
import io
P = r"C:\AITOY\build-test-sens.bat"
CR = "\r\n"
def L(s):
    return s.replace("\n", CR)
t = io.open(P, "r", encoding="gbk", newline="").read()
o = t
def rep(a, b):
    global t
    a, b = L(a), L(b)
    assert t.count(a) == 1, "anchor x%d: %r" % (t.count(a), a[:70])
    t = t.replace(a, b)

# ---------- 1) 文件头：档位说明 ----------
rep(r"""REM  档位（阈值 = (当前值-静止值)/静止值，达到阈值就算"摸到"；越低越灵）：
REM
REM    [主推] v2  -> 0.035  时序/滤波同档3 + **摇晃降敏**（真机反馈后的默认档）
REM    [基线] base-> 0.060  与 build-test 同一套参数（新编到 build-test-v0\；
REM                           build-test\ 那份是留着对比的旧 bin，一个字都不动）
REM    [对比] v2s -> 0.020  同上，只把阈值再压低（更灵）
""",
r"""REM  档位（阈值 = (当前值-静止值)/静止值，达到阈值就算"摸到"；越低越灵）：
REM
REM    [主推] v1  -> 0.050  基线0.06 只降**一小步** + 摇晃只**轻微**降敏
REM                           （2026-09-29 晚：真机反馈 v2/v2s 调得太猛 ——
REM                            触点太灵、摇晃太钝，所以 v1 每项只动一点）
REM    [上次] v2  -> 0.035  时序/滤波同档3 + **摇晃降敏**（偏猛，留作对照）
REM    [基线] base-> 0.060  与 build-test 同一套参数（新编到 build-test-v0\；
REM                           build-test\ 那份是留着对比的旧 bin，一个字都不动）
REM    [对比] v2s -> 0.020  同上，只把阈值再压低（更灵）
""")

# ---------- 2) 摇晃降敏说明段 ----------
rep(r"""REM  摇晃降敏（v2/v2s 才有；真实参数与理由见 config.h 的"摇晃/推挤降敏"那一段）：
REM      push 阈值 0.15g -> 0.30g、涌起保持 40 -> 80ms、转动门限 60 -> 40dps、
REM      shake 峰值 1.8g -> 2.5g / 3 -> 4 个峰 / 冷却 600 -> 1500ms、
REM      板级"摇晃唤醒"冷却 1s -> 3s（原来写死在 esp_spot_board_push.cc）。
REM      目标：轻轻碰 / 拿起来 / 走人经过都不触发，明显摇一下才触发。
""",
r"""REM  摇晃降敏（v1/v2/v2s 才有；真实参数与理由见 config.h 的"摇晃/推挤降敏"那一段）：
REM      [v1 微调，本次主推] push 0.15g->0.20g、保持 40->50ms、门限 60->55dps、
REM         shake 峰值 1.8g->2.0g、3 个峰 / 冷却 600ms **保持旧值不动**、
REM         板级"摇晃唤醒"冷却 1s->1.5s
REM      [v2/v2s 偏猛] push 0.30g、80ms、40dps、2.5g / 4 个峰 / 1500ms、冷却 3s
REM      目标：轻轻碰 / 拿起来 / 走人经过都不触发，明显摇一下才触发；
REM      v1 就是"只比原来钝一点点"，不是 v2 那种成倍地拧。
""")

# ---------- 3) 档位块：插在 set LEVEL=%~1 之后 ----------
rep(r"""set XZ=C:\AITOY\esp-spot\example\xiaozhi_wakeword_up
set LEVEL=%~1

""",
r"""set XZ=C:\AITOY\esp-spot\example\xiaozhi_wakeword_up
set LEVEL=%~1

REM  ---- v1 微调档（2026-09-29 晚，本次主推）--------------------------
REM  用户口径：上次调得太猛（触点太灵、摇晃太钝），这次每项只动一小步。
REM  触摸 0.060 -> 0.050（只降 0.01，不再用 0.035/0.020）；
REM  摇晃 push 0.15g->0.20g / 保持 40->50ms / 门限 60->55dps / 板级冷却 1s->1.5s；
REM  shake 峰值 1.8g->2.0g，shake 峰数 3 与冷却 600ms 保持旧值。
REM  时序/滤波（charge 234 / 全扫 11ms）与基线一致，一个字没动。
if /i "%LEVEL%"=="v1" (
    set MILLI=50
    set PAT=0.05
    set SENSLEVEL=7
    set PUSHMG=200
    set DIR=build-test-v1
    set SDKCONF=%XZ%\sdkconfig.console-test-v1
    set VARIANT=档v1 阈值0.050（基线0.06 只降一小步）+ 摇晃轻微降敏（本次主推）
    goto :level_ok
)

""")

# ---------- 4) 用法提示 ----------
rep(r"""echo [用法] build-test-sens.bat base^|v2^|v2s^|2^|3^|4 [flash [COMx]]
echo        v2  = 阈值0.035 + 摇晃降敏（主推，菜单第 15 项的默认档）
echo        v2s = 阈值0.020 + 摇晃降敏（更灵，供对比）
echo        base = 基线0.06（与 build-test 同参数；那份 build-test\ 的 bin 不动）
echo        2/3/4 = 旧三档 0.035 / 0.015 / 0.008（无摇晃降敏，单变量对照）
echo        只编译不烧录：build-test-sens.bat v2
echo        编译并烧录  ：build-test-sens.bat v2 flash COM5
""",
r"""echo [用法] build-test-sens.bat v1^|v2^|v2s^|base^|2^|3^|4 [flash [COMx]]
echo        v1  = 阈值0.050 + 摇晃轻微降敏（主推，菜单第 15 项的默认档）
echo        v2  = 阈值0.035 + 摇晃降敏（上次那个，偏猛，留作对照）
echo        v2s = 阈值0.020 + 摇晃降敏（更灵，供对比）
echo        base = 基线0.06（与 build-test 同参数；那份 build-test\ 的 bin 不动）
echo        2/3/4 = 旧三档 0.035 / 0.015 / 0.008（无摇晃降敏，单变量对照）
echo        只编译不烧录：build-test-sens.bat v1
echo        编译并烧录  ：build-test-sens.bat v1 flash COM5
""")

# ---------- 5) 自检 4/4 的错误话术 ----------
rep(r"""    echo         本档要求的摇晃阈值没编进去：v2/v2s 要 300（降敏），旧三档要 150（现状）
""",
r"""    echo         本档要求的摇晃阈值没编进去：v1 要 200，v2/v2s 要 300，base/旧三档要 150
""")
rep(r"""REM 自检 4/4：摇晃降敏（v2/v2s = 300，旧三档 = 150 即"没降敏"）——
""",
r"""REM 自检 4/4：摇晃降敏（v1 = 200 轻微，v2/v2s = 300，base/旧三档 = 150 即"没降敏"）——
""")

# ---------- 6) 烧录后的话术 ----------
rep(r"""echo      开机日志应有：touch sensitivity: threshold=%PAT% ^(sens level %SENSLEVEL%^)
echo                     与 motion desense: push_threshold_mg=%PUSHMG% ...
""",
r"""echo      开机日志应有：touch sensitivity: threshold=%PAT% ^(sens level %SENSLEVEL%^)
echo                     与 motion desense: push_threshold_mg=%PUSHMG% ...
echo                     第 16 项验收按**阈值数值**比对（自定义档也认），并把 motion desense 那行记进验收记录。
""")

assert t != o
io.open(P, "w", encoding="gbk", newline="").write(t)
print("[ok] build-test-sens.bat 已加 v1 档；字节数", len(t.encode("gbk")))
