# ===================================================================
#  ESP-Spot doll voice pack builder
#
#  Reads <role>/<lang>/lines.json (UTF-8) + roles.json, synthesizes every
#  clip with Windows SAPI, applies the role's character (rate/pitch),
#  encodes to the format the firmware expects (Opus-in-OGG, 16 kHz mono,
#  60 ms frames) and copies the pack into the firmware's doll_voice_pack
#  folder, ready for `idf.py build`.
#
#  Usage:
#     powershell -NoProfile -ExecutionPolicy Bypass -File make-pack.ps1 `
#        -Role santa -Lang zh
#
#  Notes
#   * Clip names must match main/doll_voice.cc (boot, nose_1, nose_long,
#     hat_1, belly_1..4, neck_1).
#   * Chinese text is read with .NET UTF-8 (works without BOM), so this
#     script stays pure ASCII.
#   * When the cloud TTS is wired in, only the voice/rate/pitch part needs
#     to change; the encode + copy + verify steps stay as they are.
# ===================================================================
param(
    [Parameter(Mandatory=$true)][string]$Role,
    [Parameter(Mandatory=$true)][ValidateSet("zh", "en")][string]$Lang,
    [string]$FirmwarePackDir = "C:\AITOY\esp-spot\example\xiaozhi_wakeword_up\main\doll_voice_pack",
    [switch]$KeepWav
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Speech

# ---- locate inputs -------------------------------------------------
if ($Role -notmatch '^[a-z0-9_]{1,24}$') { throw "invalid role name: $Role" }
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$packDir = Join-Path $scriptDir (Join-Path $Role $Lang)
$linesPath = Join-Path $packDir "lines.json"
if (-not (Test-Path $linesPath)) { throw "missing $linesPath" }

$roles = [System.IO.File]::ReadAllText((Join-Path $scriptDir "roles.json")) | ConvertFrom-Json
$roleCfg = $roles.$Role
if ($null -eq $roleCfg) { throw "role $Role is not defined in roles.json" }
$voiceName = if ($Lang -eq "en") { $roleCfg.voice_en } else { $roleCfg.voice_zh }
$rate = [int]$roleCfg.rate
$pitch = [double]$roleCfg.pitch

$lines = [System.IO.File]::ReadAllText($linesPath) | ConvertFrom-Json

foreach ($d in @("wav", "ogg")) {
    $p = Join-Path $packDir $d
    if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p | Out-Null }
}

Write-Host ("role={0} ({1})  lang={2}  voice={3}  rate={4}  pitch={5}" -f `
    $Role, $roleCfg.name, $Lang, $voiceName, $rate, $pitch)

# ---- synthesize ----------------------------------------------------
$synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
try { $synth.SelectVoice($voiceName) } catch { throw "voice not installed: $voiceName" }
$synth.Rate = $rate

$clipNames = @()
foreach ($prop in $lines.PSObject.Properties) {
    if ($prop.Name -like "_*") { continue }
    $name = $prop.Name
    if ($name -notmatch '^[a-z0-9_]{1,32}$') { throw "unsafe clip name: $name" }
    $text = [string]$prop.Value
    if ([string]::IsNullOrWhiteSpace($text)) { continue }

    $wav = Join-Path (Join-Path $packDir "wav") "$name.wav"
    if (Test-Path $wav) { Remove-Item $wav -Force }
    $synth.SetOutputToWaveFile($wav)
    $synth.Speak($text)
    Write-Host ("  tts  {0,-10} {1}" -f $name, $text)
    $clipNames += $name
}
$synth.Dispose()

# ---- character + encode --------------------------------------------
# rubberband moves pitch and formants together, which is what turns the
# neutral system voice into a character (deep Santa, squeaky duck, ...).
$pitchFilter = "rubberband=pitch=$pitch`:formant=shifted"
$encoded = 0
foreach ($name in $clipNames) {
    $wav = Join-Path (Join-Path $packDir "wav") "$name.wav"
    $ogg = Join-Path (Join-Path $packDir "ogg") "$name.ogg"
    if (Test-Path $ogg) { Remove-Item $ogg -Force }
    & ffmpeg -y -v error -i "$wav" `
        -af "$pitchFilter,loudnorm=I=-18:TP=-1.5:LRA=11" `
        -c:a libopus -b:a 24k -ac 1 -ar 16000 -frame_duration 60 "$ogg"
    if ($LASTEXITCODE -ne 0) { throw "ffmpeg failed on $name" }
    $size = (Get-Item $ogg).Length
    Write-Host ("  ogg  {0,-10} {1,6} bytes" -f $name, $size)
    $encoded++
}

if (-not $KeepWav) {
    Remove-Item (Join-Path $packDir "wav") -Recurse -Force
}

# ---- install into the firmware -------------------------------------
if (-not (Test-Path $FirmwarePackDir)) {
    New-Item -ItemType Directory -Path $FirmwarePackDir | Out-Null
}
# Remove any previous pack so a stale clip cannot survive a rebuild.
Get-ChildItem -Path $FirmwarePackDir -File | Where-Object { $_.Name -like "*.ogg" } | Remove-Item -Force
Copy-Item -Path (Join-Path $packDir "ogg\*.ogg") -Destination $FirmwarePackDir -Force
$installed = (Get-ChildItem -Path $FirmwarePackDir -File -Filter *.ogg).Count
Write-Host ("installed {0} clips -> {1}" -f $installed, $FirmwarePackDir)

Write-Host ""
Write-Host "done. next: rebuild so the clips are packed into the assets image"
Write-Host "  C:\AITOY\rebuild-idf55.bat C:\AITOY\esp-spot\example\xiaozhi_wakeword_up"
Write-Host "(delete build\generated_assets.bin first if the clip set changed)"
exit 0
