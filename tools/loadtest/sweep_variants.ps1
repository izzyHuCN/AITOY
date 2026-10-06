# ===================================================================
#  Sweep the cloud side of every doll variant (self-hosted line).
#
#   本机自建栈：
#     powershell -NoProfile -ExecutionPolicy Bypass -File sweep_variants.ps1 -Variants en,es,zh
#   云服务器：
#     ... -Variants en,es,zh -Server 1.2.3.4 -User ubuntu -KeyPath C:\AITOY\deploy\keys\aitoy_cloud
#
#  其它参数：
#     -Clip boot.ogg         用哪段本地音频当"孩子说话"
#     -RestoreAgent ag_bear_zh   跑完把设备绑定恢复成谁
#     -OutFile <path>        报表路径（默认 christmas-assets\cloud-sweep-<日期>.csv）
#
#  For every variant it
#    1. points the test device's console binding at that variant's agent
#    2. replays THAT variant's own voice-pack clip as if the child spoke
#    3. reads back: ASR text, assistant reply, first-TTS latency, audio bytes
#    4. asserts  cloud voice == the voice of that variant's local pack
#       and that the reply is in the variant's language
#    5. records the [aitoy] postprocess line（证明 voice_fx.json 在位：变调/回声真的跑了）
#    6. writes christmas-assets\cloud-sweep-<date>.csv
#
#  ⚠️ 音色必须是"本槽自己的会话"的（2026-09-28 修）：
#     容器日志是共享的 —— 并发/真机唤醒时，"窗口内最后一条 private_voice" 可能是别路会话的，
#     会把好套件误判成"音色不一致"（假 FAIL），也可能反过来掩盖真实串台。
#     现在按**本槽人设签名**归属：doll-voice\<角色>\<语言>\persona.txt 的首行
#     （实测 45/45 与 DB ai_agent.system_prompt 逐字节一致、且 45 套之间互不子串）去匹配
#     配置行里的 prompt 字段；命中的那一行才取 private_voice / language。
#     窗口内找不到本槽会话 → 记「音色=无法归属（窗口内无本槽会话）」，**不算 PASS**。
#
#  需要：目标栈的 4 个容器在跑；模拟设备用的 MAC 必须已在 ai_device 里。
#  ⚠️ 跑的时候别唤醒真机：真机与模拟器同一个 MAC，日志会互相污染（交接文档 §4 坑 13）。
# ===================================================================
param(
    [string[]]$Variants = @("en", "es"),
    # 只跑某些角色（单套体检用）：输入英文角色名，如 -OnlyRoles pumpkin_monster
    # ⚠️ 不能叫 -Roles：PowerShell 变量名大小写不敏感，会和下面的 $roles 撞成同一个变量
    [string[]]$OnlyRoles = @(),
    # ⚠ 这是**模拟器（device_sim.py）默认设备**，不是真机
    [string]$DeviceId = "d0:cf:13:31:64:4c",
    [string]$Clip = "nose_1.ogg",
    [string]$RestoreAgent = "ag_bear_zh",
    [string]$Container = "xiaozhi-esp32-server",
    [string]$OutDir = "C:\AITOY\christmas-assets",
    [string]$OutFile = "",
    [int]$Turns = 1,
    # 失败重试：首次失败后最多再试 $Retries 次（默认 0 = 只跑一次，与原行为一致）
    # 报表"第几次通过"列记的是第几次尝试 PASS 的；一直没过就是 "-"
    [int]$Retries = 0,
    [int]$RetryDelaySec = 5,
    # 云路由：不传 -Server = 本机 Docker
    [string]$Server = "",
    [string]$User = "",
    [string]$KeyPath = "",
    [string]$RemoteRoot = "/opt/xiaozhi",
    # 语音服务地址（默认：本机 127.0.0.1 / 云 = -Server）
    [string]$VoiceHost = "",
    [int]$VoicePort = 8000
)

$ErrorActionPreference = "Continue"

# python writes UTF-8; without this the console decodes it as GBK and any
# Chinese ASR text lands in the CSV as mojibake
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# powershell -File passes "-Variants en,es" as ONE string, so split it here
if ($Variants.Count -eq 1 -and $Variants[0] -match ",") {
    $Variants = $Variants[0].Split(",") | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" }
}

