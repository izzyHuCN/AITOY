# ===================================================================
#  本机 / 云端 双模路由（供 sweep_variants / prep-group / apply-voice-matrix 共用）
#
#  约定：不传 -Server → 走本机 Docker（与以前完全一样，零回归）
#        传了 -Server → 走 SSH + 远端 Docker（云服务器）
#
#  主机名/容器名两边一致，所以上层脚本只换"执行通道"，不改逻辑。
#  口令不从脚本字面量取：MySQL 用容器内的 $MYSQL_ROOT_PASSWORD，Redis 用编排文件里的
#  requirepass（云端走服务器自带的 deploy/update.sh cache）。
# ===================================================================

$script:AitoyDb = "xiaozhi-esp32-server-db"
$script:AitoyRedis = "xiaozhi-esp32-server-redis"
$script:AitoyServer = "xiaozhi-esp32-server"
$script:AitoyWeb = "xiaozhi-esp32-server-web"
$script:AitoyLocalCompose = "C:\AITOY\xiaozhi-server\docker-compose.full.yml"

function New-AitoyTarget {
    param(
        [string]$Server = "",
        [string]$User = "",
        [string]$KeyPath = "",
        [string]$RemoteRoot = "/opt/xiaozhi"
    )
    $t = [ordered]@{
        Mode = "local"; Label = "local"; Server = ""; User = ""; KeyPath = ""; RemoteRoot = $RemoteRoot
        Target = ""; Sudo = ""; SshOpts = @()
        Db = $script:AitoyDb; Redis = $script:AitoyRedis; Server1 = $script:AitoyServer; Web = $script:AitoyWeb
    }
    if ([string]::IsNullOrWhiteSpace($Server)) { return [pscustomobject]$t }

    if ([string]::IsNullOrWhiteSpace($KeyPath) -and (Test-Path "C:\AITOY\deploy\keys\aitoy_cloud")) {
        $KeyPath = "C:\AITOY\deploy\keys\aitoy_cloud"
    }
    $sshOpts = @("-o", "StrictHostKeyChecking=accept-new", "-o", "ConnectTimeout=15")
    if ($KeyPath -ne "") { $sshOpts += @("-i", $KeyPath) }

    $candidates = if ($User -ne "") { @($User) } else { @("ubuntu", "root", "lighthouse", "deploy", "debian", "centos") }
    $login = $null
    foreach ($c in $candidates) {
        $prev = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        $probe = & ssh @sshOpts "$c@$Server" "echo AITOY-OK" 2>&1
        $ErrorActionPreference = $prev
        if (($probe -join "`n") -match "AITOY-OK") { $login = $c; break }
    }
    if (-not $login) {
        throw "SSH 连不上 $Server（试过：$($candidates -join '/')）：检查实例是否开机、公钥是否绑定、防火墙 22、IP 是否正确"
    }
    $t.Mode = "cloud"; $t.Label = $Server; $t.Server = $Server; $t.User = $login
    $t.KeyPath = $KeyPath; $t.Target = "$login@$Server"; $t.SshOpts = $sshOpts
    $t.Sudo = if ($login -eq "root") { "" } else { "sudo " }
    return [pscustomobject]$t
}

function Test-AitoyTarget {
    param($T)
    if ($T.Mode -eq "local") {
        $names = & docker ps --filter "name=xiaozhi-esp32-server" --format "{{.Names}}" 2>$null
        Write-Host ("[目标] 本机 Docker：运行中容器 " + (@($names).Count) + " 个（应为 4）")
        return
    }
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $out = & ssh @($T.SshOpts) $T.Target "$($T.Sudo)docker ps --filter name=xiaozhi-esp32-server --format '{{.Names}}'" 2>&1
    $ErrorActionPreference = $prev
    $n = @($out | Where-Object { "$_" -match "xiaozhi" }).Count
    Write-Host ("[目标] 云端 $($T.Server)（登录 $($T.User)）：运行中容器 $n 个（应为 4）")
    if ($n -lt 1) { throw "云端一个容器都没跑：先 bash $($T.RemoteRoot)/deploy/02-deploy-stack.sh" }
}

# MySQL：SQL 走 stdin（彻底避开引号地狱），口令从容器环境变量取。
# ⚠️ 必须带 --default-character-set=utf8mb4：漏了的话 mysql 客户端按 latin1 输出，
#    中文 agent_name 读回来全是 '?'（与交接文档坑 1 同一类事故，已实测踩到）。
function Invoke-AitoyMysql {
    param($T, [string]$Sql)
    $inner = 'sh -c ''mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -N -B --default-character-set=utf8mb4'''
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        if ($T.Mode -eq "local") {
            $out = $Sql | & docker exec -i $T.Db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -N -B --default-character-set=utf8mb4' 2>$null
        } else {
            $out = $Sql | & ssh @($T.SshOpts) $T.Target "$($T.Sudo)docker exec -i $($T.Db) $inner" 2>$null
        }
    } finally {
        $ErrorActionPreference = $prev
    }
    return @($out)
}

# 清缓存：本机直接删（口令从编排文件读）；云端用服务器自带的 update.sh cache
function Clear-AitoyCache {
    param($T)
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        if ($T.Mode -eq "local") {
            $pw = ""
            if (Test-Path $script:AitoyLocalCompose) {
                $m = [regex]::Match([System.IO.File]::ReadAllText($script:AitoyLocalCompose), "requirepass\s+(\S+)")
                if ($m.Success) { $pw = $m.Groups[1].Value }
            }
            if ($pw -eq "") { Write-Warning "读不到本机 Redis 口令，跳过清缓存"; return }
            & docker exec $T.Redis redis-cli -a $pw --no-auth-warning DEL server:config sys:params 2>$null | Out-Null
            foreach ($pat in @("model:data:*", "timbre:details:*")) {
                $keys = & docker exec $T.Redis redis-cli -a $pw --no-auth-warning KEYS $pat 2>$null
                foreach ($k in @($keys)) {
                    if ("$k".Trim() -ne "") { & docker exec $T.Redis redis-cli -a $pw --no-auth-warning DEL "$k" 2>$null | Out-Null }
                }
            }
        } else {
            & ssh @($T.SshOpts) $T.Target "$($T.Sudo)bash $($T.RemoteRoot)/deploy/update.sh cache" 2>$null | Out-Null
        }
    } finally {
        $ErrorActionPreference = $prev
    }
}

# 容器日志：$Since 传 docker 认的时长串（如 "12s"）
function Get-AitoyLogs {
    param($T, [string]$Container, [string]$Since = "90s")
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        if ($T.Mode -eq "local") {
            $out = & docker logs --since $Since $Container 2>&1
        } else {
            $out = & ssh @($T.SshOpts) $T.Target "$($T.Sudo)docker logs --since $Since $Container 2>&1" 2>&1
        }
    } finally {
        $ErrorActionPreference = $prev
    }
    return (@($out) -join "`n")
}

function Restart-AitoyServices {
    param($T)
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        if ($T.Mode -eq "local") {
            & docker restart $T.Web 2>$null | Out-Null
            & docker restart $T.Server1 2>$null | Out-Null
        } else {
            & ssh @($T.SshOpts) $T.Target "$($T.Sudo)bash $($T.RemoteRoot)/deploy/update.sh all" 2>$null | Out-Null
        }
    } finally {
        $ErrorActionPreference = $prev
    }
}
