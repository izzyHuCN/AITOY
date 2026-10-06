$files = @("C:\AITOY\tools\touch-test-verify.ps1","C:\AITOY\tools\check-touch-levels.ps1","C:\AITOY\tools\check-profiles.ps1")
$tot = 0
foreach ($f in $files) {
  $err = $null
  [void][System.Management.Automation.Language.Parser]::ParseFile($f, [ref]$null, [ref]$err)
  $n = @($err).Count; $tot += $n
  Write-Host ("{0,-32} AST errors = {1}" -f (Split-Path $f -Leaf), $n)
  foreach ($e in @($err)) { Write-Host ("    line " + $e.Extent.StartLineNumber + ": " + $e.Message) }
}
Write-Host ("TOTAL = " + $tot)
