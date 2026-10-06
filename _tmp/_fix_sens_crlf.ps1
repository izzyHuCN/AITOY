# Normalize line endings of build-test-sens.bat back to pure CRLF.
# Reason: one edit used '(?m)^echo        base = .*$' whose $0 swallowed the CR of the
# matched line, which left a stray CR-CRLF before the inserted line and one lone LF
# after it. This turns every CR(+CR*)LF into one CRLF and every lone LF into CRLF.
$ErrorActionPreference = "Stop"
$p   = "C:\AITOY\build-test-sens.bat"
$enc = [System.Text.Encoding]::GetEncoding(936)
$t   = [System.IO.File]::ReadAllText($p, $enc)
$before = $t
$t = $t -replace "\r+", "`r"          # collapse CR CR -> CR
$t = $t -replace "(?<!\r)\n", "`r`n"  # lone LF -> CRLF
$t = $t -replace "`r(?!\n)", "`r`n"   # lone CR -> CRLF
if ($t -eq $before) { Write-Output "nothing to fix" } else {
    [System.IO.File]::WriteAllText($p, $t, $enc)
    Write-Output ("fixed: bytes " + $enc.GetByteCount($before) + " -> " + $enc.GetByteCount($t))
}
