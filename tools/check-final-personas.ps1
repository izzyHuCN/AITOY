# ===================================================================
#  人设最终版自检：C:\AITOY\人设最终版.csv 是「哪些 角色+语言 已真机验收通过」的唯一真源，
#  本脚本保证这张表、它引用的验收记录、以及菜单里**实际显示的**标记三边一致。
#
#      powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\check-final-personas.ps1
#
#  为什么要有这一支：登记表是手写的，有三种错都不会自己响 ——
#    "登记了但菜单没显示"（标记没生效，用户以为标了）、"依据记录写了但文件不在"、
#    "引用了一份带 [FAIL] 的记录"（把没验过的当验过的）。
#  本脚本就是那道"错了会响"的闸。
#
#  它查什么（全部只读，不烧录、不碰串口、不写任何文件）：
#    1) 登记表格式：每行 6 列（多出的空列容忍）；角色slug 必须在 voices.json 里存在；
#       语言必须是 zh/en/es；最终版必须是 是/待定
#    2) 「最终版=是」的行：依据记录必须在 christmas-assets\ 里真实存在。
#       另一种依据：「批量烧录对账.csv」——项目根那张真机烧录对账表（不在
#       christmas-assets\）。它只证明「按这个角色烧录+绑定 OK」、不是验收结论，
#       所以还要正文能查到「角色+语言+带MAC」的对账行、且备注写了「用户真机确认」
#    3) 那份记录里不能有 [FAIL]（连汇总行一起打印出来当证据）。
#       唯一的例外：该行**备注里明写了「FAIL已复核」** —— 那是人逐条复核过记录里的
#       [FAIL]、判定不影响验收之后留的显式签名（汇总行与第一处 FAIL 照样打印）。
#       没写这五个字就是拦下 —— 不允许"有 FAIL 也悄悄过"。
#    4) tools\list-roles.ps1 -Numbered 里**不再出现**「（最终版…）」标记，且清单能被正常解析
#       （2026-10-05 用户口径：所有角色/语言都已是最终版，清单不再标注；标记重现已退休，
#        这一步只查"清单格式还认得出来 + 没把老标记放回来"）
#
#  退出码：0 = 全一致；1 = 有不一致（明细见输出）；2 = 登记表/voices.json 缺失或读不到
# ===================================================================
param([string]$Root = "C:\AITOY")

$ErrorActionPreference = "Stop"
# 备注里出现这个词 = 人已逐条复核过依据记录里的 [FAIL]，按复核结论放行（见上面第 3 条）
$waiver = "FAIL已复核"
$bad = 0
function Ok  ([string]$m) { Write-Host ("  [OK]   " + $m) }
function Bad ([string]$m) { Write-Host ("  [ERR]  " + $m); $script:bad++ }
function Info([string]$m) { Write-Host ("  [--]   " + $m) }

$csvPath    = Join-Path $Root "人设最终版.csv"
$voicesPath = Join-Path $Root "doll-voice\voices.json"
$listScript = Join-Path $Root "tools\list-roles.ps1"
$recDir     = Join-Path $Root "christmas-assets"

foreach ($p in @($csvPath, $voicesPath)) {
    if (-not (Test-Path -LiteralPath $p)) { Write-Host ("[失败] 不在：" + $p); exit 2 }
}
if (-not (Test-Path -LiteralPath $listScript)) { Write-Host ("[失败] 不在：" + $listScript); exit 2 }

