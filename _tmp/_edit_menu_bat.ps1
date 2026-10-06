# Apply the item-15 (level chooser) edits to ESP-Spot测试菜单.bat: GBK + CRLF in/out.
# Each edit is a pair of texts in a UTF-8 snippet file, split by a line of "@@@@@".
# ASCII-only source: the snippets carry the Chinese text, read explicitly as UTF-8.
$ErrorActionPreference = "Stop"
$p   = "C:\AITOY\ESP-Spot" + ([char]0x6D4B + [char]0x8BD5 + [char]0x83DC + [char]0x5355) + ".bat"
$enc = [System.Text.Encoding]::GetEncoding(936)
$t   = [System.IO.File]::ReadAllText($p, $enc)
$before = $t

function Pair([string]$name) {
    $s = [System.IO.File]::ReadAllText(("C:\AITOY\_tmp\" + $name), [System.Text.Encoding]::UTF8)
    $s = $s -replace "\r\n", "`n"
    $s = $s -replace "(?<!\r)\n", "`r`n"      # -> CRLF, so the pieces match the .bat
    $i = $s.IndexOf("@@@@@")
    if ($i -lt 0) { throw ("no marker in " + $name) }
    $o = $s.Substring(0, $i)
    $n = $s.Substring($i + 5)
    if ($o.EndsWith("`r`n")) { $o = $o.Substring(0, $o.Length - 2) }
    if ($n.EndsWith("`r`n")) { $n = $n.Substring(0, $n.Length - 2) }
    if ($n.StartsWith("`r`n")) { $n = $n.Substring(2) }
    return @($o, $n)
}

foreach ($f in "_m_1.txt", "_m_2.txt", "_m_3.txt", "_m_4.txt") {
    $pr = Pair $f
    $old = $pr[0]; $new = $pr[1]
    $n = ([regex]::Matches($script:t, [regex]::Escape($old))).Count
    if ($n -ne 1) { throw ("anchor not unique ($n) in " + $f) }
    $script:t = $script:t.Replace($old, $new)
    Write-Output ("OK " + $f + "  chars " + $old.Length + " -> " + $new.Length)
}
if ($t -eq $before) { throw "nothing changed" }
[System.IO.File]::WriteAllText($p, $t, $enc)
Write-Output ("menu bat rewritten: bytes " + $enc.GetByteCount($before) + " -> " + $enc.GetByteCount($t))
