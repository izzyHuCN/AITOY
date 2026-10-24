# ===================================================================
#  把 doll-voice\voices.json 的音色矩阵同步到自建智控台（MySQL）
#
#  用法：
#     powershell -NoProfile -File apply-voice-matrix.ps1 -WhatIf      # 只看要改什么
#     powershell -NoProfile -File apply-voice-matrix.ps1              # 改库 + 清缓存
#     ... -NoRestart                                                  # 只改库，不重启容器
#     ... -Server 1.2.3.4 -User ubuntu                                # 改云服务器的库（不传 = 本机自建栈）
#
#  做四件事：
#    1) 逐个槽位比当前库值，打印差异表（含 tts_pitch，避免"pitch 漂了却显示已一致"）
#    2) 缺音色行就补 ai_tts_voice（id 续 TTS_EdgeTTS91xx）
#    3) UPDATE ai_agent：tts_voice_id / tts_rate / agent_name
#       （万圣幽灵还写 system_prompt = 该语言 persona.txt）
#    4) 清 Redis 配置缓存 + 重启 -web 与语音服务
#
#  ⚠️ 为什么 tts_rate 必须同步：云端语速来自 ai_agent.tts_rate，本地语速来自
#     voices.json.**speech_rate**（火山腿；engine=volc 时 rate 只是 edge 回滚占位字段，
#     现役链路里根本不生效 —— 拿 rate 去比会得出"云端不一致"的假结论）。
#     两边不一致 = 同一个音色两种语速。变调同理由 ai_agent.tts_pitch
#     承载（单位=**半音**，见下面 $pitchPct 的换算），云端 provider 直接把它作为
#     火山原生 post_process.pitch 下发；回声仍由 patches/voice_fx.json 在云端跑同一条链。
# ===================================================================
param(
    [switch]$WhatIf,
    [switch]$NoRestart,
    [string]$Server = "",
    [string]$User = "",
    [string]$KeyPath = "",
    [string]$RemoteRoot = "/opt/xiaozhi"
)

$ErrorActionPreference = "Stop"
# PowerShell 捕获原生命令输出时默认按控制台代码页(GBK)解码 —— mysql 吐的是 UTF-8，
# 不设这一行的话读回来的中文人名全是乱码（交接文档坑 25），差异比对会永远显示"需要改"。
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$DOLL = "C:\AITOY\doll-voice"
$SQLFILE = Join-Path $env:TEMP "aitoy-voice-matrix.sql"
$loadtest = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $loadtest "cloud.ps1")

$voices = [System.IO.File]::ReadAllText((Join-Path $DOLL "voices.json")) | ConvertFrom-Json
$roles = $voices.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" }
$langs = @("zh", "en", "es")
$langSuffix = @{ zh = "中文"; en = "English"; es = "Espanol" }

# 下面的"角色名/音色名/语速"校验都是**用法错误**：以前用 throw，用户看到的是满屏
# "所在位置 / CategoryInfo / FullyQualifiedErrorId"，其实只是 voices.json 里写错了一个字段。
# 统一改成说人话 + exit 1；这些校验都在拼 SQL 阶段，退出时一行库都还没动。
function Fail-Usage([string]$title, [string[]]$detail) {
    Write-Host ""
    Write-Host "============================================================"
    Write-Host ("  [失败] " + $title)
    foreach ($d in $detail) { Write-Host $d }
    Write-Host "============================================================"
    exit 1
}

$T = New-AitoyTarget -Server $Server -User $User -KeyPath $KeyPath -RemoteRoot $RemoteRoot
Write-Host ("目标：{0}" -f $T.Label)
if (-not $WhatIf) { Test-AitoyTarget $T }

function Invoke-MySql([string]$sql, [switch]$Tabular) {
    # SQL 走 stdin、口令从容器环境变量读（本机/云同一套逻辑，见 cloud.ps1）
    $out = Invoke-AitoyMysql $T $sql
    # 原生命令的输出可能是"一整块字符串"，也可能是字符串数组 —— 统一拆成非空行
    $lines = @()
    foreach ($l in $out) {
        if ($l -is [string]) {
            foreach ($part in ($l -split "`r?`n")) { if ($part.Trim() -ne "") { $lines += $part } }
        }
    }
    return $lines
}

