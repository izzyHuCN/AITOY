# ===================================================================
#  BGM 素材取回 + 截取（供"触摸加背景音乐"用，交接文档 §9）
#
#  用法：
#     powershell -NoProfile -File C:\AITOY\doll-voice\fetch-bgm.ps1 -Csv <候选表.csv> -OutDir C:\AITOY\BGM素材
#     ... -Trim -StartSec 12 -LenSec 30      同时产出截取版（掠前奏 + 淡入淡出 + 响度对齐）
#
#  候选表 CSV 列（UTF-8）：标题,作者,来源页,音频直链,时长秒
#  **只允许 https + cdn.pixabay.com**（解析到内网/环回一律拒绝）—— 与 Python 侧同一套保护。
#
#  产物：<OutDir>\<标题>.mp3（完整，仅供试听/留档）
#        <OutDir>\clip\<标题>.mp3（截取版，满足 15~60 秒 + 淡入淡出 + -18 LUFS）
#        <OutDir>\素材清单.csv（含来源页、许可、时长、截取窗口）
# ===================================================================
param(
    [Parameter(Mandatory=$true)][string]$Csv,
    [string]$OutDir = "C:\AITOY\BGM素材",
    [switch]$Trim,
    [int]$StartSec = -1,     # -1 = 自动（时长的 12%，最多 15 秒）
    [int]$LenSec = 30,
    [string]$AllowedHost = "cdn.pixabay.com"
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

function Assert-SafeUrl([string]$url) {
    $u = [System.Uri]$url
    if ($u.Scheme -ne "https") { throw "只允许 https：$url" }
    if ($u.Host -ne $AllowedHost) { throw "主机不在白名单（只允许 $AllowedHost）：$($u.Host)" }
    foreach ($ipText in ([System.Net.Dns]::GetHostAddresses($u.Host) | ForEach-Object { $_.IPAddressToString })) {
        $ip = [System.Net.IPAddress]::Parse($ipText)
        $b = $ip.GetAddressBytes()
        $isPrivate = ($b[0] -eq 10) -or ($b[0] -eq 127) -or ($b[0] -eq 169 -and $b[1] -eq 254) -or
                     ($b[0] -eq 172 -and $b[1] -ge 16 -and $b[1] -le 31) -or ($b[0] -eq 192 -and $b[1] -eq 168)
        if ($isPrivate) { throw "解析到内网地址，拒绝：$($u.Host) -> $ip" }
    }
    return $url
}

$rows = Import-Csv -LiteralPath $Csv -Encoding UTF8
if (-not $rows) { throw "候选表是空的：$Csv" }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
if ($Trim) { New-Item -ItemType Directory -Force -Path (Join-Path $OutDir "clip") | Out-Null }

$manifest = New-Object System.Collections.ArrayList
$i = 0
foreach ($r in $rows) {
    $i++
    $title = "$($r.标题)".Trim()
    $url = "$($r.音频直链)".Trim()
    if (-not $title -or -not $url) { Write-Warning "第 $i 行缺标题或直链，跳过"; continue }
    $safe = Assert-SafeUrl $url

    $full = Join-Path $OutDir ($title + ".mp3")
    if (-not (Test-Path $full) -or (Get-Item $full).Length -lt 10240) {
        $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
        & curl.exe -sL --max-time 120 -H "User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64)" -H "Referer: https://pixabay.com/" -o $full $safe
        $code = $LASTEXITCODE
        $ErrorActionPreference = $prev
        if ($code -ne 0 -or -not (Test-Path $full)) { throw "下载失败（exit $code）：$title" }
    }
    $sizeK = [int]((Get-Item $full).Length / 1KB)

    $dur = 0.0
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $dur = [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 $full 2>&1)
    $ErrorActionPreference = $prev
    if ($dur -le 0) { throw "下下来的文件不是音频：$title" }

    $clipInfo = ""
    if ($Trim) {
        if ($StartSec -ge 0) { $start = [Math]::Min($StartSec, [Math]::Max(0, $dur - 5)) }
        else { $start = [Math]::Min(15, [Math]::Floor($dur * 0.12)) }
        $len = [Math]::Min($LenSec, [Math]::Max(15, $dur - $start))
        if ($len -lt 15) { $start = 0; $len = [Math]::Min($LenSec, $dur) }
        $fadeOutStart = [Math]::Max(0.1, $len - 0.8)
        $af = ("afade=t=in:st=0:d=0.4,afade=t=out:st={0:N2}:d=0.8,loudnorm=I=-18:TP=-1.5:LRA=11" -f $fadeOutStart)
        $clip = Join-Path (Join-Path $OutDir "clip") ($title + ".mp3")
        $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
        $fout = & ffmpeg -y -v warning -ss $start -t $len -i $full -af $af -c:a libmp3lame -b:a 128k -ar 44100 $clip 2>&1
        $fcode = $LASTEXITCODE
        $ErrorActionPreference = $prev
        if ($fcode -ne 0) { Write-Warning ("截取失败：$title"); foreach ($l in (@($fout) | Select-Object -Last 3)) { Write-Host ("   | " + $l) } }
        else { $clipInfo = ("{0}s 起，长 {1}s" -f $start, $len) }
    }

    [void]$manifest.Add([pscustomobject][ordered]@{
        "标题"     = $title
        "作者"     = "$($r.作者)"
        "来源页"   = "$($r.来源页)"
        "音频直链" = $url
        "许可"     = "Pixabay Content License（可商用、免署名；不可转售或再分发原曲）"
        "时长(秒)" = [math]::Round($dur, 1)
        "大小KB"   = $sizeK
        "截取窗口" = $clipInfo
        "完整文件" = $full
    })
    Write-Host ("  [{0}] {1}  {2}s  {3}KB {4}" -f $i, $title, [math]::Round($dur, 1), $sizeK, $clipInfo)
}

$manifest | Export-Csv -Path (Join-Path $OutDir "素材清单.csv") -NoTypeInformation -Encoding UTF8
Write-Host ""
Write-Host ("完成：{0}   共 {1} 首；清单：素材清单.csv" -f $OutDir, $manifest.Count)
