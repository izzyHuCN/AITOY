# ===================================================================
#  批量新建智能体（ai_agent 插行）—— 幂等：已存在的跳过，不会覆盖
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File add-agents.ps1
#     ... -OnlyRoles elf,hat            只建指定角色（分阶段上量时用）
#     ... -WhatIf                       只预览，不动库
#     ... -Server <IP> -User root -KeyPath <pem>   把行插到云服务器
#
#  做法：INSERT INTO ai_agent ... SELECT ... FROM ai_agent WHERE id='<同语言模板>'
#  —— 不硬编码 27 个列值，而是从该语言的现成智能体（默认 ag_santa_<lang>）复制
#  "基础设施列"（user_id / asr_model_id / vad_model_id / llm_model_id / vllm_model_id /
#   mem_model_id / intent_model_id / tts_language / tts_volume / lang_code / language / sort），
#  只覆盖 id / agent_code / agent_name / system_prompt / tts_model_id。
#  这样中英的 ASR 继续用豆包、西语继续用 ASR_Qwen3Flash，不会因为漏填列而跑偏。
#
#  音色三件套（tts_voice_id / tts_rate / tts_pitch）先照模板复制，随后由
#  apply-voice-matrix.ps1 按 voices.json 校准 —— 两步是配套的，别只跑这一步。
#
#  ⚠️ 外部输入（角色名、语言、智能体名）先过白名单正则再拼 SQL；SQL 落 UTF-8 文件、
#     用 cmd 重定向 + --default-character-set=utf8mb4 导入（避开 PowerShell 管道编码坑）。
# ===================================================================
param(
    [string[]]$OnlyRoles = @(),
    [switch]$WhatIf,
    [string]$Server = "",
    [string]$User = "",
    [string]$KeyPath = "",
    [string]$RemoteRoot = "/opt/xiaozhi"
)

$ErrorActionPreference = "Stop"
$Root = "C:\AITOY"
$DOLL = Join-Path $Root "doll-voice"
$loadtest = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $loadtest "cloud.ps1")
# python/其它原生命令往 stderr 写提示是常态；成败只看输出与退出码
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$SQLFILE = Join-Path $env:TEMP "aitoy-add-agents.sql"

