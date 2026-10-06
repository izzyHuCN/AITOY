# 只读验证：把 list-roles.ps1 -Numbered 的输出按「筛选台/sieve」用的正则逐行解析
# （list-roles.ps1 头部警告：中文名带空格会让该正则解析出 0 行 —— 这里数未解析行数）
$ErrorActionPreference = "Stop"
$out = @(& powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\list-roles.ps1 -Numbered)
$n = 0; $bad = 0
foreach ($l in $out) {
    if ($l -match '^\s*([ab]-\d+-\d+)\s+([a-z0-9_]{1,24})\s+(\S*)\s*\[(基础|SKU)\]\s*$') { $n++ }
    else { $bad++; Write-Host ("  [未解析] " + $l) }
}
Write-Host ("  可解析角色行 = {0} ；未解析行（含标题/提示行）= {1}" -f $n, $bad)
