# 生成 C:\AITOY\筛选工程_交接\试听\筛选清单.csv
#   135 套 × 16 条 = 2160 行；UTF-8 带 BOM；时长/大小全部 ffprobe / 文件系统实测。
#   只读 doll-voice 素材，只写 筛选工程_交接\试听\。
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$Root  = "C:\AITOY\doll-voice"
$OutCsv = "C:\AITOY\筛选工程_交接\试听\筛选清单.csv"
$Pref = @("boot","wake","nose_1","nose_long","hat_1",
          "belly_1","belly_2","belly_3","belly_4","neck_1",
          "hand_1","hand_2","foot_1","foot_2","head_1","head_2")

# ---- 部位（含引脚；引脚源 = esp_spot_board_push.cc 的 add_pad 映射 + config.h 的 TOUCH_PAD_*_CHANNEL）----
function Get-Part {
    param([string]$k)
    switch -Regex ($k) {
        '^boot$'      { return "开机(boot·无触点)" }
        '^wake$'      { return "唤醒(无触点)" }
        '^nose_1$'    { return "鼻子(IO3·短按)" }
        '^nose_long$' { return "鼻子(IO3·长按)" }
        '^hat_1$'     { return "帽子(IO9)" }
        '^belly_(\d)$' { return ("肚子(IO13·轮播{0}/4)" -f $Matches[1]) }
        '^neck_1$'    { return "脖子(IO14)" }
        '^hand_(\d)$' { return ("手(无引脚·轮播{0}/2)" -f $Matches[1]) }
        '^foot_(\d)$' { return ("脚(无引脚·轮播{0}/2)" -f $Matches[1]) }
        '^head_(\d)$' { return ("头(无引脚·{0}/2)" -f $Matches[1]) }
        default       { return $k }
    }
}

# ---- 编号 → slug：直接问项目的编号真源 tools\list-roles.ps1 -Numbered ----
$numOut = & powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\list-roles.ps1" -Numbered 2>&1
$rowsMeta = New-Object System.Collections.ArrayList
$seen = @{}
foreach ($l in @($numOut)) {
    $s = "$l"
    if ($s -match '^\s*([ab]-\d+-\d+)\s+([a-z0-9_]{1,24})\s+\S+\s+\[(基础|SKU)\]\s*$') {
        $num = $Matches[1]; $slug = $Matches[2]; $kind = $Matches[3]
        if (-not $seen.ContainsKey($slug)) {
            $seen[$slug] = $true
            [void]$rowsMeta.Add([pscustomobject]@{ Num = $num; Slug = $slug; Kind = $kind })
        }
    }
}
if ($rowsMeta.Count -ne 45) { throw ("编号表只解析出 {0} 个角色，应为 45（list-roles.ps1 -Numbered 格式变了吗？）" -f $rowsMeta.Count) }
Write-Host ("编号解析：{0} 个角色（基础 {1} / SKU {2}）" -f `
    $rowsMeta.Count, (@($rowsMeta | Where-Object { $_.Kind -eq '基础' }).Count), (@($rowsMeta | Where-Object { $_.Kind -eq 'SKU' }).Count))

function CsvField {
    param([string]$v)
    $v = [string]$v
    if ($v -match '[",\r\n]') { return '"' + ($v -replace '"', '""') + '"' }
    return $v
}

$lines = New-Object System.Collections.ArrayList
[void]$lines.Add("SKU编号,角色slug,语言,部位,文件名,时长(秒),大小(KB),台词,保留(是/否),备注")

$n = 0
$sumSec = 0.0
$sumBytes = 0L
$t0 = Get-Date
foreach ($m in $rowsMeta) {
    foreach ($lang in @("zh","en","es")) {
        $oggDir = Join-Path $Root (Join-Path $m.Slug (Join-Path $lang "ogg"))
        $lp = Join-Path $Root (Join-Path $m.Slug (Join-Path $lang "lines.json"))
        if (-not (Test-Path $lp)) { throw ("缺少 lines.json：{0}/{1}" -f $m.Slug, $lang) }
        $L = [System.IO.File]::ReadAllText($lp, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
        foreach ($k in $Pref) {
            $f = Join-Path $oggDir ("$k.ogg")
            if (-not (Test-Path $f)) { throw ("缺少 ogg：{0}/{1}/{2}.ogg" -f $m.Slug, $lang, $k) }
            $secs  = [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 "$f" 2>&1)
            $bytes = (Get-Item $f).Length
            $sumSec += $secs; $sumBytes += $bytes
            $text = ""
            if ($L.PSObject.Properties.Name -contains $k) { $text = [string]$L.$k }
            $row = @(
                (CsvField $m.Num),
                (CsvField $m.Slug),
                (CsvField $lang),
                (CsvField (Get-Part $k)),
                (CsvField "$k.ogg"),
                ("{0:N2}" -f $secs),
                ("{0:N2}" -f ($bytes / 1024)),
                (CsvField $text),
                "",
                ""
            ) -join ","
            [void]$lines.Add($row)
            $n++
        }
    }
    if ($n % 240 -eq 0) { Write-Host ("  ... {0} 行  {1:N0}s" -f $n, ((Get-Date) - $t0).TotalSeconds) }
}

[System.IO.File]::WriteAllLines($OutCsv, $lines, (New-Object System.Text.UTF8Encoding($true)))
Write-Host ""
Write-Host ("写出 {0} 行（含表头 {1} 行数据）" -f $lines.Count, $n)
Write-Host ("总时长 {0:N1} 秒；总大小 {1:N1} MB" -f $sumSec, ($sumBytes / 1MB))
Write-Host ("耗时 {0:N0}s -> {1}" -f ((Get-Date) - $t0).TotalSeconds, $OutCsv)
