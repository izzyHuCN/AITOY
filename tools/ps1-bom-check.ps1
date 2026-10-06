# Scan .ps1 files under C:\AITOY for "contains non-ASCII but has no UTF-8 BOM".
# PowerShell 5.1 reads such files as GBK: Chinese text gets mangled and the
# script fails to parse. This file is deliberately ASCII-only.
#
#   powershell -File C:\AITOY\tools\ps1-bom-check.ps1            # report only
#   powershell -File C:\AITOY\tools\ps1-bom-check.ps1 -Fix       # rewrite as UTF-8 with BOM
param([switch]$Fix)

# 注意：跳过项用的是"路径子串"匹配，所以必须带尾部反斜杠，否则会误伤文件名。
# 2026-09-26 踩过："\build" 会把 "doll-voice\build-pack.ps1" 整个跳过 → 它掉了 BOM 也查不出来。
$root = "C:\AITOY"
$skip = @("\esp-idf-5.5\", "\esp-idf\", "\esp-adf\", "\esp-spot\", "\libpatch", "\libpatch55",
          "\bmi270_110\", "\node_modules\", "\.git\", "\.zcode\", "\.mimosa\",
          "\doll-voice\packs\", "\build\", "\managed_components\")

$bad = 0
$okCount = 0
foreach ($f in Get-ChildItem -Path $root -Recurse -Filter *.ps1 -File -ErrorAction SilentlyContinue) {
    $p = $f.FullName
    $skipped = $false
    foreach ($s in $skip) { if ($p.Contains($s)) { $skipped = $true; break } }
    if ($skipped) { continue }

    $b = [System.IO.File]::ReadAllBytes($p)
    $bom = ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF)
    $nonAscii = $false
    foreach ($x in $b) { if ($x -gt 127) { $nonAscii = $true; break } }

    if (-not $nonAscii) { continue }
    if ($bom) { $okCount++; continue }

    $bad++
    if ($Fix) {
        $text = [System.IO.File]::ReadAllText($p, (New-Object System.Text.UTF8Encoding($false)))
        [System.IO.File]::WriteAllText($p, $text, (New-Object System.Text.UTF8Encoding($true)))
        Write-Host ("[FIXED] " + $p)
    } else {
        Write-Host ("[NO-BOM] " + $p)
    }
}

Write-Host ""
Write-Host ("ps1 with non-ASCII: fine {0} / missing BOM {1}" -f $okCount, $bad)
if ($bad -gt 0 -and -not $Fix) { Write-Host "run again with -Fix to add the BOM (content unchanged, 3 bytes added)" }
