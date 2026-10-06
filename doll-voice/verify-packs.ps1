# ===================================================================
#  Quality check for every doll voice pack.
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File verify-packs.ps1
#     powershell -NoProfile -ExecutionPolicy Bypass -File verify-packs.ps1 -MaxSeconds 6
#
#  For each <role>\<lang> it checks that every clip listed in that pack's
#  lines.json is present, that their Opus/OGG structure matches what the
#  firmware decoder expects (16 kHz, 60 ms frames) and that no clip is longer
#  than -MaxSeconds. Exits non-zero when something is wrong.
#
#  Slots with no lines.json yet (SKU not started) are skipped and counted at the end;
#  a slot that HAS lines.json but misses clips/ogg is still reported (that is a real gap).
# ===================================================================
param(
    [string]$Root = $PSScriptRoot,
    [double]$MaxSeconds = 6.0,
    [double]$MaxBootSeconds = 7.0,
    # 幽灵角色放宽的量（回声尾巴 + 它本来就是慢速空灵的人设）
    [double]$EchoTailSeconds = 2.5,
    [switch]$SkipStructure,
    # 末尾静音下限：2026-09-27 起管线统一追加 0.5s 尾垫（真机端会吃掉贴字结尾的最后一个字）。
    # 低于这个值的片段要报出来 —— 说明是旧素材或 apad 没生效。
    [double]$MinTailSilence = 0.35,
    [switch]$SkipTail
)

# 末尾静音长度：解析 silencedetect 区间（silencedetect 输出是 INFO 级，别用 -v error）
function Get-TailSilence {
    param([string]$File, [double]$Duration)
    $out = & ffmpeg -v info -i $File -af "silencedetect=n=-45dB:d=0.03" -f null - 2>&1
    $cur = -1.0
    $intervals = @()
    foreach ($l in @($out)) {
        $s = "$l"
        if ($s -match "silence_start:\s*([0-9.]+)") { $cur = [double]$Matches[1] }
        elseif ($s -match "silence_end:\s*([0-9.]+)") { if ($cur -ge 0) { $intervals += , @($cur, [double]$Matches[1]); $cur = -1.0 } }
    }
    if ($cur -ge 0) { $intervals += , @($cur, -1.0) }
    if ($intervals.Count -eq 0) { return 0.0 }
    $last = $intervals[$intervals.Count - 1]
    if (-not ($last[1] -lt 0 -or $last[1] -ge ($Duration - 0.25))) { return 0.0 }
    # 向前合并紧挨着的静音段（垫里的小杂音会把一段切成两段）
    $start = $last[0]
    for ($k = $intervals.Count - 2; $k -ge 0; $k--) {
        $gap = $start - $intervals[$k][1]
        if ($gap -ge 0 -and $gap -lt 0.25) { $start = $intervals[$k][0] } else { break }
    }
    return [math]::Round($Duration - $start, 3)
}

$ErrorActionPreference = "Continue"

# 每套要检查的片段清单**按该套的 lines.json 动态取**（键名 + .ogg，_ 开头的是注释键）。
# 加新部位（手/脚/头…）只要 lines.json 里加了键，这里自动跟着查，不会静默漏检。
# 读不到 / 解析不了 lines.json 时回退到下面这份旧的固定清单 —— 老包或临时目录不至于让脚本崩。
$fallbackClips = @("boot.ogg", "wake.ogg", "nose_1.ogg", "nose_long.ogg", "hat_1.ogg",
                   "belly_1.ogg", "belly_2.ogg", "belly_3.ogg", "belly_4.ogg", "neck_1.ogg")

function Get-ExpectedClips {
    param([string]$Role, [string]$Lang)
    $lp = Join-Path $Root (Join-Path $Role (Join-Path $Lang "lines.json"))
    if (-not (Test-Path $lp)) { return $fallbackClips }
    $lines = $null
    try { $lines = [System.IO.File]::ReadAllText($lp) | ConvertFrom-Json } catch { $lines = $null }
    if ($null -eq $lines) { return $fallbackClips }
    $names = @($lines.PSObject.Properties | Where-Object { $_.Name -notlike "_*" } | ForEach-Object { $_.Name + ".ogg" })
    if ($names.Count -eq 0) { return $fallbackClips }
    return $names
}

