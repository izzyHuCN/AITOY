# ===================================================================
#  ESP-Spot 玩偶语音包生成器 —— 双引擎：edge-tts（旧/回滚）与 火山（豆包）2.0（现役）
#
#  契约不变：读 <role>/<lang>/lines.json，写 <role>/<lang>/ogg/*.ogg（Opus/16kHz/24kbps/60ms），
#  可选 -Install 装进固件工程。音色/语速/变调/回声全部来自 voices.json（唯一真源）。
#
#  用法：
#     powershell -NoProfile -ExecutionPolicy Bypass -File make-pack-tts.ps1 -Role bear -Lang zh
#     ... -Engine edge            强制用 edge-tts（回滚用；voices.json 里保留着 edge 字段）
#     ... -Engine volc            强制用火山
#     ... [-Install] [-KeepTts]
#     ... -OnlyKeys hand_1,hand_2  只渲染这几条（加新部位用；**已定稿的老音频一条都不重渲染**）
#
#  滤镜链（**本地与云端必须同序**）：fx（如幽灵的 aecho）→ rubberband 变调 → loudnorm -18
#  rubberband 固定用 `formant=shifted`：实测语义是"**共振峰跟着音高一起搬**"（不是"保共振峰"，
#  保共振峰是 preserved）；详见下面 $preFilters 处的注释。改用 preserved 会让已定稿音频全部失效。
#  火山腿直接调用同目录的 volc_tts.py —— 与"云端双向流式"同 endpoint/同鉴权/同 resource_id，
#  这样"触摸时的声音"和"对话时的声音"才是同一把嗓子。
# ===================================================================
param(
    [Parameter(Mandatory=$true)][string]$Role,
    [Parameter(Mandatory=$true)][ValidateSet("zh", "en", "es")][string]$Lang,
    [ValidateSet("auto", "edge", "volc")][string]$Engine = "auto",
    [string]$FirmwarePackDir = "C:\AITOY\esp-spot\example\xiaozhi_wakeword_up\main\doll_voice_pack",
    [switch]$Install,
    [switch]$KeepTts,
    # 只渲染指定的键（单个或 -OnlyKeys hand_1,hand_2,foot_1,foot_2,head_1,head_2）。
    # 用途：给已定稿人设**加新部位**时不重渲染老音频 —— volc TTS 不可字节复现，
    # 重跑会让用户已审听通过的音频变样。不传 = 与改动前完全一致（渲染全部键）。
    [string[]]$OnlyKeys = @()
)

$ErrorActionPreference = "Stop"

if ($Role -notmatch '^[a-z0-9_]{1,24}$') { throw "invalid role name: $Role" }

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$VOLC = Join-Path $scriptDir "volc_tts.py"

# edge_tts 只装在 Python 3.7-32 里（系统 python 3.12 没有）—— 这里显式找一个能 import edge_tts 的解释器
function Resolve-TtsPython {
    $cands = New-Object System.Collections.ArrayList
    if ($env:AITOY_TTS_PYTHON) { [void]$cands.Add($env:AITOY_TTS_PYTHON) }
    $cmd = Get-Command python -ErrorAction SilentlyContinue
    if ($cmd) { [void]$cands.Add($cmd.Source) }
    [void]$cands.Add("C:\Users\26922\AppData\Local\Programs\Python\Python37-32\python.exe")
    foreach ($c in $cands) {
        if (-not $c -or -not (Test-Path $c)) { continue }
        $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
        & $c -c "import edge_tts" 2>&1 | Out-Null
        $code = $LASTEXITCODE
        $ErrorActionPreference = $prev
        if ($code -eq 0) { return $c }
    }
    return ""
}

# 火山单 Key：只从环境变量或本机数据库读，不写进文件、不打印
function Get-VolcKey {
    if (-not [string]::IsNullOrWhiteSpace($env:AITOY_VOLC_KEY)) { return $env:AITOY_VOLC_KEY.Trim() }
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try {
        $sql = "USE xiaozhi_esp32_server; SELECT JSON_UNQUOTE(JSON_EXTRACT(config_json,'$.access_token')) FROM ai_model_config WHERE id='TTS_HuoshanApiKey';"
        $raw = & docker exec xiaozhi-esp32-server-db mysql -uroot -pREDACTED -N -B -e $sql 2>$null
        $k = ($raw | Where-Object { $_ -and $_.Trim().Length -gt 10 } | Select-Object -First 1)
        if ($k) { return $k.Trim() }
    } finally { $ErrorActionPreference = $prev }
    return ""
}

