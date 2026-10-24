# rebind-each.ps1 — 逐块换绑：插上一块 → 认人设 → 立刻写库 + 加白名单 → 回读
# 用法: ... -File C:\AITOY\tools\rebind-each.ps1 -IdleMinutes 15 -CaptureSeconds 20
param(
  [int]$IdleMinutes = 15,
  [int]$CaptureSeconds = 20,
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
foreach ($r in $sizeMap) { $k=[string]$r.size; if(-not($bySize.ContainsKey($k))){$bySize[$k]=@()}; $bySize[$k]+=$r }

function Get-EspBoards {
  $out=@(); $seen=@{}
  foreach ($d in (Get-PnpDevice -Class Ports -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -match 'VID_303A' })) {
    $com = if ($d.FriendlyName -match '(COM\d+)') { $matches[1] } else { $null }
    if (-not $com) { continue }
    $mac=''
    try { $p=(Get-PnpDeviceProperty -InstanceId $d.InstanceId -KeyName 'DEVPKEY_Device_Parent' -ErrorAction Stop).Data
          if ($p -match 'VID_303A&PID_1001\\([0-9A-Fa-f:]{17})') { $mac=$matches[1].ToLower() } } catch {}
    if ($mac -and -not $seen.ContainsKey($mac)) { $seen[$mac]=1; $out += [pscustomobject]@{ Com=$com; Mac=$mac } }
  }
  $out
}

function Capture-Boot([string]$Com,[int]$Seconds) {
  $sp = New-Object System.IO.Ports.SerialPort $Com,115200,'None',8,'One'
  $sp.ReadTimeout=300; $sp.DtrEnable=$false
  try { $sp.Open() } catch { return $null }
  Start-Sleep -Milliseconds 150
  $sp.RtsEnable=$true; Start-Sleep -Milliseconds 120; $sp.RtsEnable=$false
  $sb=New-Object System.Text.StringBuilder
  $dl=(Get-Date).AddSeconds($Seconds)
  while((Get-Date) -lt $dl){ try{ $l=$sp.ReadLine(); if($l){[void]$sb.AppendLine($l)} } catch { Start-Sleep -Milliseconds 40 } }
  $sp.Close(); $sb.ToString()
}

function Identify([string]$txt) {
  $b=$null; if ($txt -match 'play boot\.ogg \((\d+) bytes\)') { $b=[int]$matches[1] }
  $w='';  if ($txt -match 'Command:\s*([^,]+),') { $w=$matches[1].Trim() }
  $role=''; $lang=''
  if ($b -ne $null -and $bySize.ContainsKey([string]$b)) {
    $cand=$bySize[[string]$b]
    if ($cand.Count -eq 1) { $role=$cand[0].role; $lang=$cand[0].lang }
    else {
      foreach ($c in $cand) {
        $k=$c.role+'|'+$c.lang; $ww=$null
        if ($wakeMap.PSObject.Properties.Name -contains $k) { $ww=$wakeMap.$k.wake }
        if ($ww -and $w -and ($w -ieq $ww)) { $role=$c.role; $lang=$c.lang; break }
      }
      if (-not $role) { $role=$cand[0].role; $lang=$cand[0].lang }
    }
  }
  [pscustomobject]@{ boot=$b; wake=$w; role=$role; lang=$lang }
}

function Invoke-Bind([string]$Mac, [string]$Agent, [string]$Alias) {
  $dev='dev_'+($Mac -replace ':','')
  $sql="INSERT INTO ai_device (id,user_id,mac_address,last_connected_at,auto_update,board,alias,agent_id,app_version,sort,creator,create_date,updater,update_date) VALUES ('$dev',2102406302298660866,'$Mac',NULL,0,'esp-spot','$Alias','$Agent','2.0.5',0,2102406302298660866,NOW(),2102406302298660866,NOW()) ON DUPLICATE KEY UPDATE agent_id=VALUES(agent_id), alias=VALUES(alias), update_date=NOW(); SELECT mac_address, agent_id FROM ai_device WHERE mac_address='$Mac';"
  $p=Join-Path $OutDir 'one.sql'
  [System.IO.File]::WriteAllText($p,$sql,(New-Object System.Text.UTF8Encoding($false)))
  & scp -o BatchMode=yes -i $Key $p "${Server}:/tmp/rebind_one.sql" | Out-Null
  & ssh -o BatchMode=yes -i $Key $Server "sudo -n docker exec -i xiaozhi-esp32-server-db sh -c 'MYSQL_PWD=`$MYSQL_ROOT_PASSWORD exec mysql -uroot -N -B xiaozhi_esp32_server' < /tmp/rebind_one.sql" 2>&1
}

