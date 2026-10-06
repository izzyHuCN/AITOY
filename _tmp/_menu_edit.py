# -*- coding: utf-8 -*-
# 菜单第 15/16 项对齐（GBK + CRLF 保持）：三处最小改动 + 一处补写
import sys, io

P = r'C:\AITOY\ESP-Spot测试菜单.bat'
raw = open(P, 'rb').read()
txt = raw.decode('gbk')
if '\r\n' not in txt:
    print('WARN: no CRLF found')
edits = []

# ---- 1) 菜单第 15 项的抬头：现在先选产品档（回车=santa），抬头必须照实说 ----
old1 = 'echo   15. 玩偶触摸测试              （santa·zh + 测试映射固件：选档 v1b定稿/v1/v2/v2s/基线/自定义 + 圣诞包 + 绑 ag_santa_zh）'
new1 = 'echo   15. 玩偶触摸测试              （先选产品档：回车=santa·zh，另有 bear_teddy 小熊；固件走真实映射 + 资源包 + 绑 ag_角色_语言；再选档 v1b定稿/v1/v2/v2s/基线/自定义）'
edits.append(('menu-label-15', old1, new1))

# ---- 2) 第 15 项说明里两行没转义的尖括号（cmd 会当成重定向：现网跑会打"系统找不到指定的文件"）----
old2 = 'echo     2. 烧 <角色>-<语言>-assets.bin 到资源分区（约 1 分钟）'
new2 = 'echo     2. 烧 ^<角色^>-^<语言^>-assets.bin 到资源分区（约 1 分钟）'
edits.append(('lt-escape-2', old2, new2))

old3 = 'echo     3. 把云端绑定切到 ag_<角色>_<语言>'
new3 = 'echo     3. 把云端绑定切到 ag_^<角色^>_^<语言^>'
edits.append(('lt-escape-3', old3, new3))

# ---- 3) 第 16 项动作表：四个触点按**本次产品档**打印（不再写死 santa 的鼻子/帽子）----
old4 = ('echo     （具体的四个触点按**上面的产品档**来 —— 不同产品答的台词不一样，\r\n'
        'echo       santa 档 = IO13 肚子 / IO14 脖子 / IO3 鼻子 / IO9 帽子）\r\n'
        'echo     1 说唤醒词（santa 档 =「圣诞老人」）   2 IO13 摸两下\r\n'
        'echo     3 IO14 摸两下              4 IO3 短按 + 长按\r\n'
        'echo     5 IO9 摸一下               6 IO7 音乐点 摸一下\r\n'
        'echo     7 摇一摇                   8 唤醒后说一句话（santa 档 =「讲个圣诞故事」）')
new4 = ('if defined PVTAG (\r\n'
        'echo     （四个触点按**上面的产品档**来 —— 不同产品答的台词不一样；\r\n'
        'echo       本档 !PVTAG! = IO13 !PVIO13! / IO14 !PVIO14! / IO3 !PVIO3! / IO9 !PVIO9!）\r\n'
        'echo     1 说唤醒词（角色 !PVROLE!，唤醒词见身份卡）   2 IO13 摸两下 -^> !PVIO13!\r\n'
        'echo     3 IO14 摸两下 -^> !PVIO14!          4 IO3 短按 + 长按 -^> !PVIO3!\r\n'
        'echo     5 IO9 摸一下 -^> !PVIO9!            6 IO7 音乐点 摸一下（bgm_1..3 随机）\r\n'
        'echo     7 摇一摇                         8 唤醒后说一句话（角色 !PVROLE!）\r\n'
        ') else (\r\n'
        'echo     （本项还没记录产品档 —— 按 santa 档的动作表；第 15 项选完产品档后这里会换成那一档）\r\n'
        'echo       santa 档 = IO13 肚子 hand / IO14 脖子 foot / IO3 鼻子 nose / IO9 帽子 hat）\r\n'
        'echo     1 说唤醒词（santa 档 =「圣诞老人」）   2 IO13 摸两下\r\n'
        'echo     3 IO14 摸两下              4 IO3 短按 + 长按\r\n'
        'echo     5 IO9 摸一下               6 IO7 音乐点 摸一下\r\n'
        'echo     7 摇一摇                   8 唤醒后说一句话（santa 档 =「讲个圣诞故事」）\r\n'
        ')')
edits.append(('item16-action-table', old4, new4))

# ---- 4) 第 15 项把**映射**也写进 _tmp\touch-level.txt（用户要求：档位/映射都要落盘）----
old5 = ('>>"!LVFILE!" echo burner=build-test-sens.bat !LVTAG!\r\n'
        '>>"!LVFILE!" echo product_tag=!PVTAG!\r\n')
new5 = ('>>"!LVFILE!" echo burner=build-test-sens.bat !LVTAG!\r\n'
        '>>"!LVFILE!" echo product_tag=!PVTAG!\r\n'
        '>>"!LVFILE!" echo role=!PVROLE!\r\n'
        '>>"!LVFILE!" echo lang=!PVLANG!\r\n'
        '>>"!LVFILE!" echo io3=!PVIO3!\r\n'
        '>>"!LVFILE!" echo io9=!PVIO9!\r\n'
        '>>"!LVFILE!" echo io13=!PVIO13!\r\n'
        '>>"!LVFILE!" echo io14=!PVIO14!\r\n'
        '>>"!LVFILE!" echo map=!PVMAP!\r\n')
edits.append(('level-file-map', old5, new5))

ok = True
for name, old, new in edits:
    n = txt.count(old)
    if n != 1:
        print('FAIL  %-22s found %d occurrences (want 1)' % (name, n))
        ok = False
    else:
        txt = txt.replace(old, new)
        print('OK    %-22s replaced' % name)
if not ok:
    print('nothing written')
    sys.exit(1)

out = txt.encode('gbk', 'strict')
open(P, 'wb').write(out)
print('written: %d -> %d bytes' % (len(raw), len(out)))
