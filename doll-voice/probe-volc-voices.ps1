# 火山（豆包）音色探测 —— 只读：逐个试合成，能出声 = 已授权
#
# 目的：换 TTS 前先摸清账号里到底哪些音色能用、西语有没有（硬门槛）。
# 判据：音频字节数 > 0 且 ffprobe 能解析 = 已授权；否则记下服务端报错原文。
# 产出：<OutDir>\ 下 可用音色.csv + audition\<语种>\<音色ID>.mp3 + README.md
#
# 凭据：只从环境变量 AITOY_VOLC_KEY 或本机 MySQL（config_json.access_token）读取，
#       绝不写进文件、绝不打印。
#
# 用法：
#   powershell -File C:\AITOY\doll-voice\probe-volc-voices.ps1
#   powershell -File C:\AITOY\doll-voice\probe-volc-voices.ps1 -Series uranus -Only zh_female_vv_uranus_bigtts
#   powershell -File C:\AITOY\doll-voice\probe-volc-voices.ps1 -SkipSpanishCrossTest

[CmdletBinding()]
param(
    [string]$OutDir = "",
    [string[]]$Series = @("uranus", "moon", "mars"),
    [string[]]$Only = @(),
    [int]$DelayMs = 250,
    [switch]$SkipSpanishCrossTest,
    [switch]$SkipAudition,
    # 显式候选清单（一行一个：音色ID[,测试语种[,resource_id[,类别]]]，# 开头是注释）。
    # 为什么需要它：控制台目录（ai_tts_voice）是不完整的 —— 西语的 8 个、英文的 24 个都不在目录里，
    # 是拿官方音色表里的 ID 直接实测才发现的。所以"扩池"不能只扫目录，要能直接点名测。
    # 传了它就不再从库里取候选池，也不受 -Series 过滤。
    [string]$CandidatesFile = ""
)

$ErrorActionPreference = "Stop"
$HERE = $PSScriptRoot
$PY = Join-Path $HERE "volc_tts.py"
$DB = "xiaozhi-esp32-server-db"
$PYEXE = "python"

if (-not (Test-Path -LiteralPath $PY)) { throw "找不到 volc_tts.py：$PY" }
if ([string]::IsNullOrWhiteSpace($OutDir)) {
    $OutDir = Join-Path "C:\AITOY" ("火山探测_" + (Get-Date -Format "yyyyMMdd"))
}

# ---------------------------------------------------------------- 凭据（只读，不打印）
function Get-VolcKey {
    if (-not [string]::IsNullOrWhiteSpace($env:AITOY_VOLC_KEY)) { return $env:AITOY_VOLC_KEY.Trim() }
    # docker 往 stderr 写提示是常态：临时降级，避免 PS 5.1 把它当终止错误（本项目踩过）
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $sql = "USE xiaozhi_esp32_server; SELECT JSON_UNQUOTE(JSON_EXTRACT(config_json,'$.access_token')) FROM ai_model_config WHERE id='TTS_HuoshanApiKey';"
        $raw = & docker exec $DB mysql -uroot -pREDACTED -N -B -e $sql 2>$null
        $key = ($raw | Where-Object { $_ -and $_.Trim().Length -gt 10 } | Select-Object -First 1)
        if ($key) { return $key.Trim() }
    } catch {
        Write-Host "[提示] 从本机数据库读 Key 失败：$($_.Exception.Message)"
    } finally {
        $ErrorActionPreference = $prev
    }
    return ""
}

$key = Get-VolcKey
if ([string]::IsNullOrWhiteSpace($key)) {
    throw "没拿到火山 Key。请先启动本机自建栈（测试菜单第 8 项），或手动设置环境变量 AITOY_VOLC_KEY（值见交接文档 §3.1）后重跑。"
}
$env:AITOY_VOLC_KEY = $key
Write-Host ("[凭据] 已就绪（长度 " + $key.Length + "，不回显）")

