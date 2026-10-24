# 本机导出：MySQL 逻辑导出 + 打包要上传到云端的文件
#
#     powershell -File C:\AITOY\deploy\export-local.ps1
#     powershell -File C:\AITOY\deploy\export-local.ps1 -SkipModels     # 不用 Vosk 离线模型时
#
# 产物在 C:\AITOY\deploy\out\
#   db.sql                     智控台数据库（全部智能体 + 设备绑定 + 模型行含密钥 + 音色行）
#   docker-compose.full.yml    4 容器编排
#   .env                       口令/库名真源（deploy\.env 的副本；两个 compose 都引用它）
#   data.config.yaml           API 模式最小配置（含智控台 secret）
#   patches/*.py               火山单 Key 鉴权补丁
#   patches/voice_fx.json      云端后期配方（变调/回声）—— 与 .py 同等重要，漏了云端会静默丢音色
#   patches/edge_tts_postprocess.py  EdgeTTS 后处理补丁
#   models/...                 （可选）离线西语 Vosk 模型
#   data-bin/*.bin             固件 OTA 升级包（原来是空的就跳过）
#   expected.txt               库里三张表的行数 —— first-deploy 第 5 步拿它自检（别再写死数字）
#
#  ⚠️ out\ 里含密钥：只上传到自己的服务器，不要外发、不要入库。

param(
    [switch]$SkipModels,
    [string]$OutDir = "C:\AITOY\deploy\out"
)

$ErrorActionPreference = "Stop"
$SRC = "C:\AITOY\xiaozhi-server"
$DB  = "xiaozhi-esp32-server-db"

if (Test-Path $OutDir) { Remove-Item $OutDir -Recurse -Force }
New-Item -ItemType Directory -Path $OutDir | Out-Null

Write-Host "[1/5] 导出数据库（含全部智能体、设备绑定、模型与音色配置）..."
# 关键：dump 必须在容器里落盘、再用 docker cp 取出来。
# 之前用 PowerShell 变量接 mysqldump 输出，PowerShell 会按控制台代码页(GBK)解码
# UTF-8 字节 → db.sql 里中文全变乱码（人设/智能体名/描述全毁，交接文档 §5.3 #25）。
$dumpFile = Join-Path $OutDir "db.sql"
$remoteDump = "/tmp/export-db.sql"
& docker exec $DB sh -c "mysqldump -uroot -pREDACTED --single-transaction --default-character-set=utf8mb4 --databases xiaozhi_esp32_server > $remoteDump 2>/dev/null"
if ($LASTEXITCODE -ne 0) { throw "容器内 mysqldump 失败：确认容器 $DB 在运行（docker ps）" }
& docker cp "${DB}:$remoteDump" $dumpFile
& docker exec $DB rm -f $remoteDump
if (-not (Test-Path $dumpFile)) { throw "db.sql 没生成" }
$size = (Get-Item $dumpFile).Length
if ($size -lt 20000) { throw ("db.sql 只有 {0} 字节，明显不完整：确认容器 {1} 在运行" -f $size, $DB) }

# 自检中文没被解坏（正常导出必含 sys_params 描述里的"地址"；乱码特征是"鍦板"）
$text = [System.IO.File]::ReadAllText($dumpFile, [System.Text.Encoding]::UTF8)
$agentInserts = ([regex]::Matches($text, "INSERT INTO ``ai_agent``")).Count
if ($agentInserts -lt 1) { throw "db.sql 里没有 ai_agent 插入语句：导出不完整" }
if ($text -notmatch "地址" -or $text -match "鍦板") {
    throw "db.sql 中文乱码（导出方式被改坏了）——别上传这个文件，先修 export-local.ps1"
}
Write-Host ("       db.sql 已写出（{0:N0} KB，ai_agent 插入 {1} 处，中文自检通过）" -f ($size / 1KB), $agentInserts)
# 期望行数：跟着产物一起上服务器（first-deploy 拿它对，别再写死数字 —— 写死过 21）
$prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
$liveRow = & docker exec $DB mysql -uroot -pREDACTED -D xiaozhi_esp32_server -N -B -e "SELECT (SELECT COUNT(*) FROM ai_agent),(SELECT COUNT(*) FROM ai_tts_voice),(SELECT COUNT(*) FROM ai_device);" 2>$null
$liveCode = $LASTEXITCODE
$ErrorActionPreference = $prevEap
if ($liveCode -ne 0) { throw "查库行数失败（容器里 mysql exit $liveCode）" }
$liveCols = ([string]($liveRow | Select-Object -First 1)).Trim().Split("`t")
if ($liveCols.Length -lt 3) { throw "取不到 ai_agent / ai_tts_voice / ai_device 的行数" }
[IO.File]::WriteAllText((Join-Path $OutDir "expected.txt"), ("AI_AGENT=" + $liveCols[0] + "`nAI_TTS_VOICE=" + $liveCols[1] + "`nAI_DEVICE=" + $liveCols[2] + "`n"), (New-Object System.Text.UTF8Encoding($false)))
Write-Host ("       期望行数已写出 out\expected.txt（agent {0} / 音色 {1} / 设备 {2}）" -f $liveCols[0], $liveCols[1], $liveCols[2])

