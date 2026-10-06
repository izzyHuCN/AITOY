# ===================================================================
#  回声自相关检查 —— 证明幽灵角色的 aecho 真的进了音频
#
#  原理：aecho 会在 200/400/650 ms 处产生三段回声 → 解码成 PCM 后，
#  在这三个延迟上做归一化自相关，应该出现明显峰值。
#  参考值（2026-09-26 实测）：带回声的对照组 200ms=0.55 / 400ms=0.28 / 650ms=0.14；
#                            没有回声的旧本地包 ≈ 0.005 / −0.008 / 0.002。
#
#  用法：
#     powershell -NoProfile -File C:\AITOY\doll-voice\check-echo.ps1 -Role pumpkin_pillow -Lang zh
#     ... -File C:\AITOY\doll-voice\santa\zh\ogg\boot.ogg     # 单文件（对照组）
# ===================================================================
param(
    [string]$Role = "",
    [ValidateSet("zh", "en", "es")][string]$Lang = "zh",
    [string]$File = "",
    [double]$WindowSeconds = 1.5
)

$ErrorActionPreference = "Continue"
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$tmp = Join-Path $env:TEMP "aitoy-echo-check.raw"
$LAGS_MS = @(200, 400, 650)

function Measure-Echo([string]$path) {
    & ffmpeg -y -v error -i $path -ac 1 -ar 16000 -f s16le "$tmp" 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $tmp)) { throw "ffmpeg 解码失败：$path" }
    $bytes = [System.IO.File]::ReadAllBytes($tmp)
    $n = [Math]::Floor($bytes.Length / 2)
    $want = [Math]::Min($n, [int]($WindowSeconds * 16000))
    if ($want -lt 16000) { return @{ Err = "音频太短" } }
    $x = New-Object 'double[]' $want
    for ($i = 0; $i -lt $want; $i++) {
        $v = [BitConverter]::ToInt16($bytes, $i * 2)
        $x[$i] = [double]$v
    }
    $res = @{}
    foreach ($ms in $LAGS_MS) {
        $lag = [int]($ms * 16)   # 16000 Hz → 每毫秒 16 个采样
        if ($lag -ge $want) { $res[$ms] = [double]::NaN; continue }
        $m = $want - $lag
        $sxy = 0.0; $sxx = 0.0; $syy = 0.0
        for ($i = 0; $i -lt $m; $i++) {
            $a = $x[$i]; $b = $x[$i + $lag]
            $sxy += $a * $b; $sxx += $a * $a; $syy += $b * $b
        }
        $den = [Math]::Sqrt($sxx * $syy)
        $res[$ms] = if ($den -gt 0) { $sxy / $den } else { 0.0 }
    }
    return $res
}

function Show-Result([string]$label, $r) {
    if ($r.Err) { Write-Host ("{0,-34} {1}" -f $label, $r.Err); return }
    $v = @($r[200], $r[400], $r[650])
    $verdict = "无回声（正常，该角色不该有）"
    if (($v[0] -gt 0.08) -and ($v[2] -gt 0.03)) { $verdict = "有回声" }
    Write-Host ("{0,-34} 200ms={1,6:N3}  400ms={2,6:N3}  650ms={3,6:N3}   -> {4}" -f $label, $v[0], $v[1], $v[2], $verdict)
}

if ($File -ne "") {
    Show-Result (Split-Path -Leaf $File) (Measure-Echo $File)
} else {
    if ($Role -eq "") { throw "要么给 -File，要么给 -Role（配合 -Lang）" }
    $oggDir = Join-Path $scriptDir (Join-Path $Role (Join-Path $Lang "ogg"))
    if (-not (Test-Path $oggDir)) { throw "没有这个目录：$oggDir" }
    Write-Host ("角色 {0}/{1}：" -f $Role, $Lang)
    $hits = 0
    foreach ($f in (Get-ChildItem $oggDir -Filter *.ogg | Sort-Object Name)) {
        $r = Measure-Echo $f.FullName
        Show-Result ("  " + $f.Name) $r
        if (-not $r.Err -and $r[200] -gt 0.08) { $hits++ }
    }
    Write-Host ("  小结：本套语音里有 {0} 段检出回声峰值" -f $hits)
}
if (Test-Path $tmp) { Remove-Item $tmp -Force }
