$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Root = "C:\AITOY\doll-voice"

# 15 基础角色（现役、有 45 套试听）
$BASE = @("santa","child","duck","elf","hat","rabbit","reindeer","snowman","tree",
          "bear","cookie","beard","pumpkin_monster","pumpkin_pillow","skeleton")

$voices = [System.IO.File]::ReadAllText((Join-Path $Root "voices.json"), [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$all = @($voices.PSObject.Properties | Where-Object { $_.Name -notlike "_*" } | ForEach-Object { $_.Name })
Write-Host ("voices.json roles ({0}): {1}" -f $all.Count, ($all -join ", "))

# SKU slugs from the 选品 CSV
$csv = Import-Csv -Path "C:\AITOY\选品-人设对照表_30套_20260928.csv" -Encoding UTF8
$sku = @($csv | ForEach-Object { $_.'人设 slug' })
Write-Host ("SKU ({0}): {1}" -f $sku.Count, ($sku -join ", "))

$PREFERRED = @("boot","wake","nose_1","nose_long","hat_1","belly_1","belly_2","belly_3","belly_4","neck_1",
               "hand_1","hand_2","foot_1","foot_2","head_1","head_2")

$missingSlots = @()
$badKeys = @()
$okSlots = 0
$total = 0
$noBase = @()
foreach ($r in @($BASE + $sku)) {
    if ($all -notcontains $r) { $noBase += $r; continue }
    foreach ($lang in @("zh","en","es")) {
        $total++
        $d = Join-Path $Root (Join-Path $r (Join-Path $lang "ogg"))
        $lp = Join-Path $Root (Join-Path $r (Join-Path $lang "lines.json"))
        if (-not (Test-Path $d)) { $missingSlots += "$r-$lang (no ogg dir)"; continue }
        if (-not (Test-Path $lp)) { $missingSlots += "$r-$lang (no lines.json)"; continue }
        $lines = [System.IO.File]::ReadAllText($lp, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
        $keys = @($lines.PSObject.Properties | Where-Object { $_.Name -notlike "_*" } | ForEach-Object { $_.Name })
        $missKey = @($PREFERRED | Where-Object { $keys -notcontains $_ })
        $extraKey = @($keys | Where-Object { $PREFERRED -notcontains $_ })
        $missOgg = @($keys | Where-Object { -not (Test-Path (Join-Path $d "$_.ogg")) })
        if ($missKey.Count -gt 0) { $badKeys += "$r-$lang missingKey: $($missKey -join ',')" }
        if ($extraKey.Count -gt 0) { $badKeys += "$r-$lang extraKey: $($extraKey -join ',')" }
        if ($missOgg.Count -gt 0) { $badKeys += "$r-$lang missingOgg: $($missOgg -join ',')" }
        $okSlots++
    }
}
Write-Host ""
Write-Host ("slots probed: {0}  ok: {1}" -f $total, $okSlots)
Write-Host ("roles not in voices.json: {0}" -f (($noBase | Select-Object -Unique) -join ", "))
Write-Host "--- problems ---"
if ($missingSlots.Count -eq 0) { Write-Host "  (none)" } else { $missingSlots | ForEach-Object { Write-Host ("  " + $_) } }
if ($badKeys.Count -eq 0) { Write-Host "  (keys/ogg all clean)" } else { $badKeys | ForEach-Object { Write-Host ("  " + $_) } }
