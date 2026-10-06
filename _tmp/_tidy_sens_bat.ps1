# cosmetic: drop two stray blank lines the insertion left in build-test-sens.bat
$ErrorActionPreference = "Stop"
$p   = "C:\AITOY\build-test-sens.bat"
$enc = [System.Text.Encoding]::GetEncoding(936)
$t   = [System.IO.File]::ReadAllText($p, $enc)
$before = $t
$t = $t.Replace("set VOLPIN=0`r`n`r`n`r`nREM  ---- v1", "set VOLPIN=0`r`n`r`nREM  ---- v1")
$t = $t.Replace("`r`n`r`nif defined LOUDCHK (", "`r`nif defined LOUDCHK (")
if ($t -eq $before) { Write-Output "nothing to fix" } else {
    [System.IO.File]::WriteAllText($p, $t, $enc)
    Write-Output ("tidied: bytes " + $enc.GetByteCount($before) + " -> " + $enc.GetByteCount($t))
}