function Invoke-Whitelist([string]$Mac) {
  $wl=@(
   '#!/bin/bash','set -e',
   ('NEW="' + $Mac + '"'),
   'F=/opt/xiaozhi/docker-compose.cloud.yml',
   'sudo -n python3 - "$F" "$NEW" <<"PY"',
   'import io,re,sys',
   'p,new=sys.argv[1],sys.argv[2]',
   's=io.open(p,encoding="utf-8").read()',
   'm=re.search(r"AITOY_TARGET_MACS:-(.*?)\}", s)',
   'have=[x.strip().lower() for x in m.group(1).split(",") if x.strip()]',
   'if new.lower() not in have: have.append(new.lower())',
   's=s[:m.start(1)]+",".join(have)+s[m.end(1):]',
   'io.open(p,"w",encoding="utf-8").write(s)',
   'print("WL", len(have))',
   'PY',
   'cd /opt/xiaozhi && sudo -n docker compose -f "$F" up -d --no-deps --force-recreate >/dev/null 2>&1',
   'sleep 7',
   'sudo -n docker ps --filter name=xiaozhi-esp32-server --format "{{.Names}} {{.Status}}"'
  )
  $p=Join-Path $OutDir 'one_wl.sh'
  [System.IO.File]::WriteAllText($p, (($wl -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
  & scp -o BatchMode=yes -i $Key $p "${Server}:/tmp/rebind_one_wl.sh" | Out-Null
  & ssh -o BatchMode=yes -i $Key $Server 'bash /tmp/rebind_one_wl.sh' 2>&1 | Select-Object -Last 2
}

Write-Host "=== 逐块换绑模式：插一块处理一块，空闲 $IdleMinutes 分钟自动结束 ==="
$done=@{}; $rows=@(); $lastNew=Get-Date
while ($true) {
  if ($rows.Count -gt 0 -and (Get-Date) -gt $lastNew.AddMinutes($IdleMinutes)) { break }
  $found=$false
  foreach ($b in (Get-EspBoards)) {
    if ($done.ContainsKey($b.Mac)) { continue }
    $found=$true
    Write-Host ""
    Write-Host ("[{0}] {1} {2} — 读日志…" -f (Get-Date -Format 'HH:mm:ss'), $b.Com, $b.Mac) -ForegroundColor Cyan
    $txt = Capture-Boot -Com $b.Com -Seconds $CaptureSeconds
    if (-not $txt) { Write-Host "  打不开口，10 秒后重试" -ForegroundColor Red; Start-Sleep -Seconds 10; continue }
    [System.IO.File]::WriteAllText((Join-Path $OutDir ("boot-" + ($b.Mac -replace ':','') + ".log")), $txt, (New-Object System.Text.UTF8Encoding($false)))
    $id = Identify $txt
    $ip=''; if ($txt -match 'Got IP:\s*([0-9\.]+)') { $ip=$matches[1] }
    if (-not $id.role) {
      Write-Host ("  认不出（boot.ogg={0} wake='{1}'），跳过" -f $id.boot,$id.wake) -ForegroundColor Yellow
      $done[$b.Mac]=1; continue
    }
    $agent="ag_{0}_{1}" -f $id.role,$id.lang
    $alias="rebind-$($id.role)-$($id.lang)"
    Write-Host ("  人设 {0}/{1} -> {2}  ip={3}" -f $id.role,$id.lang,$agent,$ip) -ForegroundColor Green
    $rb = Invoke-Bind -Mac $b.Mac -Agent $agent -Alias $alias
    Write-Host ("  库: " + ($rb -join ' | '))
    $wlv = Invoke-Whitelist -Mac $b.Mac
    Write-Host ("  白名单: " + ($wlv -join ' | '))
    $done[$b.Mac]=1; $lastNew=Get-Date
    $rows += [pscustomobject]@{ at=(Get-Date -Format 'yyyy-MM-dd HH:mm:ss'); mac=$b.Mac; role=$id.role; lang=$id.lang; agent=$agent; ip=$ip }
    $rows | Export-Csv (Join-Path $OutDir 'rebind-log.csv') -NoTypeInformation -Encoding UTF8
  }
  if (-not $found) { Start-Sleep -Seconds 4 }
}
Write-Host ""
Write-Host ("=== 结束，共换绑 {0} 块 ===" -f $rows.Count)
$rows | Format-Table mac,role,lang,agent,ip -AutoSize