Write-Host "[2/5] 复制编排与配置..."
Copy-Item (Join-Path $SRC "docker-compose.full.yml") $OutDir -Force
Copy-Item (Join-Path $SRC "data\.config.yaml") (Join-Path $OutDir "data.config.yaml") -Force
# .env：口令真源（C:\AITOY\deploy\.env）随包上服务器 → /opt/xiaozhi/.env。
# 两个 compose 都写成 ${AITOY_DB_PASSWORD:-...}：缺了 .env 还能退回旧值跑，但线上就没有可改口令的地方了。
$envSrc = "C:\AITOY\deploy\.env"
if (-not (Test-Path $envSrc)) { throw "没找到 $envSrc：口令真源缺失（deploy\.env），先补上再导出" }
Copy-Item $envSrc (Join-Path $OutDir ".env") -Force
# ⚠️ 别用 Get-Content：它读「无 BOM 的 UTF-8 中文文件」会按 GBK 解，可能把换行吃掉 →
#    行数/键数少算（实测这个 .env 有 3 条，报成 2 条）。一律 ReadAllText + UTF8。
$envCount = @([IO.File]::ReadAllText($envSrc, [System.Text.Encoding]::UTF8) -split "`r?`n" | Where-Object { $_ -match '^AITOY_' }).Count
Write-Host "       .env 已写出（$envCount 项：库名 + 数据库口令 + Redis 口令）"

Write-Host "[3/5] 复制补丁（火山单 Key 鉴权 + 后期配方）..."
New-Item -ItemType Directory -Path (Join-Path $OutDir "patches") | Out-Null
Copy-Item (Join-Path $SRC "patches\*.py") (Join-Path $OutDir "patches") -Force
# voice_fx.json 必须一起带上：docker-compose 挂载它，缺了云端会静默丢掉变调/回声
# （sweep 只比音色名，扫不出来 —— 交接文档 §4 坑清单里最阴的一条）
Copy-Item (Join-Path $SRC "patches\*.json") (Join-Path $OutDir "patches") -Force -ErrorAction SilentlyContinue
$fxOut = Join-Path $OutDir "patches\voice_fx.json"
if (-not (Test-Path $fxOut)) { throw "没复制到 patches\voice_fx.json：云端会丢掉全部变调/回声，先修 export-local.ps1" }
$fxCount = ([regex]::Matches([System.IO.File]::ReadAllText($fxOut, [System.Text.Encoding]::UTF8), '"role"')).Count
Write-Host ("       patches 已写出（含 voice_fx.json，{0} 条配方）" -f $fxCount)

if (-not $SkipModels) {
    $vosk = Join-Path $SRC "models\vosk-model-small-es-0.42"
    if (Test-Path $vosk) {
        Write-Host "[4/5] 复制离线西语模型（约 54MB，稍等）..."
        New-Item -ItemType Directory -Path (Join-Path $OutDir "models") | Out-Null
        Copy-Item $vosk (Join-Path $OutDir "models") -Recurse -Force
    } else {
        Write-Host "[4/5] 没找到 Vosk 模型，跳过（用百炼就不用它）"
    }
} else {
    Write-Host "[4/5] -SkipModels：不复制离线模型"
}

$binSrc = Join-Path $SRC "data\bin"
if ((Test-Path $binSrc) -and (Get-ChildItem $binSrc -Filter *.bin -ErrorAction SilentlyContinue)) {
    Write-Host "[5/5] 复制固件 OTA 包..."
    New-Item -ItemType Directory -Path (Join-Path $OutDir "data-bin") | Out-Null
    Copy-Item (Join-Path $binSrc "*.bin") (Join-Path $OutDir "data-bin") -Force
} else {
    Write-Host "[5/5] data\bin 里没有固件包，跳过"
}

$size = (Get-ChildItem $OutDir -Recurse -File | Measure-Object -Property Length -Sum).Sum
Write-Host ""
Write-Host ("导出完成：{0}（{1:N1} MB）" -f $OutDir, ($size / 1MB))
Write-Host "下一步：把整个 out\ 目录传到服务器 /opt/xiaozhi/（见 deploy\README.md）"
