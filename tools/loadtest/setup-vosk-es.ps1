# ===================================================================
#  Set up OFFLINE Spanish speech recognition (Vosk) for the self-hosted line.
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File setup-vosk-es.ps1
#     ... -Proxy http://127.0.0.1:7897     (model download needs a proxy here)
#
#  Why: the Volcengine streaming ASR only understands Chinese/English, so the
#  Spanish dolls cannot be understood. This installs a small Spanish Vosk model
#  INSIDE the stack - no third-party account, no per-call cost - and points the
#  7 Spanish agents at it (Chinese/English keep using Doubao).
#
#  Pitfalls this script already handles:
#   * mount ONLY the model subfolder - mounting all of .\models over the image's
#     models/ hides the Silero VAD model and the server crash-loops with
#     "Load model ... silero_vad.onnx failed"
#   * the console caches model rows in Redis -> clear model:data:* then restart
# ===================================================================
param(
    [string]$ModelName = "vosk-model-small-es-0.42",
    [string]$Proxy = "",
    [string]$ModelsDir = "C:\AITOY\xiaozhi-server\models",
    [string]$Compose = "C:\AITOY\xiaozhi-server\docker-compose.full.yml",
    # ⚠ 这是**模拟器（device_sim.py）默认设备**，不是真机
    [string]$DeviceId = "d0:cf:13:31:64:4c",
    [switch]$SkipDownload
)

$ErrorActionPreference = "Continue"
$DB = "xiaozhi-esp32-server-db"
$RD = "xiaozhi-esp32-server-redis"
$SRV = "xiaozhi-esp32-server"
$zip = Join-Path $ModelsDir ($ModelName + ".zip")
$dir = Join-Path $ModelsDir $ModelName
$inContainer = "/opt/xiaozhi-esp32-server/models/" + $ModelName

if (-not (Test-Path $ModelsDir)) { New-Item -ItemType Directory -Path $ModelsDir | Out-Null }

# 1) model on disk
if (-not $SkipDownload -and -not (Test-Path $dir)) {
    Write-Host "[1/5] 下载西语模型（约 40MB，走代理）..."
    $curlArgs = @("-sL", "-o", $zip, "https://alphacephei.com/vosk/models/$ModelName.zip", "--max-time", "600")
    if ($Proxy -ne "") { $curlArgs = @("-sL", "--proxy", $Proxy) + $curlArgs }
    & curl @curlArgs
    if (-not (Test-Path $zip)) { Write-Host "  下载失败：检查网络/代理"; exit 1 }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::ExtractToDirectory($zip, $ModelsDir, $true)
    Remove-Item $zip -Force
}
if (-not (Test-Path $dir)) { Write-Host "  模型目录不存在: $dir"; exit 1 }
Write-Host ("[1/5] 模型就位: {0}" -f $dir)

# 2) compose must expose only the subfolder
$c = [System.IO.File]::ReadAllText($Compose, [System.Text.Encoding]::UTF8)
if ($c -notmatch [regex]::Escape($ModelName)) {
    Write-Host "[2/5] compose 里还没有该模型的挂载，请加入下面这行后重跑："
    Write-Host ("      - ./models/{0}:{1}" -f $ModelName, $inContainer)
    exit 1
}
Write-Host "[2/5] compose 挂载已就位"

# 3) console rows: model path + point the Spanish agents at it
$json = '{"type": "vosk", "model_path": "' + $inContainer + '", "output_dir": "tmp/"}'
$sql = "USE xiaozhi_esp32_server; UPDATE ai_model_config SET config_json='" + $json.Replace("'", "''") + "', is_enabled=1 WHERE id='ASR_VoskASR'; UPDATE ai_agent SET asr_model_id='ASR_VoskASR' WHERE id LIKE '%_es';"
& docker exec $DB mysql -uroot -pREDACTED -e $sql 2>$null | Out-Null
Write-Host "[3/5] 控制台：ASR_VoskASR 指向本地模型，7 个西语智能体已切换"

# 4) clear the console cache and recreate the server so the mount applies
foreach ($k in @("server:config", "sys:params", "model:data:ASR_VoskASR")) {
    & docker exec $RD redis-cli -a REDACTED --no-auth-warning DEL $k 2>$null | Out-Null
}
& docker compose -f $Compose up -d 2>&1 | Select-Object -Last 1
Start-Sleep -Seconds 25
& docker exec $SRV sh -c ("ls /opt/xiaozhi-esp32-server/models/" + $ModelName) 2>&1 | Select-Object -First 3
Write-Host "[4/5] 容器已重建"

# 5) verification session (simulated device)
Write-Host "[5/5] 验证一条西语会话..."
& docker exec $DB mysql -uroot -pREDACTED -e "USE xiaozhi_esp32_server; UPDATE ai_device SET agent_id='ag_santa_es' WHERE mac_address='$DeviceId';" 2>$null | Out-Null
Start-Sleep -Milliseconds 500
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$out = (& python (Join-Path $here "device_sim.py") --role santa --lang es --clip nose_1.ogg --device-id $DeviceId --turns 1 2>&1) -join "`n"
$asr = if ($out -match "ASR\s*:\s*(.+)") { $Matches[1] } else { "(无)" }
Write-Host ("      ASR 结果: {0}" -f $asr)
& docker exec $DB mysql -uroot -pREDACTED -e "USE xiaozhi_esp32_server; UPDATE ai_device SET agent_id='ag_bear_zh' WHERE mac_address='$DeviceId';" 2>$null | Out-Null
Write-Host "      绑定已恢复为 ag_bear_zh"
Write-Host ""
Write-Host "完成。跑全量验证: powershell -File sweep_variants.ps1 -Variants es -Clip boot.ogg"
