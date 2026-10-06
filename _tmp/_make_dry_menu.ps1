# Build a DRY-RUN copy of the test menu in C:\AITOY\_tmp and run item 15's chooser with
# "6" on stdin. The copy: HERE forced to C:\AITOY, the item-15 record redirected to
# _tmp\_dry_touch-level.txt, the level chooser reachable as a subcommand, and both
# flashing script calls replaced by "echo [DRY] ..." - nothing can touch the board.
# Output: C:\AITOY\_tmp\_dry_menu_out.txt (and the run writes _dry_touch-level.txt).
$ErrorActionPreference = "Stop"
$src = "C:\AITOY\ESP-Spot" + ([char]0x6D4B + [char]0x8BD5 + [char]0x83DC + [char]0x5355) + ".bat"
$dst = "C:\AITOY\_tmp\_dry_menu.bat"
$enc = [System.Text.Encoding]::GetEncoding(936)
$t   = [System.IO.File]::ReadAllText($src, $enc)

function Rep1([string]$old, [string]$new) {
    $n = ([regex]::Matches($script:t, [regex]::Escape($old))).Count
    if ($n -ne 1) { throw ("anchor not unique ($n): " + $old) }
    $script:t = $script:t.Replace($old, $new)
}

Rep1 "set HERE=%~dp0" ("set HERE=%~dp0" + "`r`n" + "REM [DRY COPY] the copy lives in _tmp, but everything must resolve against C:\AITOY" + "`r`n" + "set HERE=C:\AITOY\")
Rep1 'set "LVFILE=C:\AITOY\_tmp\touch-level.txt"' ('set "LVFILE=C:\AITOY\_tmp\_dry_touch-level.txt"' + "`r`n" + "REM [DRY COPY] item 15 must not overwrite the real record")
Rep1 'if /i "%~1"=="aud_voc_run" goto :run_aud_voc' ('if /i "%~1"=="aud_voc_run" goto :run_aud_voc' + "`r`n" + 'if /i "%~1"=="dry_pick" call :level_pick' + "`r`n" + 'if /i "%~1"=="dry_pick" exit /b 0')
Rep1 'call "%HERE%build-test-sens.bat" !LVTAG! flash !AITOY_PORT!' 'echo [DRY COPY] NOT calling build-test-sens.bat !LVTAG! flash !AITOY_PORT!'
Rep1 'call "%HERE%flash-assets.bat" santa zh !AITOY_PORT!' 'echo [DRY COPY] NOT calling flash-assets.bat santa zh !AITOY_PORT!'

[System.IO.File]::WriteAllText($dst, $t, $enc)
Write-Output ("dry copy written: " + $dst)
