# 仓库全量备份到外接盘（E:）
# 用法： powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\backup-to-E.ps1
#        -或-  powershell ... -File ... -DryRun
param(
    [string]$Target = 'E:\aitoy',
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$src = 'C:\AITOY'

$drive = Split-Path -Qualifier $Target
if (-not (Test-Path $drive)) {
    Write-Host "[X] 目标盘 $drive 不存在 —— 外接盘没插或没识别。"
    Write-Host "    插好后重跑本脚本即可。"
    exit 2
}

$free = (Get-PSDrive ($drive.TrimEnd(':'))).Free
$need = (Get-ChildItem $src -Recurse -File -Force -ErrorAction SilentlyContinue |
         Measure-Object Length -Sum).Sum
$needGB = [math]::Round($need / 1GB, 2)
$freeGB = [math]::Round($free / 1GB, 2)

Write-Host ("源:   {0}  ({1} GB)" -f $src, $needGB)
Write-Host ("目标: {0}  剩余 {1} GB" -f $Target, $freeGB)

if ($free -lt $need * 1.05) {
    Write-Host "[X] 目标盘空间不足（需要约 $needGB GB，可用 $freeGB GB）。"
    exit 3
}

if ($DryRun) {
    Write-Host "[DRYRUN] 不复制。要真正执行，去掉 -DryRun。"
    exit 0
}

New-Item -ItemType Directory -Force -Path $Target | Out-Null
$logDir = Join-Path $Target '_backup-logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$log = Join-Path $logDir ("backup-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))

Write-Host "[*] 开始 robocopy（首次全量约需 10-30 分钟，取决于盘速）…"
$rcArgs = @(
    $src, $Target,
    '/MIR', '/COPY:DAT', '/DCOPY:DAT', '/R:1', '/W:1',
    '/NP', '/NFL', '/NDL', '/TEE', "/LOG+:$log",
    '/XD', "$src\_dist\交付_20261022"
)
& robocopy @rcArgs | Out-Null
$code = $LASTEXITCODE
# robocopy: 0=无变化 1=已复制 2=多余文件 3=1+2 >=8=出错
if ($code -ge 8) {
    Write-Host "[X] robocopy 出错，退出码 $code，见 $log"
    exit $code
}
Write-Host ("[OK] 备份完成（robocopy 退出码 {0}），日志: {1}" -f $code, $log)
Write-Host ("     目标大小: {0:N1} GB" -f ((Get-ChildItem $Target -Recurse -File -Force -ErrorAction SilentlyContinue |
        Measure-Object Length -Sum).Sum / 1GB))
