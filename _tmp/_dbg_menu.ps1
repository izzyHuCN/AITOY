$enc = [System.Text.Encoding]::GetEncoding(936)
$p   = "C:\AITOY\ESP-Spot" + ([char]0x6D4B + [char]0x8BD5 + [char]0x83DC + [char]0x5355) + ".bat"
$t   = [System.IO.File]::ReadAllText($p, $enc)
$s   = [System.IO.File]::ReadAllText("C:\AITOY\_tmp\_m_1.txt", [System.Text.Encoding]::UTF8)
$s   = ($s -replace "\r\n", "`n") -replace "(?<!\r)\n", "`r`n"
$i   = $s.IndexOf("@@@@@")
$o   = $s.Substring(0, $i)
if ($o.EndsWith("`r`n")) { $o = $o.Substring(0, $o.Length - 2) }
$o1  = ($o -split "`r`n")[0]
$o2  = ($o -split "`r`n")[1]
Write-Output ("snippet o1: [" + $o1 + "]")
Write-Output ("contains o1 in menu: " + $t.Contains($o1))
Write-Output ("contains o2 in menu: " + $t.Contains($o2))
# find the menu line that starts with the same ASCII prefix
$menuLines = $t -split "`r`n"
foreach ($ln in $menuLines) {
    if ($ln.StartsWith("echo     0. ")) {
        Write-Output ("menu line: [" + $ln + "]")
        Write-Output ("same length: " + ($ln.Length -eq $o1.Length) + "  len " + $ln.Length + " vs " + $o1.Length)
        $n = [Math]::Min($ln.Length, $o1.Length)
        for ($k = 0; $k -lt $n; $k++) {
            if ($ln[$k] -ne $o1[$k]) {
                Write-Output ("first diff at " + $k + ": menu U+" + ([int]$ln[$k]).ToString("X4") + " [" + $ln[$k] + "] snippet U+" + ([int]$o1[$k]).ToString("X4") + " [" + $o1[$k] + "]")
                break
            }
        }
    }
}