$packDir = Join-Path $scriptDir (Join-Path $Role $Lang)
$linesPath = Join-Path $packDir "lines.json"
if (-not (Test-Path $linesPath)) { throw "missing $linesPath" }

$voices = [System.IO.File]::ReadAllText((Join-Path $scriptDir "voices.json")) | ConvertFrom-Json
$roleCfg = $voices.$Role
if ($null -eq $roleCfg) { throw "role $Role is not defined in voices.json" }
$cfg = $roleCfg.$Lang
if ($null -eq $cfg) { throw "role $Role has no $Lang variant" }

# 引擎选择：-Engine auto 时看 voices.json 的 engine 字段（缺省 edge）
$useEngine = $Engine
if ($useEngine -eq "auto") {
    $useEngine = "edge"
    if ($cfg.PSObject.Properties.Name -contains "engine" -and $cfg.engine) { $useEngine = [string]$cfg.engine }
}

$voice = [string]$cfg.voice
$rateArg = "{0}{1}%" -f $(if ([int]$cfg.rate -ge 0) { "+" } else { "" }), [int]$cfg.rate
$pitch = [string]$cfg.pitch
$fx = ""
if ($cfg.PSObject.Properties.Name -contains "fx" -and $cfg.fx) { $fx = [string]$cfg.fx }

# 滤镜链顺序与云端一致：fx 在最前，然后变调，最后响度归一
# 响度用**单遍 loudnorm**（v1，2026-09-27 用户定稿 —— 与现役 135 套的处理保持一致，
# 避免"验收过的声音又变了"；句尾轻字问题由尾音垫解决）。
$preFilters = @()
if ($fx -ne "") { $preFilters += $fx }
# ⚠️ formant 语义（实测 `ffmpeg -h filter=rubberband`）：**shifted(0) = 共振峰跟着音高一起搬，
# preserved(1) = 保共振峰**。下面这行固定用 shifted（不是"保共振峰"），实测小系数下两者差别 <2%，
# 继续用 shifted 以免 135 套已定稿音频全部失效；要换 preserved 必须先重出全量音频并重验收。
if ([double]$pitch -ne 1.0) { $preFilters += ("rubberband=pitch={0}:formant=shifted" -f $pitch) }
$preChainStr = $preFilters -join ","
$LOUDNESS = "I=-10:TP=-1.0:LRA=11"
# 尾音垫（2026-09-27 加）：真机试听发现"每句话最后一个字像被截断"。体检 210 段发现
# 末尾静音**全是 0.00 秒**（每句都贴着自己的最后一个字结尾）→ 设备端任何一点尾巴损耗都会吃掉字。
# 统一在响度之后追加 0.5 秒静音（audible 内容不变，只把字"包"在静音里）。
$PAD_SECONDS = 0.5
$renderFilter = if ($preChainStr -ne "") { "$preChainStr,loudnorm=$LOUDNESS,apad=pad_dur=$PAD_SECONDS" } else { "loudnorm=$LOUDNESS,apad=pad_dur=$PAD_SECONDS" }

$lines = [System.IO.File]::ReadAllText($linesPath) | ConvertFrom-Json

# 期望条数 = 本套 lines.json 里**非 "_" 开头的键**（键名即固件里查找的文件名，_开头的是注释键）。
# 加新部位（手/脚/头…）不用改本脚本：只要 lines.json 里加了键，这里就自动跟着变。
$fullClips = @($lines.PSObject.Properties | Where-Object { $_.Name -notlike "_*" }).Count

# ---- -OnlyKeys（2026-09-28 加）：只渲染指定的键 ---------------------------------
# 为什么需要：volc TTS **不可字节复现** —— 同一句话重合成的音频和上一次不一样。
# 135 套已通过人耳审核的音频一旦重渲染就等于"又变了"，所以加新部位（hand_/foot_/head_）时
# 只跑新键，老键一条都不碰。
# 传了 -OnlyKeys：列表里出现 lines.json 里**不存在**的键 → 友好报错退出（不静默跳过 ——
# 静默跳过 = 以为渲染了其实没有，等装上真机才发现那一条没声音）。
# 不传：$partial = $false，$renderSet 保持全量，行为与加这个参数之前完全一致。
$renderSet = @($lines.PSObject.Properties | Where-Object { $_.Name -notlike "_*" } | ForEach-Object { $_.Name })
$onlyList = @()
foreach ($k in @($OnlyKeys)) {
    # 允许 -OnlyKeys "hand_1, hand_2" 这种带引号/逗号/空格的写法，也允许数组
    foreach ($part in ([string]$k -split ",")) {
        $t = $part.Trim()
        if ($t -ne "" -and $t -notin $onlyList) { $onlyList += $t }
    }
}
$partial = ($onlyList.Count -gt 0)
if ($partial) {
    $unknown = @($onlyList | Where-Object { $_ -notin $renderSet })
    if ($unknown.Count -gt 0) {
        throw ("-OnlyKeys 里有本套不存在的键：{0}`n  {1}/{2} 的 lines.json 里可用的键共 {3} 个：{4}`n  （键名要与 lines.json 完全一致；键名即固件里查找的文件名）" -f ($unknown -join ", "), $Role, $Lang, $renderSet.Count, ($renderSet -join ", "))
    }
    $renderSet = $onlyList
}
# 闸门用的"本次期望条数"：给了 -OnlyKeys 就是列表长度，没给就是 lines.json 的全量键数
$expectedClips = $renderSet.Count

