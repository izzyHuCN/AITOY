# Phase 3：把云端的「设备该连哪儿」改成公网地址 + 清缓存 + 重启 + 验证
#
#     powershell -File C:\AITOY\deploy\set-cloud-address.ps1 -Server 1.2.3.4
#     ... -User ubuntu -KeyPath C:\AITOY\deploy\keys\aitoy_cloud
#     ... -NoRestart      只改不重启（少见）
#     ... -SkipVerify     跳过最后的 HTTP 验证
#
# 改的是 sys_params 三行（等价于智控台【参数管理】里手改，但可脚本化、有证据）：
#     server.websocket  ws://<IP>:8000/xiaozhi/v1/      （设备对话通道）
#     server.ota        http://<IP>:8002/xiaozhi/ota/   （设备签到/取地址，漏了设备会报「缺少 ota 地址」）
#     server.fronted_url http://<IP>:8002               （控制台显示用）
#
# 为什么不用 .config.yaml：那两个地址是智控台**数据库**里的系统参数，改文件没用（交接文档 §3.2）。
# 改完必须清 Redis（server:config / sys:params）并重启，否则接口仍返回旧地址（§4 坑 29）。

param(
    [Parameter(Mandatory=$true)][string]$Server,
    [string]$User = "",
    [string]$KeyPath = "C:\AITOY\deploy\keys\aitoy_cloud",
    [string]$RemoteRoot = "/opt/xiaozhi",
    # ⚠ 这是**旧测试板**的 MAC，仅作示例（本脚本只拿它发一次 OTA 探测请求）。
    #   真机请显式传 -DeviceId；当前板子的 MAC：tools\find-board-mac.ps1
    [string]$DeviceId = "d0:cf:13:31:64:4c",
    [switch]$NoRestart,
    [switch]$SkipVerify
)

$ErrorActionPreference = "Stop"
if (-not (Test-Path $KeyPath)) { throw "找不到私钥 $KeyPath" }
$SSH_OPTS = @("-i", $KeyPath, "-o", "StrictHostKeyChecking=accept-new", "-o", "ConnectTimeout=15")

function Invoke-Remote([string]$cmd) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    & ssh @SSH_OPTS $target $cmd
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($code -ne 0) { throw "远端命令失败（exit $code）: $cmd" }
}

function Invoke-RemoteCapture([string]$cmd) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $out = & ssh @SSH_OPTS $target $cmd 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($code -ne 0) { throw "远端命令失败（exit $code）: $cmd`n$($out -join "`n")" }
    return ($out -join "`n")
}

# ---- 0) 登录
$candidates = if ($User -ne "") { @($User) } else { @("ubuntu", "root", "lighthouse", "deploy", "debian", "centos") }
$target = $null
foreach ($c in $candidates) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $probe = & ssh @SSH_OPTS "$c@$Server" "echo AITOY-OK" 2>&1
    $ErrorActionPreference = $prev
    if (($probe -join "`n") -match "AITOY-OK") { $target = "$c@$Server"; $User = $c; break }
}
if (-not $target) { throw "SSH 连不上 $Server（试过：$($candidates -join '/')）" }
$SUDO = if ($User -eq "root") { "" } else { "sudo " }
Write-Host "登录用户 = $User"

