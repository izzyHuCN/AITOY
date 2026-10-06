<#
  check-docs-consistency.ps1 —— 文档 / 配置一致性只读自检（不改任何文件）

  查什么：
    [1] 两份 .env 内容一致（deploy\.env = 云端真源；xiaozhi-server\.env = 本机栈）
    [2] docs\STATUS.md 里的现役数字 vs xiaozhi-server\seed_agents.sql 头注里的数字
    [3] 汇总 tools\ps1-bom-check.ps1 的结论（不重写一份 BOM 检查）
    [4] docs\真源索引.md 里**带反引号**的路径必须真实存在
        —— 约定：已经搬走 / 历史路径**不要**加反引号，避免这条检查误报

  退出码：0 = 全 PASS（SKIP 不算失败）；1 = 有 FAIL
  用法：powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-docs-consistency.ps1
#>
[CmdletBinding()]
param(
    [string]$Root = 'C:\AITOY'
)

$ErrorActionPreference = 'Stop'
$script:Pass = 0; $script:Fail = 0; $script:Skip = 0

function Ok([string]$m)   { $script:Pass++; Write-Host ("  [PASS] " + $m) }
function Bad([string]$m)  { $script:Fail++; Write-Host ("  [FAIL] " + $m) }
function Skip([string]$m) { $script:Skip++; Write-Host ("  [SKIP] " + $m) }

Write-Host ("=== check-docs-consistency  root=" + $Root + " ===") -ForegroundColor Cyan

# ---------------------------------------------------------------- [1] 两份 .env
Write-Host ""
Write-Host "[1] 两份 .env 内容一致"

$envFiles = @(
    @{ Label = 'deploy\.env';         Path = (Join-Path $Root 'deploy\.env') },
    @{ Label = 'xiaozhi-server\.env'; Path = (Join-Path $Root 'xiaozhi-server\.env') }
)
$texts = @{}
foreach ($e in $envFiles) {
    if (-not (Test-Path -LiteralPath $e.Path)) {
        Bad ($e.Label + " 不存在：" + $e.Path)
    } else {
        $texts[$e.Label] = [System.IO.File]::ReadAllText($e.Path)
    }
}
if ($texts.Count -eq 2) {
    $sets = @{}
    foreach ($k in $texts.Keys) {
        $sets[$k] = @($texts[$k] -split "`r?`n" |
            Where-Object { $_.Trim() -ne '' -and $_.Trim() -notmatch '^#' } |
            ForEach-Object { $_.Trim() } | Sort-Object)
    }
    $ka = 'deploy\.env'; $kb = 'xiaozhi-server\.env'
    $onlyA = @($sets[$ka] | Where-Object { $_ -notin $sets[$kb] })
    $onlyB = @($sets[$kb] | Where-Object { $_ -notin $sets[$ka] })
    if ($onlyA.Count -eq 0 -and $onlyB.Count -eq 0) {
        Ok ("两份 .env 一致（各 " + $sets[$ka].Count + " 条有效行）")
    } else {
        if ($onlyA.Count -gt 0) { Bad ("只在 " + $ka + " 里：" + ($onlyA -join ' | ')) }
        if ($onlyB.Count -gt 0) { Bad ("只在 " + $kb + " 里：" + ($onlyB -join ' | ')) }
    }
}

# ------------------------------------------- [2] STATUS.md 数字 vs seed_agents.sql
Write-Host ""
Write-Host "[2] docs\STATUS.md 现役数字 vs xiaozhi-server\seed_agents.sql 头注"

$statusPath = Join-Path $Root 'docs\STATUS.md'
$seedPath   = Join-Path $Root 'xiaozhi-server\seed_agents.sql'