# ---- 1) 现有 ai_tts_voice 行（edge 与火山两种引擎都要查：voice 名 -> 行 id）----
$voiceToRow = @{}          # edge 音色名 -> 行 id
$volcVoiceToRow = @{}      # 火山音色 ID -> 行 id
$usedIds = @()
foreach ($mid in @("TTS_EdgeTTS", "TTS_HuoshanApiKey")) {
    $rows = Invoke-MySql ("USE xiaozhi_esp32_server; SELECT id, tts_voice FROM ai_tts_voice WHERE tts_model_id='{0}';" -f $mid)
    foreach ($line in $rows) {
        if ($line -notmatch "`t") { continue }
        $p = $line -split "`t"
        if ($p.Count -lt 2) { continue }
        if ($mid -eq "TTS_EdgeTTS") { $voiceToRow[$p[1].Trim()] = $p[0].Trim() }
        else { $volcVoiceToRow[$p[1].Trim()] = $p[0].Trim() }
        $usedIds += $p[0].Trim()
    }
}
Write-Host ("库里现有音色行：EdgeTTS {0} 条 / 火山 {1} 条" -f $voiceToRow.Count, $volcVoiceToRow.Count)

# 新音色行的 id：edge 从 9114 往后排（91xx 是本项目的命名段）；火山按 provider 的下标段 0001 起
$nextId = 9114
while ($usedIds -contains ("TTS_EdgeTTS{0}" -f $nextId)) { $nextId++ }
$nextVolcId = 1
while ($usedIds -contains ("TTS_HuoshanApiKey_{0:D4}" -f $nextVolcId)) { $nextVolcId++ }

$sql = New-Object System.Collections.ArrayList
[void]$sql.Add("USE xiaozhi_esp32_server;")
$diffs = New-Object System.Collections.ArrayList
$newRows = 0
$changed = 0