# ---- 0) voices.json 里合法的角色 slug ---------------------------------
$slugs = @()
try {
    $json = [System.IO.File]::ReadAllText($voicesPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
    $slugs = @($json.PSObject.Properties | Where-Object { -not $_.Name.StartsWith("_") } | ForEach-Object { $_.Name })
} catch { Write-Host ("[失败] voices.json 读不出来：" + $_.Exception.Message); exit 2 }
if ($slugs.Count -eq 0) { Write-Host "[失败] voices.json 里一个角色都没有"; exit 2 }
$langsOk = @("zh", "en", "es")

# ---- 1) 读登记表 ------------------------------------------------------
# 只认 UTF-8；# 开头是注释；表头行（第一列 = 角色slug）跳过。
# 字段切分容忍双引号包裹（Excel 另存时会给带逗号的字段加引号）。
function Split-CsvLine([string]$line) {
    $out = New-Object System.Collections.ArrayList
    $cur = New-Object System.Text.StringBuilder
    $inQ = $false
    for ($i = 0; $i -lt $line.Length; $i++) {
        $ch = $line[$i]
        if ($inQ) {
            if ($ch -eq '"') {
                if ($i + 1 -lt $line.Length -and $line[$i + 1] -eq '"') { [void]$cur.Append('"'); $i++ }
                else { $inQ = $false }
            } else { [void]$cur.Append($ch) }
        } else {
            if ($ch -eq '"') { $inQ = $true }
            elseif ($ch -eq ',') { [void]$out.Add($cur.ToString()); [void]$cur.Clear() }
            else { [void]$cur.Append($ch) }
        }
    }
    [void]$out.Add($cur.ToString())
    return @($out)
}

$rows = New-Object System.Collections.ArrayList
$lineNo = 0
foreach ($ln in [System.IO.File]::ReadAllLines($csvPath, [System.Text.Encoding]::UTF8)) {
    $lineNo++
    $l = $ln.Trim()
    if ($l -eq "" -or $l.StartsWith("#")) { continue }
    $f = Split-CsvLine $l
    if ($f[0].Trim() -eq "角色slug") { continue }                 # 表头
    if ($f.Count -lt 6) {
        Bad ("登记表第 $lineNo 行只有 $($f.Count) 个字段（要 6 个：角色slug,语言,最终版,依据记录,登记时间,备注）")
        continue
    }
    [void]$rows.Add([pscustomobject]@{
        LineNo = $lineNo
        Slug   = $f[0].Trim()
        Lang   = $f[1].Trim()
        Final  = $f[2].Trim()
        Rec    = $f[3].Trim()
        Date   = $f[4].Trim()
        Note   = $f[5].Trim()
    })
}
if ($rows.Count -eq 0) {
    Bad "登记表里一行数据都没有（表头下面应该至少有一行）"
    Write-Host ""
    Write-Host ("[失败] 有 $bad 处问题。")
    exit 1
}
Ok ("登记表：$($rows.Count) 行数据（表头 + 注释已跳过）")

# ---- 2) 每行：slug / 语言 / 最终版取值 --------------------------------
foreach ($r in $rows) {
    $where = "第 $($r.LineNo) 行（$($r.Slug)/$($r.Lang)）"
    if ($r.Slug -eq "") { Bad ("$where 角色slug 是空的"); continue }
    if ($slugs -notcontains $r.Slug) {
        Bad ("$where 角色slug「$($r.Slug)」在 voices.json 里不存在（合法值见 tools\list-roles.ps1 -Numbered）")
        continue
    }
    if ($r.Lang -eq "") { Bad ("$where 语言是空的"); continue }
    if ($langsOk -notcontains $r.Lang) { Bad ("$where 语言「$($r.Lang)」不合法（只能是 zh / en / es）"); continue }
    if ($r.Final -ne "是" -and $r.Final -ne "待定") {
        Bad ("$where 「最终版」列是「$($r.Final)」，只能是 是 / 待定")
        continue
    }
    Ok ("$where slug 在 voices.json 里、语言合法、最终版=$($r.Final)")
}

# ---- 3) 哪些 slug 三语都登记了（决定该显示「（最终版）」还是「（最终版·xx）」）----
$finBySlug = @{}
foreach ($r in $rows) {
    if ($r.Final -ne "是") { continue }
    if (-not $finBySlug.ContainsKey($r.Slug)) { $finBySlug[$r.Slug] = New-Object System.Collections.ArrayList }
    if (-not $finBySlug[$r.Slug].Contains($r.Lang)) { [void]$finBySlug[$r.Slug].Add($r.Lang) }
}
function Expected-Mark([string]$slug) {
    if (-not $finBySlug.ContainsKey($slug)) { return "" }
    $hit = @($langsOk | Where-Object { $finBySlug[$slug].Contains($_) })     # 固定 zh,en,es 顺序
    if ($hit.Count -eq 0) { return "" }
    if ($hit.Count -eq $langsOk.Count) { return "（最终版）" }
    return ("（最终版·" + ($hit -join ",") + "）")
}

# ---- 4) 「最终版=是」的行：依据记录 + 记录里没有 [FAIL] ----------------
$toCheck = @($rows | Where-Object { $_.Final -eq "是" })
if ($toCheck.Count -eq 0) {
    Info "登记表里没有「最终版=是」的行 —— 没人要标，跳过依据记录与菜单标记校验"
} else {
    Ok ("有 $($toCheck.Count) 行登记为「是」，开始核对依据记录")
}
foreach ($r in $toCheck) {
    $where = "（$($r.Slug)/$($r.Lang)）"
    if ($r.Rec -eq "") {
        Bad ("$where 「依据记录」是空的 —— 登记为「是」必须写一份 christmas-assets\ 下的验收记录文件名")
        continue
    }
    # 依据也可以写「批量烧录对账.csv」（项目根那张对账表，不在 christmas-assets\ 下）——
    # 对账只能证明「这块板按这个角色烧录+绑定 OK」，真机验收结论必须由人在备注里写明
    # 「用户真机确认」；两个条件（对账行可查 + 备注签名）都中才放行，见下面分支。
    $isLedger = ($r.Rec -eq "批量烧录对账.csv")
    $recPath = Join-Path $recDir $r.Rec
    if ($isLedger) { $recPath = Join-Path $Root $r.Rec }
    if (-not (Test-Path -LiteralPath $recPath)) {
        Bad ("$where 依据记录不在：$recPath")
        continue
    }
    $recText = ""
    try { $recText = [System.IO.File]::ReadAllText($recPath, [System.Text.Encoding]::UTF8) }
    catch { Bad ("$where 依据记录读不出来：$($r.Rec)（$($_.Exception.Message)）"); continue }

    # ---- 3.5) 依据=批量烧录对账.csv：对账行(角色+语言+带MAC) + 备注「用户真机确认」 ----
    if ($isLedger) {
        $hits = @()
        foreach ($ln in ($recText -split "`r?`n")) {
            $t = $ln.Trim()
            if ($t -eq "" -or $t.StartsWith("#") -or $t.StartsWith("时间")) { continue }   # 空行/注释/表头
            $ff = Split-CsvLine $t
            if ($ff.Count -lt 4) { continue }
            if ($ff[1].Trim() -notmatch '^([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}$') { continue } # 板子MAC 列
            if ($ff[2].Trim() -ne $r.Slug -or $ff[3].Trim() -ne $r.Lang) { continue }       # 角色/语言列
            $hits += $t
        }
        if ($hits.Count -eq 0) {
            Bad ("$where 依据=$($r.Rec)，但正文里查不到「角色=$($r.Slug) / 语言=$($r.Lang) / 带MAC」的对账行")
            continue
        }
        if ($r.Note -notlike "*用户真机确认*") {
            Bad ("$where 依据=$($r.Rec) 时，备注 里必须写明「用户真机确认」（对账证明不了真机验收，那是人给的结论）")
            foreach ($h in $hits) { Write-Host ("           对账行：" + $h) }
            continue
        }
        Ok ("$where 依据=$($r.Rec)（项目根）在、正文查到 $($hits.Count) 条对应对账行、备注写了「用户真机确认」")
        foreach ($h in $hits) { Write-Host ("           对账行：" + $h) }
        continue
    }

    $sumLine = ""
    $sm = [regex]::Match($recText, "(?m)^\s*-?\s*汇总：(.*)$")
    if ($sm.Success) { $sumLine = $sm.Value.Trim() }

    $failHits = @([regex]::Matches($recText, "\[FAIL\]"))
    # 汇总表里同一处 FAIL 会出现两次（结论总表 + 逐条标题），只报第一次出现的位置给人看
    $firstAt = ""
    $fm = [regex]::Match($recText, "(?m)^.*\[FAIL\].*$")
    if ($fm.Success) { $firstAt = $fm.Value.Trim() }
    if ($failHits.Count -eq 0) {
        Ok ("$where 依据记录在、且没有 [FAIL]：$($r.Rec)")
        if ($sumLine) { Write-Host ("           汇总行：" + $sumLine) }
        continue
    }
    # 记录里有 [FAIL]：默认拦下。只有备注里**明写**了「FAIL已复核」才放行 ——
    # 那是人逐条复核过这些 [FAIL]、判定不影响验收之后留的显式签名，
    # 不是"有 FAIL 也能过"的自动放行。放行时汇总行与第一处 FAIL 照样打出来，跑不掉。
    if ($r.Note -like ("*" + $waiver + "*")) {
        Ok ("$where 依据记录在：$($r.Rec)（备注写了「$waiver」，按复核结论放行 $($failHits.Count) 处 [FAIL]）")
        if ($sumLine) { Write-Host ("           汇总行：" + $sumLine) }
        if ($firstAt) { Write-Host ("           已复核放行的第一处：" + $firstAt) }
        continue
    }
    Bad ("$where 依据记录里有 $($failHits.Count) 处 [FAIL]，不能当作「已验收通过」：$($r.Rec)")
    Write-Host ("           要么换一份 0 FAIL 的验收记录，要么在 备注 里写明「$waiver」（复核结论）")
    if ($sumLine) { Write-Host ("           汇总行：" + $sumLine) }
    if ($firstAt) { Write-Host ("           第一处：" + $firstAt) }
    continue
}

# ---- 5) 菜单清单格式还认得出来（标记已退休，不再校验标记）----------------
#  2026-10-05 用户口径：所有角色/语言都已是最终版，list-roles.ps1 -Numbered 不再追加
#  「（最终版…）」标记 —— 这一步从"校验标记存在且语言一致"改成"校验清单还能被解析、
#  且不再出现标记"（出现标记 = 有人把老逻辑放回来了，要发现）。
if ($toCheck.Count -gt 0) {
    # 与菜单/筛选台同一个口径：子进程跑 list-roles.ps1 -Numbered，抓 stdout
    $numOut = @(& powershell -NoProfile -ExecutionPolicy Bypass -File $listScript -Numbered 2>&1 | ForEach-Object { "$_" })
    $bySlug = @{}
    foreach ($l in $numOut) {
        $m = [regex]::Match("$l", '^\s*([ab]-\d+-\d+)\s+([a-z0-9_]{1,24})\s+(\S*)\s*\[(基础|SKU)\]\s*$')
        if ($m.Success) {
            $s = $m.Groups[2].Value
            if (-not $bySlug.ContainsKey($s)) { $bySlug[$s] = $m.Groups[3].Value }
        }
    }
    if ($bySlug.Count -eq 0) {
        Bad ("list-roles.ps1 -Numbered 一行都没解析出来（清单格式变了吗？）")
    } else {
        Ok ("list-roles.ps1 -Numbered：解析出 $($bySlug.Count) 个角色行（不带标记 = 应有的样子）")
    }
    foreach ($r in $toCheck) {
        $where = "（$($r.Slug)）"
        if (-not $bySlug.ContainsKey($r.Slug)) {
            Bad ("$where 清单里没有这个角色行")
            continue
        }
        $zhCell = $bySlug[$r.Slug]
        if ($zhCell -like "*（最终版*") {
            Bad ("$where 清单里又出现「（最终版…）」标记了（实际中文名：$zhCell）—— 2026-10-05 起已退休，别再追加")
        }
    }
}

Write-Host ""
if ($bad -gt 0) {
    Write-Host ("[失败] 有 $bad 处问题 —— 上面每条都写了是哪一行、错在哪。")
    Write-Host "       登记表 = C:\AITOY\人设最终版.csv（改这张表就生效，不用改代码）。"
    exit 1
}
Write-Host "[OK] 人设最终版登记表与依据记录一致（清单标记已按 2026-10-05 口径退休）。"
exit 0
