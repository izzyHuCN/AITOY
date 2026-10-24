# ===================================================================
#  Turn on Spanish speech recognition by pointing the 7 Spanish agents
#  at the console's Groq Whisper row (the Volcengine streaming ASR only
#  understands Chinese/English).
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File enable-groq-asr.ps1 -ApiKey "gsk_xxx"
#     ... -Disable        (switch the Spanish agents back to the Chinese/English ASR)
#
#  What it changes (all inside the local console database):
#    1. ai_model_config  ASR_GroqASR.config_json  -> your api_key
#    2. ai_agent         the 7 *_es agents        -> asr_model_id = ASR_GroqASR
#    3. clears the console's Redis config cache and restarts the console
#  Nothing else is touched: Chinese and English agents keep using Doubao.
# ===================================================================
param(
    [string]$ApiKey = "",
    [string]$ModelName = "whisper-large-v3-turbo",
    [string]$BaseUrl = "https://api.groq.com/openai/v1/audio/transcriptions",
    [switch]$Disable,
    [string]$Container = "xiaozhi-esp32-server"
)

$ErrorActionPreference = "Continue"
$DB = "xiaozhi-esp32-server-db"
$RD = "xiaozhi-esp32-server-redis"

function Invoke-Sql([string]$sql) {
    & docker exec $DB mysql -uroot -pREDACTED -e ("USE xiaozhi_esp32_server; " + $sql) 2>$null | Out-Null
}

function Clear-ConsoleCache {
    foreach ($k in @("server:config", "sys:params")) {
        & docker exec $RD redis-cli -a REDACTED --no-auth-warning DEL $k 2>$null | Out-Null
    }
    $keys = & docker exec $RD redis-cli -a REDACTED --no-auth-warning KEYS "model:data:*" 2>$null
    foreach ($k in $keys) { & docker exec $RD redis-cli -a REDACTED --no-auth-warning DEL $k 2>$null | Out-Null }
    & docker exec $RD redis-cli -a REDACTED --no-auth-warning DEL "timbre:details:ASR_GroqASR" 2>$null | Out-Null
}

if ($Disable) {
    Invoke-Sql "UPDATE ai_agent SET asr_model_id='ASR_DoubaoStreamASRApiKey' WHERE id LIKE '%_es';"
    Clear-ConsoleCache
    Write-Host "Spanish agents switched BACK to the Chinese/English ASR (Doubao)."
    & docker compose -f C:\AITOY\xiaozhi-server\docker-compose.full.yml restart $Container 2>&1 | Select-Object -Last 1
    exit 0
}

if ([string]::IsNullOrWhiteSpace($ApiKey) -or $ApiKey.Length -lt 12) {
    Write-Host "用法: enable-groq-asr.ps1 -ApiKey gsk_xxx    (或 -Disable 关掉)"
    exit 2
}

# 1) put the key into the console's Groq ASR row
$json = '{"type": "openai", "api_key": "' + $ApiKey + '", "base_url": "' + $BaseUrl + '", "model_name": "' + $ModelName + '", "output_dir": "tmp/"}'
$jsonEscaped = $json.Replace("'", "''")
Invoke-Sql "UPDATE ai_model_config SET config_json='$jsonEscaped', is_enabled=1 WHERE id='ASR_GroqASR';"
Write-Host ("[1/3] ASR_GroqASR 已写入 key（模型 {0}）" -f $ModelName)

# 2) point the Spanish agents at it (per-agent, so zh/en are untouched)
Invoke-Sql "UPDATE ai_agent SET asr_model_id='ASR_GroqASR' WHERE id LIKE '%_es';"
$count = & docker exec $DB mysql -uroot -pREDACTED -N -e "USE xiaozhi_esp32_server; SELECT COUNT(*) FROM ai_agent WHERE asr_model_id='ASR_GroqASR';" 2>$null
Write-Host ("[2/3] 已把 {0} 个智能体（西语）切到 Groq Whisper" -f $count)

# 3) clear cache + restart console so the new rows are served
Clear-ConsoleCache
& docker compose -f C:\AITOY\xiaozhi-server\docker-compose.full.yml restart $Container 2>&1 | Select-Object -Last 1
Write-Host "[3/3] 控制台缓存已清、语音服务已重启"
Write-Host ""
Write-Host "验证: cd C:\AITOY\tools\loadtest ; python device_sim.py --role santa --lang es --clip wake.ogg --device-id d0:cf:13:31:64:4c"
Write-Host "      期望: ASR 输出西班牙语文本（而不是中文/英文）"
