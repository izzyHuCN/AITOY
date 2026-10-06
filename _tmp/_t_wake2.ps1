. C:\AITOY\tools\doll-identity.ps1
$slots = @(Get-DollSlots)
Write-Host ("slots total = {0}" -f $slots.Count)
$dup = @($slots | Group-Object { $_.Wake + '||' + $_.Display } | Where-Object { $_.Count -gt 1 })
Write-Host ("duplicate (wake+display) groups = {0}" -f $dup.Count)
foreach ($g in $dup) {
    Write-Host ("  [{0}]" -f $g.Name)
    foreach ($s in $g.Group) { Write-Host ("      {0}-{1}  agent={2}" -f $s.Role, $s.Lang, $s.Agent) }
}
$dupsanta = @($slots | Where-Object { $_.Wake -ieq 'sheng dan lao ren' })
Write-Host ("wake 'sheng dan lao ren' matches = {0}" -f $dupsanta.Count)
foreach ($s in $dupsanta) { Write-Host ("      {0}-{1} display=[{2}]" -f $s.Role, $s.Lang, $s.Display) }
