# 首次部署：把本机 deploy\out\ 的内容传上云服务器并起栈（Phase 1 + 2）
#
# 前置：本机已跑过  powershell -File C:\AITOY\deploy\export-local.ps1
# 用法：
#     powershell -File C:\AITOY\deploy\first-deploy.ps1 -Server 1.2.3.4
#     powershell -File C:\AITOY\deploy\first-deploy.ps1 -Server 1.2.3.4 -User ubuntu
#     ... -SkipModels        不用 Vosk 离线模型时（用百炼）
#     ... -OnlyCheck         只连上去看一眼，不安装不上传
#
# 默认用密钥登录：C:\AITOY\deploy\keys\aitoy_cloud（公钥要在腾讯云绑到实例上）
# 没有密钥就用密码：本机 Git Bash 装个 sshpass、或在云控制台的网页终端里手动跑
#
# 做四件事：
#   1) 连通性检查 + 生成目录        2) 上传 out\ 的内容（含改名 data/.config.yaml）
#   3) 跑 01-init-server.sh         4) 跑 02-deploy-stack.sh（起栈 + 导库 + 打印 ai_agent 行数）
#
# ⚠️ out\ 里含密钥：只传自己的服务器。

param(
    [Parameter(Mandatory=$true)][string]$Server,
    [string]$User = "",
    [string]$KeyPath = "C:\AITOY\deploy\keys\aitoy_cloud",
    [string]$RemoteRoot = "/opt/xiaozhi",
    [switch]$SkipModels,
    [switch]$OnlyCheck
)

$ErrorActionPreference = "Stop"
$OUT = "C:\AITOY\deploy\out"
$DEPLOY = "C:\AITOY\deploy"

if (-not (Test-Path (Join-Path $OUT "db.sql"))) { throw "没有 $OUT\db.sql：先跑 powershell -File C:\AITOY\deploy\export-local.ps1" }
if (-not (Test-Path $KeyPath)) { throw "找不到私钥 $KeyPath" }

# Windows 的 ssh.exe 要求私钥不能被别的账户读到，否则会**静默忽略**这把密钥，
# 表现成莫名其妙的 "Permission denied"。这里每次先把权限收紧（只留自己）。
try {
    $me = (whoami).Trim()
    & icacls $KeyPath /inheritance:r 2>&1 | Out-Null
    & icacls $KeyPath /remove:g "*S-1-5-32-545" "*S-1-1-0" "*S-1-5-11" 2>&1 | Out-Null
    & icacls $KeyPath /grant:r "${me}:R" 2>&1 | Out-Null
} catch { Write-Warning "收紧私钥权限失败（若报 Permission denied 再手动处理）：$_" }

$SSH_OPTS = @("-i", $KeyPath, "-o", "StrictHostKeyChecking=accept-new", "-o", "ServerAliveInterval=30", "-o", "ConnectTimeout=15")
function Invoke-SSH([string]$cmd, [switch]$AllowFail) {
    Write-Host ("  $ " + $cmd)
    # ssh 往 stderr 写东西时，PS 5.1 + ErrorActionPreference=Stop 会把它当致命错误直接中断脚本，
    # 于是真正的失败点被一句莫名的 NativeCommandError 盖掉。这里一律按 $LASTEXITCODE 判定。
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    & ssh @SSH_OPTS $target $cmd
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($code -ne 0 -and -not $AllowFail) { throw "远端命令失败（exit $code）：$cmd" }
}

function Invoke-SSHCapture([string]$cmd) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $out = & ssh @SSH_OPTS $target $cmd 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($code -ne 0) { throw "远端命令失败（exit $code）：$cmd`n$($out -join "`n")" }
    return ($out -join "`n")
}

# 登录用户名：不指定就依次试（云厂商镜像的默认用户各不相同）
$candidates = if ($User -ne "") { @($User) } else { @("root", "ubuntu", "lighthouse", "debian", "centos") }
Write-Host "==== 0) 连通性（试登录用户：$($candidates -join ' / ')）===="
$target = $null
foreach ($c in $candidates) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $probe = & ssh @SSH_OPTS "$c@$Server" "echo AITOY-OK" 2>&1
    $ErrorActionPreference = $prev
    if (($probe -join "`n") -match "AITOY-OK") { $target = "$c@$Server"; $User = $c; break }
}
if (-not $target) {
    throw "SSH 连不上 $Server（试过：$($candidates -join '/')）。检查：实例已开机、公钥已绑到实例、控制台防火墙放行了 22、IP 没写错"
}
Write-Host "  登录用户 = $User"
Invoke-SSH "uname -a; whoami; (nproc; free -m | head -2) 2>/dev/null | head -6"
if ($OnlyCheck) { Write-Host "OnlyCheck：到此为止"; exit 0 }
# 非 root 用户用 sudo（云厂商 Ubuntu 镜像的默认用户一般有免密 sudo）
$SUDO = if ($User -eq "root") { "" } else { "sudo " }

