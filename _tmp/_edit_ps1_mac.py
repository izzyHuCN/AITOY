# -*- coding: utf-8 -*-
"""Byte-safe UTF-8 BOM + LF edits: wire MAC autodetect into real-device entries."""
import io

BOM = b"\xef\xbb\xbf"

def load(p):
    d = open(p, "rb").read()
    assert d.startswith(BOM), p
    d = d[3:]
    assert d.count(b"\r") == 0, ("unexpected CR in " + p)
    return d.decode("utf-8")

def save(p, s):
    open(p, "wb").write(BOM + s.encode("utf-8"))

def rep(s, old, new, cnt=1, tag=""):
    assert s.count(old) == cnt, "[%s] expected %d hit(s), got %d for: %r" % (tag, cnt, s.count(old), old[:90])
    return s.replace(old, new, cnt)

SIM = "    # \u26a0 \u8fd9\u662f**\u6a21\u62df\u5668\uff08device_sim.py\uff09\u9ed8\u8ba4\u8bbe\u5907**\uff0c\u4e0d\u662f\u771f\u673a"

# =========================================================================
# 1) tools\loadtest\prep-group.ps1   --- 真机入口：接自动识别
# =========================================================================
P = r"C:\AITOY\tools\loadtest\prep-group.ps1"
s = load(P)

s = rep(s,
"""    [string]$DeviceId = "d0:cf:13:31:64:4c",
""",
"""    # \u677f\u5b50 MAC\uff1a\u4e0d\u5199 = \u81ea\u52a8\u8bc6\u522b\uff08\u552f\u4e00\u5b9e\u73b0 tools\\find-board-mac.ps1\uff0c\u4ece USB \u8bfb\uff09\u3002
    # \u2717 \u8fd9\u91cc\u4ee5\u524d\u5199\u6b7b "d0:cf:13:31:64:4c"\uff08\u65e7\u677f\uff09\u2014\u2014 \u6362\u4e00\u5757\u677f\u5b50\u4ee5\u540e\uff0c\u4e0b\u9762\u7b2c 3 \u6b65\u90a3\u6761 UPDATE
    #   \u6539\u7684\u662f**\u65e7\u677f\u90a3\u4e00\u884c**\uff0c\u65b0\u677f\u4e00\u884c\u52a8\u90fd\u4e0d\u52a8\uff08\u8868\u73b0\u662f"\u5305\u70e7\u4e86\u3001\u5524\u9192\u4e5f\u5bf9\uff0c
    #   \u4f46\u4e00\u8bf4\u8bdd\u4e91\u7aef\u4e0d\u8ba4"\uff09\u2014\u2014 \u4e00\u6761\u5047\u7eff\u6bd4\u62a5\u9519\u66f4\u96be\u67e5\u3002\u6240\u4ee5\u6539\u6210\u5f53\u573a\u4ece USB \u8ba4\u3002
    # \u8ba4\u4e0d\u51fa\u6765\u4e5f**\u4e0d\u731c**\uff1a\u7b2c 3 \u6b65\u4f1a\u660e\u8bf4"\u6ca1\u8ba4\u5230 MAC\u3001\u672c\u6b21\u4e0d\u6539\u7ed1\u5b9a"\uff0c\u524d\u9762\u5237\u56fa\u4ef6/\u70e7\u5305\u7167\u5e38\u3002
    [string]$DeviceId = "",
""", tag="prep-param")