$loadtest = Split-Path -Parent $MyInvocation.MyCommand.Path
$voicesPath = "C:\AITOY\doll-voice\voices.json"
$voices = [System.IO.File]::ReadAllText($voicesPath) | ConvertFrom-Json
# 人设真源：doll-voice\<角色>\<语言>\persona.txt
# （2026-09-28 实测：45/45 与 DB ai_agent.system_prompt 逐字节一致，所以文件首行 == 云端会话
#   配置行里 prompt 字段的首行；只读，不改动 doll-voice 下任何东西）
$personaRoot = "C:\AITOY\doll-voice"
# 运行期 TTS language 字段（服务器按 TTS 支持集归一化后的值；实测 45 套只有这三个：
# zh-CN / en-US / es-MX。注意配置里 ASR 也有个 "language"，所以取的是 private_voice 之后那个）
$runtimeLang = @{ "zh" = "zh-CN"; "en" = "en-US"; "es" = "es-MX" }

# 可选角色按每行 4 个排版：整串排一行会被控制台折行，折出来的空白看着像乱码
function Show-Roles([string[]]$roles) {
    for ($i = 0; $i -lt $roles.Count; $i += 4) {
        $chunk = @($roles[$i..([Math]::Min($i + 3, $roles.Count - 1))]) -join ", "
        if ($i -eq 0) { Write-Host ("  可选角色：" + $chunk) }
        else          { Write-Host ("            " + $chunk) }   # 12 空格对齐到"可选角色："之后
    }
}