# ---------------------------------------------------------------- 候选池（从库里取，ASCII 字段）
# 按 ID 形状推断系列 / 语种 / resource；显式给了就不猜。saturn 系（含 *_tob）走 REDACTED。
function Resolve-VoiceMeta {
    param([string]$Voice, [string]$Series = "", [string]$Lang = "", [string]$Resource = "", [string]$Kind = "")
    $s = $Series
    if ([string]::IsNullOrWhiteSpace($s)) {
        $s = "other"
        if ($Voice -match "_uranus_bigtts$") { $s = "uranus" }
        elseif ($Voice -match "_moon_bigtts$") { $s = "moon" }
        elseif ($Voice -match "_mars_bigtts$") { $s = "mars" }
        elseif ($Voice -match "^saturn_" -or $Voice -match "_saturn_bigtts$" -or $Voice -match "_tob$") { $s = "saturn" }
    }
    $l = $Lang
    if ([string]::IsNullOrWhiteSpace($l)) {
        $l = "zh"
        if ($Voice -like "en_*") { $l = "en" }
        elseif ($Voice -like "multi_*") { $l = "es" }
        elseif ($Voice -like "es_*" -or $Voice -like "mx_*") { $l = "es" }
    }
    $r = $Resource
    if ([string]::IsNullOrWhiteSpace($r)) {
        if ($s -eq "uranus" -or $s -eq "saturn") { $r = "REDACTED" } else { $r = "REDACTED" }
    }
    $k = $Kind
    if ([string]::IsNullOrWhiteSpace($k)) { $k = "auto" }
    return [pscustomobject]@{ Voice = $Voice; Series = $s; Lang = $l; Resource = $r; Kind = $k }
}

function Get-Candidates {
    $sql = "USE xiaozhi_esp32_server; SELECT DISTINCT tts_voice FROM ai_tts_voice WHERE tts_voice LIKE '%bigtts%' ORDER BY tts_voice;"
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $rows = & docker exec $DB mysql -uroot -pREDACTED -N -B --default-character-set=utf8mb4 -e $sql 2>$null
    } finally {
        $ErrorActionPreference = $prev
    }
    $list = @()
    foreach ($r in $rows) {
        $v = "$r".Trim()
        if ($v -notmatch "^[a-z0-9_]+_bigtts$") { continue }
        $meta = Resolve-VoiceMeta -Voice $v
        if ($Series -notcontains $meta.Series) { continue }
        if ($Only.Count -gt 0 -and ($Only -notcontains $v)) { continue }
        $list += $meta
    }
    return $list
}

# 显式候选清单：一行 = 音色ID[,测试语种[,resource_id[,类别(native|cross)]]]
# 类别用来区分"原生西语音色"和"拿别语种音色念西语"，CSV 的判定列会照此写，别混着算。
function Get-CandidatesFromFile {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { throw ("找不到候选清单：" + $Path) }
    $list = @()
    $lineNo = 0
    foreach ($raw in [System.IO.File]::ReadAllLines($Path)) {
        $lineNo++
        $line = "$raw".Trim()
        if ($line -eq "" -or $line.StartsWith("#")) { continue }
        $parts = @($line.Split(",") | ForEach-Object { $_.Trim() })
        $voice = $parts[0]
        # 白名单校验：只接受火山音色 ID 的形状，异常值直接拒绝（不让它进命令行）
        if ($voice -notmatch "^[a-z][a-z0-9_\-]{2,60}$") {
            throw ("候选清单第 " + $lineNo + " 行音色 ID 形态异常，拒绝使用：" + $voice)
        }
        $lang = ""; $res = ""; $kind = ""
        if ($parts.Count -gt 1) { $lang = $parts[1] }
        if ($parts.Count -gt 2) { $res = $parts[2] }
        if ($parts.Count -gt 3) { $kind = $parts[3] }
        $list += (Resolve-VoiceMeta -Voice $voice -Lang $lang -Resource $res -Kind $kind)
    }
    return $list
}