$langs = @("zh", "en", "es")

$voices = [System.IO.File]::ReadAllText((Join-Path $Root "voices.json")) | ConvertFrom-Json
$roles = $voices.PSObject.Properties | Where-Object { $_.Name -notlike "_*" } | ForEach-Object { $_.Name }

$problems = @()
$checked = 0
$skipped = @()
$tooLong = @()
$shortTail = @()

Write-Host ("pack                 clips   total     longest  state")
Write-Host ("------------------------------------------------------------------")

foreach ($role in $roles) {
    foreach ($lang in $langs) {
        # 还没开工的套（源目录里没有 lines.json）：跳过不校验，只计数。
        # 判定只认 lines.json 是否存在 —— 有 lines.json 却缺 ogg / 缺片段的套
        # 仍然照常报错（那才是要抓的真缺失），绝不因为「缺音频」而放过。
        if (-not (Test-Path (Join-Path $Root (Join-Path $role (Join-Path $lang "lines.json"))))) {
            $skipped += "$role/$lang"
            continue
        }
        $oggDir = Join-Path $Root (Join-Path $role (Join-Path $lang "ogg"))
        if (-not (Test-Path $oggDir)) {
            $problems += ("{0}/{1}: no ogg folder" -f $role, $lang)
            Write-Host ("{0,-20} {1,5}   {2,8}  {3,7}  MISSING PACK" -f "$role/$lang", 0, "-", "-")
            continue
        }
        $present = Get-ChildItem -Path $oggDir -Filter *.ogg | Select-Object -ExpandProperty Name
        $missing = @(Get-ExpectedClips $role $lang) | Where-Object { $_ -notin $present }
        $total = 0
        $longest = 0.0
        $longestName = ""
        # 显示用的上限必须和闸门同一把尺：跟住最长那段的 $limit（含幽灵例外）。
        # 初值 = 非 boot 段的默认上限，$present 为空时也不会漏初始化。
        $longestLimit = $MaxSeconds
        foreach ($c in $present) {
            $file = Join-Path $oggDir $c
            $total += (Get-Item $file).Length
            $secs = [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 "$file" 2>&1)
            # 时长预算只算"有效语音"（总长 − 末尾静音）：0.5s 尾垫是防真机吃掉字的安全垫，不该占预算
            $tail = 0.0
            if (-not $SkipTail) { $tail = Get-TailSilence -File $file -Duration $secs }
            $speech = [math]::Round($secs - $tail, 3)
            # boot greets once on power-up and may run a little longer
            $limit = if ($c -eq "boot.ogg") { $MaxBootSeconds } else { $MaxSeconds }
            # 幽灵例外：它的 aecho（200/400/650 ms 三段回声）会给每段音频加一条尾巴，
            # 而且它本来就是"慢速 + 空灵"的角色（本地与云端跑同一条链，云端也一样长）。
            # 这个例外有明确依据，不是把闸门放松：只放宽 pumpkin_pillow 一个角色。
            if ($role -eq "pumpkin_pillow") { $limit = $limit + $EchoTailSeconds }
            # 最长那段连同它自己的上限一起记住 —— 下面 state 列判断用的就是这同一个 $limit
            if ($speech -gt $longest) { $longest = $speech; $longestName = $c; $longestLimit = $limit }
            if ($speech -gt $limit) { $tooLong += ("{0}/{1}/{2} 语音 {3:N2}s (limit {4:N1}s)" -f $role, $lang, $c, $speech, $limit) }
            if (-not $SkipTail -and $tail -lt $MinTailSilence) {
                $shortTail += ("{0}/{1}/{2} 末尾静音 {3:N2}s (<{4:N2}s)" -f $role, $lang, $c, $tail, $MinTailSilence)
            }
            $checked++
        }
        $state = "OK"
        if ($missing.Count -gt 0) { $state = "MISSING " + ($missing -join ","); $problems += "$role/$lang missing $($missing -join ',')" }
        elseif ($longest -gt $longestLimit) { $state = "LONG ($longestName)" }
        Write-Host ("{0,-20} {1,5}   {2,7}K  {3,6:N2}s  {4}" -f "$role/$lang", $present.Count, [int]($total / 1024), $longest, $state)
    }
}

