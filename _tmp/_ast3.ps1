$files = @("C:\AITOY\tools\check-touch-levels.ps1","C:\AITOY\tools\touch-test-verify.ps1","C:\AITOY\tools\ps1-bom-check.ps1")
foreach ($f in $files) {
  $err = $null
  [void][System.Management.Automation.Language.Parser]::ParseFile($f, [ref]$null, [ref]$err)
  Write-Host ("{0}: errors={1}" -f (Split-Path $f -Leaf), @($err).Count)
  foreach ($e in @($err)) { Write-Host ("   " + $e.Extent.StartLineNumber + ": " + $e.Message) }
}
