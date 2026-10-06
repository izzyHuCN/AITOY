# ===================================================================
#  Print the role list for the test menu, read from doll-voice\voices.json.
#
#  The menu used to hard-code "santa(圣诞老人) child(圣诞小孩) ..." in three
#  places, so every new role meant editing the .bat in three spots and one
#  forgotten edit left a stale hint.  Now the menu calls this script instead:
#  add a role to voices.json and the hint follows automatically.
#
#  默认输出（老格式，别处引用/文档写的都是它）——原样不动：
#     每行 4 个、条目之间只有「, 」一个逗号一个空格，形如 santa(圣诞老人), child(圣诞小孩) ...
#
#  -Numbered（测试菜单用）——一行一个角色，带编号；这一份同时是 .bat 的
#  「编号 -> 角色」映射源（菜单把它写进 %TEMP%\aitoy-roles.txt，:check_role 按首列反查 slug）：
#      编号 = 组字母-产品号-变体号
#        a = 圣诞组   圣诞老人/小孩/小熊/麋鹿/鸭子/精灵/帽子/雪人/兔子/饼干/树/胡须
#                     + 新加的 侏儒(小矮人)/老鼠/袋鼠（中文名都是「圣诞…」，造型也是圣诞选品）
#        b = 万圣组   万圣幽灵、南瓜怪、骷髅怪（含各自的抱枕款）
#      同一基础角色/同一产品共用「产品号」（例：全是圣诞老人 => a-1-*）；
#      变体号从 1 起：基础角色 = 1，其它按 slug 里的 rNN 升序。
#      例：a-1-1 = santa，a-1-2 = santa_r05，a-1-3 = santa_r27，a-1-4 = santa_r30
#  -Numbered 的角色名后**不再加任何标记**（2026-10-05 用户口径：全部角色/语言都已是
#      最终版，不用再标「（最终版）」）。人设最终版.csv 保留作历史记录；
#      旧格式（会在中文名后追加「（最终版·zh）」/「（最终版）」）已退休，见下面 Get-FinalMark。
#      只动中文名这一格 —— 不新增列、不动 slug 列、不动行尾的 [基础]/[SKU]。
#      ⚠ 中文名里**不能出现空格**（含全角空格）：_tmp\sieve\gen-sieve-csv.ps1 用
#        ^...\s+\S+\s+\[(基础|SKU)\]\s*$ 吃这一行，中文名一带空格它就解析出 0 行并 throw。
#        （2026-09-30 实测：当时标记是紧贴中文名的全角括号才躲过这条；现在的名字本身不含空格。）
#  ⚠ 行格式被 .bat 解析：首列必须是编号、列与列之间必须有空格、中文名里不能有空格。
#     菜单的 :show_example / :check_role 靠「首列编号」和「slug」反查，改格式要同步改 .bat。
# ===================================================================
param(
    [switch]$Numbered        # 一行一个角色 + 编号（测试菜单用）
)
$ErrorActionPreference = 'Stop'

function Fail($msg) {
    Write-Host ("  角色：读取 voices.json 失败（{0}）；请直接输角色 id" -f $msg)
    exit 0        # never break the menu
}
function FailNum($msg) {
    Write-Host ("  角色：编号表有问题（{0}）；请直接输角色 id" -f $msg)
    exit 0
}

$path = Join-Path $PSScriptRoot '..\doll-voice\voices.json'
if (-not (Test-Path $path)) { Fail '文件不存在' }

try {
    $json = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
} catch { Fail $_.Exception.Message }

# slug 顺序 = voices.json 里的顺序；zhMap = slug -> 中文名
$slugs = New-Object System.Collections.ArrayList
$zhMap = @{}
foreach ($p in $json.PSObject.Properties) {
    if ($p.Name.StartsWith('_')) { continue }            # _comment 之类的说明键
    $zh = ''
    if ($p.Value.PSObject.Properties.Name -contains 'zh') { $zh = $p.Value.zh.name }
    if (-not $zh) { $zh = $p.Name }
    [void]$slugs.Add($p.Name)
    $zhMap[$p.Name] = $zh
}
if ($slugs.Count -eq 0) { Fail '里面没有角色' }

# ---------------------------------------------------------------- 最终版登记表（2026-10-05 起不再显示标记）
# C:\AITOY\人设最终版.csv 仍然保留（哪些 角色+语言 已真机验收通过的历史记录），但
# **2026-10-05 用户口径**：所有角色/语言都已是最终版（D 盘交付包也已全为最终版），
# 清单里不再追加「（最终版…）」标记 —— 一个字符都不加，省得"没标的像是没定稿"。
# check-final-personas.ps1 同步改成不再要求清单里出现标记（只查登记表自身与依据记录）。
$finalMap = @{}
$finalPath = Join-Path $PSScriptRoot '..\人设最终版.csv'
if (Test-Path -LiteralPath $finalPath) {
    try {
        foreach ($ln in [System.IO.File]::ReadAllLines($finalPath, [System.Text.Encoding]::UTF8)) {
            $l = $ln.Trim()
            if ($l -eq '' -or $l.StartsWith('#')) { continue }      # 注释行
            $f = $l -split ','
            if ($f.Count -lt 3) { continue }
            $fslug = $f[0].Trim()
            if ($fslug -eq '角色slug') { continue }                 # 表头
            if ($f[2].Trim() -eq '是') { $finalMap[($fslug + '|' + $f[1].Trim())] = $true }
        }
    } catch { $finalMap = @{} }
}
# 标记里的语言顺序固定 zh,en,es（跟 voices.json 一致），只登记一种语言时也写出来避免歧义
$finalLangs = @('zh', 'en', 'es')
function Get-FinalMark([string]$slug) {
    # 2026-10-05 起恒返回空串（用户：全都定稿了，不用再标）。函数留着是为了哪天想恢复
    # 只改这一处即可；$finalMap 也仍然读着，供将来的自检/报表复用。
    return ''
}

