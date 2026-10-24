# ===================================================================
#  从本机正在跑的自建栈导出"种子数据"（迁移 / 重建用）
#
#     powershell -NoProfile -File make-seed-sql.ps1
#
#  导出三张表的**数据**（不带建表语句，表结构由智控台启动时自动建）：
#     ai_tts_voice  —— 音色行（EdgeTTS 回滚腿 + 火山 TTS_HuoshanApiKey 现役腿）
#     ai_agent      —— 全部智能体（含人设全文 system_prompt；数量由脚本从库里现查）
#     ai_device     —— 设备绑定
#  产物：本目录 seed_agents.sql（旧文件自动备份成 seed_agents.backup-<日期>.sql）
#
#  ⚠️ 为什么 dump 在容器里做、再用 docker cp 取出来：用 PowerShell 变量接
#     mysqldump 的输出会按控制台代码页(GBK)解码 UTF-8 字节 → 中文人设全变乱码
#     （deploy\README.md 里记过这个坑）。这里全程不碰编码。
# ===================================================================
param(
    [string]$OutFile = "",
    [switch]$NoBackup
)

$ErrorActionPreference = "Stop"
$HERE = Split-Path -Parent $MyInvocation.MyCommand.Path
if ($OutFile -eq "") { $OutFile = Join-Path $HERE "seed_agents.sql" }
$DB = "xiaozhi-esp32-server-db"
$TABLES = @("ai_tts_voice", "ai_agent", "ai_device")

$running = (& docker ps --format "{{.Names}}" 2>&1) | Where-Object { $_ -eq $DB }
if (-not $running) { throw "容器 $DB 没在跑（先 docker desktop start + compose up）" }

# 现查库里的行数：头注与自检都用它，别再写死（写死过 135，库已经 150 → 头注在骗人）
$prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
$liveRow = & docker exec $DB mysql -uroot -pREDACTED -D xiaozhi_esp32_server -N -B -e "SELECT (SELECT COUNT(*) FROM ai_agent),(SELECT COUNT(*) FROM ai_tts_voice),(SELECT COUNT(*) FROM ai_device);" 2>$null
$liveCode = $LASTEXITCODE
$ErrorActionPreference = $prevEap
if ($liveCode -ne 0) { throw "查库行数失败（容器里 mysql exit $liveCode）" }
$liveAgent = 0; $liveVoice = 0; $liveDevice = 0
if ($liveRow) {
    $p = ([string]($liveRow | Select-Object -First 1)).Trim().Split("`t")
    if ($p.Length -ge 3) { $liveAgent = [int]$p[0]; $liveVoice = [int]$p[1]; $liveDevice = [int]$p[2] }
}
if ($liveAgent -le 0) { throw "查不到库里的智能体数（docker exec mysql 失败）——不能写出没口径的头注" }

$tmpLocal = Join-Path $env:TEMP "aitoy-seed.sql"
$tmpRemote = "/tmp/aitoy-seed.sql"

Write-Host "[1/4] 容器内导出（字节级，不经 PowerShell 的编码）..."
$cmd = "mysqldump -uroot -pREDACTED --no-create-info --complete-insert --skip-add-locks --skip-comments --default-character-set=utf8mb4 xiaozhi_esp32_server {0} > {1} 2>/dev/null" -f ($TABLES -join " "), $tmpRemote
$prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
& docker exec $DB sh -c $cmd
$code = $LASTEXITCODE
$ErrorActionPreference = $prev
if ($code -ne 0) { throw "容器内 mysqldump 失败（exit $code）" }

Write-Host "[2/4] 取回本机..."
& docker cp "${DB}:$tmpRemote" $tmpLocal | Out-Null
& docker exec $DB rm -f $tmpRemote | Out-Null
if (-not (Test-Path $tmpLocal)) { throw "docker cp 没取到文件" }

Write-Host "[3/4] 加文件头..."
$dump = [System.IO.File]::ReadAllText($tmpLocal, (New-Object System.Text.UTF8Encoding($false)))
$header = @"
-- ===================================================================
--  ESP-Spot 玩偶 · 自建侧种子数据（$liveAgent 智能体 + $liveVoice 音色 + $liveDevice 设备绑定）
--
--  由 make-seed-sql.ps1 从本机正在跑的栈导出（不手改）。
--  改音色矩阵的流程：tools\loadtest\apply-voice-matrix.ps1（改库）→ 再跑本脚本。
--  含：ai_tts_voice（$liveVoice 行）、ai_agent（$liveAgent 个，system_prompt 是人设全文）、
--      ai_device（$liveDevice 行）。表结构由智控台启动时自动创建，这里只有数据。
-- ===================================================================
"@
if ((Test-Path $OutFile) -and -not $NoBackup) {
    $bak = Join-Path (Split-Path $OutFile) ("seed_agents.backup-{0}.sql" -f (Get-Date -Format "yyyyMMdd-HHmm"))
    Copy-Item $OutFile $bak -Force
    Write-Host ("      旧文件已备份：{0}" -f (Split-Path $bak -Leaf))
}
[System.IO.File]::WriteAllText($OutFile, $header + "`r`n" + $dump, (New-Object System.Text.UTF8Encoding($false)))
Remove-Item $tmpLocal -Force

Write-Host "[4/4] 自检..."
$text = [System.IO.File]::ReadAllText($OutFile, (New-Object System.Text.UTF8Encoding($false)))
$agents = ([regex]::Matches($text, "'ag_[a-z0-9_]+_(zh|en|es)'")).Count
$ghost = $text.Contains("万圣幽灵·中文")
$mojibake = $text.Contains("鍦板")
Write-Host ("      智能体 id 命中 {0} 处（库里 $liveAgent 个：id + agent_code 各 1 次 = $(2 * $liveAgent)，再加 ai_device 里的绑定）；含万圣幽灵：{1}；乱码：{2}" -f $agents, $ghost, $mojibake)
if ($agents -lt (2 * $liveAgent)) { Write-Host ("      WARN 命中数 {0} < 期望 {1}：导出可能被截断，别拿这个文件去建库" -f $agents, (2 * $liveAgent)) }
if ($mojibake) { throw "导出的 seed 里出现乱码，先别用这个文件！" }
Write-Host ("完成：{0}（{1:N0} KB）" -f $OutFile, ((Get-Item $OutFile).Length / 1KB))
