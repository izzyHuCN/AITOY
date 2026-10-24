# rebind-wifi.ps1 — 只换配网（不改固件/人设）：把板子的 WiFi 换成展会路由
# 用法: ... -File C:\AITOY\tools\rebind-wifi.ps1 -IdleMinutes 15
param(
  [string]$Nvs = "C:\AITOY\_dist\nvs\nvs-lte2.bin",
  [string]$Ssid = "REDACTED",
  [int]$IdleMinutes = 15,
  [int]$CaptureSeconds = 24,
  [string]$OutDir = "C:\AITOY\_dist\rebind-wifi-20261023"
)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
if (-not (Test-Path $Nvs)) { throw "缺少 NVS 镜像 $Nvs" }
$py = 'C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe'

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
  Start-Sleep -Milliseconds 200
  $sp.RtsEnable=$true; Start-Sleep -Milliseconds 120; $sp.RtsEnable=$false
  $sb=New-Object System.Text.StringBuilder
  $dl=(Get-Date).AddSeconds($Seconds)
  while((Get-Date) -lt $dl){ try{ $l=$sp.ReadLine(); if($l){[void]$sb.AppendLine($l)} } catch { Start-Sleep -Milliseconds 40 } }
  $sp.Close(); $sb.ToString()
}

Write-Host ("=== 换配网模式：目标 WiFi {0} / 镜像 {1} ===" -f $Ssid, (Split-Path $Nvs -Leaf))
$done=@{}; $rows=@(); $lastNew=Get-Date; $touched=0
while ($true) {
  if ($touched -gt 0 -and (Get-Date) -gt $lastNew.AddMinutes($IdleMinutes)) { break }
  $found=$false
  foreach ($b in (Get-EspBoards)) {
    if ($done.ContainsKey($b.Mac)) { continue }
    $found=$true
    Write-Host ""
    Write-Host ("[{0}] {1} {2} — 写 NVS(0x9000)…" -f (Get-Date -Format 'HH:mm:ss'), $b.Com, $b.Mac) -ForegroundColor Cyan
    $okFlash=$false; $out=@()
    for ($try=1; $try -le 3; $try++) {
      $out = & $py -m esptool --chip esp32s3 -p $b.Com -b 460800 --before default_reset --after hard_reset write_flash 0x9000 $Nvs 2>&1
      $okFlash = ($out -join "`n") -match 'Hash of data verified|Wrote .* at 0x00009000'
      if ($okFlash) { break }
      if (($out -join "`n") -match 'port is busy|PermissionError') { Write-Host ("  口被占用，3 秒后重试({0}/3)…" -f $try); Start-Sleep -Seconds 3; continue }
      break
    }
    Write-Host ("  写入: " + $(if($okFlash){'OK'}else{'失败'}))
    if (-not $okFlash) {
      Write-Host ($out | Select-Object -Last 3)
      Write-Host "  这块稍后重试（未标记完成）" -ForegroundColor Yellow
      Start-Sleep -Seconds 3
      continue
    }
    $done[$b.Mac]=1
    Start-Sleep -Seconds 1
    $txt = Capture-Boot -Com $b.Com -Seconds $CaptureSeconds
    if (-not $txt) { Write-Host "  抓不到日志" -ForegroundColor Yellow; continue }
    [System.IO.File]::WriteAllText((Join-Path $OutDir ("boot-" + ($b.Mac -replace ':','') + ".log")), $txt, (New-Object System.Text.UTF8Encoding($false)))
    $gotSsid=''; if ($txt -match 'wifi:connected with ([^,\r\n]+)') { $gotSsid=$matches[1].Trim() }
    $ip='';       if ($txt -match 'Got IP:\s*([0-9\.]+)') { $ip=$matches[1] }
    $ws = [bool]($txt -match 'WS: Session ID')
    $ota302 = [bool]($txt -match 'status code: 302')
    $verdict = if ($gotSsid -ieq $Ssid) {
        if ($ws) { 'OK 已连上云端' }
        elseif ($ota302) { '已连路由但未授权（去路由器点“立即认证”）' }
        else { '已连路由，云端未通（待观察/可能未授权）' }
      } elseif ($gotSsid) { "连到了别的 AP: $gotSsid" } else { '未连上 WiFi' }
    $color = if ($verdict -like 'OK*') { 'Green' } elseif ($verdict -like '*未授权*') { 'Yellow' } else { 'Red' }
    Write-Host ("  ssid={0} ip={1} ws={2} -> {3}" -f $gotSsid,$ip,$ws,$verdict) -ForegroundColor $color
    $touched++; $lastNew=Get-Date
    $rows += [pscustomobject]@{ at=(Get-Date -Format 'yyyy-MM-dd HH:mm:ss'); mac=$b.Mac; ssid=$gotSsid; ip=$ip; ws=$ws; verdict=$verdict }
    $rows | Export-Csv (Join-Path $OutDir 'wifi-rebind-log.csv') -NoTypeInformation -Encoding UTF8
  }
  if (-not $found) { Start-Sleep -Seconds 4 }
}
Write-Host ""
Write-Host ("=== 结束，处理 {0} 块 ===" -f $rows.Count)
$rows | Format-Table mac,ssid,ip,ws,verdict -AutoSize