# ---------------------------------------------------------------- 老格式（默认）
if (-not $Numbered) {
    $items = @($slugs | ForEach-Object { '{0}({1})' -f $_, $zhMap[$_] })
    $perLine = 4
    $i = 0
    while ($i -lt $items.Count) {
        $last = [Math]::Min($i + $perLine - 1, $items.Count - 1)
        $chunk = @($items[$i..$last]) -join ", "
        if ($i -eq 0) { Write-Host ("   角色：{0}" -f $chunk) }
        else          { Write-Host ("         {0}" -f $chunk) }
        $i += $perLine
    }
    Write-Host ("         （共 {0} 个角色，每个都有 zh/en/es 三套）" -f $items.Count)
    exit 0
}

# ---------------------------------------------------------------- 编号表（-Numbered）
# 族表：slug 去掉 _rNN 后的族名 -> 「组字母-产品号」。
# 新角色按造型归组：侏儒/老鼠/袋鼠的 zh.name 都是「圣诞…」、造型也出自圣诞选品，
# 故进 a 组；b 组是万圣侧造型（幽灵/南瓜怪/骷髅怪/魔法扫把）。
# elf_elder_r14（圣诞精灵·老人版）中文名就是「圣诞精灵·…」-> 归 elf 族（它的音色复用 santa，
# 那是音色来源，不是产品归属）。
# 加了 voices.json 里没有登记的新族：脚本会临时排到 a 组最后并提示，往这张表里补一行即可固定。
$family = [ordered]@{
    'santa'           = 'a-1'    # 圣诞老人：santa / santa_r05 / santa_r27 / santa_r30
    'child'           = 'a-2'    # 圣诞小孩
    'bear'            = 'a-3'    # 圣诞小熊：bear / bear_r08 / bear_r33（皇家卫兵款）
    'reindeer'        = 'a-4'    # 圣诞麋鹿：reindeer / reindeer_r07
    'duck'            = 'a-5'    # 圣诞鸭子
    'elf'             = 'a-6'    # 圣诞精灵：elf / elf_r06 / elf_r12
    'elf_elder'       = 'a-6'    # 圣诞精灵·老人版 elf_elder_r14
    'hat'             = 'a-7'    # 圣诞帽子：hat / hat_r29
    'snowman'         = 'a-8'    # 圣诞雪人：snowman / _r15 / _r22 / _r28
    'rabbit'          = 'a-9'    # 圣诞兔子：rabbit / rabbit_r26
    'cookie'          = 'a-10'   # 圣诞饼干：cookie / cookie_r25
    'tree'            = 'a-11'   # 圣诞树：tree / tree_r09 / tree_r21
    'beard'           = 'a-12'   # 圣诞胡须：beard / _r17 / _r19 / _r20 / _r29
    'gnome'           = 'a-13'   # 圣诞小矮人一族（6 个槽位，整族同音色）
    'mouse'           = 'a-14'   # 圣诞老鼠 mouse_r18
    'kangaroo'        = 'a-15'   # 圣诞袋鼠 kangaroo_r18
    'dachshund'       = 'a-16'   # 圣诞小狗·腊肠犬厨师款 dachshund_r34（2026-10-05 新族）
    'pumpkin_pillow'  = 'b-1'    # 万圣幽灵（南瓜抱枕造型）
    'pumpkin_monster' = 'b-2'    # 南瓜怪
    'pumpkin'         = 'b-2'    # 南瓜怪·抱枕款 pumpkin_r23
    'skeleton'        = 'b-3'    # 骷髅怪：基础款 / 抱枕款 skeleton_r24 / 黑毛小鬼款 r31 / 绅士款 r32
    'broom'           = 'b-4'    # 魔法扫把 broom_r35（2026-10-05 新族）
}

