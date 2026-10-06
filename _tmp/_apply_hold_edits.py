# -*- coding: utf-8 -*-
"""bgm=hold 改动：touch-profiles.txt（UTF-8 CRLF）+ build-test-profile.bat（GBK CRLF）"""
import io, sys

def sub_once(text, old, new, what):
    n = text.count(old)
    assert n == 1, "expected 1 occurrence, got %d for %s" % (n, what)
    return text.replace(old, new)

# ---------------- touch-profiles.txt ----------------
P = r"C:\AITOY\tools\touch-profiles.txt"
raw = open(P, "rb").read()
assert raw[:3] != b"\xef\xbb\xbf"
t = raw.decode("utf-8")
assert t.count("\n") == t.count("\r\n")

old_bgm_doc = """#    bgm           第 10 列（**可省，缺省 = on**）：第 5 个触点（音乐点，IO7）开不开。
#                  on  = 照旧：继承档位 sdkconfig 的 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL
#                        （今天四个档的底子都是 7 = IO7），摸它就随机放 bgm_1..3.ogg
#                  off = 生成 sdkconfig 时显式写 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0：
#                        第 5 个 pad 连通道都不注册 —— 不自触发、不放 bgm，也就不会
#                        AbortSpeaking/StopListening 打断正在播的触摸语音。
#                        开机日志打 "bgm=none (BGM pad disabled by config)"。
#                  不写第 10 列的老行 = on，行为与加这一列之前**逐字节一样**。"""
new_bgm_doc = """#    bgm           第 10 列（**可省，缺省 = on**）：第 5 个触点（音乐点，IO7）怎么触发。
#                  on   = 照旧：继承档位 sdkconfig 的 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL
#                         （今天四个档的底子都是 7 = IO7），点（摸）它就随机放 bgm_1..3.ogg
#                  off  = 生成 sdkconfig 时显式写 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0：
#                         第 5 个 pad 连通道都不注册 —— 不自触发、不放 bgm，也就不会
#                         AbortSpeaking/StopListening 打断正在播的触摸语音。
#                         开机日志打 "bgm=none (BGM pad disabled by config)"。
#                  hold = 音乐点照开（通道同 on），但**长按 2 秒才放**（短按什么都不做）：
#                         生成器额外写 CONFIG_ESP_SPOT_BGM_HOLD_MS=2000（Kconfig：
#                         ESP_SPOT_BGM_HOLD_MS，0 = 点一下就放 = on 的行为）。
#                         病根：喇叭信号耦合进触摸长线 -> 音乐点被伪触发 -> 原回调
#                         AbortSpeaking + StopListening 把正在说的东西掐断，**云端 TTS
#                         也在内**（第 4 层 playing-guard 只挡本地 clip，管不到它）。
#                         长按档把"放歌 + 接管"只挂在 BUTTON_LONG_PRESS_START 上：耦合
#                         尖刺是毫秒级，iot_button 要求通道连续 active 满 2000ms
#                         （400 个 5ms tick）才发这个事件 —— 结构上到不了，不会再误触。
#                         开机日志在 "(threshold ...)" 后面多 ", bgm=hold2s"（生成器自检 9
#                         与 tools\check-profiles.ps1 都按它判）。
#                  不写第 10 列的老行 = on，行为与加这一列之前**逐字节一样**。"""
t = sub_once(t, old_bgm_doc, new_bgm_doc, "bgm doc")

old_hist = """#  "bgm pad=0 / play bgm=0 / touch 总数=0" 才算过关，否则回退备用方案（音乐点改长按 2 秒）。
"""
new_hist = """#  "bgm pad=0 / play bgm=0 / touch 总数=0" 才算过关，否则回退备用方案（音乐点改长按 2 秒）。
#  2026-10-02 深夜（二）：备用方案扶正 —— 用户报"BGM 会打断触摸词与云端对话"。机理：
#  第 4 层 playing-guard 只覆盖本地 clip（doll_voice::IsLocalAudioPlaying()），**云端 TTS
#  期间不生效**；音乐点被播放声耦合触发后 AbortSpeaking/StopListening 就把对话掐了。
#  所以 cookie_r25 本行第 10 列 on -> hold（生成器写 CONFIG_ESP_SPOT_BGM_HOLD_MS=2000）：
#  短按什么都不做、长按 2 秒照旧放歌+接管。其余四档（santa / bear_teddy / elf /
#  cookie_r25_bgm）一个字段都没动 = 掩码后逐字节相同（_tmp\_bin_identity_check.py）。
"""
t = sub_once(t, old_hist, new_hist, "history note")

