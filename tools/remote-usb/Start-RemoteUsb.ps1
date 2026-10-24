param(
    [Parameter(Mandatory=$true)][ValidatePattern('^COM[0-9]+$')][string]$Port,
    [ValidatePattern('^[a-z0-9][a-z0-9_-]{0,30}$')][string]$Session = 'colleague-aitoy',
    [string]$Python = '',
    [string]$SshAlias = 'aitoy',
    [switch]$AllowWrite
)
$ErrorActionPreference = 'Stop'
Get-Command ssh -ErrorAction Stop | Out-Null
$pythonPrefix = @()
if ($Python) {
    $pythonExe = (Resolve-Path -LiteralPath $Python).Path
} elseif (Get-Command py -ErrorAction SilentlyContinue) {
    $pythonExe = (Get-Command py).Source
    $pythonPrefix = @('-3')
} else {
    $pythonExe = (Get-Command python -ErrorAction Stop).Source
}
& $pythonExe @pythonPrefix -c "import sys,esptool,serial; assert sys.version_info >= (3,10); assert esptool.__version__ == '4.12.0'; assert serial.VERSION == '3.5'"
if ($LASTEXITCODE -ne 0) {
    throw 'Requires Python >=3.10, esptool==4.12.0, pyserial==3.5. Use -Python with your ESP-IDF Python or install the pinned packages in your own Python environment.'
}
$workerArgs = @((Join-Path $PSScriptRoot 'remote_usb.py'), 'agent', '--host', $SshAlias,
    '--port', $Port, '--session', $Session)
if ($AllowWrite) { $workerArgs += '--allow-write' }
& $pythonExe @pythonPrefix @workerArgs
exit $LASTEXITCODE
