# -*- coding: utf-8 -*-
# A2 的抬头不写死「圣诞老人」：改成按**本次产品档**的角色/语言从角色表反查显示名。
# 例：产品档 bear_teddy（bear_r08/zh）-> 唤醒「圣诞小熊」；santa 档 -> 唤醒「圣诞老人」（与原文案一致）。
# 只改抬头文案 + 加一个变量；A2 的判据（Wake word detected / play wake.ogg / 静音窗）一个字不动。
import sys
P = r'C:\AITOY\tools\touch-test-verify.ps1'
raw = open(P, 'rb').read()
txt = raw.decode('utf-8-sig')

# 1) 插入"本档唤醒显示名"变量（放在产品档那一段的打印之前）
anchor1 = 'Say ("  [产品档] {0}   角色 {1} / 语言 {2}   档位 {3}" -f $Pf.Tag, $Pf.Role, $Pf.Lang, $Pf.Level)'
ins1 = ('# A2 抬头用的"本档唤醒名"：按产品档的角色/语言从角色表（voices.json 的 wake_display）反查。\r\n'
        '# 拿不到就退回 "角色-语言" —— 绝不写死某一句（原先把"圣诞老人"写死了，熊档一跑就会挂错名）。\r\n'
        '$wakeName = ("{0}-{1}" -f $Pf.Role, $Pf.Lang)\r\n'
        'if (-not [string]::IsNullOrWhiteSpace($Pf.Role)) {\r\n'
        '    $slotHit = @(Get-DollSlots | Where-Object { $_.Role -eq $Pf.Role -and $_.Lang -eq $Pf.Lang })\r\n'
        '    if ($slotHit.Count -ge 1 -and -not [string]::IsNullOrWhiteSpace($slotHit[0].Display)) { $wakeName = [string]$slotHit[0].Display }\r\n'
        '}\r\n'
        + anchor1)
n = txt.count(anchor1)
if n != 1:
    print('FAIL anchor1: %d' % n); sys.exit(1)
txt = txt.replace(anchor1, ins1)

# 2) 三处 A2 抬头 -> 用变量
old2 = 'Add-Check "A2" "唤醒「圣诞老人」-> 本地 wake.ogg 完整播完"'
new2 = 'Add-Check "A2" ("唤醒「{0}」-> 本地 wake.ogg 完整播完" -f $wakeName)'
n2 = txt.count(old2)
if n2 != 5:
    print('FAIL anchor2: %d (want 5)' % n2); sys.exit(1)
txt = txt.replace(old2, new2)

out = txt.encode('utf-8-sig')
open(P, 'wb').write(out)
print('OK  A2 title de-hardcoded (%d sites); %d -> %d bytes' % (n2, len(raw), len(out)))
