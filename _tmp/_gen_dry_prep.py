# -*- coding: utf-8 -*-
"""Dry-run copy of prep-group.ps1: no firmware flashing, step-2 pack goes to the dry bat.
Steps 1 (firmware probe) and 3 (cloud binding SQL) stay REAL so the new MAC code is exercised.
"""
SRC = r"C:\AITOY\tools\loadtest\prep-group.ps1"
RAW = open(SRC, "rb").read()
assert RAW.startswith(b"\xef\xbb\xbf")
d = RAW[3:].decode("utf-8")
assert d.count("\r") == 0
L = d.split("\n")

def rep(old, new, cnt=1, tag=""):
    global d
    assert d.count(old) == cnt, "[%s] hits=%d" % (tag, d.count(old))
    d = d.replace(old, new, cnt)

# transcript goes to _tmp (keep the project clean)
rep('$logDir = "$Root\\tools\\loadtest\\logs"', '$logDir = "$Root\\_tmp\\logs"', tag="logdir")

# keep cloud.ps1 loadable: leave $loadtest pointing at the real tools\loadtest
rep("$loadtest = Split-Path -Parent $MyInvocation.MyCommand.Path",
    '$loadtest = "$Root\\tools\\loadtest"   # <-- DRY-RUN: keep cloud.ps1 loadable', tag="loadtest")

# firmware step: pretend it succeeded so step 3 (the code under test) actually runs
rep('    $fwOk = ($fwCode -eq 0) -and (($fwLines -join "`n") -match "\\[OK\\]|Hash of data verified|Leaving")',
    '    $fwOk = $true   # <-- DRY-RUN: never really flash', tag="fwok")

# free-serial-port: stub (it would kill monitor processes)
rep("        & powershell -NoProfile -ExecutionPolicy Bypass -File $free -Port $Port 2>&1 | Out-Null",
    '        & cmd /c "echo [DRYRUN] skipped free-serial-port" 2>&1 | Out-Null', tag="free")

# firmware flash: stub (must never actually flash)
rep("        & cmd /c $cmdLine 2>&1 | ForEach-Object {",
    '        & cmd /c "echo [DRYRUN] skipped firmware flash: $cmdLine" 2>&1 | ForEach-Object {', tag="invokefw")

# the post-flash verification can never pass without a real flash -> neutralise it too
rep('            [void]$failed.Add("\u56fa\u4ef6\u5b9e\u6d4b\u786e\u8ba4")',
    '            # <-- DRY-RUN: post-flash verification skipped (no real flash happened)\n'
    '            $fwOk = $fwOk', tag="fwverify")

# step 2: call the dry-run flash-assets copy instead of the real one
rep('    $pkOut = & cmd /c "`"$Root\\flash-assets.bat`" $Role $Lang $Port$pkMac 2>&1"',
    '    $pkOut = & cmd /c "`"$Root\\_tmp\\_dry_mac_auto.bat`" $Role $Lang $Port$pkMac 2>&1"', tag="pk")

out = d.replace("\n", "\r\n")
open(r"C:\AITOY\_tmp\_dry_mac_prepgroup.ps1", "wb").write(b"\xef\xbb\xbf" + out.encode("utf-8"))
print("wrote _dry_mac_prepgroup.ps1")
print("  serial capture still REAL (read-only 25s boot log), step-3 binding SQL still REAL")
print("  firmware flash + step-2 pack are stubbed")
