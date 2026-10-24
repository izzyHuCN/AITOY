param(
    [string]$SshAlias = 'aitoy',
    [string]$IdentityFile = '',
    [int]$Port = 18012
)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$viewerArgs = @('role_viewer.py', '--host', $SshAlias, '--port', "$Port")
if ($IdentityFile) { $viewerArgs += @('--identity', $IdentityFile) }
if (Get-Command py -ErrorAction SilentlyContinue) {
    & py -3 @viewerArgs
} elseif (Get-Command python -ErrorAction SilentlyContinue) {
    & python @viewerArgs
} elseif (Test-Path -LiteralPath 'C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe') {
    & 'C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe' @viewerArgs
} else {
    throw '需要 Python 3；可使用已有 ESP-IDF 的 Python 环境。'
}
