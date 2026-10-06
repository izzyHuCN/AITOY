param([string]$OutFile = "C:\AITOY\_tmp\_snapA.txt")
$XZ = "C:\AITOY\esp-spot\example\xiaozhi_wakeword_up"
$files = @()
foreach ($d in @("build","build-en","build-console","build-console-en")) {
    $files += (Join-Path $XZ "$d\xiaozhi.bin")
    $files += (Join-Path $XZ "$d\bootloader\bootloader.bin")
    $files += (Join-Path $XZ "$d\partition_table\partition-table.bin")
    $files += (Join-Path $XZ "$d\config\sdkconfig.h")
}
foreach ($s in @("sdkconfig","sdkconfig.en","sdkconfig.console","sdkconfig.console-en")) {
    $files += (Join-Path $XZ $s)
}
Get-ChildItem -LiteralPath $XZ -Directory | Where-Object { $_.Name -like "build-*" } | Sort-Object Name | ForEach-Object {
    $files += (Join-Path $_.FullName "xiaozhi.bin")
}
$lines = New-Object System.Collections.ArrayList
[void]$lines.Add("# sha256 snapshot (fullpath|bytes|sha256|mtime)")
foreach ($f in $files) {
    if (Test-Path -LiteralPath $f) {
        $h = (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash
        $i = Get-Item -LiteralPath $f
        [void]$lines.Add(("{0}|{1}|{2}|{3}" -f $f, $i.Length, $h, $i.LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss")))
    } else {
        [void]$lines.Add(("{0}|MISSING||" -f $f))
    }
}
[System.IO.File]::WriteAllLines($OutFile, $lines, (New-Object System.Text.UTF8Encoding($false)))
Write-Host ("wrote {0} entries -> {1}" -f $lines.Count, $OutFile)