$voices = [System.IO.File]::ReadAllText((Join-Path $DOLL "voices.json"), [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$langs = @("zh", "en", "es")

# 用法错误（角色名打错之类）说人话 + exit 1：以前 throw 出来是满屏
# "所在位置 / CategoryInfo / FullyQualifiedErrorId"，看着像脚本崩了。
function Fail-Usage([string]$title, [string[]]$detail) {
    Write-Host ""
    Write-Host "============================================================"
    Write-Host ("  [失败] " + $title)
    foreach ($d in $detail) { Write-Host $d }
    Write-Host "============================================================"
    exit 1
}
function Show-Roles([string[]]$roles) {
    # 每行 4 个、只用一个逗号加一个空格：整串排一行会被控制台折行，折出来的空白看着像乱码
    for ($i = 0; $i -lt $roles.Count; $i += 4) {
        $chunk = @($roles[$i..([Math]::Min($i + 3, $roles.Count - 1))]) -join ", "
        if ($i -eq 0) { Write-Host ("  可选角色：" + $chunk) }
        else          { Write-Host ("            " + $chunk) }   # 12 空格对齐到"可选角色："之后
    }
}

if ($OnlyRoles.Count -eq 1 -and $OnlyRoles[0] -match ",") { $OnlyRoles = $OnlyRoles[0].Split(",") | ForEach-Object { $_.Trim() } }
$roles = @($voices.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" })
$allRoles = $roles   # 找模板要用全量角色：-OnlyRoles 只筛"要建哪些"，不筛"去哪找模板"
if ($OnlyRoles.Count -gt 0) {
    $bad = @($OnlyRoles | Where-Object { $roles -notcontains $_ })
    if ($bad.Count -gt 0) {
        Write-Host ""
        Write-Host "============================================================"
        Write-Host ("  [失败] 未知角色：{0}" -f ($bad -join ", "))
        Show-Roles $roles
        Write-Host "  提示：-OnlyRoles 传清单里括号外的英文词（如 beard = 圣诞胡须），不确定先跑 tools\list-roles.ps1"
        Write-Host "  没动数据库 —— 把角色名改对后重跑本项即可。"
        Write-Host "============================================================"
        exit 1
    }
    $roles = @($roles | Where-Object { $OnlyRoles -contains $_ })
}

$T = New-AitoyTarget -Server $Server -User $User -KeyPath $KeyPath -RemoteRoot $RemoteRoot
Write-Host ("目标：{0}" -f $T.Label)
if (-not $WhatIf) { Test-AitoyTarget $T }

function Invoke-MySql([string]$sql) {
    $out = Invoke-AitoyMysql $T $sql
    $lines = @()
    foreach ($l in $out) {
        if ($l -is [string]) { foreach ($part in ($l -split "`r?`n")) { if ($part.Trim() -ne "") { $lines += $part } } }
    }
    return $lines
}

# ---- 现有智能体 + 每个语言的模板 ----
$existing = @{}
foreach ($line in (Invoke-MySql "USE xiaozhi_esp32_server; SELECT id FROM ai_agent;")) {
    $v = "$line".Trim()
    if ($v -match "^ag_[a-z0-9_]+$") { $existing[$v] = $true }
}
Write-Host ("库里现有智能体：{0} 个" -f $existing.Count)

$template = @{}
foreach ($l in $langs) {
    foreach ($r in $allRoles) {
        $cand = "ag_{0}_{1}" -f $r, $l
        if ($existing.ContainsKey($cand)) { $template[$l] = $cand; break }
    }
    if (-not $template.ContainsKey($l)) { throw ("找不到 {0} 语言的模板智能体（需要一个已存在的 ag_*_{1} 来复制基础设施列）" -f $l, $l) }
}
Write-Host ("模板：zh={0}  en={1}  es={2}" -f $template["zh"], $template["en"], $template["es"])

# ---- 组装 SQL ----
$sql = New-Object System.Collections.ArrayList
[void]$sql.Add("USE xiaozhi_esp32_server;")
[void]$sql.Add("SET NAMES utf8mb4;")
$created = New-Object System.Collections.ArrayList
$skipped = 0

foreach ($role in $roles) {
    # 与 apply-voice-matrix.ps1 同一处校验、同一套说法（都是 voices.json 写错，不是脚本故障）
    if ($role -notmatch '^[a-z][a-z0-9_]{0,31}$') {
        Fail-Usage ("角色名异常：{0}" -f $role) @(
            "  voices.json 里角色名只允许「小写字母/数字/下划线」，且第一个字符必须是字母",
            "  修 voices.json 后重跑本项；这次一行库都没写。")
    }
    foreach ($lang in $langs) {
        $cfg = $voices.$role.$lang
        if ($null -eq $cfg) { continue }
        $agentId = "ag_{0}_{1}" -f $role, $lang
        if ($existing.ContainsKey($agentId)) { $skipped++; continue }

        $personaPath = Join-Path $DOLL (Join-Path $role (Join-Path $lang "persona.txt"))
        if (-not (Test-Path -LiteralPath $personaPath)) { throw ("缺人设文件：{0}（先用 persona.txt；en/es 的 persona-short 是给小智控制台用的，自建侧用完整版）" -f $personaPath) }
        $persona = [System.IO.File]::ReadAllText($personaPath, [System.Text.Encoding]::UTF8).Replace("'", "''")

        $langSuffix = @{ zh = "中文"; en = "English"; es = "Espanol" }[$lang]
        $agentName = ("{0}·{1}" -f [string]$cfg.name, $langSuffix).Replace("'", "''")
        $tpl = $template[$lang]

        $cols = "id, agent_code, agent_name, system_prompt, user_id, asr_model_id, vad_model_id, llm_model_id, slm_model_id, vllm_model_id, tts_model_id, tts_voice_id, tts_language, tts_volume, tts_rate, tts_pitch, mem_model_id, intent_model_id, summary_memory, chat_history_conf, lang_code, language, sort, creator, created_at, updater, updated_at"
        $sel = "'{0}', '{0}', '{1}', '{2}', user_id, asr_model_id, vad_model_id, llm_model_id, slm_model_id, vllm_model_id, 'TTS_HuoshanApiKey', tts_voice_id, tts_language, tts_volume, tts_rate, tts_pitch, mem_model_id, intent_model_id, summary_memory, chat_history_conf, lang_code, language, sort, creator, NOW(), updater, NOW()" -f $agentId, $agentName, $persona
        [void]$sql.Add(("INSERT INTO ai_agent ({0}) SELECT {1} FROM ai_agent WHERE id='{2}';" -f $cols, $sel, $tpl))
        [void]$created.Add($agentId)
        Write-Host ("  + {0}  ({1}, 人设 {2} 字符, 模板 {3})" -f $agentId, $agentName, $persona.Length, $tpl)
    }
}

Write-Host ""
Write-Host ("待新建 {0} 个 / 已存在跳过 {1} 个（共 {2} 个角色 × 3 语言）" -f $created.Count, $skipped, $roles.Count)
if ($WhatIf) { Write-Host "  —— -WhatIf：没有动库"; exit 0 }
if ($created.Count -eq 0) { Write-Host "没有需要新建的智能体，收工。"; exit 0 }

# ---- 落盘并导入 ----
[System.IO.File]::WriteAllText($SQLFILE, ($sql -join "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
$prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
if ($T.Mode -eq "local") {
    $cmd = 'docker exec -i {0} mysql -uroot -pREDACTED --default-character-set=utf8mb4 < "{1}"' -f $T.Db, $SQLFILE
    & cmd /c $cmd 2>&1 | Where-Object { $_ -notmatch "Using a password" } | ForEach-Object { Write-Host ("  " + $_) }
    $code = $LASTEXITCODE
} else {
    $remoteTmp = "/tmp/aitoy-add-agents.sql"
    & scp @($T.SshOpts) $SQLFILE "$($T.Target):$remoteTmp" | Out-Null
    if ($LASTEXITCODE -ne 0) { $ErrorActionPreference = $prev; throw "scp SQL 到云端失败" }
    $inner = 'sh -c ''mysql -uroot -p"$MYSQL_ROOT_PASSWORD" --default-character-set=utf8mb4'''
    $run = "$($T.Sudo)docker exec -i $($T.Db) $inner < $remoteTmp"
    $out = & ssh @($T.SshOpts) $T.Target $run 2>&1
    $code = $LASTEXITCODE
    foreach ($l in @($out)) { if ("$l" -notmatch "Using a password") { Write-Host ("  " + $l) } }
    & ssh @($T.SshOpts) $T.Target "rm -f $remoteTmp" 2>&1 | Out-Null
}
$ErrorActionPreference = $prev
if ($code -ne 0) { throw ("导入 SQL 失败（exit {0}），文件留在 {1}" -f $code, $SQLFILE) }

# ---- 自检：行数 + 中文回读（导入链编码坏了会静默毁人名）----
$probe = Invoke-MySql "USE xiaozhi_esp32_server; SELECT COUNT(*) FROM ai_agent;"
$total = ("$($probe -join '')").Trim()
Write-Host ("  自检：ai_agent 现有行数 = {0}（新增 {1}）" -f $total, $created.Count)
$first = $created[0]
$nameProbe = ("$((Invoke-MySql ("USE xiaozhi_esp32_server; SELECT agent_name FROM ai_agent WHERE id='{0}';" -f $first)) -join '')").Trim()
Write-Host ("  自检：{0} 的 agent_name 回读 = {1}" -f $first, $nameProbe)
if ($nameProbe -notmatch "[^\x00-\x7F·]") { throw ("中文自检失败：{0} 的 agent_name = '{1}' —— 导入链的编码可能坏了" -f $first, $nameProbe) }

Write-Host ""
Write-Host "完成。下一步（把音色/语速/变调按 voices.json 校准）："
Write-Host "  powershell -File C:\AITOY\tools\loadtest\apply-voice-matrix.ps1"