old_row = "|圣诞饼干·姜饼人款（四触点=肚子/头/帽子/脚）；音乐点 IO7 重开（2026-10-02 深夜：filter=on 四层过滤已治根，静止长测过关后恢复）；触摸过滤保持 on（2026-10-02 晚：电源瞬变消隐 / 毛刺过滤 / 冷却+突发抑制）|on|on"
new_row = "|圣诞饼干·姜饼人款（四触点=肚子/头/帽子/脚）；音乐点 IO7 = **长按 2 秒才放**（2026-10-02 深夜：短按无效 —— 播放声耦合的尖刺不再能掐断触摸词/云端对话）；触摸过滤保持 on（2026-10-02 晚：电源瞬变消隐 / 毛刺过滤 / 冷却+突发抑制）|hold|on"
t = sub_once(t, old_row, new_row, "cookie_r25 row")

old_spare = """# 备用行 cookie_r25_bgm：四触点与 cookie_r25 完全一样、音乐点也开着，但第 11 列没写
#   （filter=off）。2026-10-02 深夜起 cookie_r25 本行已是 bgm=on + filter=on；本行保留作
#   老档对照/回归基线（五档编译时一起编，掩码后必须逐字节相同），平时不烧。"""
new_spare = """# 备用行 cookie_r25_bgm：四触点与 cookie_r25 完全一样、音乐点也开着，但第 10 列是 on
#   （点一下就放）、第 11 列没写（filter=off）。2026-10-02 深夜起 cookie_r25 本行已是
#   bgm=hold（长按 2 秒）+ filter=on；本行保留作**老档对照/回归基线** —— 它与
#   santa / bear_teddy / elf 一样，改完掩码后必须逐字节相同（五档编译时一起编），平时不烧。"""
t = sub_once(t, old_spare, new_spare, "spare row comment")

open(P, "wb").write(t.encode("utf-8"))
print("profiles OK")

# ---------------- build-test-profile.bat (GBK) ----------------
B = r"C:\AITOY\build-test-profile.bat"
raw = open(B, "rb").read()
b = raw.decode("gbk")
assert b.count("\n") == b.count("\r\n")

b = sub_once(b, """REM       bgm=off 时再显式写上 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0（第 5 个 pad 连
REM       通道都不注册 = 不自触发、不放 bgm、不打断别的播放）；bgm=on 时这一项
REM       **一个字节都不改**，照档位 sdkconfig 的原值编（今天 = 7 = IO7）。
REM    3) 编到 build-^<产品tag^>\ 然后自检 8 条，缺一条就非零退出""",
"""REM       bgm=off 时再显式写上 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0（第 5 个 pad 连
REM       通道都不注册 = 不自触发、不放 bgm、不打断别的播放）；bgm=on 时这一项
REM       **一个字节都不改**，照档位 sdkconfig 的原值编（今天 = 7 = IO7）；
REM       bgm=hold 时通道同 on，另外显式写 CONFIG_ESP_SPOT_BGM_HOLD_MS=2000：
REM       音乐点改成**长按 2 秒才放**（短按什么都不做）—— 播放声耦合的尖刺够不到时长。
REM    3) 编到 build-^<产品tag^>\ 然后自检 9 条，缺一条就非零退出""", "bat header a")

b = sub_once(b, """REM  自检 8 条（缺一条就报错退出：不让人拿"看着像这款产品、其实没编进去"的 bin 去烧；""",
"""REM  自检 9 条（缺一条就报错退出：不让人拿"看着像这款产品、其实没编进去"的 bin 去烧；""", "bat header b")

b = sub_once(b, """REM    7) 第 5 个 pad（音乐点）与本档第 10 列 bgm 一致：off 时 sdkconfig.h 里
REM       CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0 且 bin 里有 "bgm=none (BGM pad disabled
REM       by config)"；on 时 sdkconfig.h 里是档位给的值（今天 7）且 bin 里有 "bgm=IO7\"""",
"""REM    7) 第 5 个 pad（音乐点）与本档第 10 列 bgm 一致：off 时 sdkconfig.h 里
REM       CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0 且 bin 里有 "bgm=none (BGM pad disabled
REM       by config)"；on / hold 时 sdkconfig.h 里是档位给的值（今天 7）且 bin 里有 "bgm=IO7\"""", "bat item7")