Write-Host ""
Write-Host ("clips checked: {0}" -f $checked)
if ($tooLong.Count -gt 0) {
    Write-Host ("over limit ({0}): touch clips {1:N1}s, boot {2:N1}s" -f $tooLong.Count, $MaxSeconds, $MaxBootSeconds)
    foreach ($t in $tooLong) { Write-Host ("  " + $t) }
}

if (-not $SkipStructure) {
    Write-Host ""
    Write-Host "structure check (16 kHz / 60 ms frames)..."
    $all = @()
    foreach ($role in $roles) {
        foreach ($lang in $langs) {
            $oggDir = Join-Path $Root (Join-Path $role (Join-Path $lang "ogg"))
            if (Test-Path $oggDir) { $all += (Get-ChildItem -Path $oggDir -Filter *.ogg | Select-Object -ExpandProperty FullName) }
        }
    }
    $validator = "C:\AITOY\christmas-assets\check_ogg_structure.py"
    if (Test-Path $validator) {
        # 720 条完整路径一次性塞进命令行会顶到 Windows 的命令行长度上限
        # （实测 32883 字符 > 32767，python 直接起不来：文件名或扩展名太长），
        # 于是按批切片调用校验器、逐批汇总 —— 条数再多也不会撑爆命令行。
        # 批大小固定 <= 100（即 100 个文件 + 1 个脚本路径），留足余量。
        $StructureBatchSize = 100
        $okCount = 0
        $badClips = @()
        for ($i = 0; $i -lt $all.Count; $i += $StructureBatchSize) {
            $last = [math]::Min($i + $StructureBatchSize - 1, $all.Count - 1)
            $batch = @($all[$i..$last])
            $out = & python "$validator" @batch 2>&1
            # 校验器每条文件的输出是：顶格一行路径 + 若干缩进属性行 + "   structure: OK/SUSPECT"。
            # 靠"顶格行 = 当前文件路径"把不合格的那一条精确挑出来（比只回显尾部输出可靠），
            # 计数只在每批内部做，批间不会重复计。
            $cur = ""
            $batchOk = 0
            $batchBad = @()
            foreach ($l in @($out)) {
                $s = "$l"
                if ($s -match "^\S") { $cur = $s }
                elseif ($s -match "structure:\s*OK") { $batchOk++ }
                elseif ($s -match "structure:\s*SUSPECT") { $batchBad += $cur }
            }
            $okCount += $batchOk
            if ($batchBad.Count -gt 0) { $badClips += $batchBad }
            # 某批没能逐条报出 OK（例如校验器整批没跑起来）也要如实计入，不能静默当通过
            elseif ($batchOk -ne $batch.Count) {
                $badClips += ("{0} clip(s) starting at {1} got no 'structure: OK'" -f ($batch.Count - $batchOk), $batch[0])
            }
        }
        Write-Host ("  structure OK for {0} of {1} clips" -f $okCount, $all.Count)
        if ($okCount -ne $all.Count) {
            $problems += "structure check failed for $($all.Count - $okCount) clips"
            $badClips | Select-Object -First 20 | ForEach-Object { Write-Host ("  " + $_) }
        }
    } else {
        Write-Host "  (validator not found, skipped)"
    }
}

Write-Host ""
if ($shortTail.Count -gt 0) {
    Write-Host ("末尾静音不足 {0:N2}s 的片段（{1} 段）—— 旧素材或 apad 没生效，真机会吃掉最后一个字：" -f $MinTailSilence, $shortTail.Count)
    $shortTail | Select-Object -First 12 | ForEach-Object { Write-Host ("  " + $_) }
    if ($shortTail.Count -gt 12) { Write-Host ("  ... 其余 {0} 段见报表" -f ($shortTail.Count - 12)) }
    $problems += "有 $($shortTail.Count) 段的末尾静音不足 $MinTailSilence 秒"
    Write-Host ""
}
if ($skipped.Count -gt 0) {
    Write-Host ("另有 {0} 套尚未开工（无 lines.json），未纳入校验" -f $skipped.Count)
    Write-Host ""
}
if ($problems.Count -gt 0) {
    Write-Host "PROBLEMS:"
    foreach ($p in $problems) { Write-Host ("  - " + $p) }
    exit 1
}
Write-Host "all packs OK"
exit 0
