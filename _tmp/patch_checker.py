# -*- coding: utf-8 -*-
# 给 check-final-personas.ps1 打两个补丁（按字节替换，保持 BOM + LF 不变）：
#   A) 头部说明：允许「批量烧录对账.csv」作为依据
#   B) 第 4 节代码：$isLedger 分支（对账行可查 + 备注「用户真机确认」才放行）
import hashlib, shutil, sys

P = r"C:\AITOY\tools\check-final-personas.ps1"
shutil.copy2(P, r"C:\AITOY\_tmp\check-final-personas.ps1.bak")
data = open(P, "rb").read()
print("sha256 before:", hashlib.sha256(data).hexdigest())
assert data[:3] == b"\xef\xbb\xbf", "BOM missing"
assert b"\r\n" not in data, "unexpected CRLF"

oldA = (u"#    2) 「最终版=是」的行：依据记录必须在 christmas-assets\ 里真实存在\n").encode("utf-8")
newA = (u"#    2) 「最终版=是」的行：依据记录必须在 christmas-assets\ 里真实存在。\n"
        u"#       另一种依据：「批量烧录对账.csv」——项目根那张真机烧录对账表（不在\n"
        u"#       christmas-assets\）。它只证明「按这个角色烧录+绑定 OK」、不是验收结论，\n"
        u"#       所以还要正文能查到「角色+语言+带MAC」的对账行、且备注写了「用户真机确认」\n").encode("utf-8")

oldB = (u"    $recPath = Join-Path $recDir $r.Rec\n"
        u"    if (-not (Test-Path -LiteralPath $recPath)) {\n").encode("utf-8")
newB = (u"    # 依据也可以写「批量烧录对账.csv」(项目根那张对账表，不在 christmas-assets\)——\n"
        u"    # 对账只能证明「这块板按这个角色烧录+绑定 OK」，真机验收结论必须由人在备注里写明\n"
        u"    # 「用户真机确认」；两个条件（对账行可查 + 备注签名）都中才放行，见下面分支。\n"
        u"    $isLedger = ($r.Rec -eq \"批量烧录对账.csv\")\n"
        u"    $recPath = Join-Path $recDir $r.Rec\n"
        u"    if ($isLedger) { $recPath = Join-Path $Root $r.Rec }\n"
        u"    if (-not (Test-Path -LiteralPath $recPath)) {\n").encode("utf-8")

oldC = (u"    catch { Bad (\"$where 依据记录读不出来：$($r.Rec)（$($_.Exception.Message)）\"); continue }\n").encode("utf-8")
newC = (u"    catch { Bad (\"$where 依据记录读不出来：$($r.Rec)（$($_.Exception.Message)）\"); continue }\n"
        u"\n"
        u"    # ---- 3.5) 依据=批量烧录对账.csv：对账行(角色+语言+带MAC) + 备注「用户真机确认」 ----\n"
        u"    if ($isLedger) {\n"
        u"        $hits = @()\n"
        u"        foreach ($ln in ($recText -split \"`r?`n\")) {\n"
        u"            $t = $ln.Trim()\n"
        u"            if ($t -eq \"\" -or $t.StartsWith(\"#\") -or $t.StartsWith(\"时间\")) { continue }   # 空行/注释/表头\n"
        u"            $ff = Split-CsvLine $t\n"
        u"            if ($ff.Count -lt 4) { continue }\n"
        u"            if ($ff[1].Trim() -notmatch '^([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}$') { continue } # 板子MAC 列\n"
        u"            if ($ff[2].Trim() -ne $r.Slug -or $ff[3].Trim() -ne $r.Lang) { continue }       # 角色/语言列\n"
        u"            $hits += $t\n"
        u"        }\n"
        u"        if ($hits.Count -eq 0) {\n"
        u"            Bad (\"$where 依据=$($r.Rec)，但正文里查不到「角色=$($r.Slug) / 语言=$($r.Lang) / 带MAC」的对账行\")\n"
        u"            continue\n"
        u"        }\n"
        u"        if ($r.Note -notlike \"*用户真机确认*\") {\n"
        u"            Bad (\"$where 依据=$($r.Rec) 时，备注 里必须写明「用户真机确认」（对账证明不了真机验收，那是人给的结论）\")\n"
        u"            foreach ($h in $hits) { Write-Host (\"           对账行：\" + $h) }\n"
        u"            continue\n"
        u"        }\n"
        u"        Ok (\"$where 依据=$($r.Rec)（项目根）在、正文查到 $($hits.Count) 条对应对账行、备注写了「用户真机确认」\")\n"
        u"        foreach ($h in $hits) { Write-Host (\"           对账行：\" + $h) }\n"
        u"        continue\n"
        u"    }\n").encode("utf-8")

for name, old, new in (("A", oldA, newA), ("B", oldB, newB), ("C", oldC, newC)):
    n = data.count(old)
    print("patch %s: matches=%d" % (name, n))
    if n != 1:
        print("ABORT"); sys.exit(1)
    data = data.replace(old, new)

assert b"\r\n" not in data, "CRLF introduced!"
open(P, "wb").write(data)
print("sha256 after :", hashlib.sha256(data).hexdigest(), "size:", len(data))
