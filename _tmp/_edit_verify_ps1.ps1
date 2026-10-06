# Add the "playback volume observed" record to tools\touch-test-verify.ps1.
# The file is UTF-8 WITH BOM and LF-only: read/write it that way, insert LF-only text,
# and keep the inserted Chinese in UTF-8 snippet files (this script stays ASCII-only).
$ErrorActionPreference = "Stop"
$p   = "C:\AITOY\tools\touch-test-verify.ps1"
$u8  = New-Object System.Text.UTF8Encoding($true)     # write back WITH BOM
$t   = [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8)   # strips the BOM on read
$before = $t

function S([string]$name) {
    $s = [System.IO.File]::ReadAllText(("C:\AITOY\_tmp\" + $name), [System.Text.Encoding]::UTF8)
    return ($s -replace "\r\n", "`n").TrimEnd("`n")     # LF only, no trailing newline
}
function Rep1([string]$old, [string]$new) {
    $n = ([regex]::Matches($script:t, [regex]::Escape($old))).Count
    if ($n -ne 1) { throw ("anchor not unique ($n): " + $old) }
    $script:t = $script:t.Replace($old, $new)
}

# 1) the raw boot-log line becomes evidence of A1d (evidence only, never a verdict)
$anchor1 = '$evA1d += @(Get-MatchedLines $bootText ''motion desense: push_threshold_mg='')'
Rep1 $anchor1 ($anchor1 + "`n" + '$evA1d += @(Get-MatchedLines $bootText ''audio volume:'')')

# 2) capture the observed volume just before the motion-desense record fields
#    (anchor is an ASCII-only prefix: the line it belongs to ends in Chinese)
$anchor2 = '$script:A1dMilli = '
Rep1 $anchor2 ((S "_v_1.txt") + "`n" + $anchor2)

# 3) one line in the report header (a report-only field)
$pat = '(?m)^\s*\[void\]\$md\.Add\(\("- .*motion desense .*\$script:A1dDesense\)\)\s*$'
$m = [regex]::Matches($t, $pat)
if ($m.Count -ne 1) { throw ("md anchor not unique (" + $m.Count + ")") }
$old3 = $m[0].Value
Rep1 $old3 ($old3 + "`n" + (S "_v_2.txt"))

if ($t -eq $before) { throw "nothing changed" }
[System.IO.File]::WriteAllText($p, $t, $u8)
Write-Output ("touch-test-verify.ps1 rewritten: chars " + $before.Length + " -> " + $t.Length)
