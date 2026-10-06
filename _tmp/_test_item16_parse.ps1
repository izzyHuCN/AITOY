# 与 tools\touch-test-verify.ps1 里"读产品档真源表 + 按角色/语言挑那一行"同一套逻辑，
# 证明第 10 列加进来以后，第 16 项验收取到的四个触点与角色/语言还是对的。
$ProfileTable = "C:\AITOY\tools\touch-profiles.txt"
$profRows = New-Object System.Collections.ArrayList
foreach ($ln in [System.IO.File]::ReadAllLines($ProfileTable)) {
    $l = $ln.Trim()
    if ($l -eq "" -or $l.StartsWith("#")) { continue }
    $f = $l -split "\|"
    if ($f.Count -lt 9) { continue }
    if ($f[0].Trim() -eq "product_tag") { continue }
    [void]$profRows.Add([pscustomobject]@{
        Tag = $f[0].Trim(); Role = $f[1].Trim(); Lang = $f[2].Trim(); Level = $f[3].Trim()
        Io3 = $f[4].Trim(); Io9 = $f[5].Trim(); Io13 = $f[6].Trim(); Io14 = $f[7].Trim()
    })
}
Write-Host ("表里读到 {0} 行（老行 9 列 / 带 bgm 的 10 列都要被读到）" -f $profRows.Count)
foreach ($r in $profRows) {
    Write-Host ("  {0,-15} role={1,-10} lang={2} level={3} IO3={4} IO9={5} IO13={6} IO14={7}" -f `
        $r.Tag, $r.Role, $r.Lang, $r.Level, $r.Io3, $r.Io9, $r.Io13, $r.Io14)
}
# 第 16 项的"按角色+语言回退挑行"（没有 _tmp\touch-profile.txt 时走这条）：先命中者胜
foreach ($pair in @(@("cookie_r25", "zh"), @("santa", "zh"), @("elf", "zh"))) {
    $hit = $null
    foreach ($r in $profRows) { if ($r.Role -eq $pair[0] -and $r.Lang -eq $pair[1]) { $hit = $r; break } }
    if ($null -eq $hit) { $hit = ($profRows | Where-Object { $_.Tag -eq "santa" } | Select-Object -First 1) }
    Write-Host ("第 16 项若按角色 {0}/{1} 回退挑行 -> {2}" -f $pair[0], $pair[1], $hit.Tag)
}