# ---- 1) 生成 SQL（全 ASCII，避免经控制台传递时损坏）
$ws  = "ws://${Server}:8000/xiaozhi/v1/"
$ota = "http://${Server}:8002/xiaozhi/ota/"
$fe  = "http://${Server}:8002"
$sql = @"
USE xiaozhi_esp32_server;
UPDATE sys_params SET param_value='$ws'  WHERE param_code='server.websocket';
SELECT ROW_COUNT() AS ws_rows;
UPDATE sys_params SET param_value='$ota' WHERE param_code='server.ota';
SELECT ROW_COUNT() AS ota_rows;
UPDATE sys_params SET param_value='$fe'  WHERE param_code='server.fronted_url';
SELECT ROW_COUNT() AS fe_rows;
SELECT param_code, param_value FROM sys_params WHERE param_code IN ('server.websocket','server.ota','server.fronted_url') ORDER BY param_code;
"@
$sqlFile = Join-Path $env:TEMP "aitoy-cloud-address.sql"
[System.IO.File]::WriteAllText($sqlFile, ($sql -replace "`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))

Write-Host "[1/4] 上传并执行 SQL..."
& scp @SSH_OPTS $sqlFile "${target}:/tmp/aitoy-cloud-address.sql"
if ($LASTEXITCODE -ne 0) { throw "scp SQL 失败" }
$run = 'cat /tmp/aitoy-cloud-address.sql | ' + $SUDO + 'docker exec -i xiaozhi-esp32-server-db sh -c ''mysql -uroot -p"$MYSQL_ROOT_PASSWORD" --default-character-set=utf8mb4 -N -B'''
$out = Invoke-RemoteCapture $run
Invoke-Remote "rm -f /tmp/aitoy-cloud-address.sql" 
Write-Host $out

# 行数校验：三行都必须被改到（改 0 行说明参数名不对）
$rows = [regex]::Matches($out, "(?m)^(\d+)$") | ForEach-Object { [int]$_.Groups[1].Value }
if ($rows.Count -lt 3 -or ($rows | Where-Object { $_ -eq 0 })) {
    throw "有 UPDATE 影响 0 行（返回：$($rows -join ',')）：参数名或库结构变了，别继续"
}
if ($out -notmatch [regex]::Escape($ws) -or $out -notmatch [regex]::Escape($ota)) {
    throw "回读的地址不是公网地址：$out"
}
Write-Host "[OK] sys_params 三行已改并回读一致"

# ---- 2) 清缓存（改 MySQL 后接口仍返回旧值的坑）
Write-Host "[2/4] 清 Redis 缓存..."
Invoke-Remote "bash $RemoteRoot/deploy/update.sh cache"

# ---- 3) 重启（语音服务 + 智控台）
if (-not $NoRestart) {
    Write-Host "[3/4] 重启容器..."
    Invoke-Remote "bash $RemoteRoot/deploy/update.sh all"
} else {
    Write-Host "[3/4] -NoRestart：跳过重启（注意：不重启接口可能仍返回旧地址）"
}

# ---- 4) 验证：OTA 接口必须把公网地址下发给设备
if (-not $SkipVerify) {
    Write-Host "[4/4] 验证 OTA 接口（设备视角）..."
    Start-Sleep -Seconds 6
    $uri = "http://${Server}:8002/xiaozhi/ota/"
    try {
        $resp = Invoke-WebRequest -Uri $uri -Headers @{ "device-id" = $DeviceId } -UseBasicParsing -TimeoutSec 20
        $body = $resp.Content
    } catch {
        throw "OTA 接口请求失败（$uri）：$($_.Exception.Message)`n  检查：防火墙放行 8002、容器在跑、IP 正确"
    }
    Write-Host ("  HTTP " + $resp.StatusCode + "，返回前 400 字符：")
    Write-Host ("  " + ($body.Substring(0, [Math]::Min(400, $body.Length))))
    if ($body -notmatch [regex]::Escape("ws://${Server}:8000")) {
        throw "OTA 返回里没有公网 websocket 地址：设备会连到旧地址。检查 sys_params 106/107 与缓存"
    }
    Write-Host "[OK] OTA 已下发公网地址（ws://${Server}:8000/...）"
} else {
    Write-Host "[4/4] -SkipVerify：跳过 HTTP 验证"
}

Write-Host ""
Write-Host "完成。下一步："
Write-Host "  - 固件侧：把 sdkconfig.console / sdkconfig.console-en 的 CONFIG_OTA_URL 改成 http://${Server}:8002/xiaozhi/ota/，重编重烧"
Write-Host "  - 烧完固件必须再烧一次资源包：C:\AITOY\flash-assets.bat <角色> <语言>"
