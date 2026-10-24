# rebind-watch.ps1 — 守着 USB，板子插上就自动认人设；结束时一次性写库 + 加白名单
# 用法:
#   ... -File C:\AITOY\tools\rebind-watch.ps1 -Minutes 40 -IdleMinutes 5
#   -DryRun 只识别不写库
param(
  [int]$Minutes = 40,
  [int]$IdleMinutes = 5,
  [int]$CaptureSeconds = 20,
  [switch]$DryRun,
  [string]$OutDir = "C:\AITOY\_dist\rebind-20261023",
  [string]$Key = "C:\Users\26922\.ssh\aitoy-expo-key.pem",
  [string]$Server = "ecs-user@8.138.210.26"
)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }

$sizeMap = Get-Content 'C:\AITOY\_tmp\boot_size_map.json' -Raw -Encoding UTF8 | ConvertFrom-Json
$wakeMap = Get-Content 'C:\AITOY\_tmp\wake_map.json' -Raw -Encoding UTF8 | ConvertFrom-Json
$bySize = @{}
foreach ($r in $sizeMap) { $k=[string]$r.size; if(-not $bySize.ContainsKey($k)){$bySize[$k]=@()}; $bySize[$k]+=$r }

function Get-EspBoards {
  $list=@()
  foreach ($d in (Get-PnpDevice -Class Ports -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -match 'VID_303A' })) {
    $com = if ($d.FriendlyName -match '(COM\d+)') { $matches[1] } else { $null }
    if (-not $com) { continue }
    $mac=''
    try {
      $p=(Get-PnpDeviceProperty -InstanceId $d.InstanceId -KeyName 'DEVPKEY_Device_Parent' -ErrorAction Stop).Data
      if ($p -match 'VID_303A&PID_1001\\([0-9A-Fa-f:]{17})') { $mac=$matches[1].ToLower() }
    } catch {}
    if ($mac) { $list += [pscustomobject]@{ Com=$com; Mac=$mac } }
  }
  $seen=@{}; $out=@()
  foreach ($x in $list) { if (-not $seen.ContainsKey($x.Mac)) { $seen[$x.Mac]=1; $out += $x } }
  $out
}

function Capture-Boot([string]$Com,[int]$Seconds) {
  $sp = New-Object System.IO.Ports.SerialPort $Com,115200,'None',8,'One'
  $sp.ReadTimeout=300; $sp.DtrEnable=$false
  try { $sp.Open() } catch { return $null }
  Start-Sleep -Milliseconds 150
  $sp.RtsEnable=$true; Start-Sleep -Milliseconds 120; $sp.RtsEnable=$false
  $sb=New-Object System.Text.StringBuilder
  $deadline=(Get-Date).AddSeconds($Seconds)
  while((Get-Date) -lt $deadline){ try{ $l=$sp.ReadLine(); if($l){[void]$sb.AppendLine($l)} } catch { Start-Sleep -Milliseconds 40 } }
  $sp.Close()
  $sb.ToString()
}

function Identify([string]$txt) {
  $bootSize=$null
  if ($txt -match 'play boot\.ogg \((\d+) bytes\)') { $bootSize=[int]$matches[1] }
  $wake=''
  if ($txt -match 'Command:\s*([^,]+),') { $wake=$matches[1].Trim() }
  $role=''; $lang=''
  if ($bootSize -ne $null -and $bySize.ContainsKey([string]$bootSize)) {
    $cand=$bySize[[string]$bootSize]
    if ($cand.Count -eq 1) { $role=$cand[0].role; $lang=$cand[0].lang }
    else {
      foreach ($c in $cand) {
        $k=$c.role+'|'+$c.lang
        $w=$null
        if ($wakeMap.PSObject.Properties.Name -contains $k) { $w=$wakeMap.$k.wake }
        if ($w -and $wake -and ($wake -ieq $w)) { $role=$c.role; $lang=$c.lang; break }
      }
      if (-not $role) { $role=$cand[0].role; $lang=$cand[0].lang }
    }
  }
  [pscustomobject]@{ boot=$bootSize; wake=$wake; role=$role; lang=$lang }
}

Write-Host "=== 守候中：请逐块插板（每个口约 20 秒）。Ctrl+C 结束并写库 ==="
$processed = @{}
$results = @()
$start = Get-Date
$lastNew = Get-Date