foreach ($role in $roles) {
    # 写库前校验：只接受"小写字母/数字/下划线"的角色名与合法音色名，
    # 任何异常值直接说人话退出（不让它进 SQL 语句）。
    if ($role -notmatch '^[a-z][a-z0-9_]{0,31}$') {
        Fail-Usage ("角色名异常：{0}" -f $role) @(
            "  voices.json 里角色名只允许「小写字母/数字/下划线」，且第一个字符必须是字母",
            "  修 voices.json 后重跑本项；这次一行库都没写。")
    }
    foreach ($lang in $langs) {
        $cfg = $voices.$role.$lang
        if ($null -eq $cfg) { continue }
        $agentId = "ag_{0}_{1}" -f $role, $lang
        # 引擎分支：volc = 火山（现役，直连单 Key 双向流式）；edge = 回滚腿
        $engine = "edge"
        if ($cfg.PSObject.Properties.Name -contains "engine" -and $cfg.engine) { $engine = [string]$cfg.engine }
        if ($engine -eq "volc") {
            $voiceStr = [string]$cfg.volc_voice
            $rate = [int]$cfg.speech_rate
            $modelId = "TTS_HuoshanApiKey"
            # rubberband 系数 -> 火山原生 pitch。⚠️ 火山 pitch 的**单位是半音**（实测 2026-09-27：
            # 合成音高系数 = 2^(pitch/12)，且服务端把它钳位在 ±12 半音 = ±1 个八度）：
            #     pct = round(12 * log2(系数))
            # 旧代码按"百分点"算（100 * log2，差 8.33 倍）会把 14 个槽位顶进钳位区，
            # 听感上"云端比触摸低一个八度"（用户报的 tree 就是这个）。别改回 100.0。
            $pitchPct = [int][Math]::Round(12.0 * [Math]::Log([double]$cfg.pitch, 2.0))
            # 火山音色 ID 形态：小写字母/数字/下划线/连字符，以 bigtts / tob 结尾
            if ($voiceStr -notmatch '^[a-z][a-z0-9_\-]{2,48}(bigtts|tob)$') {
                Fail-Usage ("火山音色名异常：{0}" -f $voiceStr) @(
                    ("  出在 voices.json 的 {0} / {1} 的 volc_voice 字段（引擎 engine=volc）" -f $role, $lang),
                    "  火山音色名只允许「小写字母/数字/下划线/连字符」，并以 bigtts 或 tob 结尾",
                    "  修 voices.json 后重跑本项；这次一行库都没写。")
            }
        } else {
            $voiceStr = [string]$cfg.voice
            $rate = [int]$cfg.rate
            $modelId = "TTS_EdgeTTS"
            $pitchPct = 0
            # edge 音色名形态固定（如 zh-CN-XiaoyiNeural / en-GB-RyanNeural）
            if ($voiceStr -notmatch '^[a-z]{2}-[A-Z]{2}-[A-Za-z0-9]{2,32}$') {
                Fail-Usage ("音色名异常：{0}" -f $voiceStr) @(
                    ("  出在 voices.json 的 {0} / {1} 的 voice 字段（引擎 engine=edge）" -f $role, $lang),
                    "  edge 音色名要长这样：zh-CN-XiaoyiNeural / en-GB-RyanNeural（语言-地区-名称）",
                    "  修 voices.json 后重跑本项；这次一行库都没写。")
            }
        }
        if ($rate -lt -100 -or $rate -gt 100) {
            Fail-Usage ("语速越界：{0}" -f $rate) @(
                ("  出在 voices.json 的 {0} / {1}（{2} 字段）" -f $role, $lang, $(if ($engine -eq "volc") { "speech_rate" } else { "rate" })),
                "  语速只允许 -100 ~ 100（负=慢，正=快）",
                "  修 voices.json 后重跑本项；这次一行库都没写。")
        }

        # 音色行：没有就补一条
        if ($engine -eq "volc") {
            if (-not $volcVoiceToRow.ContainsKey($voiceStr)) {
                $rowId = "TTS_HuoshanApiKey_{0:D4}" -f $nextVolcId
                while ($usedIds -contains $rowId) { $nextVolcId++; $rowId = "TTS_HuoshanApiKey_{0:D4}" -f $nextVolcId }
                $nextVolcId++
                $volcVoiceToRow[$voiceStr] = $rowId
                $newRows++
                # name 只有 varchar(20)：去掉语种/性别前缀与 bigtts 后缀，例如 yizhipiannan(volc)
                $core = $voiceStr -replace '^(zh|en|es|mx|ja|id|multi)_(male|female)_', ""
                $core = $core -replace '_(uranus|moon|mars|saturn)?_?bigtts$', ""
                $label = "{0}(volc)" -f $core
                if ($label.Length -gt 20) { $label = $label.Substring(0, 20) }
                $langTag = switch -Regex ($voiceStr) {
                    '^(zh)_' { "普通话" }
                    '^(en|ja|id)_' { "英语" }
                    '^(es|mx)_' { "西班牙语" }
                    default { "多语种" }
                }
                [void]$sql.Add(("INSERT INTO ai_tts_voice (id, tts_model_id, name, tts_voice, languages, sort) VALUES ('{0}','TTS_HuoshanApiKey','{1}','{2}','{3}',210) ON DUPLICATE KEY UPDATE tts_voice=VALUES(tts_voice);" -f $rowId, $label, $voiceStr, $langTag))
                Write-Host ("  + 新增火山音色行 {0} -> {1}  (name={2})" -f $rowId, $voiceStr, $label)
            }
            $rowId = $volcVoiceToRow[$voiceStr]
        } else {
            if (-not $voiceToRow.ContainsKey($voiceStr)) {
                # name 只有 varchar(20)：用 "Ryan(edge)" 这种短标签（与库里 Christopher(edge) 一致）
                $short = ($voiceStr -split "-")[-1] -replace "Neural$", ""
                $label = "{0}(edge)" -f $short
                if ($label.Length -gt 20) { $label = $label.Substring(0, 20) }
                $rowId = "TTS_EdgeTTS{0}" -f $nextId
                $nextId++
                $voiceToRow[$voiceStr] = $rowId
                $newRows++
                $langTag = if ($voiceStr -like "zh-CN-*") { "普通话" } else { ($voiceStr -split "-")[0..1] -join "-" }
                [void]$sql.Add(("INSERT INTO ai_tts_voice (id, tts_model_id, name, tts_voice, languages, sort) VALUES ('{0}','TTS_EdgeTTS','{1}','{2}','{3}',200) ON DUPLICATE KEY UPDATE tts_voice=VALUES(tts_voice);" -f $rowId, $label, $voiceStr, $langTag))
                Write-Host ("  + 新增音色行 {0} -> {1}  (name={2})" -f $rowId, $voiceStr, $label)
            }
            $rowId = $voiceToRow[$voiceStr]
        }

        # 当前库里的值（用于打印差异）；注意输出里混着 "[Warning] Using a password..." 这类行
        $cur = Invoke-MySql ("USE xiaozhi_esp32_server; SELECT tts_voice_id, tts_rate, agent_name, tts_pitch, tts_model_id FROM ai_agent WHERE id='{0}';" -f $agentId)
        $curVoice = ""; $curRate = ""; $curName = ""; $curPitch = ""; $curModel = ""
        $curLine = $cur | Where-Object { $_ -match "`t" } | Select-Object -First 1
        if ($curLine) {
            $p = $curLine -split "`t"
            $curVoice = $p[0]; $curRate = $p[1]; if ($p.Count -gt 2) { $curName = $p[2] }; if ($p.Count -gt 3) { $curPitch = $p[3] }; if ($p.Count -gt 4) { $curModel = $p[4] }
        }

        $name = "{0}·{1}" -f $cfg.name, $langSuffix[$lang]
        # 三处都要比：引擎行、语速、变调（变调现在由 tts_pitch 承载，云端 provider 换算成火山原生 pitch）
        $mark = if ($curVoice -eq $rowId -and $curRate -eq "$rate" -and $curName -eq $name -and $curModel -eq $modelId -and $curPitch -eq "$pitchPct") { "=" } else { "*" }
        if ($mark -eq "*") { $changed++ }
        $pitchNote = if ($curPitch -ne "$pitchPct") { ("  pitch {0} -> {1}" -f $curPitch, $pitchPct) } else { "" }
        $engNote = if ($curModel -ne $modelId) { ("  [{0} -> {1}]" -f $curModel, $modelId) } else { "" }
        [void]$diffs.Add(("  {0} {1,-22} {2,-44} rate {3,4} -> {4,4}   名字: {5}{6}{7}" -f $mark, $agentId, $voiceStr, $curRate, $rate, $name, $engNote, $pitchNote))

        $set = ("tts_model_id='{0}', tts_voice_id='{1}', tts_rate={2}, tts_pitch={3}, agent_name='{4}'" -f $modelId, $rowId, $rate, $pitchPct, $name.Replace("'", "''"))

        # 万圣幽灵：人设整体换掉
        if ($role -eq "pumpkin_pillow") {
            $personaPath = Join-Path $DOLL (Join-Path $role (Join-Path $lang "persona.txt"))
            if (Test-Path $personaPath) {
                $persona = [System.IO.File]::ReadAllText($personaPath).Replace("'", "''")
                $set += (", system_prompt='{0}'" -f $persona)
            } else {
                Write-Warning ("万圣幽灵缺人设文件：{0}" -f $personaPath)
            }
        }

        [void]$sql.Add(("UPDATE ai_agent SET {0} WHERE id='{1}';" -f $set, $agentId))
    }
}