if (-not (Test-Path -LiteralPath $statusPath)) {
    Bad ("docs\STATUS.md 不存在：" + $statusPath)
} elseif (-not (Test-Path -LiteralPath $seedPath)) {
    Skip ("seed_agents.sql 不存在，跳过数字比对：" + $seedPath)
} else {
    $status = [System.IO.File]::ReadAllText($statusPath)
    $seed   = [System.IO.File]::ReadAllText($seedPath)

    function Get-StatusNum([string]$text, [string]$row) {
        $m = [regex]::Match($text, '\|\s*' + [regex]::Escape($row) + '\s*\|\s*\*\*(\d+)\*\*')
        if ($m.Success) { return [int]$m.Groups[1].Value }
        return $null
    }

    $mAgents = [regex]::Match($seed, '(\d+)\s*个?智能体')
    $seedAgents = $null
    if ($mAgents.Success) { $seedAgents = [int]$mAgents.Groups[1].Value }

    $statusAgents = Get-StatusNum $status '云端智能体'
    if ($null -eq $statusAgents) {
        Skip "STATUS.md 里没解析到「云端智能体」行"
    } elseif ($null -eq $seedAgents) {
        Skip "seed_agents.sql 头注里没解析到「N 个智能体」"
    } elseif ($statusAgents -eq $seedAgents) {
        Ok ("智能体数一致：" + $statusAgents)
    } else {
        Bad ("智能体数不一致：STATUS.md 写 " + $statusAgents + "，seed_agents.sql 头注写 " + $seedAgents +
             " —— 跑 xiaozhi-server\make-seed-sql.ps1 重导，或改头注（头注由脚本生成，优先重导）")
    }

    foreach ($row in @('云端音色池', '已注册设备', '角色数')) {
        $v = Get-StatusNum $status $row
        if ($null -eq $v) { Skip ("STATUS.md 里没解析到「" + $row + "」") }
        else { Skip ("「" + $row + "」= " + $v + "：seed_agents.sql 头注里没有这个数字，无从比对") }
    }
}

# --------------------------------------------------- [3] 汇总 ps1-bom-check.ps1
Write-Host ""
Write-Host "[3] 汇总 tools\ps1-bom-check.ps1"

$bomCheck = Join-Path $Root 'tools\ps1-bom-check.ps1'
if (-not (Test-Path -LiteralPath $bomCheck)) {
    Bad ("tools\ps1-bom-check.ps1 不存在：" + $bomCheck)
} else {
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $bomCheck 2>&1 | Out-String)
    $m = [regex]::Match($out, 'missing BOM\s+(\d+)')
    if (-not $m.Success) {
        Skip "没解析到 ps1-bom-check.ps1 的汇总行"
    } elseif ([int]$m.Groups[1].Value -eq 0) {
        $mf = [regex]::Match($out, 'fine\s+(\d+)')
        Ok ("BOM 门全绿（non-ASCII .ps1 合规 " + $mf.Groups[1].Value + " 个，missing BOM 0）")
    } else {
        Bad ("有 " + $m.Groups[1].Value + " 个 .ps1 缺 BOM —— 跑 tools\ps1-bom-check.ps1 -Fix")
    }
}

# ------------------------------------------- [4] 真源索引.md 里的路径必须存在
Write-Host ""
Write-Host "[4] docs\真源索引.md 里带反引号的路径存在性"

$idxPath = Join-Path $Root 'docs\真源索引.md'
if (-not (Test-Path -LiteralPath $idxPath)) {
    Skip ("docs\真源索引.md 不存在：" + $idxPath)
} else {
    $idx = [System.IO.File]::ReadAllText($idxPath)
    $toks = [regex]::Matches($idx, '`([^`\r\n]+)`') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
    $checked = 0; $missing = @()
    foreach ($k in $toks) {
        if ($k -match '[<>*{}]' -or $k -match '^https?:') { continue }
        if ($k -match '^/') { continue }
        if (-not ($k -match '\\' -or [System.IO.Path]::IsPathRooted($k))) { continue }
        $checked++
        $full = if ([System.IO.Path]::IsPathRooted($k)) { $k } else { Join-Path $Root $k }
        if (-not (Test-Path -LiteralPath $full)) { $missing += $k }
    }
    if ($missing.Count -eq 0) {
        Ok ("真源索引.md 里 " + $checked + " 个路径全部存在")
    } else {
        Bad ("真源索引.md 里有 " + $missing.Count + " 个路径不存在：" + (($missing | Select-Object -First 8) -join ' / ') +
             "  —— 若确已搬走/历史路径，请去掉反引号（本检查只认带反引号的路径）")
    }
}

# ---------------------------------------------------------------------- 汇总
Write-Host ""
Write-Host ("=== PASS " + $script:Pass + " / FAIL " + $script:Fail + " / SKIP " + $script:Skip + " ===") -ForegroundColor Cyan
if ($script:Fail -gt 0) { exit 1 } else { exit 0 }
