# -*- coding: utf-8 -*-
"""bgm=hold 改动 —— touch-profiles.txt（UTF-8，无 BOM，CRLF），按行列表替换。"""

P = r"C:\AITOY\tools\touch-profiles.txt"
raw = open(P, "rb").read()
assert raw[:3] != b"\xef\xbb\xbf"
t = raw.decode("utf-8")
assert t.count("\n") == t.count("\r\n")
lines = t.split("\r\n")

def find_block(lines, block):
    n = len(block)
    hits = [i for i in range(len(lines) - n + 1) if lines[i:i + n] == block]
    assert len(hits) == 1, "expected 1 hit, got %d (%r...)" % (len(hits), block[0][:40])
    return hits[0]

def replace_block(lines, old, new, what):
    i = find_block(lines, old)
    lines[i:i + len(old)] = new
    print("  replaced", what, "at line", i + 1)

old_bgm_doc = """#    bgm           第 10 列（**可省，缺省 = on**）：第 5 个触点（音乐点，IO7）开不开。
#                  on  = 照旧：继承档位 sdkconfig 的 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL
#                        （今天四个档的底子都是 7 = IO7），摸它就随机放 bgm_1..3.ogg
#                  off = 生成 sdkconfig 时显式写 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0：
#                        第 5 个 pad 连通道都不注册 —— 不自触发、不放 bgm，也就不会
#                        AbortSpeaking/StopListening 打断正在播的触摸语音。
#                        开机日志打 "bgm=none (BGM pad disabled by config)"。
#                  不写第 10 列的老行 = on，行为与加这一列之前**逐字节一样**。""".split("\n")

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
#                         与 tools\\check-profiles.ps1 都按它判）。
#                  不写第 10 列的老行 = on，行为与加这一列之前**逐字节一样**。""".split("\n")
replace_block(lines, old_bgm_doc, new_bgm_doc, "bgm doc")

old_hist = ['#  "bgm pad=0 / play bgm=0 / touch 总数=0" 才算过关，否则回退备用方案（音乐点改长按 2 秒）。']
new_hist = old_hist + """#  2026-10-02 深夜（二）：备用方案扶正 —— 用户报"BGM 会打断触摸词与云端对话"。机理：
#  第 4 层 playing-guard 只覆盖本地 clip（doll_voice::IsLocalAudioPlaying()），**云端 TTS
#  期间不生效**；音乐点被播放声耦合触发后 AbortSpeaking/StopListening 就把对话掐了。
#  所以 cookie_r25 本行第 10 列 on -> hold（生成器写 CONFIG_ESP_SPOT_BGM_HOLD_MS=2000）：
#  短按什么都不做、长按 2 秒照旧放歌+接管。其余四档（santa / bear_teddy / elf /
#  cookie_r25_bgm）一个字段都没动 = 掩码后逐字节相同（_tmp\\_bin_identity_check.py）。""".split("\n")
replace_block(lines, old_hist, new_hist, "history note")

old_row = ['cookie_r25|cookie_r25|zh|v1b|belly|head|hat|foot|圣诞饼干·姜饼人款（四触点=肚子/头/帽子/脚）；音乐点 IO7 重开（2026-10-02 深夜：filter=on 四层过滤已治根，静止长测过关后恢复）；触摸过滤保持 on（2026-10-02 晚：电源瞬变消隐 / 毛刺过滤 / 冷却+突发抑制）|on|on']
new_row = ['cookie_r25|cookie_r25|zh|v1b|belly|head|hat|foot|圣诞饼干·姜饼人款（四触点=肚子/头/帽子/脚）；音乐点 IO7 = 长按 2 秒才放（2026-10-02 深夜：短按无效 —— 播放声耦合的尖刺不再能掐断触摸词/云端对话）；触摸过滤保持 on（2026-10-02 晚：电源瞬变消隐 / 毛刺过滤 / 冷却+突发抑制）|hold|on']
replace_block(lines, old_row, new_row, "cookie_r25 row")

old_spare = """# 备用行 cookie_r25_bgm：四触点与 cookie_r25 完全一样、音乐点也开着，但第 11 列没写
#   （filter=off）。2026-10-02 深夜起 cookie_r25 本行已是 bgm=on + filter=on；本行保留作
#   老档对照/回归基线（五档编译时一起编，掩码后必须逐字节相同），平时不烧。""".split("\n")
new_spare = """# 备用行 cookie_r25_bgm：四触点与 cookie_r25 完全一样、音乐点也开着，但第 10 列是 on
#   （点一下就放）、第 11 列没写（filter=off）。2026-10-02 深夜起 cookie_r25 本行已是
#   bgm=hold（长按 2 秒）+ filter=on；本行保留作**老档对照/回归基线** —— 它与
#   santa / bear_teddy / elf 一样，改完掩码后必须逐字节相同（五档编译时一起编），平时不烧。""".split("\n")
replace_block(lines, old_spare, new_spare, "spare row comment")

open(P, "wb").write("\r\n".join(lines).encode("utf-8"))
print("profiles OK")
