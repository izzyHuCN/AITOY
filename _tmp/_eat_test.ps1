$zh = [string][char]0x4E2D        # U+4E2D
$pare = [string][char]0xFF09       # U+FF09 full-width right paren
$lines = @(
    ('a1|' + $zh + $pare + '|off'),
    ('a2|' + $zh + $pare + ' |off'),
    ('a3|' + $zh + '|off'),
    ('a4|' + $zh + $zh + '|off')
)
$p = 'C:\AITOY\_tmp\_eat_test.txt'
[System.IO.File]::WriteAllLines($p, $lines, (New-Object System.Text.UTF8Encoding($false)))
Write-Host ("wrote {0}" -f $p)
