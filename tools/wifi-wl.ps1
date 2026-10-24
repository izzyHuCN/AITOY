# wifi-wl.ps1 — 板子换展会 WiFi + 确保云端白名单（不改固件/人设）
# 用法:
#   ... -File C:\AITOY\tools\wifi-wl.ps1              # 自动取当前插着的第一块
#   ... -File C:\AITOY\tools\wifi-wl.ps1 -Mac 68:ee:8f:5f:46:1c
param(
  [string]$Com = '',
  [string]$Mac = '',
  [string]$Nvs = 'C:\AITOY\_dist\nvs\nvs-lte2.bin',
  [string]$Ssid = 'REDACTED',
  [int]$CaptureSeconds = 30,
  [string]$OutDir = 'C:\AITOY\_dist\rebind-wifi-20261023',
  [string]$Key = 'C:\Users\26922\.ssh\aitoy-expo-key.pem',
  [string]$Server = 'ecs-user@8.138.210.26'
)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
$py = 'C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe'
$sizeMap = Get-Content 'C:\AITOY\_tmp\boot_size_map.json' -Raw -Encoding UTF8 | ConvertFrom-Json

function Get-OneBoard {
  foreach ($d in (Get-PnpDevice -Class Ports -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -match 'VID_303A' })) {
    $c = if ($d.FriendlyName -match '(COM\d+)') { $matches[1] } else { $null }
    if (-not $c) { continue }
    $m=''
    try { $p=(Get-PnpDeviceProperty -InstanceId $d.InstanceId -KeyName 'DEVPKEY_Device_Parent' -ErrorAction Stop).Data
          if ($p -match 'VID_303A&PID_1001\\([0-9A-Fa-f:]{17})') { $m=$matches[1].ToLower() } } catch {}
    if ($m) { return [pscustomobject]@{ Com=$c; Mac=$m } }
  }
  $null
}

if (-not $Com) {
  $b = Get-OneBoard
  if (-not $b) { Write-Host '没有检测到 ESP32-S3 板子' -ForegroundColor Red; exit 1 }
} else { $b = [pscustomobject]@{ Com=$Com; Mac=$Mac.ToLower() } }
Write-Host ("板子: {0}  {1}" -f $b.Com, $b.Mac) -ForegroundColor Cyan

# 1) 换 NVS
$r = & $py -m esptool --chip esp32s3 -p $b.Com -b 460800 --before default_reset --after hard_reset write_flash 0x9000 $Nvs 2>&1
if (($r -join "`n") -notmatch 'Hash of data verified') { Write-Host "NVS 写入失败：" -ForegroundColor Red; $r | Select-Object -Last 3; exit 1 }
Write-Host "NVS 写入 OK (0x9000)"

# 2) 确保白名单
$sh = @"
#!/bin/bash
MAC="$($b.Mac)"
F=/opt/xiaozhi/docker-compose.cloud.yml
IN=`$(sudo -n docker exec xiaozhi-esp32-server printenv AITOY_TARGET_MACS | tr ',' '\n' | grep -ic "^`$MAC`$")
echo "ALREADY=`$IN"
if [ "`$IN" = "0" ]; then
  sudo -n cp "`$F" "`$F.bak-wl-`$(date +%H%M%S)"
  sudo -n python3 - "`$F" "`$MAC" <<'PY'
import io,re,sys
p,new=sys.argv[1],sys.argv[2]
lines=io.open(p,encoding="utf-8").read().split("\n")
for i,l in enumerate(lines):
    if "AITOY_TARGET_MACS=" in l and l.strip().startswith("-"):
        body=l.split("AITOY_TARGET_MACS=",1)[1]
        macs=re.findall(r"(?:[0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}", body)
        seen=[]
        for m in macs:
            m=m.lower()
            if m not in seen: seen.append(m)
        if new.lower() not in seen: seen.append(new.lower())
        indent=l[:len(l)-len(l.lstrip())]
        lines[i]=indent+"- AITOY_TARGET_MACS=`${AITOY_TARGET_MACS:-"+",".join(seen)+"}"
        print("WL_COUNT", len(seen))
        break
