# ===================================================================
#  音频尾音体检（只读）：逐段测「末尾静音」与「有效语音时长」
#
#     powershell -NoProfile -File C:\AITOY\tools\clip-audit.ps1
#     ... -OutCsv C:\AITOY\christmas-assets\clip-audit-20260927.csv
#     ... -Only santa-zh,elf-en      只查指定槽位
#
#  为什么要它：用户真机试听发现"每句话最后一个字像被截断了"。要先分清是
#   ① 音频文件贴着自己的最后一个字结尾（末尾静音≈0）→ 设备端任何一点尾巴损耗都会吃掉字
#   ② 文件内容真的缺了（合成被截断）→ 只能重新合成
#  判据：末尾静音 < 0.15 s 记「尾部贴字」；有效语音 < 0.55×期望 记「疑似缺内容」。
#  期望时长 = 字数 × 每秒字数（中文 0.28 s/字、英/西 0.095 s/字符）× 语速缩放。
#
#  只读：不改任何素材，只写一份 CSV 报表。
# ===================================================================
param(
    [string]$Root = "C:\AITOY\doll-voice",
    [string]$OutCsv = "",
    [string[]]$Only = @(),
    [double]$NoiseDb = -45,
    [double]$MinSilence = 0.03,
    [double]$MinTailSilence = 0.15,
    [double]$ContentRatio = 0.55
)

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
if ([string]::IsNullOrWhiteSpace($OutCsv)) {
    $OutCsv = Join-Path "C:\AITOY\christmas-assets" ("clip-audit-" + (Get-Date -Format "yyyyMMdd") + ".csv")
}
if ($Only.Count -eq 1 -and $Only[0] -match ",") { $Only = $Only[0].Split(",") | ForEach-Object { $_.Trim() } }