$cand = @()
if (-not [string]::IsNullOrWhiteSpace($CandidatesFile)) {
    $cand = @(Get-CandidatesFromFile -Path $CandidatesFile)
    Write-Host ("[候选] 来自显式清单：" + $CandidatesFile + "（不走库目录，也不受 -Series 过滤）")
} else {
    $cand = @(Get-Candidates)
}
if ($cand.Count -eq 0) { throw "候选池为空（检查 -Series / -Only / -CandidatesFile，或本机数据库没起来）" }

# ---------------------------------------------------------------- 台词
$TEXT = @{
    zh = "你好呀，我是你的小玩偶，今天我们一起玩好不好？"
    en = "Hello! I am your little doll. Shall we play together today?"
    es = "¡Hola! Soy tu pequeño peluche. ¿Jugamos juntos hoy?"
}

# ---------------------------------------------------------------- 单次探测
function Invoke-Probe {
    param([string]$Voice, [string]$Lang, [string]$Resource, [string]$AudioDir)

    $tmp = Join-Path $env:TEMP ("volcprobe\" + $Voice + "-" + $Lang)
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $tmp) | Out-Null
    $outFile = Join-Path $tmp ("probe-" + $Lang)

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    # 原生程序（python/ffprobe）往 stderr 写东西是常态：临时降级
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $lines = & $PYEXE $PY --speaker $Voice --text $TEXT[$Lang] --out $outFile --resource-id $Resource --format mp3 2>&1
        $exit = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prev
    }
    $sw.Stop()

    $row = [ordered]@{
        Voice = $Voice; Lang = $Lang; Resource = $Resource
        Ok = $false; Bytes = 0; Seconds = 0; FirstMs = 0; TotalMs = $sw.ElapsedMilliseconds
        File = ""; Error = ""
    }
    $resLine = $lines | Where-Object { "$_" -like "RESULT:*" } | Select-Object -Last 1
    if (-not $resLine) {
        $row.Error = "无 RESULT 输出（exit $exit）"
        return [pscustomobject]$row
    }
    try {
        $obj = ("$resLine".Substring(7).Trim() | ConvertFrom-Json)
    } catch {
        $row.Error = "RESULT 解析失败"
        return [pscustomobject]$row
    }
    if ($obj.ok -ne $true) {
        $row.Error = ("$($obj.error)").Trim()
        if ([string]::IsNullOrWhiteSpace($row.Error)) { $row.Error = "服务端没返回音频" }
        return [pscustomobject]$row
    }
    $row.Ok = $true
    $row.Bytes = [int]$obj.bytes
    if ($obj.first_audio_ms) { $row.FirstMs = [int]$obj.first_audio_ms }

    $src = "$($obj.out)"
    if ($src -and (Test-Path -LiteralPath $src)) {
        $prev2 = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            $dur = & ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 $src 2>$null
        } finally {
            $ErrorActionPreference = $prev2
        }
        if ($dur) { $row.Seconds = [math]::Round([double]$dur, 2) }
        if (-not $SkipAudition) {
            New-Item -ItemType Directory -Force -Path $AudioDir | Out-Null
            $dst = Join-Path $AudioDir ($Voice + ".mp3")
            Copy-Item -LiteralPath $src -Destination $dst -Force
            $row.File = $dst
        }
    }
    if ($row.Seconds -le 0) { $row.Ok = $false; $row.Error = "音频不可解析（ffprobe 读不出时长）" }
    return [pscustomobject]$row
}

# ---------------------------------------------------------------- 跑探测
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
Write-Host ""
Write-Host ("[信息] 候选 " + $cand.Count + " 个 → " + $OutDir)
Write-Host ""

