# -*- coding: utf-8 -*-
# 给 tools\touch-profiles.txt 加第 10 列 bgm（UTF-8 无 BOM + CRLF 保持不变）
import io, sys

P = r"C:\AITOY\tools\touch-profiles.txt"
raw = open(P, "rb").read()
assert raw[:3] != b"\xef\xbb\xbf", "unexpected BOM"
t = raw.decode("utf-8")
assert t.count("\n") == t.count("\r\n"), "not pure CRLF"
t = t.replace("\r\n", "\n")

# ---- 1) 文件头说明：加 bgm 列的说明 ----
old_hdr_tail = """#  ENCODING RULE: 本文件是 UTF-8 + CRLF。数据行的**第 8 列之外**（备注）可以写中文；
#  前 8 列请保持 ASCII —— cmd 的 for /f 与 PowerShell 都要按 | 切这 8 列，
#  备注永远在最后、永远不参与解析（生成器只取前 8 列，第 8 列还会再按 | 切一刀）。
"""
new_hdr_tail = """#  ENCODING RULE: 本文件是 UTF-8 + CRLF。数据行的**第 9 列**（备注）可以写中文；
#  其余各列请保持 ASCII —— cmd 的 for /f 与 PowerShell 都要按 | 切列，
#  备注不参与解析（生成器只取第 1~8 列 + 第 10 列；第 8 列还会再按 | 切一刀）。
"""
assert old_hdr_tail in t
t = t.replace(old_hdr_tail, new_hdr_tail)

old_intro = """#  产品里，每个产品四个触点答的台词不一样（例：小熊 = 手/脚/肚子/头）。以前这件事
#  只有"生产映射 / 测试映射"两个全局开关，加一款产品就要改固件代码。现在每款产品
#  就是这张表里的一行：哪四个功能 + 用哪一档灵敏度，编出来的 bin 自己会在开机日志里
#  把**真实映射**打出来（"touch pads ready (profile): IO3=belly(4) ..."）。
"""
new_intro = """#  产品里，每个产品四个触点答的台词不一样（例：小熊 = 手/脚/肚子/头）。以前这件事
#  只有"生产映射 / 测试映射"两个全局开关，加一款产品就要改固件代码。现在每款产品
#  就是这张表里的一行：哪四个功能 + 用哪一档灵敏度 + 第 5 个触点（音乐点 IO7）开不开，
#  编出来的 bin 自己会在开机日志里把**真实映射**打出来（"touch pads ready (profile):
#  IO3=belly(4) ... bgm=IO7" 或 "... bgm=none (BGM pad disabled by config)"）。
"""
assert old_intro in t
t = t.replace(old_intro, new_intro)

old_remark = """#    remark        备注（中文，随便写，不参与解析；不要写 | ）
"""
new_remark = """#    remark        备注（第 9 列，中文，随便写，不参与解析；不要写 | ）
#    bgm           第 10 列（**可省，缺省 = on**）：第 5 个触点（音乐点，IO7）开不开。
#                  on  = 照旧：继承档位 sdkconfig 的 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL
#                        （今天四个档的底子都是 7 = IO7），摸它就随机放 bgm_1..3.ogg
#                  off = 生成 sdkconfig 时显式写 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0：
#                        第 5 个 pad 连通道都不注册 —— 不自触发、不放 bgm，也就不会
#                        AbortSpeaking/StopListening 打断正在播的触摸语音。
#                        开机日志打 "bgm=none (BGM pad disabled by config)"。
#                  不写第 10 列的老行 = on，行为与加这一列之前**逐字节一样**。
#                  什么时候用 off：IO7 还没接线 / 线松了（浮空通道读噪声会自触发），
#                  或者这一款产品不要背景音乐。接线修好后把 off 改回 on 重编重烧即可。
"""
assert old_remark in t
t = t.replace(old_remark, new_remark)

# ---- 2) 表头加 |bgm ----
old_head = "product_tag|role_slug|lang|level_tag|io3|io9|io13|io14|remark\n"
new_head = "product_tag|role_slug|lang|level_tag|io3|io9|io13|io14|remark|bgm\n"
assert t.count(old_head) == 1
t = t.replace(old_head, new_head)

# ---- 3) 已知产品档说明补一句 ----
old_note = """#  已知的两条产品档：santa（= 现网 build-test-v1b 的映射，定稿）与 bear_teddy
#  （四触点 = 手/脚/肚子/头，泰迪熊）。
"""
new_note = """#  现有产品档：santa / bear_teddy / cookie_r25 / elf（+ 备用行 cookie_r25_bgm）。
#  2026-10-02：cookie_r25 那块板（d0:cf:13:31:63:d4）的 IO7 音乐点没接线、浮空自触发
#  （放着不动半分钟就自己放 bgm，而 BGM 一响会让路 = AbortSpeaking + StopListening，
#  把正在播的触摸语音打断），所以它这一行的第 10 列改成 off。四个触点一个没动。
"""
assert old_note in t
t = t.replace(old_note, new_note)

# ---- 4) cookie_r25 行：加 |off ----
old_row = "cookie_r25|cookie_r25|zh|v1b|belly|head|hat|foot|圣诞饼干·姜饼人款（四触点=肚子/头/帽子/脚）\n"
new_row = ("cookie_r25|cookie_r25|zh|v1b|belly|head|hat|foot|"
           "圣诞饼干·姜饼人款（四触点=肚子/头/帽子/脚）；音乐点 IO7 已关（2026-10-02：自触发+打断触摸语音）|off\n")
assert t.count(old_row) == 1, "cookie_r25 row not found exactly once"
t = t.replace(old_row, new_row)

# ---- 5) 新增备用行 cookie_r25_bgm（放最后，不动已有行序）----
assert t.endswith("elf|elf|zh|v1b|belly|hand|hat|foot|圣诞精灵·中文（四触点=肚子/手/帽子/脚）\n")
t += ("# 备用行 cookie_r25_bgm：四触点与 cookie_r25 完全一样，只多一个\"音乐点开着\"。\n"
      "#   等 IO7 接线修好、要恢复背景音乐时用它（build-test-profile.bat cookie_r25_bgm）。\n"
      "#   今天不编、不烧：留着就是那条回去的路。\n"
      "cookie_r25_bgm|cookie_r25|zh|v1b|belly|head|hat|foot|（音乐点待接线修好后启用）|on\n")

open(P, "wb").write(t.replace("\n", "\r\n").encode("utf-8"))
print("OK wrote", P)
