$a = Get-ChildItem -Path "C:/AITOY" -Filter *.ps1 -Recurse -File -ErrorAction SilentlyContinue
Write-Output ("count={0}" -f @($a).Count)
$b = Get-ChildItem -Path "C:/AITOY" -Filter *.ps1 -File
Write-Output ("topcount={0}" -f @($b).Count)
