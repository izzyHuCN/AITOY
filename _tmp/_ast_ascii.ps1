# Read-only: AST syntax check for every .ps1 under C:\AITOY.
# ASCII-only on purpose: PowerShell 5.1 reads a BOM-less file as ANSI, so any
# non-ASCII byte in this helper would change how the script itself parses.
$all = Get-ChildItem -Path 'C:/AITOY' -Filter *.ps1 -Recurse -File -ErrorAction SilentlyContinue
Write-Output ("enumerated = {0}" -f @($all).Count)

$third = @('esp-idf-5.5', 'esp-adf', 'node_modules', 'managed_components', '\_tmp\', 'flutter_app')
$mine = @()
foreach ($f in $all) {
    $isThird = $false
    foreach ($t in $third) { if ($f.FullName -like ("*" + $t + "*")) { $isThird = $true } }
    if (-not $isThird) { $mine += $f }
}

Write-Output ("relevant = {0}" -f @($mine).Count)
$bad = 0
foreach ($f in $mine) {
    $errs = $null
    $null = [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errs)
    $n = 0
    if ($errs) { $n = @($errs).Count }
    if ($n -gt 0) {
        $bad++
        Write-Output ("FAIL {0}  errors={1}" -f $f.FullName, $n)
        foreach ($e in $errs) { Write-Output ("      line {0}: {1}" -f $e.Extent.StartLineNumber, $e.Message) }
    } else {
        Write-Output ("OK   {0}" -f $f.FullName)
    }
}
Write-Output ("TOTAL relevant={0} withErrors={1}" -f @($mine).Count, $bad)
