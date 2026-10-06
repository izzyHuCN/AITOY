# ===================================================================
#  整套试听包：每个槽位（角色×语言）把该套 lines.json 里的语音**依次连播**成一条 mp3
#
#     powershell -NoProfile -File C:\AITOY\tools\make-slot-audition.ps1
#     ... -Out C:\AITOY\音频试听_45套 -Force
#     ... -Only elf-zh,santa-zh
#
#  用途：改完音频后给用户"先听再全面替换"——一条 mp3 = 一个玩偶的全部台词，
#  顺序 = 首选顺序（boot / wake / nose_1 / nose_long / hat_1 / belly_1..4 / neck_1 /
#  hand_1..2 / foot_1..2 / head_1..2），lines.json 里其它键按名字排在后面，
#  段与段之间插 0.4 秒静音。同时输出 清单.csv（含每段时长与台词）。
#
#  只读素材、只写试听目录，不动任何生产文件。
# ===================================================================
param(
    [string]$Root = "C:\AITOY\doll-voice",
    [string]$Out = "C:\AITOY\音频试听_45套",
    [string[]]$Only = @(),
    [double]$Gap = 0.4,
    [switch]$Force
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
# 首选连播顺序（= 固件播放顺序）。真正的顺序**按该套 lines.json 的键动态生成**（见 Get-ClipOrder）：
# lines.json 里有、但不在首选表里的键（以后新增的手/脚/头等）按名字排在后面 —— 保证不会漏播。
$PREFERRED = @("boot", "wake", "nose_1", "nose_long", "hat_1",
               "belly_1", "belly_2", "belly_3", "belly_4", "neck_1",
               "hand_1", "hand_2", "foot_1", "foot_2", "head_1", "head_2")

# 该套实际要连播的键顺序；读不到 lines.json 就退回首选表（缺文件照旧打印 [缺]）
function Get-ClipOrder {
    param($Lines)
    if ($null -eq $Lines) { return @($PREFERRED) }
    $names = @($Lines.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" })
    if ($names.Count -eq 0) { return @($PREFERRED) }
    return @(@($PREFERRED | Where-Object { $names -contains $_ }) +
             @($names | Where-Object { $PREFERRED -notcontains $_ } | Sort-Object))
}

if (Test-Path $Out) {
    if (-not $Force) { throw ("目标目录已存在：{0}（确认重写就加 -Force）" -f $Out) }
    Remove-Item $Out -Recurse -Force
}
New-Item -ItemType Directory -Path $Out | Out-Null
$TMP = Join-Path $env:TEMP "aitoy-slot-audition"
if (Test-Path $TMP) { Remove-Item $TMP -Recurse -Force }
New-Item -ItemType Directory -Path $TMP | Out-Null

$voices = [System.IO.File]::ReadAllText((Join-Path $Root "voices.json"), [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$roles = @($voices.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" })
if ($Only.Count -eq 1 -and $Only[0] -match ",") { $Only = $Only[0].Split(",") | ForEach-Object { $_.Trim() } }

$silence = Join-Path $TMP "sil.mp3"
& ffmpeg -y -v error -f lavfi -i "anullsrc=r=16000:cl=mono" -t $Gap -c:a libmp3lame -b:a 48k -ar 16000 -ac 1 $silence 2>&1 | Out-Null

$rows = New-Object System.Collections.ArrayList
$done = 0
foreach ($role in $roles) {
    foreach ($lang in @("zh", "en", "es")) {
        $slot = "$role-$lang"
        if ($Only.Count -gt 0 -and $Only -notcontains $slot) { continue }
        $oggDir = Join-Path $Root (Join-Path $role (Join-Path $lang "ogg"))
        if (-not (Test-Path $oggDir)) { Write-Host ("[跳过] {0}：没有 ogg 目录" -f $slot); continue }
        $lines = $null
        $lp = Join-Path $Root (Join-Path $role (Join-Path $lang "lines.json"))
        if (Test-Path $lp) { $lines = [System.IO.File]::ReadAllText($lp, [System.Text.Encoding]::UTF8) | ConvertFrom-Json }
        $name = [string]$voices.$role.$lang.name

        $parts = New-Object System.Collections.ArrayList
        $idx = 0
        $order = Get-ClipOrder $lines
        foreach ($k in $order) {
            $f = Join-Path $oggDir ("$k.ogg")
            if (-not (Test-Path $f)) { Write-Host ("  [缺] {0}/{1}.ogg" -f $slot, $k); continue }
            $idx++
            # 统一转成 mp3 再拼（这样拼出来是一条连续流，手机上放不会断）
            $seg = Join-Path $TMP ("{0}-{1:D2}.mp3" -f $slot, $idx)
            & ffmpeg -y -v error -i $f -c:a libmp3lame -b:a 48k -ac 1 -ar 16000 $seg 2>&1 | Out-Null
            $secs = [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 $seg 2>&1)
            [void]$parts.Add(("file '{0}'" -f ($seg -replace '\\', '/')))
            if ($k -ne $order[$order.Count - 1]) { [void]$parts.Add(("file '{0}'" -f ($silence -replace '\\', '/'))) }
            $text = ""
            if ($null -ne $lines -and $lines.PSObject.Properties.Name -contains $k) { $text = [string]$lines.$k }
            [void]$rows.Add([pscustomobject][ordered]@{ 槽位 = $slot; 显示名 = $name; 序号 = $idx; 片段 = $k; 时长秒 = ("{0:N2}" -f $secs); 台词 = $text })
        }
        if ($idx -eq 0) { continue }
        $listFile = Join-Path $TMP ("list-{0}.txt" -f $slot)
        [System.IO.File]::WriteAllLines($listFile, $parts, (New-Object System.Text.UTF8Encoding($false)))
        $dst = Join-Path $Out ("{0}.mp3" -f $slot)
        # 用重编码拼接而不是 -c copy：mp3 段直接 copy 会报
        # "non monotonically increasing dts"（各段时间戳互不衔接），重编码一次就干净
        & ffmpeg -y -v error -f concat -safe 0 -i $listFile -c:a libmp3lame -b:a 48k -ar 16000 -ac 1 $dst 2>&1 | Out-Null
        if (-not (Test-Path $dst)) { throw ("拼接失败：{0}" -f $slot) }
        $done++
        $total = [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 $dst 2>&1)
        Write-Host ("[{0}] {1,-14} {2} 段  合计 {3:N1}s" -f $done, $slot, $idx, $total)
    }
}

$rows | Export-Csv -Path (Join-Path $Out "清单.csv") -NoTypeInformation -Encoding UTF8
Write-Host ""
Write-Host ("共 {0} 套 → {1}" -f $done, $Out)