$ttsDir = Join-Path $packDir "tts"
$oggDir = Join-Path $packDir "ogg"
foreach ($d in @($ttsDir, $oggDir)) {
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d | Out-Null }
}

if ($useEngine -eq "volc") {
    if (-not (Test-Path $VOLC)) { throw "找不到火山合成腿：$VOLC" }
    $key = Get-VolcKey
    if ([string]::IsNullOrWhiteSpace($key)) {
        throw "没拿到火山 Key：先启动本机自建栈（测试菜单第 8 项），或设置环境变量 AITOY_VOLC_KEY"
    }
    $env:AITOY_VOLC_KEY = $key
    $volcVoice = [string]$cfg.volc_voice
    if ([string]::IsNullOrWhiteSpace($volcVoice)) { throw "$Role/$Lang 的 voices.json 里没有 volc_voice" }
    $speechRate = [int]$cfg.speech_rate
    Write-Host ("role={0}  lang={1}  engine=volc  voice={2}  speech_rate={3}  pitch={4}" -f $Role, $Lang, $volcVoice, $speechRate, $pitch)
    Write-Host ("  滤镜链: {0}  →  单遍 loudnorm(-18 LUFS)  →  尾垫 {1}s" -f $(if ($preChainStr) { $preChainStr } else { "(无)" }), $PAD_SECONDS)
} else {
    $py = Resolve-TtsPython
    if ($py -eq "") { throw "找不到带 edge_tts 的 python（回滚引擎不可用）" }
    Write-Host ("role={0}  lang={1}  engine=edge  voice={2}  rate={3}  pitch={4}" -f $Role, $Lang, $voice, $rateArg, $pitch)
    Write-Host ("  滤镜链: {0}  →  单遍 loudnorm(-18 LUFS)  →  尾垫 {1}s" -f $(if ($preChainStr) { $preChainStr } else { "(无)" }), $PAD_SECONDS)
}

if ($partial) {
    Write-Host ("  部分渲染：只跑 -OnlyKeys 指定的 {0} 条，其余 {1} 条 ogg 一条都不碰" -f $onlyList.Count, ($fullClips - $onlyList.Count))
    Write-Host ("  only: {0}" -f ($onlyList -join ","))
}

$clipNames = @()
$over = 0
$tailBad = 0
$total = 0

# 末尾静音长度：解析 silencedetect 区间，取"一直延续到文件末尾"的那一段
function Get-TailSilenceSecs {
    param([string]$File, [double]$Duration)
    # 注意：silencedetect 的输出是 INFO 级 —— 用 -v error 会把它的结果全吞掉（踩过）
    $out = & ffmpeg -v info -i $File -af "silencedetect=n=-45dB:d=0.03" -f null - 2>&1
    $cur = -1.0
    $intervals = @()
    foreach ($l in @($out)) {
        $s = "$l"
        if ($s -match "silence_start:\s*([0-9.]+)") { $cur = [double]$Matches[1] }
        elseif ($s -match "silence_end:\s*([0-9.]+)") {
            if ($cur -ge 0) { $intervals += , @($cur, [double]$Matches[1]); $cur = -1.0 }
        }
    }
    if ($cur -ge 0) { $intervals += , @($cur, -1.0) }   # 没闭合 = 一直延续到文件末尾
    if ($intervals.Count -eq 0) { return 0.0 }
    $last = $intervals[$intervals.Count - 1]
    # 末尾不是静音（静音区间在文件末之外结束）→ 没有尾垫
    if (-not ($last[1] -lt 0 -or $last[1] -ge ($Duration - 0.25))) { return 0.0 }
    # 向前合并"紧挨着的"静音段：垫里偶尔有一点小杂音会把一段切成两段，
    # 只看最后一段会把 0.5s 的垫测成 0.3s（duck-es/nose_long 就这么被误判过）
    $start = $last[0]
    for ($k = $intervals.Count - 2; $k -ge 0; $k--) {
        $gap = $start - $intervals[$k][1]
        if ($gap -ge 0 -and $gap -lt 0.25) { $start = $intervals[$k][0] } else { break }
    }
    return [math]::Round($Duration - $start, 3)
}

