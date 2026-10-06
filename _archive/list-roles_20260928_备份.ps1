# ===================================================================
#  Print the role list for the test menu, read from doll-voice\voices.json.
#
#  The menu used to hard-code "santa(圣诞老人) child(圣诞小孩) ..." in three
#  places, so every new role meant editing the .bat in three spots and one
#  forgotten edit left a stale hint.  Now the menu calls this script instead:
#  add a role to voices.json and the hint follows automatically.
#
#  Prints one 角色： line plus continuation lines, 4 entries per line.
#  每行 4 个、条目之间只有「, 」一个逗号一个空格：以前用空格拼、条目又等宽不齐，
#  屏幕上会出现 "elf,     hat" 这种看着像乱码的空白（菜单的报错提示会连带着变得难读）。
# ===================================================================
$ErrorActionPreference = 'Stop'

function Fail($msg) {
    Write-Host ("  角色：读取 voices.json 失败（{0}）；请直接输角色 id" -f $msg)
    exit 0        # never break the menu
}

$path = Join-Path $PSScriptRoot '..\doll-voice\voices.json'
if (-not (Test-Path $path)) { Fail '文件不存在' }

try {
    $json = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
} catch { Fail $_.Exception.Message }

$items = New-Object System.Collections.ArrayList
foreach ($p in $json.PSObject.Properties) {
    if ($p.Name.StartsWith('_')) { continue }            # _comment 之类的说明键
    $zh = ''
    if ($p.Value.PSObject.Properties.Name -contains 'zh') { $zh = $p.Value.zh.name }
    if (-not $zh) { $zh = $p.Name }
    [void]$items.Add(('{0}({1})' -f $p.Name, $zh))
}
if ($items.Count -eq 0) { Fail '里面没有角色' }

$perLine = 4
for ($i = 0; $i -lt $items.Count; $i++) {
    $chunk = @($items[$i..([Math]::Min($i + $perLine - 1, $items.Count - 1))]) -join ", "
    if ($i -eq 0) { Write-Host ("   角色：{0}" -f $chunk) }
    else          { Write-Host ("         {0}" -f $chunk) }
    $i += $perLine - 1
}
Write-Host ("         （共 {0} 个角色，每个都有 zh/en/es 三套）" -f $items.Count)
