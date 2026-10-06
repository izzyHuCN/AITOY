$cut = Get-Date "2026-09-30 16:29:00"
$skip = @('\_tmp\', '\esp-idf-5.5\', '\esp-adf\', '\esp-spot\example\adf\', '\build-', '\node_modules\', '\.mimosa\', '\.zcode\', '\.git\', '\xiaozhi-server\data\', '\doll-product\', '\_archive\')
Get-ChildItem -LiteralPath 'C:\AITOY' -Recurse -File -ErrorAction SilentlyContinue |
  Where-Object { $_.LastWriteTime -gt $cut } |
  ForEach-Object {
    $full = $_.FullName
    $hit = $false
    foreach ($s in $skip) { if ($full -like ("*" + $s + "*")) { $hit = $true; break } }
    if (-not $hit) { $_ }
  } |
  Sort-Object LastWriteTime |
  ForEach-Object {
    $b = [System.IO.File]::ReadAllBytes($_.FullName)
    $bom = if ($b.Length -ge 3 -and $b[0] -eq 239 -and $b[1] -eq 187 -and $b[2] -eq 191) { "UTF8-BOM" } else { "no-BOM" }
    $cr = 0; $lf = 0
    foreach ($x in $b) { if ($x -eq 13) { $cr++ }; if ($x -eq 10) { $lf++ } }
    $eol = if ($cr -eq 0 -and $lf -gt 0) { "LF" } elseif ($cr -eq $lf -and $cr -gt 0) { "CRLF" } elseif ($cr -eq 0 -and $lf -eq 0) { "none" } else { "mixed" }
    Write-Host ("{0}  {1,8}  {2}  {3}" -f $_.LastWriteTime.ToString('HH:mm:ss'), $_.Length, ($bom + "/" + $eol), $_.FullName.Replace('C:\AITOY\',''))
  }
