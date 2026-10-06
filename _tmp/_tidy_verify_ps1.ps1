# Tidy the two spots the previous edit left rough: the inserted report line's indent,
# and a doc note about the audio-volume record in the A1d header comment.
# UTF-8 + BOM + LF preserved; this script is ASCII-only (the note lives in _v_3.txt).
$ErrorActionPreference = "Stop"
$p   = "C:\AITOY\tools\touch-test-verify.ps1"
$u8  = New-Object System.Text.UTF8Encoding($true)
$t   = [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8)
$before = $t

# 1) indent the report line like its neighbours (match first, then plain-replace)
$pat = '(?m)^\[void\]\$md\.Add\(\("- .*A1dVolume\)\)$'
$m = [regex]::Matches($t, $pat)
if ($m.Count -ne 1) { throw ("volume report line not unique (" + $m.Count + ")") }
$t = $t.Replace($m[0].Value, ("    " + $m[0].Value))

# 2) doc note inside the A1d comment block (inserted before the following "A1c" line)
$anchor = '#     A1c '
$n = ([regex]::Matches($t, [regex]::Escape($anchor))).Count
if ($n -ne 1) { throw ("A1c doc anchor not unique ($n)") }
$note = ([System.IO.File]::ReadAllText("C:\AITOY\_tmp\_v_3.txt", [System.Text.Encoding]::UTF8) -replace "\r\n", "`n").TrimEnd("`n")
$t = $t.Replace($anchor, $note + "`n" + $anchor)

if ($t -eq $before) { throw "nothing changed" }
[System.IO.File]::WriteAllText($p, $t, $u8)
Write-Output ("tidied: chars " + $before.Length + " -> " + $t.Length)