Write-Host "==== 1) 上传部署脚本 ===="
Invoke-SSH "$SUDO mkdir -p $RemoteRoot/{data,patches,models,uploadfile,backup,deploy}"
& scp @SSH_OPTS (Join-Path $DEPLOY "01-init-server.sh") (Join-Path $DEPLOY "02-deploy-stack.sh") `
    (Join-Path $DEPLOY "backup.sh") (Join-Path $DEPLOY "restore.sh") (Join-Path $DEPLOY "update.sh") `
    "${target}:$RemoteRoot/deploy/"
if ($LASTEXITCODE -ne 0) { throw "scp deploy 脚本失败" }
# 让登录用户能写（02 最后会统一 chown 给 deploy 用户）
Invoke-SSH "$SUDO chown -R ${User}:${User} $RemoteRoot"

Write-Host "==== 2) 上传数据（数据库 / 编排 / 配置 / 补丁 / 模型）===="
& scp @SSH_OPTS (Join-Path $OUT "db.sql") (Join-Path $OUT "docker-compose.full.yml") "${target}:$RemoteRoot/"
if ($LASTEXITCODE -ne 0) { throw "scp db.sql / compose 失败" }

# 补丁清单：.py 补丁 + voice_fx.json（后期配方）。**必须显式列文件**：
# 之前只传 *.py → voice_fx.json 从没上去过，云端静默丢掉全部变调/回声。
$patchFiles = @(Get-ChildItem (Join-Path $OUT "patches") -File -Include *.py, *.json -ErrorAction SilentlyContinue)
if ($patchFiles.Count -eq 0) {
    $patchFiles = @(Get-ChildItem (Join-Path $OUT "patches") -File | Where-Object { $_.Extension -in ".py", ".json" })
}
if ($patchFiles.Count -eq 0) { throw "out\patches 里没有可传的补丁：先跑 export-local.ps1" }
if (-not ($patchFiles.Name -contains "voice_fx.json")) {
    throw "out\patches 缺 voice_fx.json（云端会丢变调/回声）：先跑 export-local.ps1"
}
# Docker 会把「缺失的挂载源」建成目录 → 之后 scp 同名文件会失败，这里先拆掉
Invoke-SSH "$SUDO sh -c 'for p in $RemoteRoot/patches/*.json; do [ -d `"`$p`" ] && rm -rf `"`$p`"; done; true'" -AllowFail
& scp @SSH_OPTS $patchFiles.FullName "${target}:$RemoteRoot/patches/"
if ($LASTEXITCODE -ne 0) { throw "scp patches 失败" }
Write-Host ("  补丁已传：" + (($patchFiles.Name | Sort-Object) -join ", "))

# data.config.yaml 里的 vision_explain 是本机局域网地址，云端要换成公网地址（视觉接口用）。
# 每次都要重建 tmp：以前"tmp 已存在就复用"会在**换服务器**时把上一个 IP 推上去。
$cfg = [System.IO.File]::ReadAllText((Join-Path $OUT "data.config.yaml"), [System.Text.Encoding]::UTF8)
$cfg = [regex]::Replace($cfg, "http://[\d\.]+:8003/mcp/vision/explain", "http://${Server}:8003/mcp/vision/explain")
if ($cfg -notmatch [regex]::Escape("http://${Server}:8003")) {
    throw "data.config.yaml 里没找到可替换的 vision_explain 局域网地址（格式变了？）"
}
[System.IO.File]::WriteAllText("$OUT\.config.yaml.tmp", $cfg, (New-Object System.Text.UTF8Encoding($false)))
& scp @SSH_OPTS "$OUT\.config.yaml.tmp" "${target}:$RemoteRoot/data/.config.yaml"   # 注意改名
if ($LASTEXITCODE -ne 0) { throw "scp .config.yaml 失败" }

if (-not $SkipModels) {
    $vosk = Join-Path $OUT "models\vosk-model-small-es-0.42"
    if (Test-Path $vosk) {
        Write-Host "  传离线西语模型（54MB，慢一点）..."
        & scp @SSH_OPTS -r $vosk "${target}:$RemoteRoot/models/"
        if ($LASTEXITCODE -ne 0) { throw "scp Vosk 模型失败" }
    } else { Write-Host "  out\models 里没有模型，跳过" }
}
if (Test-Path (Join-Path $OUT "data-bin")) {
    Write-Host "  传固件 OTA 包..."
    Invoke-SSH "$SUDO mkdir -p $RemoteRoot/data/bin"
    & scp @SSH_OPTS (Join-Path $OUT "data-bin\*.bin") "${target}:$RemoteRoot/data/bin/"
}

Write-Host "==== 3) 服务器初始化（docker / 时区 / 防火墙）===="
Invoke-SSH "$SUDO bash $RemoteRoot/deploy/01-init-server.sh"

Write-Host "==== 4) 起栈 + 导入数据库 ===="
Invoke-SSH "$SUDO bash $RemoteRoot/deploy/02-deploy-stack.sh"

