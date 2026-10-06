# ===================================================================
#  ESP-Spot Christmas voice: offline Chinese TTS via Windows SAPI
#
#  Reads the sentence from a UTF-8 text file (BOM recommended) and
#  writes a WAV file. Keeps this script pure ASCII so that encoding
#  never matters; all Chinese lives in the .txt inputs.
#
#  Usage:
#     powershell -NoProfile -ExecutionPolicy Bypass -File tts_santa.ps1 `
#        -TextFile text\popup.txt -OutFile wav\popup_santa.wav `
#        [-Voice "Microsoft Huihui Desktop"] [-Rate -1] [-Volume 100]
# ===================================================================
param(
    [Parameter(Mandatory=$true)][string]$TextFile,
    [Parameter(Mandatory=$true)][string]$OutFile,
    [string]$Voice = "Microsoft Huihui Desktop",
    [int]$Rate = -1,
    [int]$Volume = 100
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Speech

if (-not (Test-Path $TextFile)) {
    Write-Error "text file not found: $TextFile"
    exit 1
}

# Read as UTF-8 (works with or without BOM under PS 5.1 when we strip BOM)
$raw = [System.IO.File]::ReadAllText((Resolve-Path $TextFile))
$text = $raw.Trim([char]0xFEFF, [char]0x20, [char]0x0D, [char]0x0A, [char]0x09)
if ([string]::IsNullOrWhiteSpace($text)) {
    Write-Error "text file is empty: $TextFile"
    exit 1
}

$outDir = Split-Path -Parent $OutFile
if ($outDir -and -not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Path $outDir | Out-Null
}
if (Test-Path $OutFile) { Remove-Item $OutFile -Force }

$synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
try {
    $synth.SelectVoice($Voice)
} catch {
    Write-Error "voice not installed: $Voice"
    Write-Host "Installed voices:"
    (New-Object System.Speech.Synthesis.SpeechSynthesizer).GetInstalledVoices() |
        ForEach-Object { Write-Host ("  - " + $_.VoiceInfo.Name + " (" + $_.VoiceInfo.Culture + ")") }
    exit 1
}

$synth.Rate = $Rate
$synth.Volume = $Volume
$synth.SetOutputToWaveFile($OutFile)
$synth.Speak($text)
$synth.Dispose()

if (Test-Path $OutFile) {
    Write-Host ("TTS OK  {0}  {1} bytes" -f $OutFile, (Get-Item $OutFile).Length)
} else {
    Write-Error "no output produced"
    exit 1
}
exit 0