# 量一段音频的 loudnorm 量测值（input_i / input_tp / input_lra / input_thresh）。
# 用途一：判断响度是否离群（|input_i − (−18)| > 2.0），见下面渲染处的补偿；
# 用途二：把量测值**回填**给第二遍 loudnorm（ffmpeg 官方的"真两遍"写法），见补偿处注释。
# ⚠️ 量出来的是**含 0.5s 尾垫**的整段响度 —— 判据对全部片段一致，不影响比较。
# 静音输入时 input_i 是 "-inf"，匹配不上 → 返回 $null（调用方跳过补偿）。
# 数字保留**字符串**形态（来自 ffmpeg 的 JSON，小数点固定是 '.'）：直接拼进滤镜串，
# 不经过本地化数字格式化，避免某些区域设置把小数点写成逗号。
function Get-LoudnormStats {
    param([string]$File)
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try {
        # loudnorm 的 print_format=json 走 stderr（INFO 级），必须 -v info（-v error 会全吞掉）
        # ⚠️ 必须写 ${LOUDNESS}：双引号里 "$LOUDNESS:print_format" 会被 PS 当成"作用域限定变量名"
        #   整个吃掉（实测展开成空 → 滤镜变成 `loudnorm==json` → ffmpeg 报错 → 静默不补偿，踩过）
        $out = & ffmpeg -v info -i $File -af "loudnorm=${LOUDNESS}:print_format=json" -f null - 2>&1
    } finally { $ErrorActionPreference = $prev }
    $txt = (@($out) | ForEach-Object { "$_" }) -join "`n"
    $st = @{}
    foreach ($k in @("input_i", "input_tp", "input_lra", "input_thresh")) {
        if ($txt -match ('"{0}"\s*:\s*"(-?[0-9]+(?:\.[0-9]+)?)"' -f $k)) { $st[$k] = $Matches[1] } else { return $null }
    }
    return $st
}

# 解析用：上面那些量测值是字符串，比较大小前统一按不变区域设置转成 double
$INV = [System.Globalization.CultureInfo]::InvariantCulture