while ($true) {
  if ((Get-Date) -gt $start.AddMinutes($Minutes)) { Write-Host "到达 -Minutes 上限，结束守候"; break }
  if ((Get-Date) -gt $lastNew.AddMinutes($IdleMinutes) -and $results.Count -gt 0) { Write-Host "已 $IdleMinutes 分钟没有新板，结束守候"; break }
  $boards = Get-EspBoards
  foreach ($b in $boards) {
    if ($processed.ContainsKey($b.Mac)) { continue }
    $processed[$b.Mac] = 1
    Write-Host ""
    Write-Host ("[{0}] 新板 {1} MAC={2}，抓日志…" -f (Get-Date -Format 'HH:mm:ss'), $b.Com, $b.Mac) -ForegroundColor Cyan
    $txt = Capture-Boot -Com $b.Com -Seconds $CaptureSeconds
    if (-not $txt) { Write-Host "  打不开口，跳过" -ForegroundColor Red; continue }
    $logPath = Join-Path $OutDir ("boot-" + ($b.Mac -replace ':','') + "-" + (Get-Date -Format 'HHmmss') + ".log")
    [System.IO.File]::WriteAllText($logPath, $txt, (New-Object System.Text.UTF8Encoding($false)))
    $id = Identify $txt
    $ip=''; if ($txt -match 'Got IP:\s*([0-9\.]+)') { $ip=$matches[1] }
    $ws = ($txt -match 'WS: Session ID')
    $agent = if ($id.role) { "ag_{0}_{1}" -f $id.role,$id.lang } else { '' }
    if ($id.role) { Write-Host ("  -> {0}/{1}  => {2}   ip={3} ws={4}" -f $id.role,$id.lang,$agent,$ip,$ws) -ForegroundColor Green }
    else { Write-Host ("  -> 认不出（boot.ogg={0} wake='{1}'）" -f $id.boot,$id.wake) -ForegroundColor Yellow }
    $results += [pscustomobject]@{ com=$b.Com; mac=$b.Mac; boot_ogg=$id.boot; wake=$id.wake; role=$id.role; lang=$id.lang; agent=$agent; ip=$ip; ws=$ws; at=(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') }
    $lastNew = Get-Date
    $results | Export-Csv (Join-Path $OutDir 'rebind-log.csv') -NoTypeInformation -Encoding UTF8
  }
  Start-Sleep -Seconds 3
}

Write-Host ""
Write-Host ("共识别 {0} 块" -f $results.Count)
$results | Format-Table mac,role,lang,agent,ip,ws -AutoSize
$results | Export-Csv (Join-Path $OutDir 'rebind-log.csv') -NoTypeInformation -Encoding UTF8

if ($DryRun) { Write-Host "DryRun：未写库"; return }
$ok = $results | Where-Object { $_.agent }
if (-not $ok) { Write-Host "没有可绑定项"; return }

$sql = New-Object System.Text.StringBuilder
foreach ($r in $ok) {
  $dev='dev_'+($r.mac -replace ':','')
  [void]$sql.AppendLine("INSERT INTO ai_device (id,user_id,mac_address,last_connected_at,auto_update,board,alias,agent_id,app_version,sort,creator,create_date,updater,update_date) VALUES ('$dev',2102406302298660866,'$($r.mac)',NULL,0,'esp-spot','rebind-$($r.role)-$($r.lang)','$($r.agent)','2.0.5',0,2102406302298660866,NOW(),2102406302298660866,NOW()) ON DUPLICATE KEY UPDATE agent_id=VALUES(agent_id), alias=VALUES(alias), update_date=NOW();")
}
$sqlPath = Join-Path $OutDir 'bind.sql'
[System.IO.File]::WriteAllText($sqlPath,$sql.ToString(),(New-Object System.Text.UTF8Encoding($false)))
& scp -o BatchMode=yes -i $Key $sqlPath "${Server}:/tmp/rebind_bind.sql" | Out-Null
& ssh -o BatchMode=yes -i $Key $Server "sudo -n docker exec -i xiaozhi-esp32-server-db sh -c 'MYSQL_PWD=`$MYSQL_ROOT_PASSWORD exec mysql -uroot --default-character-set=utf8mb4 xiaozhi_esp32_server' < /tmp/rebind_bind.sql && echo SQL_OK" 2>&1 | Select-Object -Last 2

$macs = ($ok | ForEach-Object { $_.mac }) -join ','
$wl = @(
 '#!/bin/bash','set -e',
 ('NEW="' + $macs + '"'),
 'F=/opt/xiaozhi/docker-compose.cloud.yml',
 'sudo -n cp "$F" "$F.bak-rebind-$(date +%H%M%S)"',
 'sudo -n python3 - "$F" "$NEW" <<"PY"',
 'import io,re,sys',
 'p,new=sys.argv[1],sys.argv[2]',
 's=io.open(p,encoding="utf-8").read()',
 'm=re.search(r"AITOY_TARGET_MACS:-(.*?)\}", s)',
 'assert m, "AITOY_TARGET_MACS not found"',
 'have=[x.strip().lower() for x in m.group(1).split(",") if x.strip()]',
 'for x in new.split(","):',
 '    if x.lower() not in have: have.append(x.lower())',
 's=s[:m.start(1)]+",".join(have)+s[m.end(1):]',
 'io.open(p,"w",encoding="utf-8").write(s)',
 'print("WHITELIST_COUNT", len(have))',
 'PY',
 'cd /opt/xiaozhi && sudo -n docker compose -f "$F" up -d --no-deps --force-recreate',
 'sleep 6',
 'sudo -n docker ps --filter name=xiaozhi-esp32-server --format "{{.Names}} {{.Status}}"'
)
$wlPath = Join-Path $OutDir 'add_wl.sh'
[System.IO.File]::WriteAllText($wlPath, (($wl -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
& scp -o BatchMode=yes -i $Key $wlPath "${Server}:/tmp/rebind_wl.sh" | Out-Null
& ssh -o BatchMode=yes -i $Key $Server 'bash /tmp/rebind_wl.sh' 2>&1 | Select-Object -Last 3

Write-Host ""
Write-Host "=== 回读 ==="
$sel = ($ok | ForEach-Object { "SELECT mac_address, agent_id FROM ai_device WHERE mac_address='" + $_.mac + "';" }) -join " "
& ssh -o BatchMode=yes -i $Key $Server "sudo -n docker exec xiaozhi-esp32-server-db sh -c 'MYSQL_PWD=`$MYSQL_ROOT_PASSWORD exec mysql -uroot -N -B xiaozhi_esp32_server -e \"$sel\"'" 2>&1
