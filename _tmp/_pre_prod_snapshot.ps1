$XZ='C:\AITOY\esp-spot\example\xiaozhi_wakeword_up'
$out='C:\AITOY\_tmp\_bear_pre_prod.txt'
$lines=@()
foreach($b in @('build','build-en','build-console','build-console-en')){
  $f=Join-Path $XZ "$b\xiaozhi.bin"
  if(Test-Path $f){ $i=Get-Item $f; $h=(Get-FileHash $f -Algorithm MD5).Hash
    $lines += ("BIN {0}|{1}|{2}|{3}" -f $b,$i.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'),$i.Length,$h) }
  else { $lines += "BIN $b|MISSING" }
}
foreach($s in @('sdkconfig','sdkconfig.en','sdkconfig.console','sdkconfig.console-en')){
  $f=Join-Path $XZ $s
  if(Test-Path $f){ $i=Get-Item $f; $h=(Get-FileHash $f -Algorithm MD5).Hash
    $lines += ("SDK {0}|{1}|{2}|{3}" -f $s,$i.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'),$i.Length,$h) }
  else { $lines += "SDK $s|MISSING" }
}
$lines | Set-Content -Path $out -Encoding UTF8
$lines | ForEach-Object { Write-Output $_ }
