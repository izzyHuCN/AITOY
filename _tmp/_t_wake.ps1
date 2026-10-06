. C:\AITOY\tools\doll-identity.ps1
$f = Get-DollBootFacts -Path 'C:\AITOY\_tmp\_dry_verify\bear.boot.log'
Write-Host ("Ok={0} HasWakeLine={1} Wake=[{2}] Display=[{3}]" -f $f.Ok, $f.HasWakeLine, $f.Wake, $f.WakeDisplay)
$r = Find-DollSlotByWake -Wake $f.Wake -Display $f.WakeDisplay
Write-Host ("How={0} Note=[{1}] Candidates={2}" -f $r.How, $r.Note, $r.Candidates.Count)
if ($null -ne $r.Slot) { Write-Host ("MATCH: {0}-{1} display={2}" -f $r.Slot.Role, $r.Slot.Lang, $r.Slot.Display) } else { Write-Host "MATCH: <none>" }
$slots = @(Get-DollSlots)
Write-Host ("slots total = {0}" -f $slots.Count)
$m = @($slots | Where-Object { $_.Wake -ieq $f.Wake })
Write-Host ("wake-ieq matches = {0}" -f $m.Count)
foreach ($s in $m) { Write-Host ("   {0}-{1} display=[{2}]" -f $s.Role, $s.Lang, $s.Display) }
$b = @($slots | Where-Object { $_.Role -eq 'bear_r08' })
Write-Host ("bear_r08 slots = {0}" -f $b.Count)
foreach ($s in $b) { Write-Host ("   bear_r08-{0} wake=[{1}] display=[{2}]" -f $s.Lang, $s.Wake, $s.Display) }