# 从这里开始调用原生工具：它们的 stderr 会被 PS 当致命错误，统一按退出码判定
$ErrorActionPreference = "Continue"
foreach ($prop in $lines.PSObject.Properties) {
    if ($prop.Name -like "_*") { continue }
    $name = $prop.Name
    # -OnlyKeys 模式：不在列表里的键直接跳过（已定稿的音频**一个字节都不重渲染**）
    if ($partial -and $name -notin $onlyList) { continue }
    if ($name -notmatch '^[a-z0-9_]{1,32}$') { throw "unsafe clip name: $name" }
    $text = [string]$prop.Value
    if ([string]::IsNullOrWhiteSpace($text)) { continue }

    # 截断闸门：火山偶发返回"大小够、能解码、但没念完"的截断音频（交接文档坑 15；
    # 2026-09-27 定位到主因是合成腿收流阈值过小，已改 volc_tts.py 的 IDLE_STOP_SECONDS 1.5→6.0）。
    # 这里只拦**明显**截断：期望时长 = 字数 × 每秒字数。
    # 常数按 2026-09-27 实测重新标定（原 0.28/0.095 偏慢 1.5~1.8 倍，会把正常片段误判成"缺内容"）：
    # 中文 ~0.20 s/字、英/西 ~0.062 s/字符（对应 edge-tts 同文本对照实测）。
    $rateForLen = if ($useEngine -eq "volc") { [int]$speechRate } else { [int]$cfg.rate }
    $isCjk = ($text -match "[\u4e00-\u9fff]")
    $perChar = if ($isCjk) { 0.20 } else { 0.062 }
    $expectedMin = [double]($text.Length * $perChar * 0.35 * (1.0 + ($rateForLen / 100.0)))
    if ($expectedMin -lt 0.6) { $expectedMin = 0.6 }
    # 收流下限（2026-09-27 用户要求）：句子里有停顿很正常，不能把停顿当句尾。
    # 传给合成腿的 --min-speech = 应有长度 × 0.6 —— 没收到这么多语音之前，停多久都不收流。
    $minSpeech = [math]::Round(0.6 * $text.Length * $perChar / (1.0 + ($rateForLen / 100.0)), 2)
    # 上界闸门（2026-09-27 加）：服务端偶发把一句合成成"近两倍长"的异常音频
    # （实测 bear-es/belly_2：29 字符的句子返回 9.32 秒，重合成只要 5.33 秒）。
    # ⚠️ 2026-09-27 二修：原来用 2.0 倍/4 秒地板 —— 太紧，把慢速音色（-14~-20 的
    #   tree/skeleton/duck/pumpkin 等）的正常长句全判成"异常偏长"，13 个槽位因此重跑失败。
    #   实测这些音色比 0.062 的校准常数慢 1.2~1.5 倍，故放宽到 **3.5 倍 / 8 秒地板**：
    #   真正的服务端翻倍异常（9.3s、12.6s、21s 那几例）照样抓得住，慢速音色不再误杀。
    $expectedMax = [math]::Max(8.0, 3.5 * $text.Length * $perChar / (1.0 + ($rateForLen / 100.0)))

    $mp3 = Join-Path $ttsDir "$name.mp3"
    $ogg = Join-Path $oggDir "$name.ogg"
    if (Test-Path $mp3) { Remove-Item $mp3 -Force }
    if (Test-Path $ogg) { Remove-Item $ogg -Force }

    $ttsOk = $false
    $errText = ""
    for ($try = 1; $try -le 3; $try++) {
        if (Test-Path $mp3) { Remove-Item $mp3 -Force }
        if ($useEngine -eq "volc") {
            # 文本走文件：句子里有撇号/引号时命令行传参会炸
            $txt = Join-Path $ttsDir ("$name.txt")
            [System.IO.File]::WriteAllText($txt, $text, (New-Object System.Text.UTF8Encoding($false)))
            $out = & python $VOLC --speaker $volcVoice --text-file $txt --out $mp3 --format mp3 `
                       --sample-rate 24000 --speech-rate $speechRate --min-speech $minSpeech 2>&1
            $resLine = @($out | Where-Object { "$_" -like "RESULT:*" }) | Select-Object -Last 1
            if ($resLine -and $resLine -match '"error":\s*"([^"]*)"') { $errText = $Matches[1] }
        } else {
            & $py -m edge_tts --voice $voice "--rate=$rateArg" --text $text --write-media $mp3 2>&1 | Out-Null
            $resLine = ""
        }
        $ttsCode = $LASTEXITCODE
        $sizeOk = ((Test-Path $mp3) -and (Get-Item $mp3).Length -gt 1024)
        # 火山偶尔会返回截断的 mp3（大小够但解不开）→ 用 ffprobe 验一次；再加上"不能太短"的闸门
        $probeOk = $false
        $rawSec = 0.0
        if ($sizeOk) {
            $d = & ffprobe -v error -show_entries format=duration -of csv=p=0 $mp3 2>&1
            if ($d -and "$d" -match "^[0-9.]+$" -and [double]$d -gt 0.2) { $probeOk = $true; $rawSec = [double]$d }
        }
        $lenOk = ($probeOk -and $rawSec -ge $expectedMin -and $rawSec -le $expectedMax)
        if ($ttsCode -eq 0 -and $sizeOk -and $probeOk -and $lenOk) { $ttsOk = $true; break }
        if (-not $sizeOk -and $ttsCode -eq 0) { $ttsCode = 1 }
        $why = ""
        if ($errText) { $why = "  ($errText)" }
        elseif ($probeOk -and -not $lenOk) {
            if ($rawSec -lt $expectedMin) { $why = ("  (疑似截断 {0:N2}s < 下限 {1:N2}s)" -f $rawSec, $expectedMin) }
            else { $why = ("  (疑似异常偏长 {0:N2}s > 上限 {1:N2}s)" -f $rawSec, $expectedMax) }
        }
        Write-Host ("  retry {0} on {1}{2}" -f $try, $name, $why)
        # 退避：火山对"连开 session"会瞬时限流（2/5/10 秒逐级等）
        Start-Sleep -Seconds @(2, 5, 10)[[Math]::Min($try - 1, 2)]
    }
    # ---- 偏短拆段修复（2026-09-27）----------------------------------------
    # 已确诊：火山双向流式对**长/多子句**文本只合成一部分（客户端已等满 --timeout 60，
    # 服务端就只发那么多音频 —— 不是收流阈值的问题，volc_tts.py 的 IDLE_STOP 已到 8 秒）。
    # 实测（en_female_allison_uranus_bigtts / speech_rate=12）：
    #   "Careful, my nose jingles when you poke it!"（42 字符）→ 1.98~2.30s（应 ~3.3s）
    #   "Careful, my nose jingles."（24 字符）              → 2.78s（完整 ✓）
    # 注意**不能**用闸门的 0.35 倍当下限来抓它（砍掉半句照样过闸）。
    # ⚠️ 2026-09-27 修：门槛原为 0.7 —— 当时 perChar 常数偏慢 1.5~1.8 倍（见上方标定注释），
    #   大量正常英文段被误判"偏短"走了拆段拼接，接缝听感明显（用户真机反馈"断断续续/卡顿"；
    #   中文段因句子短没触发，所以中文全部通过）。常数已校准 + 收流尾巴已修，
    #   门槛收紧到 **0.45**：只有"真缺一大截"才拆段，正常句子一律保留整句（无缝）。
    # 修复 = 按标点切段 → 逐段合成（同一个音色/语速）→ 重编码拼成一条。内容一字不改，只是分段念。
    $expectedLen = $text.Length * $perChar / (1.0 + ($rateForLen / 100.0))
    if ($useEngine -eq "volc" -and $probeOk -and $rawSec -lt (0.45 * $expectedLen)) {
        $segs = @([regex]::Split($text, '(?<=[。！？；，、.!?;,:])\s*') | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" })
        if ($segs.Count -lt 2) {
            Write-Host ("  [拆段修复] {0} 无标点可切（{1:N2}s / 应有 ~{2:N2}s），保留原音频" -f $name, $rawSec, $expectedLen)
        } else {
            $beforeSec = $rawSec
            # 段间 0.1 秒静音：切点都在标点上，直接硬接会"赶"，垫一点点更像原句的停顿
            $gapFile = Join-Path $ttsDir "_gap0.1s.mp3"
            if (-not (Test-Path $gapFile)) {
                & ffmpeg -y -v error -f lavfi -i "anullsrc=r=24000:cl=mono" -t 0.1 -c:a libmp3lame -b:a 64k "$gapFile" 2>&1 | Out-Null
            }
            $gapOk = ((Test-Path $gapFile) -and (Get-Item $gapFile).Length -gt 512)
            $segFiles = @()
            $segOk = $true
            for ($si = 0; $si -lt $segs.Count; $si++) {
                $segText = [string]$segs[$si]
                $segFile = Join-Path $ttsDir ("{0}_s{1:d2}.mp3" -f $name, $si)
                $segTxt = Join-Path $ttsDir ("{0}_s{1:d2}.txt" -f $name, $si)
                [System.IO.File]::WriteAllText($segTxt, $segText, (New-Object System.Text.UTF8Encoding($false)))
                $segMin = [math]::Round(0.6 * $segText.Length * $perChar / (1.0 + ($rateForLen / 100.0)), 2)
                $segGot = $false
                for ($st = 1; $st -le 2; $st++) {
                    if (Test-Path $segFile) { Remove-Item $segFile -Force }
                    & python $VOLC --speaker $volcVoice --text-file $segTxt --out $segFile --format mp3 `
                              --sample-rate 24000 --speech-rate $speechRate --min-speech $segMin --timeout 60 2>&1 | Out-Null
                    if ($LASTEXITCODE -eq 0 -and (Test-Path $segFile) -and (Get-Item $segFile).Length -gt 1024) {
                        $sd = & ffprobe -v error -show_entries format=duration -of csv=p=0 $segFile 2>&1
                        if ($sd -and "$sd" -match "^[0-9.]+$" -and [double]$sd -gt 0.2) { $segGot = $true; break }
                    }
                    if ($st -lt 2) { Start-Sleep -Seconds 2 }
                }
                if (-not $segGot) { $segOk = $false; break }
                if ($segFiles.Count -gt 0 -and $gapOk) { $segFiles += $gapFile }
                $segFiles += $segFile
            }
            if (-not $segOk) {
                Write-Host ("  [拆段修复] {0} 第 {1}/{2} 段合成失败，保留原音频 {3:N2}s" -f $name, ($segFiles.Count + 1), $segs.Count, $beforeSec)
            } else {
                $concatList = Join-Path $ttsDir ("{0}_concat.txt" -f $name)
                $listLines = @()
                foreach ($sf in $segFiles) { $listLines += ("file '{0}'" -f ($sf -replace '\\', '/')) }
                [System.IO.File]::WriteAllLines($concatList, $listLines, (New-Object System.Text.UTF8Encoding($false)))
                $joined = Join-Path $ttsDir ("{0}_joined.mp3" -f $name)
                if (Test-Path $joined) { Remove-Item $joined -Force }
                # 必须**重编码**拼接：-c copy 会因为各段 mp3 帧头时间戳重置而报
                # "non monotonically increasing dts" 直接失败
                & ffmpeg -y -v error -f concat -safe 0 -i $concatList -c:a libmp3lame -b:a 64k -ar 24000 -ac 1 "$joined" 2>&1 | Out-Null
                $joinedSec = 0.0
                if ($LASTEXITCODE -eq 0 -and (Test-Path $joined)) {
                    $jd = & ffprobe -v error -show_entries format=duration -of csv=p=0 $joined 2>&1
                    if ($jd -and "$jd" -match "^[0-9.]+$") { $joinedSec = [double]$jd }
                }
                if ($joinedSec -gt $beforeSec) {
                    # 只有真的更长才换 —— 拼接本身也可能遇到同样的服务端抽风，别越修越短
                    $mp3 = $joined                      # 交给后面原有的滤镜链与时长检查
                    $rawSec = $joinedSec
                    $ttsOk = $true
                    $stillShort = if ($joinedSec -lt (0.45 * $expectedLen)) { "  <-- 仍偏短（服务端还是没发完）" } else { "" }
                    Write-Host ("  [拆段修复] {0} → {1} 段，重新合成后 {2:N2}s（整句原样 {3:N2}s，应有 ~{4:N2}s）{5}" -f $name, $segs.Count, $joinedSec, $beforeSec, $expectedLen, $stillShort)
                } elseif ($joinedSec -gt 0.2) {
                    Write-Host ("  [拆段修复] {0} 拼接只有 {1:N2}s，不比整句 {2:N2}s 长，保留整句" -f $name, $joinedSec, $beforeSec)
                } else {
                    Write-Host ("  [拆段修复] {0} 拼接失败（ffmpeg 非 0），保留原音频 {1:N2}s" -f $name, $beforeSec)
                }
            }
        }
    }
    if (-not $ttsOk) { throw ("TTS failed on {0} (engine={1}{2})" -f $name, $useEngine, $(if ($errText) { ", $errText" } else { "" })) }

    # 编成固件要的 16k/24kbps/60ms Opus（链 = fx → rubberband → loudnorm(-18) → 尾垫）
    & ffmpeg -y -v error -i "$mp3" -af "$renderFilter" -c:a libopus -b:a 24k -ac 1 -ar 16000 -frame_duration 60 "$ogg" 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $ogg)) { throw "ffmpeg failed on $name" }

    # ---- 响度离群补偿（2026-09-27 用户要求）--------------------------------
    # 单遍 loudnorm 对**短段/密段**收敛不足：实测 beard-es 有 3 段停在 −25.6 / −25.0 / −24.4
    # LUFS（同槽其它段 −17.6 起）→ 段间差 8 dB，听感就是"有些句子明显更小声"。
    # 补偿 = 拿**同一个 ogg** 再走一遍 loudnorm，但用 ffmpeg 官方的**真两遍**写法：把上面量到的
    # measured_I/TP/LRA/thresh 回填（**目标参数没变**，仍是 $LOUDNESS = I=-18:TP=-1.5:LRA=11）。
    # 为什么不"把同一条单遍链再跑一遍"：实测对**偏大声**的段不收敛 —— reindeer-zh/belly_3 连跑
    # 3 遍是 −15.71 → −15.72 → −15.80；回填量测值后**同一次**就到 −18.13。
    # ⚠️ 第二遍**不加 apad**：尾垫第一遍已经垫好，再来一次就变 1.0s。
    # 判据 |I − (−18)| > 2.0 才动；**在范围内 → 一个字节都不改**（已通过验收的音频原样保留）。
    # 仍收不回来的只剩**真峰顶到 TP 天花板**的密段（实测 tree-es/nose_1 I=−23.0 TP=−1.93
    # LRA=0.00：单遍xN / measured 动态 / measured 线性 四种写法全停在 −22.81）—— 要它到 −18
    # 得额外加增益+限幅，那属于改音频参数，管线不碰（此时下面日志里的"补偿后"就是物理极限）。
    $st = Get-LoudnormStats -File $ogg
    if ($null -ne $st) {
        $lufsBefore = [double]::Parse($st["input_i"], $INV)
        if ([math]::Abs($lufsBefore + 18.0) -gt 2.0) {
            $tmpOgg = Join-Path $ttsDir ("_lufsfix_{0}.ogg" -f $name)
            if (Test-Path $tmpOgg) { Remove-Item $tmpOgg -Force }
            # 只重跑 loudnorm（fx/rubberband 不重跑：变调和回声再走一遍会变成双倍效果）
            $fixFilter = "loudnorm=${LOUDNESS}:measured_I=$($st['input_i']):measured_TP=$($st['input_tp']):measured_LRA=$($st['input_lra']):measured_thresh=$($st['input_thresh'])"
            & ffmpeg -y -v error -i "$ogg" -af $fixFilter -c:a libopus -b:a 24k -ac 1 -ar 16000 -frame_duration 60 "$tmpOgg" 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0 -and (Test-Path $tmpOgg) -and (Get-Item $tmpOgg).Length -gt 1024) {
                $st2 = Get-LoudnormStats -File $tmpOgg    # 写回前先量，日志里的"补偿后"是实测值
                [System.IO.File]::Copy($tmpOgg, $ogg, $true)
                Remove-Item $tmpOgg -Force
                $afterStr = if ($null -ne $st2) { "{0:N1}" -f ([double]::Parse($st2["input_i"], $INV)) } else { "?" }
                Write-Host ("  [响度补偿] {0} {1:N1} → {2} LUFS" -f $name, $lufsBefore, $afterStr)
            } else {
                if (Test-Path $tmpOgg) { Remove-Item $tmpOgg -Force }
                Write-Host ("  [响度补偿] {0} 第二遍没成功（{1:N1} LUFS），保留第一遍音频" -f $name, $lufsBefore)
            }
        }
    }

    $size = (Get-Item $ogg).Length
    $secs = [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 "$ogg" 2>&1)
    # 有效语音 = 总长 − 末尾静音：尾垫不该算进 6/7 秒预算（否则慢速角色会全线假报警）。
    # 同时校验尾垫真的在（<0.35 秒说明滤镜链没生效或又被削掉了）。
    $tail = Get-TailSilenceSecs -File $ogg -Duration $secs
    $speech = [math]::Round($secs - $tail, 3)
    $total += $size
    $mark = ""
    if ($speech -gt 6.0) { $mark = "  <-- too long (有效语音)"; $over++ }
    if ($tail -lt 0.35) { $mark += "  <-- tail too short"; $tailBad++ }
    Write-Host ("  {0,-10} {1,6} bytes  语音 {2,5:N2}s + 尾垫 {3,4:N2}s{4}" -f $name, $size, $speech, $tail, $mark)
    $clipNames += $name
    Start-Sleep -Milliseconds 400    # 片段之间留间隔，避免服务端限流
}