# 按族归堆；没登记过的族 -> 临时排到 a 组最后
$byProduct = [ordered]@{}
foreach ($s in $slugs) {
    $fam = ($s -replace '_r\d+$', '')
    $code = ''
    if ($family.Contains($fam)) { $code = $family[$fam] }
    else {
        $maxProd = 0
        foreach ($v in $family.Values) {
            if ($v -like 'a-*') {
                $n = [int]($v.Substring(2))
                if ($n -gt $maxProd) { $maxProd = $n }
            }
        }
        $code = 'a-' + ($maxProd + 1)
        $family[$fam] = $code
        # 这条提示故意也写进菜单那份清单（菜单是重定向输出）：让人看见"新族是临时编号"，去族表补一行。
        Write-Host ("  [提示] 新角色族 {0} 没登记过，先临时编号 {1}；要固定就在 tools\list-roles.ps1 的族表里补一行" -f $fam, $code)
    }
    if (-not $byProduct.Contains($code)) { $byProduct[$code] = New-Object System.Collections.ArrayList }
    [void]$byProduct[$code].Add($s)
}

# 族内排序：基础角色（不带 _rNN）在前 -> rNN 升序 -> voices.json 顺序兜底
$rows = New-Object System.Collections.ArrayList
foreach ($code in $byProduct.Keys) {
    $ordered = @($byProduct[$code] | Sort-Object `
        @{ Expression = { if ($_ -match '_r(\d+)$') { [int]$Matches[1] } else { -1 } } }, `
        @{ Expression = { $slugs.IndexOf($_) } })
    $v = 0
    foreach ($s in $ordered) {
        $v++
        $tag = 'SKU'
        if ($s -notmatch '_r\d+$') { $tag = '基础' }
        [void]$rows.Add([pscustomobject]@{ Num = ('{0}-{1}' -f $code, $v); Slug = $s; Zh = ($zhMap[$s] + (Get-FinalMark $s)); Tag = $tag })
    }
}

# 编号必须唯一（编号是菜单的输入键，重复就会指错角色）
$dup = @($rows | Group-Object Num | Where-Object { $_.Count -gt 1 })
if ($dup.Count -gt 0) { FailNum ("重复编号 " + (($dup | ForEach-Object { $_.Name }) -join ' ')) }
if ($rows.Count -ne $slugs.Count) { FailNum ("算出 {0} 行、voices.json 里 {1} 个角色" -f $rows.Count, $slugs.Count) }

# 排序：组字母 -> 产品号 -> 变体号（都按数值，a-10 不会排到 a-2 前面）
$rows = @($rows | Sort-Object `
    @{ Expression = { ($_.Num -split '-')[0] } }, `
    @{ Expression = { [int]($_.Num -split '-')[1] } }, `
    @{ Expression = { [int]($_.Num -split '-')[2] } })

# 等宽对齐：中文/全角按 2 列算（菜单里 'type' 出来才是一条竖线，不是锯齿）
function Get-DispWidth([string]$s) {
    $w = 0
    foreach ($ch in $s.ToCharArray()) {
        $c = [int]$ch
        if (($c -ge 0x1100 -and $c -le 0x115F) -or ($c -ge 0x2E80 -and $c -le 0xA4CF) -or
            ($c -ge 0xAC00 -and $c -le 0xD7A3) -or ($c -ge 0xF900 -and $c -le 0xFAFF) -or
            ($c -ge 0xFE30 -and $c -le 0xFE6F) -or ($c -ge 0xFF00 -and $c -le 0xFF60) -or
            ($c -ge 0xFFE0 -and $c -le 0xFFE6)) { $w += 2 } else { $w += 1 }
    }
    return $w
}
function Pad([string]$s, [int]$width) {
    $n = $width - (Get-DispWidth $s)
    if ($n -lt 1) { $n = 1 }
    return ($s + (' ' * $n))
}

$numW = 8
$slugW = 2
$zhW = 2
foreach ($r in $rows) {
    if (($r.Slug.Length + 2) -gt $slugW) { $slugW = $r.Slug.Length + 2 }
    if (((Get-DispWidth $r.Zh) + 2) -gt $zhW) { $zhW = (Get-DispWidth $r.Zh) + 2 }
}

Write-Host ('  ' + (Pad '编号' $numW) + (Pad '角色 slug' $slugW) + (Pad '中文名' $zhW) + '类型')
Write-Host ('  ' + ('-' * ($numW + $slugW + $zhW)))
$groupName = [ordered]@{ 'a' = '圣诞组 a'; 'b' = '万圣组 b' }
$baseAll = @($rows | Where-Object { $_.Tag -eq '基础' }).Count
foreach ($g in @('a', 'b')) {
    $gr = @($rows | Where-Object { $_.Num.StartsWith($g + '-') })
    if ($gr.Count -eq 0) { continue }
    $b = @($gr | Where-Object { $_.Tag -eq '基础' }).Count
    Write-Host ("  === {0}（{1} 个：基础 {2} + SKU {3}）===" -f $groupName[$g], $gr.Count, $b, ($gr.Count - $b))
    foreach ($r in $gr) {
        Write-Host ('  ' + (Pad $r.Num $numW) + (Pad $r.Slug $slugW) + (Pad $r.Zh $zhW) + ('[' + $r.Tag + ']'))
    }
}
Write-Host ("         （共 {0} 个角色 = 基础 {1} + SKU {2}；编号形如 a-1-2，输编号或 slug 都行）" -f $rows.Count, $baseAll, ($rows.Count - $baseAll))
