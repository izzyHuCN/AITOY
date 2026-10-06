$enc = [System.Text.Encoding]::GetEncoding(936)
$p   = "C:\AITOY\ESP-Spot" + ([char]0x6D4B + [char]0x8BD5 + [char]0x83DC + [char]0x5355) + ".bat"
$t   = [System.IO.File]::ReadAllText($p, $enc)
$s   = [System.IO.File]::ReadAllText("C:\AITOY\_tmp\_m_1.txt", [System.Text.Encoding]::UTF8)
$s   = ($s -replace "\r\n", "`n") -replace "(?<!\r)\n", "`r`n"
$o2  = ($s.Substring(0, $s.IndexOf("@@@@@")) -split "`r`n")[1]
$m2  = $null
foreach ($ln in ($t -split "`r`n")) { if ($ln.StartsWith("echo              5 = base")) { $m2 = $ln } }
Write-Output ("menu len " + $m2.Length + " snippet len " + $o2.Length)
$n = [Math]::Min($m2.Length, $o2.Length)
for ($k = 0; $k -lt $n; $k++) {
    if ($m2[$k] -ne $o2[$k]) {
        Write-Output ("diff at " + $k + ": menu U+" + ([int]$m2[$k]).ToString("X4") + " snippet U+" + ([int]$o2[$k]).ToString("X4"))
        Write-Output ("menu   tail: [" + $m2.Substring($k) + "]")
        Write-Output ("snip   tail: [" + $o2.Substring($k) + "]")
        break
    }
}
Write-Output "--- codes of menu line ---"
($m2.ToCharArray() | ForEach-Object { if ([int]$_ -gt 127) { "U+" + ([int]$_).ToString("X4") } }) -join " "
Write-Output "--- codes of snippet line ---"
($o2.ToCharArray() | ForEach-Object { if ([int]$_ -gt 127) { "U+" + ([int]$_).ToString("X4") } }) -join " "