if (-not $KeepTts) { Remove-Item $ttsDir -Recurse -Force }

Write-Host ("clips={0}  total={1} bytes  over_6s={2}" -f $clipNames.Count, $total, $over)
if ($partial) { Write-Host ("only: {0}  ({1}/{2} 条 —— 部分渲染，其余 {3} 条 ogg 未重渲染）" -f ($onlyList -join ","), $expectedClips, $fullClips, ($fullClips - $expectedClips)) }
Write-Host ("tail_bad={0}  pad={1:N2}s" -f $tailBad, $PAD_SECONDS)
if ($tailBad -gt 0) { throw ("有 {0} 段的末尾静音不足 0.35 秒 —— 滤镜链里的 apad 没生效，别继续" -f $tailBad) }
if ($clipNames.Count -ne $expectedClips) {
    $want = if ($partial) { "本次 -OnlyKeys 指定的条数" } else { "lines.json 的非 _ 键数" }
    throw ("clips={0}（应为 {1} = {2}）—— 有片段没生成，别继续" -f $clipNames.Count, $expectedClips, $want)
}

if ($Install) {
    if (-not (Test-Path $FirmwarePackDir)) { New-Item -ItemType Directory -Path $FirmwarePackDir | Out-Null }
    Get-ChildItem -Path $FirmwarePackDir -File | Where-Object { $_.Name -like "*.ogg" } | Remove-Item -Force
    # ⚠️ 复制的是 **ogg 目录下的全部 *.ogg**（不是"本次渲染的那几条"）：-OnlyKeys 部分渲染时
    #    也整目录照搬，否则包里其它已定稿的音频会被这次安装漏掉。
    Copy-Item -Path (Join-Path $oggDir "*.ogg") -Destination $FirmwarePackDir -Force
    $installed = (Get-ChildItem -Path $FirmwarePackDir -File -Filter *.ogg).Count
    Write-Host ("installed {0} clips -> {1}" -f $installed, $FirmwarePackDir)
    # 安装闸门始终按**整包**（lines.json 的非 _ 键数）判：装上去的必须是一整套完整音频，
    # 不能拿"本次只渲染了 6 条"当合格线（否则到真机才发现缺文件）。
    if ($installed -ne $fullClips) { throw ("installed={0}（应为 {1} = lines.json 的非 _ 键数，不是本次渲染条数）" -f $installed, $fullClips) }
    Write-Host "next: delete build\generated_assets.bin, then build again"
}
exit 0