Write-Host "==== 5) 自检（这些是验收证据，不是「应该好了」）===="
# 5.1 补丁必须含 voice_fx.json（缺了云端静默丢失变调/回声，sweep 扫不出来）
$patches = Invoke-SSHCapture "ls -1 $RemoteRoot/patches/"
if ($patches -notmatch "voice_fx.json") {
    throw "云端 patches 里没有 voice_fx.json：变调/回声会失效。检查上传清单（第 2 步）"
}
Write-Host ("  [OK] patches: " + (($patches -split "`n" | Where-Object { $_.Trim() } | Sort-Object) -join ", "))

# 5.2 数据库行数（密码从容器环境变量读，不写字面量；必须带 utf8mb4，否则中文变 '?'）
# 期望值跟着产物走：out\expected.txt 是 export-local.ps1 导出时从库里现查写下的（旧快照没有这个文件）
$expFile = Join-Path $OUT "expected.txt"
if (-not (Test-Path $expFile)) { throw "out\expected.txt 不存在：重跑 deploy\export-local.ps1 再上云（旧快照没有期望行数）" }
$exp = @{}
# 同样别用 Get-Content（对无 BOM 的 UTF-8 中文会按 GBK 解并吃换行）；expected.txt 目前是纯 ASCII，但口径要一致
foreach ($line in ([IO.File]::ReadAllText($expFile, [System.Text.Encoding]::UTF8) -split "`r?`n")) {
    if ($line -match '^([A-Z_]+)=(.+)$') { $exp[$Matches[1]] = $Matches[2].Trim() }
}
foreach ($k in @('AI_AGENT', 'AI_TTS_VOICE', 'AI_DEVICE')) {
    if (-not $exp.ContainsKey($k)) { throw "out\expected.txt 缺 $k：重跑 deploy\export-local.ps1" }
}
$q = 'sh -c ''mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -N -B --default-character-set=utf8mb4 -e "USE xiaozhi_esp32_server; SELECT COUNT(*) FROM ai_agent;"'''
$agents = (Invoke-SSHCapture "$SUDO docker exec xiaozhi-esp32-server-db $q").Trim()
Write-Host ("  ai_agent = " + $agents + "（期望 " + $exp['AI_AGENT'] + "）")
if ($agents.Trim() -ne $exp['AI_AGENT']) { throw "ai_agent 行数 $agents ≠ 期望 $($exp['AI_AGENT'])：导库不完整，别继续" }

$q2 = 'sh -c ''mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -N -B --default-character-set=utf8mb4 -e "USE xiaozhi_esp32_server; SELECT COUNT(*) FROM ai_tts_voice;"'''
$voices = (Invoke-SSHCapture "$SUDO docker exec xiaozhi-esp32-server-db $q2").Trim()
Write-Host ("  ai_tts_voice = " + $voices + "（期望 " + $exp['AI_TTS_VOICE'] + "）")
if ($voices.Trim() -ne $exp['AI_TTS_VOICE']) { throw "ai_tts_voice 行数 $voices ≠ 期望 $($exp['AI_TTS_VOICE'])：音色行没导全，别继续" }

$q3 = 'sh -c ''mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -N -B --default-character-set=utf8mb4 -e "USE xiaozhi_esp32_server; SELECT mac_address, agent_id FROM ai_device;"'''
$dev = (Invoke-SSHCapture "$SUDO docker exec xiaozhi-esp32-server-db $q3").Trim()
Write-Host ("  ai_device: " + ($dev -replace "`n", " | "))
$devCount = [string](@($dev -split "`n" | Where-Object { $_.Trim() }).Count)
Write-Host ("  ai_device 行数 = " + $devCount + "（期望 " + $exp['AI_DEVICE'] + "）")
if ($devCount -ne $exp['AI_DEVICE']) { throw "ai_device 行数 $devCount ≠ 期望 $($exp['AI_DEVICE'])：设备绑定没导全，别继续" }

$q4 = 'sh -c ''mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -N -B --default-character-set=utf8mb4 -e "USE xiaozhi_esp32_server; SELECT COUNT(*) FROM ai_model_config;"'''
$models = (Invoke-SSHCapture "$SUDO docker exec xiaozhi-esp32-server-db $q4").Trim()
Write-Host ("  模型配置行 = " + $models + "（含 ASR/TTS/LLM 各供应商）")
Write-Host "  容器："
Invoke-SSH "$SUDO docker compose -f $RemoteRoot/docker-compose.full.yml ps"

Write-Host ""
Write-Host "==== 完成。接下来 ===="
Write-Host "  1) 改云端地址（sys_params 106/107 → 公网 IP）+ 清缓存 + 重启："
Write-Host "       powershell -File C:\AITOY\deploy\set-cloud-address.ps1 -Server ${Server} -User $User"
Write-Host "  2) 验收（返回里的 websocket.url 必须是公网地址）："
Write-Host "       curl http://${Server}:8002/xiaozhi/ota/ -H `"device-id: d0:cf:13:31:64:4c`""
Write-Host "  3) 智控台网页：http://${Server}:8002 （建议立刻改掉默认密码）"
