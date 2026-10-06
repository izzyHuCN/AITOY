# -*- coding: utf-8 -*-
# A1c 的报错文案：唤醒词+显示名在角色表里不唯一时（45 套里 39 组是这种"同名双胞胎"，
# 例 bear-zh 与 bear_r08-zh 的唤醒词与显示名一字不差），原文案只说"认出来是「」"，
# 看的人会以为自己烧错了固件。这里把"是歧义、不是错"讲清楚，并指向决定性的一条（A0 回读）。
# 只改**文案**：PASS/FAIL 的判据一个字不动。
import sys
P = r'C:\AITOY\tools\touch-test-verify.ps1'
raw = open(P, 'rb').read()
txt = raw.decode('utf-8-sig')

old = '    Add-Check "A1c" "板子身份 = $Slot，线路 = 自建智控台" "FAIL" $evA1c ("板上这一套认出来是「$wakeFound」，不是 $Slot（唤醒词「$($bi.Wake)」显示名「$($bi.WakeDisplay)」）")'
new = ('    $a1cWhy = ("板上这一套认出来是「$wakeFound」，不是 $Slot（唤醒词「$($bi.Wake)」显示名「$($bi.WakeDisplay)」）")\r\n'
       '    #  唤醒词+显示名不唯一 = 角色表里本来就是"同名双胞胎"（基础角色与它的 _rNN 变体共用\n'
       '    #  同一句唤醒词与同一个显示名，45 套里 39 组如此：bear/bear_r08、santa/santa_r05...）。\n'
       '    #  这种时候 A1c 分不出是哪一套 —— 不是"烧错了"，别让看的人误会。决定性的那条是\n'
       '    #  A0（SQL 回读 agent_id）与 A3（四个触点答什么），A1c 只在这里把话说明白。\n'
       '    if ($r.Candidates.Count -gt 1) {\r\n'
       '        $twins = @($r.Candidates | ForEach-Object { ("{0}-{1}" -f $_.Role, $_.Lang) })\r\n'
       '        $a1cWhy += ("。这一对唤醒词+显示名在角色表里对应 {0} 套（{1}）—— 光看开机日志分不出是哪一套（不是烧错了）。板上到底是哪一套看 A0 的 SQL 回读（应 = {2}）与 A3 的四个触点" -f $r.Candidates.Count, ($twins -join " / "), $Agent)\r\n'
       '    }\r\n'
       '    Add-Check "A1c" "板子身份 = $Slot，线路 = 自建智控台" "FAIL" $evA1c $a1cWhy')

n = txt.count(old)
if n != 1:
    print('FAIL: found %d occurrences (want 1)' % n)
    sys.exit(1)
txt = txt.replace(old, new)
out = txt.encode('utf-8-sig')   # 保持 UTF-8 BOM
if b'\r' in out:
    print('WARN: CR present in result')
open(P, 'wb').write(out)
print('OK  A1c message improved; %d -> %d bytes' % (len(raw), len(out)))