s = rep(s,
"""    Say ("  \u4e32\u53e3\uff1a{0}\uff08\u81ea\u52a8\u8bc6\u522b\uff1b\u8981\u6307\u5b9a\u5c31\u52a0 -Port COMx\uff09" -f $Port)
}

Say "============================================================"
""",
"""    Say ("  \u4e32\u53e3\uff1a{0}\uff08\u81ea\u52a8\u8bc6\u522b\uff1b\u8981\u6307\u5b9a\u5c31\u52a0 -Port COMx\uff09" -f $Port)
}

# ---- \u677f\u5b50 MAC\uff1a-DeviceId \u663e\u5f0f\u4f18\u5148\uff1b\u4e0d\u5199 = \u5f53\u573a\u4ece USB \u8ba4\uff08\u552f\u4e00\u5b9e\u73b0 tools\\find-board-mac.ps1\uff09----
#  \u548c\u7aef\u53e3\u4e00\u8d77\u8ba4\uff1a\u4e0b\u9762\u7b2c 2 \u6b65\u70e7\u5305\uff08\u8981\u628a MAC \u4f20\u7ed9 flash-assets.bat\uff09\u4e0e\u7b2c 3 \u6b65\u5199\u7ed1\u5b9a\u90fd\u8981\u5b83\u3002
#  \u4e24\u8fb9\u5fc5\u987b\u662f**\u540c\u4e00\u4e2a** MAC\uff0c\u5426\u5219\u7b2c 3 \u6b65\u56de\u8bfb\u4f1a\u5bf9\u4e0d\u4e0a\u3002
if ([string]::IsNullOrWhiteSpace($DeviceId)) {
    . "$Root\\tools\\find-board-mac.ps1"      # \u70b9\u6e90\uff1a\u53ea\u5b9a\u4e49\u51fd\u6570\uff0c\u4e0d\u6253\u5370\u3001\u4e0d\u9000\u51fa
    $DeviceId = [string](Find-AitoyBoardMac)
    if ([string]::IsNullOrWhiteSpace($DeviceId)) {
        Say ("  [MAC] \u8ba4\u4e0d\u51fa\u677f\u5b50 MAC\uff08{0}\uff09" -f $script:AitoyMacWhy)
        Say  "        \u7b2c 3 \u6b65\u7684\u4e91\u7aef\u7ed1\u5b9a\u4f1a\u8df3\u8fc7\uff08\u4e0d\u6539\u4efb\u4f55\u4e00\u884c\uff09\uff0c\u56fa\u4ef6\u4e0e\u8d44\u6e90\u5305\u7167\u5e38\u70e7\u3002"
        Say  "        \u8981\u6307\u5b9a\u5c31\u52a0 -DeviceId d0:cf:13:31:64:48"
    } else {
        Say ("  \u677f\u5b50 MAC\uff1a{0}\uff08\u81ea\u52a8\u8bc6\u522b\uff1b\u8981\u6307\u5b9a\u5c31\u52a0 -DeviceId\uff09" -f $DeviceId)
    }
} else {
    Say ("  \u677f\u5b50 MAC\uff1a{0}\uff08\u4f60\u6307\u5b9a\u7684\uff09" -f $DeviceId)
}

Say "============================================================"
""", tag="prep-macblock")

s = rep(s,
"""    $pkOut = & cmd /c "`"$Root\\flash-assets.bat`" $Role $Lang $Port 2>&1"
""",
"""    # \u7b2c 4 \u4e2a\u53c2\u6570 = \u677f\u5b50 MAC\uff1a\u672c\u811a\u672c\u5df2\u7ecf\u8ba4\u597d\u4e86\u5c31\u663e\u5f0f\u4f20\u4e0b\u53bb\uff0c
    # \u522b\u8ba9\u4e0b\u6e38\u91cd\u8ba4\u4e00\u6b21\uff08\u4e24\u8fb9\u5fc5\u987b\u662f\u540c\u4e00\u4e2a MAC\uff0c\u5426\u5219\u7b2c 3 \u6b65\u56de\u8bfb\u4f1a\u5bf9\u4e0d\u4e0a\uff09\u3002
    $pkMac = if ([string]::IsNullOrWhiteSpace($DeviceId)) { "" } else { " " + $DeviceId }
    $pkOut = & cmd /c "`"$Root\\flash-assets.bat`" $Role $Lang $Port$pkMac 2>&1"
""", tag="prep-passthru")

s = rep(s,
"""    } else {
        $T = New-AitoyTarget -Server $Server -User $User -KeyPath $KeyPath -RemoteRoot $RemoteRoot
""",
"""    } elseif ([string]::IsNullOrWhiteSpace($DeviceId)) {
        Say "[3/4] \u8df3\u8fc7\u7ed1\u5b9a\uff1a\u6ca1\u8ba4\u5230\u677f\u5b50 MAC\uff08\u8ba4\u4e0d\u5230\u5c31\u522b\u731c\uff0c\u514d\u5f97\u6539\u9519\u884c\uff09"
        Say "      \u663e\u5f0f\u6307\u5b9a\u518d\u91cd\u8dd1\uff1a-DeviceId d0:cf:13:31:64:48\uff08\u8d44\u6e90\u5305\u4e0d\u7528\u518d\u70e7\uff0c\u53ef\u52a0 -SkipPack\uff09"
    } else {
        $T = New-AitoyTarget -Server $Server -User $User -KeyPath $KeyPath -RemoteRoot $RemoteRoot
""", tag="prep-skipbinding")

