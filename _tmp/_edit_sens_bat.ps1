# Apply the "loud level" edits to build-test-sens.bat.
# GBK + CRLF in, GBK + CRLF out; every replacement is asserted to happen exactly once.
# ASCII-only on purpose (PowerShell 5.1 reads a BOM-less .ps1 as GBK), except for the
# two Chinese tokens built from [char] codes.
$ErrorActionPreference = "Stop"
$p   = "C:\AITOY\build-test-sens.bat"
$enc = [System.Text.Encoding]::GetEncoding(936)
$t   = [System.IO.File]::ReadAllText($p, $enc)
$before = $t

function Snip([string]$name) {
    $s = [System.IO.File]::ReadAllText(("C:\AITOY\_tmp\" + $name), [System.Text.Encoding]::UTF8)
    # LF -> CRLF (the .bat is CRLF throughout)
    $s = $s -replace "(?<!\r)\n", "`r`n"
    return $s
}
function NRep([string]$what, [string]$with) {
    $n = ([regex]::Matches($script:t, [regex]::Escape($what))).Count
    if ($n -ne 1) { throw ("anchor not unique ($n): " + $what) }
    $script:t = $script:t.Replace($what, $with)
    return $n
}
function RRep([string]$pat, [string]$with) {
    $m = [regex]::Matches($script:t, $pat)
    if ($m.Count -ne 1) { throw ("regex anchor not unique (" + $m.Count + "): " + $pat) }
    $script:t = [regex]::Replace($script:t, $pat, $with)
    return $m.Count
}

# 1) volume defaults next to CUSTOMCHK
[void](NRep 'set "CUSTOMCHK="' ('set "CUSTOMCHK="' + "`r`n" + (Snip "_snip_vol_defaults.txt")))
# 2) the loud level block, right before level "2"
[void](NRep 'if "%LEVEL%"=="2" (' ((Snip "_snip_loud_block.txt") + 'if "%LEVEL%"=="2" ('))
# 3) usage line
[void](RRep '(?m)^echo        base = .*$' ('$0' + "`r`n" + (Snip "_snip_usage.txt").TrimEnd("`r`n")))
# 4) the header's self-check list (was 3 items, the script does 5)
[void](RRep '(?ms)^REM      1\) build-test-sN[^\r\n]*\r?\n^REM      2\).*?\r?\n^REM      3\)[^\r\n]*' ((Snip "_snip_hdr.txt").TrimEnd("`r`n")))
# 5) renumber the self-check echoes 1..4 of 4 -> of 5
$zj = ([char]0x81EA + [char]0x68C0)
foreach ($i in 1,2,3,4) {
    $what = $zj + " $i/4"; $with = $zj + " $i/5"
    $n = ([regex]::Matches($script:t, [regex]::Escape($what))).Count
    if ($n -lt 1 -or $n -gt 2) { throw ("renumber anchor count $n for: $what") }
    $script:t = $script:t.Replace($what, $with)
}
[void](NRep ($zj + ([char]0x4E09 + [char]0x6761)) ($zj + ([char]0x4E94 + [char]0x6761)))
# 6) the new self-check 5/5, after the motion-desense check
[void](RRep '(?m)^echo        OK: bin .*motion desense: push_threshold_mg=%PUSHMG%"' ('$0' + "`r`n" + (Snip "_snip_check5.txt").TrimEnd("`r`n")))
# 7) post-flash hints for the loud level
[void](RRep '(?m)^echo\s+[^\r\n]*motion desense: push_threshold_mg=%PUSHMG% \.\.\.' ('$0' + "`r`n" + (Snip "_snip_tail.txt").TrimEnd("`r`n")))

if ($t -eq $before) { throw "nothing changed" }
[System.IO.File]::WriteAllText($p, $t, $enc)
Write-Output ("OK build-test-sens.bat rewritten: bytes " + $enc.GetByteCount($before) + " -> " + $enc.GetByteCount($t))
