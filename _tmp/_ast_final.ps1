$files = @(
 "C:\AITOY\tools\check-touch-levels.ps1",
 "C:\AITOY\tools\touch-test-verify.ps1",
 "C:\AITOY\tools\batch-flash.ps1",
 "C:\AITOY\tools\ps1-bom-check.ps1",
 "C:\AITOY\tools\find-board-mac.ps1",
 "C:\AITOY\tools\find-com-port.ps1",
 "C:\AITOY\tools\doll-identity.ps1")
$tot = 0
foreach ($f in $files) {
  $err = $null
  [void][System.Management.Automation.Language.Parser]::ParseFile($f, [ref]$null, [ref]$err)
  $n = @($err).Count; $tot += $n
  Write-Host ("{0,-30} AST errors = {1}" -f (Split-Path $f -Leaf), $n)
  foreach ($e in @($err)) { Write-Host ("    line " + $e.Extent.StartLineNumber + ": " + $e.Message) }
}
Write-Host ("TOTAL = " + $tot)
