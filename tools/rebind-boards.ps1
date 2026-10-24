# rebind-boards.ps1 — 批量换绑：不烧录，只读启动日志认人设，再写 ai_device + 白名单
# 用法:
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\rebind-boards.ps1 -Scan
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\rebind-boards.ps1 -Apply
#   -Scan  只识别并显示将要绑定的 agent（零写入）
#   -Apply 实际写库 + 加白名单（最后统一重建容器一次）
param(
  [switch]$Scan,
  [switch]$Apply,
  [int]$CaptureSeconds = 22,
  [string]$OutDir = "C:\AITOY\_dist\rebind-20261023",
  [string]$Key = "C:\Users\26922\.ssh\aitoy-expo-key.pem",
  [string]$Server = "ecs-user@8.138.210.26"
)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

function Get-EspBoards {
  $list = @()
  $devs = Get-PnpDevice -Class Ports -PresentOnly -ErrorAction SilentlyContinue |
          Where-Object { $_.InstanceId -match 'VID_303A' }
  foreach ($d in $devs) {
    $com = if ($d.FriendlyName -match '(COM\d+)') { $matches[1] } else { $null }
    if (-not $com) { continue }
    $mac = ''
    try {
      $p = (Get-PnpDeviceProperty -InstanceId $d.InstanceId -KeyName 'DEVPKEY_Device_Parent' -ErrorAction Stop).Data
      if ($p -match 'VID_303A&PID_1001\\([0-9A-Fa-f:]{17})') { $mac = $matches[1] }
    } catch {}
    $list += [pscustomobject]@{ Com = $com; Mac = $mac.ToLower() }
  }
  $list | Sort-Object Com -Unique
}

function Capture-Boot([string]$Com, [int]$Seconds) {
  $sp = New-Object System.IO.Ports.SerialPort $Com,115200,'None',8,'One'
  $sp.ReadTimeout = 300
  $sp.DtrEnable = $false
  try { $sp.Open() } catch { return @{ Ok = $false; Text = ''; Why = "open failed: $($_.Exception.Message)" } }
  Start-Sleep -Milliseconds 150
  $sp.RtsEnable = $true; Start-Sleep -Milliseconds 120; $sp.RtsEnable = $false
  $sb = New-Object System.Text.StringBuilder
  $deadline = (Get-Date).AddSeconds($Seconds)
  while ((Get-Date) -lt $deadline) {
    try { $l = $sp.ReadLine(); if ($l) { [void]$sb.AppendLine($l) } } catch { Start-Sleep -Milliseconds 40 }
  }
  $sp.Close()
  return @{ Ok = $true; Text = $sb.ToString(); Why = '' }
}

# ---- 指纹表：boot.ogg 字节数 -> 角色 ----
$mapPath = 'C:\AITOY\_tmp\boot_size_map.json'
if (-not (Test-Path $mapPath)) { throw "缺少指纹表 $mapPath（先跑生成脚本）" }
$sizeMap = Get-Content $mapPath -Raw -Encoding UTF8 | ConvertFrom-Json
$bySize = @{}
foreach ($r in $sizeMap) {
  $k = [string]$r.size
  if (-not $bySize.ContainsKey($k)) { $bySize[$k] = @() }
  $bySize[$k] += $r
}

if (-not $Scan -and -not $Apply) { $Scan = $true }
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }

Write-Host "=== 逐板识别（$($(if($Apply){'APPLY'}else{'SCAN'}))）==="
$boards = Get-EspBoards
if (-not $boards) { Write-Host "没有插着 ESP32-S3 板子"; return }
Write-Host ("发现 " + $boards.Count + " 个口")

$results = @()
foreach ($b in $boards) {
  Write-Host ""
  Write-Host ("--- {0}  MAC={1}" -f $b.Com, $(if($b.Mac){$b.Mac}else{'?'})) -ForegroundColor Cyan
  $cap = Capture-Boot -Com $b.Com -Seconds $CaptureSeconds
  if (-not $cap.Ok) { Write-Host ("  抓取失败：" + $cap.Why) -ForegroundColor Red; continue }
  $txt = $cap.Text
  $logPath = Join-Path $OutDir ("boot-" + ($b.Mac -replace ':','') + "-" + (Get-Date -Format 'HHmmss') + ".log")
  [System.IO.File]::WriteAllText($logPath, $txt, (New-Object System.Text.UTF8Encoding($false)))

  $bootSize = $null
  if ($txt -match 'play boot\.ogg \((\d+) bytes\)') { $bootSize = [int]$matches[1] }
  $wake = ''
  if ($txt -match 'Command:\s*([^,]+),') { $wake = $matches[1].Trim() }
  $ip = ''
  if ($txt -match 'Got IP:\s*([0-9\.]+)') { $ip = $matches[1] }
  $ws = ($txt -match 'WS: Session ID')
  $ssid = ''
  if ($txt -match 'wifi:connected with ([^,\r\n]+)') { $ssid = $matches[1].Trim() }

  $cand = @()
  if ($bootSize -ne $null -and $bySize.ContainsKey([string]$bootSize)) { $cand = $bySize[[string]$bootSize] }
  $role = ''; $lang = ''
  if ($cand.Count -eq 1) { $role = $cand[0].role; $lang = $cand[0].lang }
  elseif ($cand.Count -gt 1) {
    foreach ($c in $cand) {
      $wm = Get-Content 'C:\AITOY\_tmp\wake_map.json' -Raw -Encoding UTF8 | ConvertFrom-Json
      $k = $c.role + '|' + $c.lang
      if ($wm.$k -and $wm.$k.wake -and $wake -and ($wake -ieq $wm.$k.wake)) { $role = $c.role; $lang = $c.lang; break }
    }
    if (-not $role) { $role = $cand[0].role; $lang = $cand[0].lang }
  }
  $agent = if ($role) { "ag_{0}_{1}" -f $role, $lang } else { '' }

  Write-Host ("  boot.ogg={0}  wake='{1}'  ssid={2}  ip={3}  ws={4}" -f $bootSize,$wake,$ssid,$ip,$ws)
  if ($role) { Write-Host ("  -> 人设 {0} / {1}  => {2}" -f $role,$lang,$agent) -ForegroundColor Green }
  else { Write-Host "  -> 无法识别人设（boot.ogg 指纹不在表内）" -ForegroundColor Yellow }

  $results += [pscustomobject]@{
    com = $b.Com; mac = $b.Mac; boot_ogg = $bootSize; wake = $wake; lang = $lang
    role = $role; agent = $agent; ssid = $ssid; ip = $ip; ws = $ws; at = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
  }
}