b = sub_once(b, """REM       burst 250ms, playing-guard)"；off 时反过来（两处都不许出现 —— 一行过滤代码都不许编进去）
REM
REM  不带 flash = 只编译（一个字都不烧）。""",
"""REM       burst 250ms, playing-guard)"；off 时反过来（两处都不许出现 —— 一行过滤代码都不许编进去）
REM    9) 音乐点触发方式与本档第 10 列一致：hold 时 sdkconfig.h 里
REM       "#define CONFIG_ESP_SPOT_BGM_HOLD_MS 2000" 且 bin 里有 ", bgm=hold2s"（长按档的
REM       开机日志后缀）；on / off 时反过来 —— sdkconfig.h 里是 0、bin 里不许有 ", bgm=hold"
REM       （长按那套代码一行都不许编进去，老档 bin 才逐字节不变）
REM
REM  不带 flash = 只编译（一个字都不烧）。""", "bat item9")

b = sub_once(b, """set "P_BGMOK="
if /i "!P_BGM!"=="on"  set "P_BGMOK=1"
if /i "!P_BGM!"=="off" set "P_BGMOK=1\"""",
"""set "P_BGMOK="
if /i "!P_BGM!"=="on"   set "P_BGMOK=1"
if /i "!P_BGM!"=="off"  set "P_BGMOK=1"
if /i "!P_BGM!"=="hold" set "P_BGMOK=1\"""", "bat validate")

b = sub_once(b, """REM ---- 第 5 个 pad（音乐点）：第 10 列 bgm = on（缺省）/ off ----
REM   on  = 继承档位 sdkconfig 的 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL，**一个字节都不改**：
REM         老产品档（不写第 10 列的行）行为与加这一列之前逐字节一样。
REM   off = 生成 sdkconfig 时显式写 0：第 5 个 pad 连通道都不注册（不自触发、不放
REM         bgm、不打断别的播放），开机日志打 "bgm=none (BGM pad disabled by config)"。""",
"""REM ---- 第 5 个 pad（音乐点）：第 10 列 bgm = on（缺省）/ off / hold ----
REM   on   = 继承档位 sdkconfig 的 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL，**一个字节都不改**：
REM          老产品档（不写第 10 列的行）行为与加这一列之前逐字节一样。
REM   off  = 生成 sdkconfig 时显式写 0：第 5 个 pad 连通道都不注册（不自触发、不放
REM          bgm、不打断别的播放），开机日志打 "bgm=none (BGM pad disabled by config)"。
REM   hold = 通道同 on（继承档位值），另外写 CONFIG_ESP_SPOT_BGM_HOLD_MS=2000：音乐点
REM          改成**长按 2 秒才放**（短按什么都不做，只留一条 DEBUG 日志桩）—— 播放声
REM          耦合的毫秒级尖刺结构上到不了 2000ms，不会再掐断触摸词/云端对话；长按照旧
REM          （AbortSpeaking + StopListening + PlayRandomBgm）。开机日志在 "(threshold ...)"
REM          后面多 ", bgm=hold2s"（生成器自检 9 与 check-profiles.ps1 都按它判）。""", "bat bgm doc")

b = sub_once(b, """if /i "!P_BGM!"=="on" if "!BGM_EFF!"=="0" echo    [提示] 档位 sdkconfig 里音乐点本来就是 0 —— 这一档 bgm=on 也等于关。
""",
"""if /i "!P_BGM!"=="on" if "!BGM_EFF!"=="0" echo    [提示] 档位 sdkconfig 里音乐点本来就是 0 —— 这一档 bgm=on 也等于关。
REM  长按档（hold）：通道同 on，额外把 CONFIG_ESP_SPOT_BGM_HOLD_MS 与开机日志后缀
REM  定下来。2000 = 用户口径（按住 2 秒才放）；改这个数要三个地方一起改：
REM  本行 / touch-profiles.txt 第 10 列说明 / check-profiles.ps1 的 hold 检查（都按 2000）。
set "BGM_HOLD_MS="
set "BGM_HOLD_TAG="
if /i "!P_BGM!"=="hold" (
    set "BGM_HOLD_MS=2000"
    set "BGM_HOLD_TAG=, bgm=hold2s"
    if "!BGM_EFF!"=="0" echo    [提示] 档位 sdkconfig 里音乐点本来就是 0 —— 这一档 bgm=hold 也等于关（长按也不会有东西放）。
)
""