# 角色清单从 voices.json 动态读（唯一真源）——以后加角色不用改本脚本
$roles = @($voices.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" })
if ($OnlyRoles.Count -eq 1 -and $OnlyRoles[0] -match ",") { $OnlyRoles = $OnlyRoles[0].Split(",") | ForEach-Object { $_.Trim() } }
if ($OnlyRoles.Count -gt 0) {
    $bad = @($OnlyRoles | Where-Object { $roles -notcontains $_ })
    if ($bad.Count -gt 0) {
        # 输入打错就说人话 + exit 1：throw 出来是满屏 "所在位置 / CategoryInfo"，看着像崩了
        Write-Host ""
        Write-Host "============================================================"
        Write-Host ("  [失败] 未知角色：{0}" -f ($bad -join ", "))
        Show-Roles $roles
        Write-Host "  提示：-OnlyRoles 传清单里括号外的英文词（如 beard = 圣诞胡须），不确定先跑 tools\list-roles.ps1"
        Write-Host "  没动数据库、没跑测、没改绑定 —— 把角色名改对后重跑本项即可。"
        Write-Host "============================================================"
        exit 1
    }
    $roles = @($roles | Where-Object { $OnlyRoles -contains $_ })
}

# 云/本机双模路由
. (Join-Path $loadtest "cloud.ps1")
$T = New-AitoyTarget -Server $Server -User $User -KeyPath $KeyPath -RemoteRoot $RemoteRoot
if ([string]::IsNullOrWhiteSpace($VoiceHost)) {
    $VoiceHost = if ($T.Mode -eq "cloud") { $T.Server } else { "127.0.0.1" }
}
Write-Host ("[语音目标] ws://{0}:{1}/xiaozhi/v1/   报表标记: {2}" -f $VoiceHost, $VoicePort, $T.Label)
Test-AitoyTarget $T

# 后期处理的日志标记（两条腿各自的写法）：
#   EdgeTTS 腿：  [aitoy] 后期处理已应用 ... / [aitoy] 读取 ... 失败
#   火山腿：      [aitoy] 同源后期已装配 ... / [aitoy] 无配方 ...
$FX_OK = "后期处理已应用|同源后期已装配"
$FX_BAD = "读取 .* 失败"
$FX_NORECIPE = "无配方"

function Set-Binding([string]$agentId) {
    $sql = "USE xiaozhi_esp32_server; UPDATE ai_device SET agent_id='$agentId' WHERE mac_address='$DeviceId'; SELECT ROW_COUNT(); SELECT agent_id FROM ai_device WHERE mac_address='$DeviceId';"
    $out = Invoke-AitoyMysql $T $sql
    Start-Sleep -Milliseconds 400
    $rows = @($out | Where-Object { "$_" -match "^\d+$" })
    $bound = @($out | Where-Object { "$_" -match "^ag_" }) | Select-Object -Last 1
    return [pscustomobject]@{ Changed = ($rows.Count -gt 0 -and [int]$rows[0] -gt 0); Bound = "$bound" }
}

# 本槽人设签名 = 该角色/语言人设文件的首行。
# 为什么不直接用整段人设：首行已经足够独特（45 套互不子串，最短 53 字），
# 而且日志里的 prompt 是 JSON 转义过的，比对前还得反转义（见 Get-ConfigLineFields）。
function Get-SlotSignature {
    param([string]$Role, [string]$Lang)
    $p = Join-Path (Join-Path (Join-Path $personaRoot $Role) $Lang) "persona.txt"
    if (-not (Test-Path -LiteralPath $p)) { return "" }
    $t = ([System.IO.File]::ReadAllText($p)).Replace("`r`n", "`n")
    return (($t -split "`n")[0]).Trim()
}

# 从一条 "异步获取差异化配置成功: {...}" 日志行里取 prompt / private_voice / TTS language。
# prompt 在日志里是 json.dumps 输出的字符串（换行=\n、引号=\"），所以必须按 JSON 反转义再比对：
# 否则像 skeleton 这种首行就带引号的人设（You are the "Skeleton" ...）永远匹配不上。
# ⚠️ 配置里有两个 "language"（ASR 一个、TTS 一个），必须从 private_voice 之后取，
#    否则拿到的是 ASR 的语言，串台判断会失效。
function Get-ConfigLineFields {
    param([string]$Line)
    $prompt = ""
    $m = [regex]::Match($Line, '"prompt":\s*"((?:[^"\\]|\\.)*)"')
    if ($m.Success) {
        try { $prompt = ('"' + $m.Groups[1].Value + '"' | ConvertFrom-Json) }
        catch { $prompt = $m.Groups[1].Value }
    }
    $voice = ""; $lang = ""
    $iv = $Line.IndexOf('"private_voice"')
    if ($iv -ge 0) {
        $tail = $Line.Substring($iv)
        $mv = [regex]::Match($tail, '"private_voice":\s*"([^"]*)"')
        if ($mv.Success) { $voice = $mv.Groups[1].Value }
        $ml = [regex]::Match($tail, '"language":\s*"([^"]*)"')
        if ($ml.Success) { $lang = $ml.Groups[1].Value }
    }
    return [pscustomobject]@{ Prompt = $prompt; Voice = $voice; Lang = $lang }
}

# 归属本槽会话 + 取音色/语言/后期处理状态。
#   $Signature 本槽人设签名（首行）；命中该签名的配置行才算本槽会话，取最后一条（最近一次会话）
#   找不到 → Attributed=$false，Voice 写成"无法归属（窗口内无本槽会话）"，绝不当作"音色不一致"，
#             也不会算 PASS（调用方看到 Attributed=$false 就判 FAIL）
function Get-CloudVoice {
    param([string]$Since = "90s", [string]$Signature = "", [string]$ExpectedVoice = "")
    $log = Get-AitoyLogs $T $Container $Since

    $voice = ""
    $lang = ""
    $attributed = $false
    $attribution = ""
    if ($Signature -eq "") {
        # 读不到人设文件时退化成老行为（最后一条 private_voice），但明确标注依据，别假装是本槽的
        $m = [regex]::Matches($log, '"private_voice":\s*"([^"]+)"')
        if ($m.Count -gt 0) { $voice = $m[$m.Count - 1].Groups[1].Value }
        $attribution = "人设签名缺失(退化为窗口末条)"
    } else {
        $cfgLines = @([regex]::Matches($log, "[^\r\n]*异步获取差异化配置成功[^\r\n]*") | ForEach-Object { $_.Value })
        $other = @()
        foreach ($ln in $cfgLines) {
            $f = Get-ConfigLineFields $ln
            if ($f.Prompt -ne "" -and $f.Prompt.Contains($Signature)) {
                # 命中本槽签名：这一行就是本槽自己的会话（可能多条 → 取最后一条）
                $voice = $f.Voice
                $lang = $f.Lang
                $attributed = $true
            } elseif ($f.Voice -ne "" -or $f.Lang -ne "") {
                $other += ("voice=" + $f.Voice + "/lang=" + $f.Lang)
            }
        }
        if ($attributed) {
            $attribution = "本槽人设签名命中(首行" + $Signature.Length + "字)"
        } else {
            $voice = "无法归属（窗口内无本槽会话）"
            if ($cfgLines.Count -eq 0) {
                $attribution = "窗口内无配置行"
            } else {
                $seen = @($other | Select-Object -Unique)
                $attribution = ("窗口内 " + $cfgLines.Count + " 条配置行均非本槽" + $(if ($seen.Count -gt 0) { "（看到 " + (($seen | Select-Object -First 2) -join "; ") + "）" } else { "" }))
            }
        }
    }

    # 后期处理证据：窗口内**所有** [aitoy] 行一起判（火山腿一次会话会写 3 条：
    # 「语速用火山原生标度」/「同源后期已装配」/「流式回声已启用」，只看最后一条会误判）
    # 若能归属出本槽音色，则只在 voice=<本槽音色> 的行里判（防真机/别路同窗口污染）；
    # 一条都没有时退回整窗口判（老行为，兼容非火山腿没有 voice= 字段的写法）
    $fxState = "无记录"
    $fxChain = ""
    $fxAll = @([regex]::Matches($log, "\[aitoy\][^\r\n]*") | ForEach-Object { $_.Value })
    $fxLines = $fxAll
    if ($ExpectedVoice -ne "" -and $voice -eq $ExpectedVoice) {
        $scoped = @($fxAll | Where-Object { $_ -match ("voice=" + [regex]::Escape($ExpectedVoice) + "(\s|$)") })
        if ($scoped.Count -gt 0) { $fxLines = $scoped }
    }
    if ($fxLines.Count -gt 0) {
        $joined = $fxLines -join "`n"
        if ($joined -match $FX_OK) { $fxState = "已应用" }
        elseif ($joined -match $FX_BAD) { $fxState = "配方缺失" }
        elseif ($joined -match $FX_NORECIPE) { $fxState = "无配方" }
        else { $fxState = "未识别" }
        $assemble = $fxLines | Where-Object { $_ -match "同源后期已装配|后期处理已应用" } | Select-Object -Last 1
        if ($assemble) {
            if ($assemble -match "af=([^\r\n]+)") { $fxChain = $Matches[1].Trim() }
            if ($assemble -match "pitch_factor=([0-9.]+)") { $fxChain = ("pitch=" + $Matches[1]) }
            if ($assemble -match "pitch=(-?\d+)%") { $fxChain += (" / 原生pitch=" + $Matches[1] + "%") }
            if ($assemble -match "fx=(aecho[^ ]*)") { $fxChain += " / 回声=有" }
        }
    }
    return [pscustomobject]@{ Voice = $voice; Lang = $lang; Attributed = $attributed; Attribution = $attribution; FxState = $fxState; FxChain = $fxChain }
}

function Test-Spanish([string]$text) {
    if ([string]::IsNullOrWhiteSpace($text)) { return $false }
    if ($text -match "[¿¡ñáéíóúÑÁÉÍÓÚ]") { return $true }
    $words = @(" que ", " de ", " la ", " el ", " es ", " un ", " una ", " por ", " para ", " con ", " muy ", " está ", " hola ", " no ", " sí ", " y ")
    foreach ($w in $words) { if ($text.ToLower().Contains($w)) { return $true } }
    return $false
}

function Test-English([string]$text) {
    if ([string]::IsNullOrWhiteSpace($text)) { return $false }
    $letters = ($text.ToCharArray() | Where-Object { $_ -match "[A-Za-zÀ-ÿ]" }).Count
    if ($letters -lt 6) { return $false }
    $words = @(" the ", " you ", " and ", " is ", " to ", " of ", " a ", " i ", " we ", " it ", " let ", " can ", " my ", " your ")
    foreach ($w in $words) { if ($text.ToLower().Contains($w)) { return $true } }
    # single short sentence without function words is still plausibly English
    return ($text -notmatch "[¿¡ñáéíóú]")
}

function Test-Chinese([string]$text) {
    if ([string]::IsNullOrWhiteSpace($text)) { return $false }
    # 中文字符（CJK 统一表意文字）占比够高就算中文；顺手排除"整句都是英文"的情况
    $cjk = ([regex]::Matches($text, "[\u4e00-\u9fff]")).Count
    $latin = ([regex]::Matches($text, "[A-Za-z]")).Count
    if ($cjk -lt 4) { return $false }
    return ($cjk -ge $latin)
}

$rows = @()
$i = 0
$total = $roles.Count * $Variants.Count
$maxAttempt = 1 + [Math]::Max(0, $Retries)

foreach ($lang in $Variants) {
    foreach ($role in $roles) {
        $i++
        $cfg = $voices.$role.$lang
        if ($null -eq $cfg) { Write-Host ("  [{0}/{1}] {2}/{3} 无此变体，跳过" -f $i, $total, $role, $lang); continue }
        $agentId = ("ag_{0}_{1}" -f $role, $lang)
        # 期望音色：voices.json 里 engine=volc 时看火山音色，否则看 edge 音色（回滚腿）
        $slotEngine = "edge"
        if ($cfg.PSObject.Properties.Name -contains "engine" -and $cfg.engine) { $slotEngine = [string]$cfg.engine }
        $expectedVoice = if ($slotEngine -eq "volc") { [string]$cfg.volc_voice } else { [string]$cfg.voice }
        # 本槽人设签名：用来在共享日志里认出"本槽自己的会话"
        $sig = Get-SlotSignature -Role $role -Lang $lang
        if ($sig -eq "") { Write-Host ("        [警告] 读不到人设 {0}\{1}\persona.txt：本槽无法按签名归属，本套不可能 PASS" -f $role, $lang) }
        $expLang = [string]$runtimeLang[$lang]

        $attempt = 0
        $row = $null
        while ($attempt -lt $maxAttempt) {
            $attempt++
            if ($attempt -gt 1) {
                Write-Host ("        未通过，第 {0} 次重试（等 {1}s）" -f $attempt, $RetryDelaySec)
                Start-Sleep -Seconds $RetryDelaySec
            }
            Write-Host ("  [{0}/{1}] {2}/{3}  绑定 -> {4}{5}" -f $i, $total, $role, $lang, $agentId, $(if ($attempt -gt 1) { "  (第 $attempt 次尝试)" } else { "" }))
            $bind = Set-Binding $agentId

            # 日志窗口：从这次跑测开始算（不再用固定 90 秒，避免连跑张冠李戴）
            $t0 = Get-Date
            $simOut = (& python (Join-Path $loadtest "device_sim.py") --role $role --lang $lang --clip $Clip `
                        --device-id $DeviceId --turns $Turns --host $VoiceHost --port $VoicePort 2>&1) -join "`n"
            Start-Sleep -Milliseconds 300
            $since = [int]((New-TimeSpan -Start $t0 -End (Get-Date)).TotalSeconds) + 2

            $asr = ""; $reply = ""; $firstMs = ""; $bytes = ""; $simOk = $false
            if ($simOut -match "ASR\s*:\s*(.+)") { $asr = $Matches[1].Trim() }
            if ($simOut -match "REPLY\s*:\s*(.+)") { $reply = $Matches[1].Trim() }
            if ($simOut -match "first_tts=(\S+?)\s") { $firstMs = $Matches[1] }
            if ($simOut -match "tts=(\d+) bytes") { $bytes = $Matches[1] }
            if ($simOut -match "result\s*:\s*OK") { $simOk = $true }

            $cv = Get-CloudVoice -Since "$($since)s" -Signature $sig -ExpectedVoice $expectedVoice
            $cloudVoice = $cv.Voice
            # 音色一致：必须先归属成功（本槽会话），再比音色。归属失败 ≠ 音色不一致
            $voiceOk = ($cv.Attributed -and $cloudVoice -ne "" -and $cloudVoice -eq $expectedVoice)
            $langOk = switch ($lang) {
                "es" { Test-Spanish $reply }
                "zh" { Test-Chinese $reply }
                default { Test-English $reply }
            }
            # 会话语言字段（从本槽会话那行的 TTS language 取）：防"模拟会话被绑到别的语言 agent"的真实串台
            $lineLangOk = ($cv.Attributed -and $cv.Lang -ne "" -and $cv.Lang.StartsWith($lang))
            $replyOk = -not [string]::IsNullOrWhiteSpace($reply)
            $bytesOk = ($bytes -ne "" -and [int]$bytes -gt 0)
            $fxOk = ($cv.FxState -eq "已应用")
            # 只有"本槽会话 + 音色与期望一致 + 语言OK + 后期已应用 + 回复非空 + 字节>0"才算 PASS
            $verdict = if ($simOk -and $voiceOk -and $langOk -and $lineLangOk -and $replyOk -and $bytesOk -and $fxOk) { "PASS" } else { "FAIL" }
            $note = @()
            if (-not $simOk) { $note += "无音频/会话失败" }
            if (-not $cv.Attributed) { $note += "音色无法归属(窗口内无本槽会话)" }
            elseif (-not $voiceOk) { $note += ("音色不一致(云端 " + $cloudVoice + ")") }
            if (-not $lineLangOk) { $note += ("会话语言字段=" + $cv.Lang + "(期望 " + $expLang + ")") }
            if (-not $langOk) { $note += "回复语言不符" }
            if (-not $replyOk) { $note += "回复为空" }
            if (-not $bytesOk) { $note += ("TTS字节=" + $(if ($bytes -eq "") { "无" } else { $bytes })) }
            if (-not $bind.Changed -and $bind.Bound -ne $agentId) { $note += ("绑定未生效(实际 " + $bind.Bound + ")") }
            if (-not $fxOk) { $note += ("后期处理 " + $cv.FxState) }

            Write-Host ("        结果 {0}  云端音色={1}  语言={2}  后期={3}  归属={4}" -f $verdict, $cloudVoice, $(if ($langOk -and $lineLangOk) { "OK" } else { "不符" }), $cv.FxState, $cv.Attribution)
            Write-Host ("        回复: {0}" -f $reply)
            if ($cv.FxChain -ne "") { Write-Host ("        滤镜: {0}" -f $cv.FxChain) }

            $row = [pscustomobject]@{
                时间 = (Get-Date -Format "HH:mm:ss"); 目标 = $T.Label; 变体 = "$role/$lang"; Agent = $agentId
                ASR = $asr; 回复原文 = $reply; 首字ms = $firstMs; TTS字节 = $bytes
                云端音色 = $cloudVoice; 期望音色 = $expectedVoice
                音色一致 = $(if ($voiceOk) { "是" } elseif ($cv.Attributed) { "否" } else { "无法归属" })
                语言判定 = $(if ($langOk -and $lineLangOk) { "OK" } else { "不符" })
                后期处理 = $cv.FxState; 云端滤镜 = $cv.FxChain
                归属依据 = $cv.Attribution
                第几次通过 = ""
                结果 = $verdict; 备注 = ($note -join "；")
            }
            if ($verdict -eq "PASS") { break }
        }
        $row.第几次通过 = $(if ($row.结果 -eq "PASS") { "$attempt" } else { "-" })
        $rows += $row
    }
}

# restore the usual binding
if ($RestoreAgent -ne "") {
    Write-Host ("  恢复绑定 -> {0}" -f $RestoreAgent)
    [void](Set-Binding $RestoreAgent)
}

if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir | Out-Null }
# 原有 16 列的名字与顺序一个没动（在后面补了"归属依据""第几次通过"两列，方便对照是"本槽会话"还是别路）
$header = "时间,目标,变体,Agent,ASR,回复原文,首字ms,TTS字节,云端音色,期望音色,音色一致,语言判定,后期处理,云端滤镜,归属依据,第几次通过,结果,备注"
if ([string]::IsNullOrWhiteSpace($OutFile)) {
    $OutFile = Join-Path $OutDir ("cloud-sweep-{0}.csv" -f (Get-Date -Format "yyyyMMdd"))
}
# 表头不一致（老报表列少）时不硬往老文件里塞，另起一个带时间戳的文件
if (Test-Path $OutFile) {
    $firstLine = (Get-Content -LiteralPath $OutFile -TotalCount 1)
    $body = [System.IO.File]::ReadAllLines($OutFile)
    if ($body.Count -gt 0 -and $body[0].TrimStart([char]0xFEFF) -ne $header) {
        $OutFile = Join-Path $OutDir ("cloud-sweep-{0}-{1}.csv" -f (Get-Date -Format "yyyyMMdd"), (Get-Date -Format "HHmmss"))
        Write-Host ("[提示] 已有报表表头不同，本次写到新文件：" + $OutFile)
    }
}
$lines = @()
if (Test-Path $OutFile) { $lines += @([System.IO.File]::ReadAllLines($OutFile)) } else { $lines += $header }
foreach ($r in $rows) {
    $lines += ("{0},{1},{2},{3},{4},{5},{6},{7},{8},{9},{10},{11},{12},{13},{14},{15},{16},{17}" -f `
        $r.时间, $r.目标, $r.变体, $r.Agent, ($r.ASR -replace ",", "，"), ($r.回复原文 -replace ",", "，"), `
        $r.首字ms, $r.TTS字节, $r.云端音色, $r.期望音色, $r.音色一致, $r.语言判定, $r.后期处理, ($r.云端滤镜 -replace ",", "，"), `
        ($r.归属依据 -replace ",", "，"), $r.第几次通过, $r.结果, ($r.备注 -replace ",", "，"))
}
[System.IO.File]::WriteAllLines($OutFile, $lines, (New-Object System.Text.UTF8Encoding($true)))

# @() 包一层：单套体检时 $rows 只有一个元素，不加会被 PS 解包成标量
    # （.Count 变 $null → "通过 空 套"，而且失败时会误判 exit 0）
    $pass = @($rows | Where-Object { $_.结果 -eq "PASS" }).Count
Write-Host ""
Write-Host ("=" * 60)
Write-Host ("  目标 {0}：共 {1} 套，通过 {2} 套" -f $T.Label, $rows.Count, $pass)
$bad = @($rows | Where-Object { $_.结果 -ne "PASS" })
foreach ($b in $bad) { Write-Host ("  FAIL  {0}  {1}" -f $b.变体, $b.备注) }
$retried = @($rows | Where-Object { $_.第几次通过 -ne "1" -and $_.第几次通过 -ne "-" })
if ($retried.Count -gt 0) {
    Write-Host ("  [重试通过] {0} 套不是第一次就过：" -f $retried.Count)
    foreach ($n in $retried) { Write-Host ("    {0}  第 {1} 次通过" -f $n.变体, $n.第几次通过) }
}
$noattr = @($rows | Where-Object { $_.归属依据 -notlike "本槽人设签名命中*" })
if ($noattr.Count -gt 0) {
    Write-Host ("  [注意] {0} 套的云端会话不是靠本槽签名归属的 —— 看「归属依据」列" -f $noattr.Count)
    foreach ($n in $noattr) { Write-Host ("    {0}  {1}" -f $n.变体, $n.归属依据) }
}
$noFx = @($rows | Where-Object { $_.后期处理 -ne "已应用" })
if ($noFx.Count -gt 0) {
    Write-Host ("  [注意] {0} 套的后期处理不是「已应用」——检查云端 patches/voice_fx.json 是否在位" -f $noFx.Count)
    foreach ($n in $noFx) { Write-Host ("    {0}  {1}" -f $n.变体, $n.后期处理) }
}
Write-Host ("  明细: {0}" -f $OutFile)
Write-Host ("=" * 60)
# 退出码要如实反映结果：否则菜单/调用方会把"全红"也报成 [OK] 跑完了
if ($bad.Count -gt 0) { exit 1 }
exit 0
