# 本地 → 云端：同步配置改动并重启对应容器
#
#     powershell -File C:\AITOY\deploy\sync-to-cloud.ps1 -Server 1.2.3.4
#     ... -What config          # 只推 data/.config.yaml
#     ... -What patches         # 只推 patches/（.py 补丁 + voice_fx.json）
#     ... -What models          # 只推离线模型（大文件）
#     ... -What all             # 全部（默认）
#     ... -User ubuntu -KeyPath C:\AITOY\deploy\keys\aitoy_cloud
#
# 设计给「每天都要改配置」的用法：
#   1) 先在本地改（本机 xiaozhi-server\data\.config.yaml / patches/ / 用 set-es-asr.ps1 改 DB）
#   2) 跑本脚本推上去（会先让云端备份一次）
#   3) 脚本自动重启受影响的容器（config -> server；patches -> server；DB 改动用 deploy\seed 或 SQL 后清缓存）
#
# 两个坑（都在这里堵住了）：
#   - 本地 .config.yaml 里的 vision_explain 是**局域网地址**，直推会把云端改好的公网地址改回局域网
#     → 推送前按 -Server 改写。
#   - patches 只传 *.py 会漏掉 voice_fx.json → 云端静默丢变调/回声。
#
# 需要 Windows 自带 OpenSSH（scp/ssh）；没配密钥就用密码交互。

param(
    [Parameter(Mandatory=$true)][string]$Server,
    [string]$User = "",
    [string]$KeyPath = "",
    [ValidateSet("config", "patches", "models", "all")][string]$What = "all",
    [string]$RemoteRoot = "/opt/xiaozhi",
    [switch]$NoRestart
)

$ErrorActionPreference = "Stop"
$SRC = "C:\AITOY\xiaozhi-server"

if ($KeyPath -eq "" -and (Test-Path "C:\AITOY\deploy\keys\aitoy_cloud")) {
    $KeyPath = "C:\AITOY\deploy\keys\aitoy_cloud"
}
$SSH_OPTS = @("-o", "StrictHostKeyChecking=accept-new", "-o", "ConnectTimeout=15")
if ($KeyPath -ne "") { $SSH_OPTS += @("-i", $KeyPath) }

function Invoke-Remote([string]$cmd) {
    # ps1 + ErrorActionPreference=Stop 会把 ssh 的 stderr 当致命错误，按退出码判定
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    & ssh @SSH_OPTS $target $cmd
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($code -ne 0) { throw "远端命令失败（exit $code）: $cmd" }
}

# 登录用户：不指定就依次试（云厂商镜像默认用户各不相同，另有 first-deploy 建的 deploy）
$candidates = if ($User -ne "") { @($User) } else { @("ubuntu", "root", "lighthouse", "deploy", "debian", "centos") }
$target = $null
foreach ($c in $candidates) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $probe = & ssh @SSH_OPTS "$c@$Server" "echo AITOY-OK" 2>&1
    $ErrorActionPreference = $prev
    if (($probe -join "`n") -match "AITOY-OK") { $target = "$c@$Server"; $User = $c; break }
}
if (-not $target) { throw "SSH 连不上 $Server（试过：$($candidates -join '/')）：检查实例、公钥、防火墙 22" }

Write-Host ("目标: {0}   内容: {1}" -f $target, $What)

# 0) 先备份（幂等；云端脚本不存在就跳过）
Write-Host "[0/3] 让云端先备份数据库..."
$prev = $ErrorActionPreference
$ErrorActionPreference = "Continue"
& ssh @SSH_OPTS $target "test -x $RemoteRoot/deploy/backup.sh && $RemoteRoot/deploy/backup.sh || echo '(云端还没有 backup.sh，跳过)'"
$ErrorActionPreference = $prev

# 1) 上传
if ($What -in @("config", "all")) {
    Write-Host "[1/3] 推 data/.config.yaml（API 模式最小配置，vision 地址按 -Server 改写）"
    $cfg = [System.IO.File]::ReadAllText((Join-Path $SRC "data\.config.yaml"), [System.Text.Encoding]::UTF8)
    $cfgNew = [regex]::Replace($cfg, "http://[\d\.]+:8003/mcp/vision/explain", "http://${Server}:8003/mcp/vision/explain")
    if ($cfgNew -notmatch [regex]::Escape("http://${Server}:8003")) {
        throw "data\.config.yaml 里没找到 vision_explain 的局域网地址（格式变了？）：拒绝直推，避免把云端地址改坏"
    }
    $tmp = Join-Path $env:TEMP "aitoy-config-sync.yaml"
    [System.IO.File]::WriteAllText($tmp, $cfgNew, (New-Object System.Text.UTF8Encoding($false)))
    & scp @SSH_OPTS $tmp "${target}:$RemoteRoot/data/.config.yaml"
    if ($LASTEXITCODE -ne 0) { throw "scp .config.yaml 失败" }
}
if ($What -in @("patches", "all")) {
    Write-Host "[1/3] 推 patches/（.py 补丁 + voice_fx.json 配方）"
    $patchSrc = Join-Path $SRC "patches"
    $files = @(Get-ChildItem $patchSrc -File | Where-Object { $_.Extension -in ".py", ".json" })
    if ($files.Count -eq 0) { throw "$patchSrc 里没有 .py/.json 补丁" }
    if (-not ($files.Name -contains "voice_fx.json")) { throw "$patchSrc 缺 voice_fx.json（云端会丢变调/回声）" }
    Invoke-Remote "sh -c 'for p in $RemoteRoot/patches/*.json; do [ -d `"`$p`" ] && rm -rf `"`$p`"; done; true'"
    & scp @SSH_OPTS $files.FullName "${target}:$RemoteRoot/patches/"
    if ($LASTEXITCODE -ne 0) { throw "scp patches 失败" }
    Invoke-Remote "dos2unix $RemoteRoot/patches/*.py $RemoteRoot/patches/*.json >/dev/null 2>&1 || true"
    Write-Host ("      已推：" + (($files.Name | Sort-Object) -join ", "))
}
if ($What -in @("models", "all")) {
    $vosk = Join-Path $SRC "models\vosk-model-small-es-0.42"
    if (Test-Path $vosk) {
        Write-Host "[1/3] 推离线西语模型（46MB，慢）"
        & scp @SSH_OPTS -r $vosk "${target}:$RemoteRoot/models/"
        if ($LASTEXITCODE -ne 0) { throw "scp Vosk 模型失败" }
    } else {
        Write-Host "[1/3] 本地没有 Vosk 模型，跳过"
    }
}

# 2) 属主
Invoke-Remote "chown -R 1000:1000 $RemoteRoot/data $RemoteRoot/patches $RemoteRoot/models 2>/dev/null || true"

# 3) 重启
if (-not $NoRestart) {
    Write-Host "[3/3] 重启语音服务（改配置/补丁后必须）"
    Invoke-Remote "cd $RemoteRoot && docker compose -f docker-compose.full.yml restart xiaozhi-esp32-server"
    Write-Host "完成。若改的是智控台里的模型/音色行，记得清缓存（用服务器上的脚本，避免口令外传）："
    Write-Host "  ssh $target `"bash $RemoteRoot/deploy/update.sh cache`""
} else {
    Write-Host "[3/3] -NoRestart：已上传，未重启"
}
