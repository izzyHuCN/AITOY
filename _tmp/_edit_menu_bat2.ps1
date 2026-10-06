# Same pair-file editor as _edit_menu_bat.ps1, for one more line (item 16's description).
$ErrorActionPreference = "Stop"
$p   = "C:\AITOY\ESP-Spot" + ([char]0x6D4B + [char]0x8BD5 + [char]0x83DC + [char]0x5355) + ".bat"
$enc = [System.Text.Encoding]::GetEncoding(936)
$t   = [System.IO.File]::ReadAllText($p, $enc)
$before = $t

$s = [System.IO.File]::ReadAllText("C:\AITOY\_tmp\_m_5.txt", [System.Text.Encoding]::UTF8)
$s = ($s -replace "\r\n", "`n") -replace "(?<!\r)\n", "`r`n"
$i = $s.IndexOf("@@@@@")
if ($i -lt 0) { throw "no marker" }
$old = $s.Substring(0, $i); if ($old.EndsWith("`r`n")) { $old = $old.Substring(0, $old.Length - 2) }
$new = $s.Substring($i + 5); if ($new.StartsWith("`r`n")) { $new = $new.Substring(2) }; if ($new.EndsWith("`r`n")) { $new = $new.Substring(0, $new.Length - 2) }
$n = ([regex]::Matches($t, [regex]::Escape($old))).Count
if ($n -ne 1) { throw ("anchor not unique ($n)") }
$t = $t.Replace($old, $new)
if ($t -eq $before) { throw "nothing changed" }
[System.IO.File]::WriteAllText($p, $t, $enc)
Write-Output ("menu bat: bytes " + $enc.GetByteCount($before) + " -> " + $enc.GetByteCount($t))