Write-Host ""
Write-Host "差异（* = 需要改，= = 已一致）："
$diffs | ForEach-Object { Write-Host $_ }
Write-Host ""
Write-Host ("汇总：新增音色行 {0} 条，需要改的智能体 {1} 个（本轮遍历 {2} 个角色）{3}" -f $newRows, $changed, $roles.Count, $(if ($WhatIf) { "  —— -WhatIf：没有动库" } else { "" }))

if ($WhatIf) { exit 0 }

# ---- 落盘并导入 ----
[System.IO.File]::WriteAllText($SQLFILE, ($sql -join "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
$prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
if ($T.Mode -eq "local") {
    # 本机：用 cmd 重定向保证字节级 UTF-8，别用 PowerShell 管道（坑 1：中文会变乱码）
    $cmd = 'docker exec -i {0} mysql -uroot -pREDACTED --default-character-set=utf8mb4 < "{1}"' -f $T.Db, $SQLFILE
    & cmd /c $cmd 2>&1 | Where-Object { $_ -notmatch "Using a password" } | ForEach-Object { Write-Host ("  " + $_) }
    $code = $LASTEXITCODE
} else {
    # 云端：scp 传文件（字节级）、远端重定向进容器，同样避开管道编码问题
    $remoteTmp = "/tmp/aitoy-voice-matrix.sql"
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
if ($code -ne 0) { throw "导入 SQL 失败（exit $code），文件留在 $SQLFILE" }

# 中文自检：导入链坏了会静默毁人名（坑 1），这里回读一条中文 agent_name 验证
$probe = Invoke-MySql "USE xiaozhi_esp32_server; SELECT agent_name FROM ai_agent WHERE id='ag_santa_zh';"
$probeName = ("$($probe -join '')").Trim()
if ($probeName -notmatch "圣诞老人") {
    throw ("中文自检失败：回读 ag_santa_zh 的 agent_name = '{0}'（应为「圣诞老人·中文」）——导入链的编码坏了" -f $probeName)
}
Write-Host ("  中文自检通过（ag_santa_zh agent_name = {0}）" -f $probeName)

# ---- 清缓存 + 重启 ----
Clear-AitoyCache $T
Write-Host "  缓存已清（server:config / sys:params / model:data:* / timbre:details:*）"

if (-not $NoRestart) {
    Restart-AitoyServices $T
    Write-Host ("  已重启智控台与语音服务（{0}）" -f $T.Label)
}

# ---- 自检：每个智能体指向的音色行必须存在（避免"悬空引用"这种哑故障）----
$dangling = Invoke-MySql "USE xiaozhi_esp32_server; SELECT a.id FROM ai_agent a LEFT JOIN ai_tts_voice v ON a.tts_voice_id = v.id WHERE v.id IS NULL;"
$dangling = $dangling | Where-Object { $_ -match "^ag_" }
if ($dangling) {
    Write-Warning ("以下智能体指向了不存在的音色行（会导致语音异常）：{0}" -f ($dangling -join ", "))
} else {
    $cnt = @((Invoke-MySql "USE xiaozhi_esp32_server; SELECT id FROM ai_agent;") | Where-Object { "$_" -match "^ag_" }).Count
    Write-Host ("  自检通过：{0} 个智能体的音色行都存在 ✅" -f $cnt)
}

Write-Host ""
Write-Host "完成。验收：tools\loadtest\sweep_variants.ps1 -Variants en,es,zh -Clip boot.ogg"
