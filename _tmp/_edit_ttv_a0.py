# -*- coding: utf-8 -*-
"""touch-test-verify.ps1: A0 回读为空时要说清"这个 MAC 在 ai_device 里没有行"，
而不是打一句 `回读到的是「」，不是 ag_santa_zh`（新板第一次跑就是这种，看着像绑定错了）。"""
P = r"C:\AITOY\tools\touch-test-verify.ps1"
RAW = open(P, "rb").read()
assert RAW.startswith(b"\xef\xbb\xbf")
d = RAW[3:].decode("utf-8")
assert d.count("\r") == 0

old = """    if ($cloudAgent -ieq $Agent) {
        Add-Check "A0" "\u4e91\u7aef\u7ed1\u5b9a = $Agent\uff08SQL \u56de\u8bfb\uff09" "PASS" $evA0
    } else {
        Add-Check "A0" "\u4e91\u7aef\u7ed1\u5b9a = $Agent\uff08SQL \u56de\u8bfb\uff09" "FAIL" $evA0 ("\u56de\u8bfb\u5230\u7684\u662f\u300c$cloudAgent\u300d\uff0c\u4e0d\u662f $Agent \u2014\u2014 \u8dd1\u83dc\u5355\u7b2c 15 \u9879\u4f1a\u628a\u5b83\u5207\u8fc7\u6765")
    }"""
new = """    if ($cloudAgent -ieq $Agent) {
        Add-Check "A0" "\u4e91\u7aef\u7ed1\u5b9a = $Agent\uff08SQL \u56de\u8bfb\uff09" "PASS" $evA0
    } elseif ($cloudAgent -eq "" -or $cloudAgent -eq "NULL") {
        Add-Check "A0" "\u4e91\u7aef\u7ed1\u5b9a = $Agent\uff08SQL \u56de\u8bfb\uff09" "FAIL" $evA0 ("ai_device \u91cc\u6ca1\u6709 MAC=$DeviceId \u8fd9\u4e00\u884c\uff08\u65b0\u677f\u7b2c\u4e00\u6b21\u8dd1\u5c31\u662f\u8fd9\u6837\uff09\u2014\u2014 \u5148\u8ba9\u677f\u5b50\u914d\u7f51 + \u4e0a\u7535\u8054\u7f51\u8dd1\u4e00\u6b21\uff0c\u4e91\u7aef\u624d\u4f1a\u81ea\u52a8\u7ed9\u5b83\u5efa\u884c\uff1b\u7136\u540e\u8dd1\u83dc\u5355\u7b2c 15 \u9879\u628a\u7ed1\u5b9a\u5207\u5230 $Agent")
    } else {
        Add-Check "A0" "\u4e91\u7aef\u7ed1\u5b9a = $Agent\uff08SQL \u56de\u8bfb\uff09" "FAIL" $evA0 ("\u56de\u8bfb\u5230\u7684\u662f\u300c$cloudAgent\u300d\uff0c\u4e0d\u662f $Agent \u2014\u2014 \u8dd1\u83dc\u5355\u7b2c 15 \u9879\u4f1a\u628a\u5b83\u5207\u8fc7\u6765")
    }"""
assert d.count(old) == 1, "hits=%d" % d.count(old)
d = d.replace(old, new, 1)

# 验收记录里把 MAC 的来源也写清楚（是人给的还是认出来的）
old2 = '''    [void]$md.Add(("- \u4e32\u53e3\uff1a{0}    \u8bbe\u5907 MAC\uff1a{1}" -f $Port, $DeviceId))'''
assert d.count(old2) == 1, "report line hits=%d" % d.count(old2)
new2 = '''    [void]$md.Add(("- \u4e32\u53e3\uff1a{0}    \u8bbe\u5907 MAC\uff1a{1}" -f $Port, $DeviceId))
    [void]$md.Add(("- MAC \u6765\u6e90\uff1a{0}" -f $MacSrc))'''
d = d.replace(old2, new2, 1)

# 记录 $MacSrc
old3 = '''$macWhy = ""
if ([string]::IsNullOrWhiteSpace($DeviceId)) {'''
assert d.count(old3) == 1, "macsrc anchor hits=%d" % d.count(old3)
new3 = '''$macWhy = ""
$MacSrc = "\u4f60\u6307\u5b9a\u7684\uff08-DeviceId\uff09"
if ([string]::IsNullOrWhiteSpace($DeviceId)) {'''
d = d.replace(old3, new3, 1)

old4 = '''        Say ("  [MAC] \u81ea\u52a8\u8bc6\u522b\u5230\u677f\u5b50 {0}\uff08\u8981\u6307\u5b9a\u5c31\u52a0 -DeviceId\uff09" -f $DeviceId)'''
assert d.count(old4) == 1, "macmsg1 hits=%d" % d.count(old4)
d = d.replace(old4, old4 + '\n        $MacSrc = "\u81ea\u52a8\u8bc6\u522b\uff08tools\\find-board-mac.ps1 \u4ece USB \u8bfb\uff09"', 1)

old5 = '''        $macWhy = ("\u8ba4\u4e0d\u51fa\u677f\u5b50 MAC\uff1a{0}\u3002\u52a0 -DeviceId d0:cf:13:31:64:48 \u53ef\u663e\u5f0f\u6307\u5b9a" -f $script:AitoyMacWhy)'''
assert d.count(old5) == 1, "macmsg2 hits=%d" % d.count(old5)
d = d.replace(old5, old5 + '\n        $MacSrc = "\u8ba4\u4e0d\u51fa\u6765"', 1)

open(P, "wb").write(b"\xef\xbb\xbf" + d.encode("utf-8"))
print("OK touch-test-verify.ps1 A0/MAC-source messages improved")