s = rep(s,
"""                Say ("      [\u5931\u8d25] \u7ed1\u5b9a\u6ca1\u751f\u6548\uff08\u5f71\u54cd {0} \u884c\uff0c\u56de\u8bfb='{1}'\uff09" -f $rows, "$actual".Trim())
                Say ("             \u68c0\u67e5\u8fd9\u4e2a MAC \u662f\u5426\u5728 ai_device \u8868\u91cc\uff1a{0}" -f $DeviceId)
""",
"""                Say ("      [\u5931\u8d25] \u7ed1\u5b9a\u6ca1\u751f\u6548\uff08\u5f71\u54cd {0} \u884c\uff0c\u56de\u8bfb='{1}'\uff09" -f $rows, "$actual".Trim())
                if ($rows -eq 0 -and "$actual".Trim() -eq "") {
                    Say ("             ai_device \u91cc\u6ca1\u6709 MAC={0} \u8fd9\u4e00\u884c\uff08\u5f71\u54cd 0 \u884c\u3001\u56de\u8bfb\u4e3a\u7a7a\uff09\uff1a" -f $DeviceId)
                    Say  "             \u65b0\u677f\u8981\u5148\u4e0a\u7535\u8054\u7f51\u8dd1\u4e00\u6b21\uff0c\u4e91\u7aef\u624d\u4f1a\u81ea\u52a8\u7ed9\u5b83\u5efa\u884c\uff1b\u5efa\u5b8c\u91cd\u8dd1\u672c\u9879\u5373\u53ef\u3002"
                } else {
                    Say ("             \u68c0\u67e5\u8fd9\u4e2a MAC \u662f\u5426\u5728 ai_device \u8868\u91cc\uff1a{0}" -f $DeviceId)
                }
""", tag="prep-rowhint")

save(P, s)
print("OK prep-group.ps1")

# =========================================================================
# 2) tools\touch-test-verify.ps1  --- 真机入口：接自动识别
# =========================================================================
P = r"C:\AITOY\tools\touch-test-verify.ps1"
s = load(P)

s = rep(s,
"""    [string]$DeviceId = "d0:cf:13:31:64:4c",
""",
"""    # \u677f\u5b50 MAC\uff1a\u4e0d\u5199 = \u81ea\u52a8\u8bc6\u522b\uff08\u552f\u4e00\u5b9e\u73b0 tools\\find-board-mac.ps1\uff0c\u4ece USB \u8bfb\uff09\u3002
    # \u2717 \u8fd9\u91cc\u4ee5\u524d\u5199\u6b7b "d0:cf:13:31:64:4c"\uff08\u65e7\u677f\uff09\uff1a\u6362\u677f\u5b50\u4ee5\u540e A0 \u56de\u8bfb\u7684\u662f**\u65e7\u677f\u90a3\u4e00\u884c**\uff0c
    #   \u65b0\u677f\u660e\u660e\u6ca1\u7ed1\u4e5f\u4f1a\u663e\u793a [PASS] \u2014\u2014 \u4e00\u6761\u5047\u7eff\u7684\u9a8c\u6536\u6bd4\u62a5\u9519\u66f4\u5371\u9669\u3002
    [string]$DeviceId = "",
""", tag="ttv-param")