$voices = [System.IO.File]::ReadAllText((Join-Path $Root "voices.json"), [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$roles = @($voices.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" })
$langs = @("zh", "en", "es")

# 末尾静音长度：解析 silencedetect 的区间，取"一直延续到文件末尾"的那一段
function Get-TailSilence {
    param([string]$File, [double]$Duration)
    # 注意：silencedetect 的输出是 INFO 级 —— 用 -v error 会把它的结果全吞掉（2026-09-27 踩过，
    # 那次误得出"末尾静音全是 0"的结论，实际是测量 bug）
    $args = @("-v", "info", "-i", $File, "-af", ("silencedetect=n={0}dB:d={1}" -f $NoiseDb, $MinSilence), "-f", "null", "-")
    $out = & ffmpeg @args 2>&1
    $cur = -1.0
    $intervals = @()
    foreach ($l in @($out)) {
        $s = "$l"
        if ($s -match "silence_start:\s*([0-9.]+)") { $cur = [double]$Matches[1] }
        elseif ($s -match "silence_end:\s*([0-9.]+)") {
            if ($cur -ge 0) { $intervals += , @($cur, [double]$Matches[1]); $cur = -1.0 }
        }
    }
    if ($cur -ge 0) { $intervals += , @($cur, -1.0) }   # 没闭合 = 一直延续到文件末尾
    if ($intervals.Count -eq 0) { return 0.0 }          # 全程有声，没有静音段
    $last = $intervals[$intervals.Count - 1]
    if (-not ($last[1] -lt 0 -or $last[1] -ge ($Duration - 0.25))) { return 0.0 }
    # 向前合并紧挨着的静音段（垫里的小杂音会把一段切成两段）
    $start = $last[0]
    for ($k = $intervals.Count - 2; $k -ge 0; $k--) {
        $gap = $start - $intervals[$k][1]
        if ($gap -ge 0 -and $gap -lt 0.25) { $start = $intervals[$k][0] } else { break }
    }
    return [math]::Round($Duration - $start, 3)
}

$rows = New-Object System.Collections.ArrayList
$i = 0
foreach ($role in $roles) {
    foreach ($lang in $langs) {
        $slot = "$role-$lang"
        if ($Only.Count -gt 0 -and $Only -notcontains $slot) { continue }
        $oggDir = Join-Path $Root (Join-Path $role (Join-Path $lang "ogg"))
        if (-not (Test-Path $oggDir)) { continue }
        $linesPath = Join-Path $Root (Join-Path $role (Join-Path $lang "lines.json"))
        $lines = $null
        if (Test-Path $linesPath) { $lines = [System.IO.File]::ReadAllText($linesPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json }
        $cfg = $voices.$role.$lang
        $rate = 0
        if ($null -ne $cfg) {
            if ($cfg.PSObject.Properties.Name -contains "engine" -and $cfg.engine -eq "volc") { $rate = [int]$cfg.speech_rate }
            elseif ($cfg.PSObject.Properties.Name -contains "rate") { $rate = [int]$cfg.rate }
        }
        foreach ($f in @(Get-ChildItem -Path $oggDir -Filter "*.ogg" | Sort-Object Name)) {
            $i++
            $name = [System.IO.Path]::GetFileNameWithoutExtension($f.Name)
            $dur = [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 $f.FullName 2>&1)
            $tail = Get-TailSilence -File $f.FullName -Duration $dur
            $eff = [math]::Round($dur - $tail, 3)
            $text = ""
            if ($null -ne $lines -and $lines.PSObject.Properties.Name -contains $name) { $text = [string]$lines.$name }
            $isCjk = ($text -match "[\u4e00-\u9fff]")
            # 速率因子：语速百分比越大说得越快
            $speed = 1.0 + ($rate / 100.0)
            if ($speed -lt 0.3) { $speed = 0.3 }
            [void]$rows.Add([pscustomobject][ordered]@{
                "槽位" = $slot; "语言" = $lang; "片段" = $name
                "总时长" = $dur; "末尾静音" = $tail; "有效语音" = $eff
                "字数" = $text.Length; "每秒字" = $(if ($text.Length -gt 0) { [math]::Round($eff / $text.Length * $speed, 4) } else { 0 })
                "CJK" = $isCjk; "语速" = $rate; "文本" = $text
            })
        }
    }
}

# 自标定：每个语言用"实测每秒字数"的中位数当基准（不同音色语速差别很大，
# 用固定常数会把一批正常段误判成"缺内容"——2026-09-27 实测 elf-zh 十段全落在 0.52~0.54 就是这么来的）
$pace = @{}
foreach ($lang in $langs) {
    $vals = @($rows | Where-Object { $_.语言 -eq $lang -and $_.字数 -gt 0 -and $_.每秒字 -gt 0 } | ForEach-Object { $_.每秒字 } | Sort-Object)
    if ($vals.Count -gt 0) { $pace[$lang] = $vals[[int]($vals.Count / 2)] } else { $pace[$lang] = 0.2 }
}

# 判定
foreach ($r in $rows) {
    $p = $pace[$r.语言]
    $expect = [double]($r.字数 * $p / (1.0 + ($r.语速 / 100.0)))
    $r | Add-Member -Force -NotePropertyName "期望" -NotePropertyValue ([math]::Round($expect, 2))
    $r | Add-Member -Force -NotePropertyName "比值" -NotePropertyValue $(if ($expect -gt 0.4) { [math]::Round($r.有效语音 / $expect, 2) } else { 0 })
    $verdict = "正常"
    if ($r.字数 -gt 0 -and $r."比值" -lt $ContentRatio) { $verdict = "疑似缺内容" }
    elseif ($r.末尾静音 -lt $MinTailSilence) { $verdict = "尾部贴字" }
    $r | Add-Member -Force -NotePropertyName "判定" -NotePropertyValue $verdict
    Write-Host ("  {0,-14} {1,-12} 总{2,6:N2}s  尾静音{3,5:N2}s  语音{4,6:N2}s  期望{5,6:N2}s  比{6,5:N2}  {7}" -f `
        $r.槽位, $r.片段, $r.总时长, $r.末尾静音, $r.有效语音, $r.期望, $r."比值", $verdict)
}

Write-Host ""
$out = $rows | Select-Object 槽位, 语言, 片段, @{n = "总时长"; e = { "{0:N2}" -f $_.总时长 } }, @{n = "末尾静音"; e = { "{0:N2}" -f $_.末尾静音 } },
    @{n = "有效语音"; e = { "{0:N2}" -f $_.有效语音 } }, 期望, 比值, 判定, 字数, 语速
$out | Export-Csv -Path $OutCsv -NoTypeInformation -Encoding UTF8
Write-Host ("自标定基准（每秒字，按语言中位数）：zh={0:N3}  en={1:N3}  es={2:N3}" -f $pace["zh"], $pace["en"], $pace["es"])
$byVerdict = $rows | Group-Object 判定 | Sort-Object Count -Descending
Write-Host ("共体检 {0} 段：" -f $rows.Count)
foreach ($g in $byVerdict) { Write-Host ("  {0,-12} {1} 段" -f $g.Name, $g.Count) }
Write-Host ""
Write-Host "末尾静音分布（越接近 0 越危险）："
foreach ($lang in $langs) {
    $t = @($rows | Where-Object { $_.语言 -eq $lang } | ForEach-Object { $_.末尾静音 } | Sort-Object)
    if ($t.Count -gt 0) {
        Write-Host ("  {0}：最小 {1:N2}s  中位 {2:N2}s  最大 {3:N2}s  （<0.01s 的有 {4} 段 / 共 {5} 段）" -f `
            $lang, $t[0], $t[[int]($t.Count / 2)], $t[$t.Count - 1], @($t | Where-Object { $_ -lt 0.01 }).Count, $t.Count)
    }
}
Write-Host ""
Write-Host "疑似缺内容（要重新合成）："
$bad = @($rows | Where-Object { $_.判定 -eq "疑似缺内容" })
if ($bad.Count -eq 0) { Write-Host "  （无）" } else { $bad | Sort-Object 比值 | ForEach-Object { Write-Host ("  {0}/{1}  有效语音 {2:N2}s / 期望 {3:N2}s（比 {4}）  文本：{5}" -f $_.槽位, $_.片段, $_.有效语音, $_.期望, $_.比值, $_.文本) } }
Write-Host ""
Write-Host "尾部贴字最严重的 12 段（末尾静音 < 0.15 秒）："
$rows | Where-Object { $_.判定 -eq "尾部贴字" } | Sort-Object 末尾静音 | Select-Object -First 12 | ForEach-Object {
    Write-Host ("  {0,-14} {1,-12} 尾静音 {2:N2}s  总长 {3:N2}s" -f $_.槽位, $_.片段, $_.末尾静音, $_.总时长)
}
Write-Host ""
Write-Host ("报表：" + $OutCsv)
