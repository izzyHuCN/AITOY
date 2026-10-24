# ===================================================================
#  Choose which ASR the 7 SPANISH agents use (Chinese/English are untouched).
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File set-es-asr.ps1 -Provider qwen -ApiKey sk-xxx
#     powershell -NoProfile -ExecutionPolicy Bypass -File set-es-asr.ps1 -Provider vosk
#     powershell -NoProfile -ExecutionPolicy Bypass -File set-es-asr.ps1 -Provider groq -ApiKey gsk_xxx
#     powershell -NoProfile -ExecutionPolicy Bypass -File set-es-asr.ps1 -Provider doubao   (回退：西语也走中文/英文识别器，不推荐)
#
#  Providers (what we measured on this machine, 2026-09-23):
#     vosk    offline Vosk small-es model inside the stack - no account, no cost,
#             full sentences are hit-or-miss (it often only catches the first words)
#     qwen    Aliyun Bailian qwen3-asr-flash - domestic access, Spanish supported,
#             needs language='es' or short Spanish clips get written in Chinese
#             (best accuracy of the three, pay per use)
#     groq    Whisper large-v3-turbo - good, but signup needs Google (blocked here)
#     doubao  Volcengine streaming 2.0 - Chinese/English only, so Spanish is nonsense
#
#  Runs a verification session at the end and prints what the doll heard.
# ===================================================================
param(
    [Parameter(Mandatory=$true)][ValidateSet("qwen", "vosk", "groq", "doubao")][string]$Provider,
    [string]$ApiKey = "",
    # ⚠ 这是**模拟器（device_sim.py）默认设备**，不是真机
    [string]$DeviceId = "d0:cf:13:31:64:4c",
    [string]$Compose = "C:\AITOY\xiaozhi-server\docker-compose.full.yml",
    [switch]$SkipVerify
)

$ErrorActionPreference = "Continue"
$DB = "xiaozhi-esp32-server-db"
$RD = "xiaozhi-esp32-server-redis"
$SRV = "xiaozhi-esp32-server"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

$modelRow = @{
    qwen   = "ASR_Qwen3Flash"
    vosk   = "ASR_VoskASR"
    groq   = "ASR_GroqASR"
    doubao = "ASR_DoubaoStreamASRApiKey"
}

function Invoke-Sql([string]$sql) {
    & docker exec $DB mysql -uroot -pREDACTED -e ("USE xiaozhi_esp32_server; " + $sql) 2>$null | Out-Null
}

$row = $modelRow[$Provider]

# 1) cloud providers need their key written into the console row
if ($Provider -in @("qwen", "groq")) {
    if ([string]::IsNullOrWhiteSpace($ApiKey)) { Write-Host "该 provider 需要 -ApiKey"; exit 2 }
    if ($Provider -eq "qwen") {
        $json = '{"type": "qwen3_asr_flash", "api_key": "' + $ApiKey + '", "base_url": "https://dashscope.aliyuncs.com/compatible-mode/v1", "enable_itn": true, "enable_lid": true, "language": "es", "model_name": "qwen3-asr-flash", "output_dir": "tmp/"}'
    } else {
        $json = '{"type": "openai", "api_key": "' + $ApiKey + '", "base_url": "https://api.groq.com/openai/v1/audio/transcriptions", "model_name": "whisper-large-v3-turbo", "output_dir": "tmp/"}'
    }
    Invoke-Sql ("UPDATE ai_model_config SET config_json='" + $json.Replace("'", "''") + "', is_enabled=1 WHERE id='" + $row + "';")
    Write-Host ("[1/4] {0} 已写入 key" -f $row)
} else {
    Write-Host ("[1/4] {0} 无需 key" -f $row)
}

# 2) point the Spanish agents at it
Invoke-Sql ("UPDATE ai_agent SET asr_model_id='" + $row + "' WHERE id LIKE '%_es';")
$n = & docker exec $DB mysql -uroot -pREDACTED -N -e ("USE xiaozhi_esp32_server; SELECT COUNT(*) FROM ai_agent WHERE asr_model_id='" + $row + "';") 2>$null
Write-Host ("[2/4] {0} 个西语智能体 -> {1}" -f $n, $row)

# 3) clear the console cache for that row and restart the voice server
foreach ($k in @("server:config", "sys:params", "model:data:$row")) {
    & docker exec $RD redis-cli -a REDACTED --no-auth-warning DEL $k 2>$null | Out-Null
}
& docker compose -f $Compose restart $SRV 2>&1 | Select-Object -Last 1
Start-Sleep -Seconds 18
Write-Host "[3/4] 缓存已清、语音服务已重启"

# 4) verification session
if (-not $SkipVerify) {
    Invoke-Sql ("UPDATE ai_device SET agent_id='ag_santa_es' WHERE mac_address='" + $DeviceId + "';")
    Start-Sleep -Milliseconds 500
    $out = (& python (Join-Path $here "device_sim.py") --role santa --lang es --clip neck_1.ogg --device-id $DeviceId --turns 1 2>&1) -join "`n"
    $asr = if ($out -match "ASR\s*:\s*(.+)") { $Matches[1] } else { "(无)" }
    $tts = if ($out -match "tts=(\d+) bytes") { $Matches[1] } else { "0" }
    Write-Host ("[4/4] 验证：听到「{0}」，回复音频 {1} 字节" -f $asr, $tts)
    Invoke-Sql ("UPDATE ai_device SET agent_id='ag_bear_zh' WHERE mac_address='" + $DeviceId + "';")
    Write-Host "      绑定已恢复为 ag_bear_zh"
}
Write-Host ""
Write-Host "跑全量西语验证: powershell -File sweep_variants.ps1 -Variants es -Clip boot.ogg"