$csv = Join-Path $OutDir 'rebind-log.csv'
$results | Export-Csv -Path $csv -NoTypeInformation -Encoding UTF8
Write-Host ""
Write-Host ("识别结果已存：{0}" -f $csv)

if (-not $Apply) {
  Write-Host "（Scan 模式，未写库/未改白名单；确认无误后加 -Apply）"
  return
}

# ---- 写库 + 白名单 ----
$ok = $results | Where-Object { $_.agent -and $_.mac }
if (-not $ok) { Write-Host "没有可绑定的行"; return }

$sql = New-Object System.Text.StringBuilder
foreach ($r in $ok) {
  $dev = 'dev_' + ($r.mac -replace ':','')
  [void]$sql.AppendLine("INSERT INTO ai_device (id,user_id,mac_address,last_connected_at,auto_update,board,alias,agent_id,app_version,sort,creator,create_date,updater,update_date) VALUES ('$dev',2102406302298660866,'$($r.mac)',NULL,0,'esp-spot','rebind-$($r.role)-$($r.lang)',  '$($r.agent)','2.0.5',0,2102406302298660866,NOW(),2102406302298660866,NOW()) ON DUPLICATE KEY UPDATE agent_id=VALUES(agent_id), alias=VALUES(alias), update_date=NOW();")
}
$sqlPath = Join-Path $OutDir 'bind.sql'
[System.IO.File]::WriteAllText($sqlPath, $sql.ToString(), (New-Object System.Text.UTF8Encoding($false)))
& scp -o BatchMode=yes -i $Key $sqlPath "${Server}:/tmp/rebind_bind.sql" | Out-Null
& ssh -o BatchMode=yes -i $Key $Server "sudo -n docker exec -i xiaozhi-esp32-server-db sh -c 'MYSQL_PWD=`$MYSQL_ROOT_PASSWORD exec mysql -uroot --default-character-set=utf8mb4 xiaozhi_esp32_server' < /tmp/rebind_bind.sql && echo SQL_OK" 2>&1 | Select-Object -Last 3

$macs = ($ok | ForEach-Object { $_.mac }) -join ','
$wl = @()
$wl += '#!/bin/bash'
$wl += 'set -e'
$wl += ('NEW="' + $macs + '"')
$wl += 'F=/opt/xiaozhi/docker-compose.cloud.yml'
$wl += 'sudo -n cp "$F" "$F.bak-rebind-$(date +%H%M%S)"'
$wl += 'sudo -n python3 - "$F" "$NEW" <<"PY"'
$wl += 'import io,os,re,sys'
$wl += 'p,new=sys.argv[1],sys.argv[2]'
$wl += 's=io.open(p,encoding="utf-8").read()'
$wl += 'm=re.search(r"AITOY_TARGET_MACS:-(.*?)\}", s)'
$wl += 'assert m, "AITOY_TARGET_MACS not found"'
$wl += 'cur=m.group(1)'
$wl += 'have=[x.strip().lower() for x in cur.split(",") if x.strip()]'
$wl += 'for x in new.split(","):'
$wl += '    if x.lower() not in have: have.append(x.lower())'
$wl += 's=s[:m.start(1)]+",".join(have)+s[m.end(1):]'
$wl += 'io.open(p,"w",encoding="utf-8").write(s)'
$wl += 'print("WHITELIST_COUNT", len(have))'
$wl += 'PY'
$wl += 'cd /opt/xiaozhi && sudo -n docker compose -f "$F" up -d --no-deps --force-recreate xiaozhi-esp32-server >/dev/null 2>&1 || sudo -n docker compose -f "$F" up -d --no-deps --force-recreate'
$wl += 'sleep 6'
$wl += 'sudo -n docker ps --filter name=xiaozhi-esp32-server --format "{{.Names}} {{.Status}}"'
$wlPath = Join-Path $OutDir 'add_wl.sh'
[System.IO.File]::WriteAllText($wlPath, (($wl -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
& scp -o BatchMode=yes -i $Key $wlPath "${Server}:/tmp/rebind_wl.sh" | Out-Null
& ssh -o BatchMode=yes -i $Key $Server 'bash /tmp/rebind_wl.sh' 2>&1 | Select-Object -Last 4

Write-Host ""
Write-Host "=== 换绑完成，回读结果 ==="
$sel = ($ok | ForEach-Object { "SELECT mac_address, agent_id, alias FROM ai_device WHERE mac_address='" + $_.mac + "';" }) -join " "
& ssh -o BatchMode=yes -i $Key $Server "sudo -n docker exec xiaozhi-esp32-server-db sh -c 'MYSQL_PWD=`$MYSQL_ROOT_PASSWORD exec mysql -uroot -N -B xiaozhi_esp32_server -e \"$sel\"'" 2>&1
