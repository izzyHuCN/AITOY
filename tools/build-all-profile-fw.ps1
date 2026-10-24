# Build every product profile; always verify the current accepted revision.
param([string]$Langs = 'en,zh', [string]$Tags = '', [switch]$Force)
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Python = 'C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $Python)) { throw 'Missing ESP-IDF Python runtime' }
# Existing directories are reusable ninja caches, never evidence of successful release.
$buildArgs = @((Join-Path $PSScriptRoot 'build-release-fw.py'), '--profiles-only', '--langs', $Langs)
if ($Tags -ne '') { $buildArgs += @('--tags', $Tags) }
& $Python @buildArgs
exit $LASTEXITCODE
