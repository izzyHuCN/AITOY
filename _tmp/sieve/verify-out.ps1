# 核验 筛选工程_交接 的产出：mp3 数量/非空/每套 16 句时长验算 + CSV 行数列数
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$Aud  = "C:\AITOY\筛选工程_交接\试听"
$Csv  = Join-Path $Aud "筛选清单.csv"
$Root = "C:\AITOY\doll-voice"
$Gap  = 0.4
$Pref = @("boot","wake","nose_1","nose_long","hat_1",
          "belly_1","belly_2","belly_3","belly_4","neck_1",
          "hand_1","hand_2","foot_1","foot_2","head_1","head_2")

Write-Host "===== 1) 连播 mp3 ====="
$mp3 = @(Get-ChildItem -Path $Aud -Filter *.mp3 | Sort-Object Name)
Write-Host ("mp3 个数：{0}" -f $mp3.Count)
$empty = @($mp3 | Where-Object { $_.Length -eq 0 })
Write-Host ("零字节：{0}" -f $empty.Count)
Write-Host ("合计大小：{0:N1} MB" -f (($mp3 | Measure-Object Length -Sum).Sum / 1MB))
$badName = @($mp3 | Where-Object { $_.BaseName -notmatch '^[a-z0-9_]{1,24}-(zh|en|es)$' })
Write-Host ("命名不合 <SKU>-<语言>：{0}" -f $badName.Count)
if ($badName.Count -gt 0) { $badName | ForEach-Object { Write-Host ("  " + $_.Name) } }

Write-Host ""
Write-Host "===== 2) 时长验算（Σ16 条 ogg + 15×0.4s 间隔 vs 实测 mp3）====="
$pick = @("santa_r05-zh", "gnome_r10-en", "skeleton_r24-es")
foreach ($slot in $pick) {
    $parts = $slot -split '-'
    $lang = $parts[-1]
    $slug = ($parts[0..($parts.Count-2)] -join '-')
    $sum = 0.0
    foreach ($k in $Pref) {
        $f = Join-Path $Root (Join-Path $slug (Join-Path $lang "ogg\$k.ogg"))
        $sum += [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 "$f" 2>&1)
    }
    $pred = $sum + 15 * $Gap
    $mf = Join-Path $Aud ("$slot.mp3")
    $act = [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 "$mf" 2>&1)
    $diff = $act - $pred
    $diffS = ("{0:+#0.000;-#0.000;0}" -f $diff)
    Write-Host ("{0,-14} 16 条 ogg 合计 {1,7:N2}s + 15×0.4s 间隔 = {2,7:N2}s   实测 mp3 {3,7:N2}s   差 {4}" -f `
        $slot, $sum, $pred, $act, $diffS)
}

Write-Host ""
Write-Host "===== 3) 筛选清单.csv ====="
$raw = [System.IO.File]::ReadAllText($Csv, [System.Text.Encoding]::UTF8)
$bytes = [System.IO.File]::ReadAllBytes($Csv)
$hasBom = ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
$bomS = "无 !!"
if ($hasBom) { $bomS = "有 (EF BB BF)" }
Write-Host ("BOM：{0}" -f $bomS)
$all = @($raw -split "`r?`n" | Where-Object { $_ -ne "" })
Write-Host ("总行数：{0}（表头 1 + 数据 {1}）" -f $all.Count, ($all.Count - 1))
$hdr = $all[0] -split ','
Write-Host ("列数：{0} / 列名：{1}" -f $hdr.Count, ($hdr -join " | "))
Write-Host ("表头是否等于约定：{0}" -f ($all[0] -eq "SKU编号,角色slug,语言,部位,文件名,时长(秒),大小(KB),台词,保留(是/否),备注"))
# 用 Import-Csv 正规解析一次，确认每行都 10 列
$rows = Import-Csv -Path $Csv -Encoding UTF8
Write-Host ("Import-Csv 解析行数：{0}" -f $rows.Count)
$colOk = @($rows | Where-Object { $_.'SKU编号' -and $_.'角色slug' -and $_.'语言' -and $_.'部位' -and $_.'文件名' -and $_.'时长(秒)' -and $_.'大小(KB)' -and $_.'台词' -ne $null }).Count
Write-Host ("关键列全非空的行：{0}" -f $colOk)
Write-Host ("角色 slug 数：{0}   语言数：{1}   每套条数唯一值：{2}" -f `
    (@($rows | Select-Object -ExpandProperty '角色slug' -Unique).Count), `
    (@($rows | Select-Object -ExpandProperty '语言' -Unique).Count), `
    ((@($rows | Group-Object '角色slug','语言' | ForEach-Object { $_.Count } | Select-Object -Unique) | Sort-Object) -join ","))
$blankKeep = @($rows | Where-Object { $_.'保留(是/否)' -ne "" -and $_.'保留(是/否)' -ne $null }).Count
Write-Host ("『保留』列非空的行数（应为 0）：{0}" -f $blankKeep)
Write-Host ("时长合计：{0:N1} 秒 = {1:N2} 小时" -f `
    (($rows | ForEach-Object { [double]$_.'时长(秒)' } | Measure-Object -Sum).Sum), `
    (($rows | ForEach-Object { [double]$_.'时长(秒)' } | Measure-Object -Sum).Sum / 3600))