io.open(p,"w",encoding="utf-8").write("\n".join(lines))
PY
  cd /opt/xiaozhi && sudo -n docker compose -f "`$F" up -d --no-deps --force-recreate >/dev/null 2>&1
  sleep 8
  sudo -n docker ps --filter name=xiaozhi-esp32-server --format "{{.Names}} {{.Status}}"
fi
"@
$sp1 = Join-Path $OutDir 'wl_once.sh'
[System.IO.File]::WriteAllText($sp1, ($sh -replace "`r`n","`n"), (New-Object System.Text.UTF8Encoding($false)))
& scp -o BatchMode=yes -i $Key $sp1 "${Server}:/tmp/wl_once.sh" | Out-Null
$wl = & ssh -o BatchMode=yes -i $Key $Server 'bash /tmp/wl_once.sh' 2>&1
Write-Host ("白名单: " + (($wl | Where-Object { $_ -match 'ALREADY|WL_COUNT|Up|healthy' }) -join ' | '))

# 3) 抓日志判定
Start-Sleep -Seconds 2
$sp = New-Object System.IO.Ports.SerialPort $b.Com,115200,'None',8,'One'
$sp.ReadTimeout=300; $sp.DtrEnable=$false
try { $sp.Open() } catch { Write-Host "打不开口: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
Start-Sleep -Milliseconds 200
$sp.RtsEnable=$true; Start-Sleep -Milliseconds 120; $sp.RtsEnable=$false
$sb=New-Object System.Text.StringBuilder
$dl=(Get-Date).AddSeconds($CaptureSeconds)
while((Get-Date) -lt $dl){ try{ $l=$sp.ReadLine(); if($l){[void]$sb.AppendLine($l)} } catch { Start-Sleep -Milliseconds 40 } }
$sp.Close()
$txt=$sb.ToString()
[System.IO.File]::WriteAllText((Join-Path $OutDir ("boot-" + ($b.Mac -replace ':','') + ".log")), $txt, (New-Object System.Text.UTF8Encoding($false)))

$boot=$null; if ($txt -match 'play boot\.ogg \((\d+) bytes\)') { $boot=[int]$matches[1] }
$wake='';   if ($txt -match 'Command:\s*([^,]+),') { $wake=$matches[1].Trim() }
$ssid='';   if ($txt -match 'wifi:connected with ([^,\r\n]+)') { $ssid=$matches[1].Trim() }
$ip='';     if ($txt -match 'Got IP:\s*([0-9\.]+)') { $ip=$matches[1] }
$ws=[bool]($txt -match 'WS: Session ID')
$cand = if ($boot) { $sizeMap | Where-Object { $_.size -eq $boot } } else { @() }
$role = if (@($cand).Count -ge 1) { ($cand | Select-Object -First 1).role } else { '?' }
$lang = if (@($cand).Count -ge 1) { ($cand | Select-Object -First 1).lang } else { '?' }
$verdict = if ($ws) { 'OK 云端已连' } elseif ($txt -match 'status code: 302') { '路由器未授权' } elseif ($ssid) { '已连WiFi但云端不通' } else { '未连上WiFi' }
$color = if ($ws) { 'Green' } elseif ($verdict -like '*未授权*') { 'Yellow' } else { 'Red' }

Write-Host ""
Write-Host ("  人设指纹: {0} ({1}/{2})  wake='{3}'" -f $boot,$role,$lang,$wake)
Write-Host ("  ssid={0}  ip={1}  ws={2}" -f $ssid,$ip,$ws)
Write-Host ("  => {0}" -f $verdict) -ForegroundColor $color

$row = [pscustomobject]@{ at=(Get-Date -Format 'yyyy-MM-dd HH:mm:ss'); com=$b.Com; mac=$b.Mac; role=$role; lang=$lang; boot_ogg=$boot; ssid=$ssid; ip=$ip; ws=$ws; verdict=$verdict }
$csv = Join-Path $OutDir 'wifi-wl-log.csv'
if (Test-Path $csv) { $row | Export-Csv $csv -NoTypeInformation -Encoding UTF8 -Append } else { $row | Export-Csv $csv -NoTypeInformation -Encoding UTF8 }