s = rep(s,
"""$cloudAgent = ""
$cloudWhy = ""
if (Get-Command docker -ErrorAction SilentlyContinue) {
""",
"""$cloudAgent = ""
$cloudWhy = ""
# ---- \u677f\u5b50 MAC\uff1a-DeviceId \u663e\u5f0f\u4f18\u5148\uff1b\u4e0d\u5199 = \u5f53\u573a\u4ece USB \u8ba4\uff08\u552f\u4e00\u5b9e\u73b0 tools\\find-board-mac.ps1\uff09----
#   \u8ba4\u4e0d\u51fa\u6765 = A0 \u5224"\u672a\u89c2\u5bdf\u5230"\uff08\u4e0d\u662f FAIL\uff09\uff1a\u6ca1\u628a\u63e1\u5c31\u4e0d\u7ed9\u7ed3\u8bba\uff0c\u4f46\u4e5f\u4e0d\u5047\u7eff\u3002
$macWhy = ""
if ([string]::IsNullOrWhiteSpace($DeviceId)) {
    . (Join-Path $Root "tools\\find-board-mac.ps1")   # \u70b9\u6e90\uff1a\u53ea\u5b9a\u4e49\u51fd\u6570\uff0c\u4e0d\u6253\u5370\u3001\u4e0d\u9000\u51fa
    $DeviceId = [string](Find-AitoyBoardMac)
    if ([string]::IsNullOrWhiteSpace($DeviceId)) {
        $macWhy = ("\u8ba4\u4e0d\u51fa\u677f\u5b50 MAC\uff1a{0}\u3002\u52a0 -DeviceId d0:cf:13:31:64:48 \u53ef\u663e\u5f0f\u6307\u5b9a" -f $script:AitoyMacWhy)
    } else {
        Say ("  [MAC] \u81ea\u52a8\u8bc6\u522b\u5230\u677f\u5b50 {0}\uff08\u8981\u6307\u5b9a\u5c31\u52a0 -DeviceId\uff09" -f $DeviceId)
    }
} else {
    Say ("  [MAC] \u7528\u4f60\u6307\u5b9a\u7684 {0}" -f $DeviceId)
}

if ($macWhy -ne "") {
    $cloudWhy = $macWhy
} elseif (Get-Command docker -ErrorAction SilentlyContinue) {
""", tag="ttv-macblock")

save(P, s)
print("OK touch-test-verify.ps1")

# =========================================================================
# 3) \u5176\u4f59\u5de5\u5177\uff1a\u4fdd\u7559\u9ed8\u8ba4\u503c\uff0c\u4f46\u6807\u660e"\u8fd9\u662f\u6a21\u62df\u5668/\u65e7\u677f\u9ed8\u8ba4\u8bbe\u5907"
# =========================================================================
FOR_OTHER = {
    r"C:\AITOY\tools\loadtest\sweep_variants.ps1": SIM,
    r"C:\AITOY\tools\loadtest\set-es-asr.ps1": SIM,
    r"C:\AITOY\tools\loadtest\setup-vosk-es.ps1": SIM,
    r"C:\AITOY\tools\check-alignment.ps1":
        "    # \u26a0 \u8fd9\u662f**\u65e7\u6d4b\u8bd5\u677f**\u7684 MAC\uff08d0:cf:13:31:64:4c\uff09\u3002\u771f\u673a\u8bf7\u663e\u5f0f\u4f20 -DeviceId\uff0c\n"
        "    #   \u5f53\u524d\u63d2\u7740\u7684\u54ea\u5757\u677f\u5b50\uff1a\u8dd1 powershell -NoProfile -File C:\\AITOY\\tools\\find-board-mac.ps1\uff08\u8f93\u51fa\u5373 MAC\uff09\u3002",
    r"C:\AITOY\deploy\set-cloud-address.ps1":
        "    # \u26a0 \u8fd9\u662f**\u65e7\u6d4b\u8bd5\u677f**\u7684 MAC\uff0c\u4ec5\u4f5c\u793a\u4f8b\uff08\u672c\u811a\u672c\u53ea\u62ff\u5b83\u53d1\u4e00\u6b21 OTA \u63a2\u6d4b\u8bf7\u6c42\uff09\u3002\n"
        "    #   \u771f\u673a\u8bf7\u663e\u5f0f\u4f20 -DeviceId\uff1b\u5f53\u524d\u677f\u5b50\u7684 MAC\uff1atools\\find-board-mac.ps1",
}
OLD = """    [string]$DeviceId = "d0:cf:13:31:64:4c",
"""
for p, cmt in FOR_OTHER.items():
    s = load(p)
    s = rep(s, OLD, cmt + "\n" + OLD, tag=p)
    save(p, s)
    print("OK " + p)
