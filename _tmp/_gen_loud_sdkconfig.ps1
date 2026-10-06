# Generate sdkconfig.console-test-loud from sdkconfig.console-test-v1 (the loud level:
# same touch/shake knobs as v1, but sens level 1 and the playback volume pinned to 100).
# Only three things change: SENS_LEVEL 7 -> 1, plus the two new volume symbols inserted
# in the "Plush doll audio (playback volume)" section (before "Plush doll configuration").
# ASCII only, no BOM, CRLF - same as the other sdkconfig files.
$ErrorActionPreference = "Stop"
$dir = "C:\AITOY\esp-spot\example\xiaozhi_wakeword_up"
$src = Join-Path $dir "sdkconfig.console-test-v1"
$dst = Join-Path $dir "sdkconfig.console-test-loud"

$lines = [System.IO.File]::ReadAllLines($src)
$out = New-Object System.Collections.ArrayList
$sensed = 0
$volset = 0
$volpin = 0
$placed = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
    $l = $lines[$i]
    if ($l.StartsWith("CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL=")) {
        [void]$out.Add("CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL=1"); $sensed++; continue
    }
    if ($l -eq "CONFIG_ESP_SPOT_OUTPUT_VOLUME=100") { $volset++; continue }
    if ($l -eq "CONFIG_ESP_SPOT_OUTPUT_VOLUME_PIN=y") { $volpin++; continue }
    # insert the new menu right before the "Plush doll configuration" section header
    if ($l -eq "# Plush doll configuration" -and $placed -eq 0) {
        [void]$out.Add("#")
        [void]$out.Add("# Plush doll audio (playback volume)")
        [void]$out.Add("#")
        [void]$out.Add("CONFIG_ESP_SPOT_OUTPUT_VOLUME=100")
        [void]$out.Add("CONFIG_ESP_SPOT_OUTPUT_VOLUME_PIN=y")
        [void]$out.Add("# end of Plush doll audio (playback volume)")
        [void]$out.Add("")
        $placed++
    }
    [void]$out.Add($l)
}
if ($sensed -ne 1) { throw "SENS_LEVEL: expected exactly 1 replacement, got $sensed" }
if ($placed -ne 1) { throw "insertion point not found (placed=$placed)" }
[System.IO.File]::WriteAllText($dst, (($out -join "`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("OK wrote " + $dst + "  lines=" + $out.Count + " sens=$sensed volset=$volset volpin=$volpin")