$rows = New-Object System.Collections.ArrayList
$i = 0
foreach ($c in $cand) {
    $i++
    $pct = [int](100 * $i / $cand.Count)
    Write-Host ("[" + $i + "/" + $cand.Count + " " + $pct + "%] " + $c.Voice + " (" + $c.Lang + ")") -NoNewline
    $audioDir = Join-Path $OutDir ("audition\" + $c.Lang)
    $r = Invoke-Probe -Voice $c.Voice -Lang $c.Lang -Resource $c.Resource -AudioDir $audioDir
    [void]$rows.Add([pscustomobject]@{ Series = $c.Series; Kind = $c.Kind; Row = $r })
    if ($r.Ok) { Write-Host ("  → 可用 " + $r.Bytes + " B / " + $r.Seconds + "s") }
    else { Write-Host ("  → 不可用：" + $r.Error) }
    Start-Sleep -Milliseconds $DelayMs
}

# ---------------------------------------------------------------- 西语交叉测试（英/多语种音色念西语）
if (-not $SkipSpanishCrossTest) {
    $cross = @()
    foreach ($c in $cand) {
        if ($c.Kind -eq "cross") { continue }   # 显式清单里已标成交叉的，别重复测
        if ($c.Lang -eq "en" -or $c.Lang -eq "multi") { $cross += $c }
    }
    if ($cross.Count -gt 0) {
        Write-Host ""
        Write-Host ("[信息] 西语交叉测试（" + $cross.Count + " 个英/多语种音色念西语台词）")
        foreach ($c in $cross) {
            Write-Host ("[西语交叉] " + $c.Voice) -NoNewline
            $audioDir = Join-Path $OutDir "audition\es"
            $r = Invoke-Probe -Voice $c.Voice -Lang "es" -Resource $c.Resource -AudioDir $audioDir
            [void]$rows.Add([pscustomobject]@{ Series = $c.Series; Kind = "cross"; Row = $r })
            if ($r.Ok) { Write-Host ("  → 出声 " + $r.Bytes + " B / " + $r.Seconds + "s（是否像西语要人耳听）") }
            else { Write-Host ("  → 不可用：" + $r.Error) }
            Start-Sleep -Milliseconds $DelayMs
        }
    }
}

# ---------------------------------------------------------------- CSV
$csv = Join-Path $OutDir "可用音色.csv"
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("音色ID,系列,resource_id,测试语种,结果,音频字节数,时长s,首字ms,总耗时ms,判定,试听文件,备注,类别")
foreach ($item in $rows) {
    $r = $item.Row
    $verdict = "不可用"
    if ($r.Ok) {
        # 西语行分两种：native = 官方西语音色（可直接用）；其余（含 cross）= 拿别语种音色念西语，口音要人耳听。
        if ($r.Lang -eq "es" -and $item.Kind -ne "native") { $verdict = "出声（待听）" } else { $verdict = "可用" }
    }
    $cells = @(
        $r.Voice, $item.Series, $r.Resource, $r.Lang,
        ($(if ($r.Ok) { "ok" } else { "fail" })),
        $r.Bytes, $r.Seconds, $r.FirstMs, $r.TotalMs, $verdict,
        $r.File, ($r.Error -replace ",", "，"), $item.Kind
    )
    [void]$sb.AppendLine(($cells -join ","))
}
$utf8bom = New-Object System.Text.UTF8Encoding($true)
[System.IO.File]::WriteAllText($csv, $sb.ToString(), $utf8bom)

# ---------------------------------------------------------------- README
$okRows = @($rows | Where-Object { $_.Row.Ok })
$zhOk = @($okRows | Where-Object { $_.Row.Lang -eq "zh" } | ForEach-Object { $_.Row.Voice } | Sort-Object -Unique)
$enOk = @($okRows | Where-Object { $_.Row.Lang -eq "en" } | ForEach-Object { $_.Row.Voice } | Sort-Object -Unique)
$esOk = @($okRows | Where-Object { $_.Row.Lang -eq "es" } | ForEach-Object { $_.Row.Voice } | Sort-Object -Unique)
$esNative = @($okRows | Where-Object { $_.Row.Lang -eq "es" -and $_.Kind -eq "native" } | ForEach-Object { $_.Row.Voice } | Sort-Object -Unique)
$esCross = @($okRows | Where-Object { $_.Row.Lang -eq "es" -and $_.Kind -ne "native" } | ForEach-Object { $_.Row.Voice } | Sort-Object -Unique)

$readme = New-Object System.Text.StringBuilder
[void]$readme.AppendLine("# 火山音色探测 · 自动生成摘要（" + (Get-Date -Format "yyyy-MM-dd HH:mm") + "）")
[void]$readme.AppendLine("")
[void]$readme.AppendLine("注意：本文件是脚本每次重跑的自动摘要；**人工结论写在同目录的 README.md**" + "（含「控制台目录不完整」那条教训与各语种清单），别覆盖它。")
[void]$readme.AppendLine("")
[void]$readme.AppendLine("只读探测：每个音色合成一句台词，能出声（字节数 > 0 且可解析）即视为已授权。")
[void]$readme.AppendLine("")
[void]$readme.AppendLine("## 怎么听")
[void]$readme.AppendLine("")
[void]$readme.AppendLine("1. 打开 ``audition\zh``、``audition\en``、``audition\es`` 三个文件夹，直接双击 mp3。")
[void]$readme.AppendLine("2. 对照 ``可用音色.csv`` 看每个文件的字节数/时长/服务端报错原文。")
[void]$readme.AppendLine("")
[void]$readme.AppendLine("## 结论摘要")
[void]$readme.AppendLine("")
[void]$readme.AppendLine("- 中文可用：" + $zhOk.Count + " 个")
[void]$readme.AppendLine("- 英文可用：" + $enOk.Count + " 个")
[void]$readme.AppendLine("- 西语出声：" + $esOk.Count + " 个（原生西语音色 " + $esNative.Count + " 个 / 交叉念西语 " + $esCross.Count + " 个）")
[void]$readme.AppendLine("  - 原生（类别=native）：官方西语音色，可直接用。")
[void]$readme.AppendLine("  - 交叉（类别=cross）：拿中/英音色念西语，出声不代表口音能接受，必须人耳听 ``audition\es``。")
[void]$readme.AppendLine("")
[void]$readme.AppendLine("## 注意")
[void]$readme.AppendLine("")
[void]$readme.AppendLine("- ``uranus`` 系列走 resource ``REDACTED``（与云端现役一致）；``moon``/``mars`` 系列走 ``REDACTED``。")
[void]$readme.AppendLine("- 西语交叉测试是拿英/多语种音色念西语台词，出声不代表口音能接受，必须人耳听。")
[void]$readme.AppendLine("- 目录里有 ≠ 已授权：CSV 里 fail 的那些就是没授权的（服务端报错原文在备注列）。")
$utf8bom2 = New-Object System.Text.UTF8Encoding($true)
[System.IO.File]::WriteAllText((Join-Path $OutDir "README-自动生成.md"), $readme.ToString(), $utf8bom2)

# ---------------------------------------------------------------- 汇总
Write-Host ""
Write-Host "================ 汇总 ================"
Write-Host ("中文可用 " + $zhOk.Count + " / 英文可用 " + $enOk.Count + " / 西语出声 " + $esOk.Count + "（原生 " + $esNative.Count + "）")
if ($esNative.Count -gt 0) { Write-Host ("西语原生候选：" + ($esNative -join ", ")) }
if ($esCross.Count -gt 0) { Write-Host ("西语交叉候选（要人耳听口音）：" + ($esCross.Count) + " 个，见 audition\es") }
Write-Host ("报表：" + $csv)
Write-Host ("试听：" + (Join-Path $OutDir "audition"))
if ($zhOk.Count + $enOk.Count + $esOk.Count -eq 0) {
    Write-Host "[失败] 一个可用音色都没有：先检查授权与 Key"
    exit 1
}
exit 0
