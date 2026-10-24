# ===================================================================
#  ESP-Spot 150 槽一致性预检（50 角色 x zh|en|es；静态三向预检：不接真机 / 不烧录 / 不占串口）
#
#  一句话：把「资源包 / voices.json / 云端智控台 / 云端配方表」四份数据
#  对 50 角色 x zh|en|es = 150 个槽位逐一对账，谁跟谁不一致立刻指出来。
#  改完 voices.json / 重打资源包 / 同步过云端之后，先跑这个再上真机。
#
#  用法（测试菜单第 12 项「音色矩阵：预览/同步」-> 一致性预检（150 套））：
#      powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\check-consistency.ps1
#
#  未开工的槽位（$SlotsDir 下没有 <角色>\<语言>\lines.json，例如新 SKU 文案还没写）
#  一律跳过并计数，不判「不一致」；判定只认 lines.json 是否存在 —— 有 lines.json 却缺资源包/
#  包内唤醒词不符的槽位照常对账（那才是要抓的真缺失）。
#  ⚠️ 2026-10-05 起 `doll-voice\packs` 默认是空的（按需 build-pack 生成，省空间）：
#     **资源包不存在 = "还没生成" → [skip] 并计数**（与 check-profiles.ps1 同一口径），
#     该槽位的"包内唤醒词/语言"两项随包一起跳过；其余三项（云端音色/语速/变调、配方）照常对账。
#
#  每个槽位核四件事：
#    1) 资源包   doll-voice\packs\<角色>-<语言>-assets.bin 存在、字节数 > 1 MB（打印 MB；不存在 = [skip]）
#    2) 包内唤醒词  用 python doll-voice\show-pack.py 解析包里的 index.json，
#                    取 language / wake word / display，与 voices.json 的
#                    lang_code / wake / wake_display 比
#    3) 云端音色   智控台 ai_agent(ag_<角色>_<语言>) 的 tts_model_id / tts_voice_id /
#                    tts_rate / tts_pitch / agent_name；tts_voice_id 经 ai_tts_voice
#                    反解出真实音色名，与 voices.json 的 volc_voice(或 edge 的 voice)
#                    / speech_rate(或 rate) 比；tts_pitch 按 round(12*log2(pitch))
#                    换算成半音再比（火山 pitch 的单位是半音）
#    4) 配方表   xiaozhi-server\patches\voice_fx.json 里该槽位的 (voice, rate) 配方
#                （火山腿 = volc_voice + speech_rate，edge 腿 = voice + rate，两腿都算），
#                并核对配方里的 pitch / fx 与 voices.json 是否一致
#
#  退出码：0 = 已开工的槽全部一致（还没开工的槽：无 lines.json => 跳过 + 计数，不算不一致）
#          1 = 有不一致（明细见控制台清单与 CSV）
#          2 = 环境没准备好（Docker/MySQL 没起、缺 python、读不到文件）—— 不是素材问题
#
#  报表：C:\AITOY\christmas-assets\consistency-<yyyyMMdd>.csv（UTF-8 带 BOM，Excel 直接开）
#
#  只读：不写数据库、不动容器、不碰串口。唯一写盘产物是那份 CSV。
# ===================================================================

$ErrorActionPreference = "Stop"
# PowerShell 抓原生命令输出默认按控制台代码页(GBK)解码 —— mysql / python 吐的是 UTF-8，
# 不设这一行读回来的中文全是乱码，agent_name / 唤醒词比对会永远"不一致"。（同 apply-voice-matrix.ps1）
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$Root        = "C:\AITOY"
$PacksDir    = Join-Path $Root "doll-voice\packs"
$SlotsDir    = Join-Path $Root "doll-voice"      # 槽位源目录：<SlotsDir>\<角色>\<语言>\lines.json
$VoicesPath  = Join-Path $Root "doll-voice\voices.json"
$FxPath      = Join-Path $Root "xiaozhi-server\patches\voice_fx.json"
$ShowPack    = Join-Path $Root "doll-voice\show-pack.py"
$CsvDir      = Join-Path $Root "christmas-assets"
$DbContainer = "xiaozhi-esp32-server-db"
$DbName      = "xiaozhi_esp32_server"
$DbPass      = "REDACTED"
$MinPack     = 1MB
$Langs       = @("zh", "en", "es")
$LangSuffix  = @{ zh = "中文"; en = "English"; es = "Espanol" }
# 云端火山腿的 provider 行前缀（与 loadtest\apply-voice-matrix.ps1 保持一致）
$VolcModel   = "TTS_HuoshanApiKey"
$EdgeModel   = "TTS_EdgeTTS"

function Fail-Env {
    param([string]$Title, [string[]]$Detail = @())
    Write-Host ""
    Write-Host "============================================================"
    Write-Host ("  [失败] " + $Title)
    foreach ($d in $Detail) { Write-Host ("  " + $d) }
    Write-Host "============================================================"
    exit 2
}

# 跑一条 SQL（-e 形式），返回非空行数组；stderr 里的口令告警过滤掉。
function Invoke-Db {
    param([string]$Sql)
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $raw = & docker exec $DbContainer mysql -uroot "-p$DbPass" -N -B --default-character-set=utf8mb4 -e $Sql 2>&1
    } finally {
        $ErrorActionPreference = $prev
    }
    $script:DbExit = $LASTEXITCODE
    $lines = @()
    foreach ($l in @($raw)) {
        $s = "$l"
        if ($s.Trim() -eq "") { continue }
        if ($s -match "Using a password on the command line") { continue }
        $lines += $s
    }
    return $lines
}

Write-Host ""
Write-Host "============================================================"
Write-Host "  ESP-Spot 150 槽一致性预检（静态，不接真机）"
Write-Host "============================================================"
Write-Host ("  真源：{0}" -f $VoicesPath)
Write-Host ("  包目录：{0}" -f $PacksDir)
Write-Host ("  云端：本机 Docker / 容器 {0}" -f $DbContainer)
Write-Host ""

# ---------------- 0) 环境预检 ----------------
if ($null -eq (Get-Command docker -ErrorAction SilentlyContinue)) {
    Fail-Env "本机自建栈没起：先跑菜单第 8 项" @("（找不到 docker 命令）")
}
$prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
$dbUp = @()
try { $dbUp = @(& docker ps --filter "name=$DbContainer" --format "{{.Names}}" 2>$null) } catch { $dbUp = @() }
$ErrorActionPreference = $prevEap
if (@($dbUp) -notcontains $DbContainer) {
    Fail-Env "本机自建栈没起：先跑菜单第 8 项" @("（$DbContainer 容器不在运行中）")
}

foreach ($f in @($VoicesPath, $FxPath, $ShowPack)) {
    if (-not (Test-Path $f)) { Fail-Env "预检需要的文件不在：$f" @("仓库不完整？") }
}
if ($null -eq (Get-Command python -ErrorAction SilentlyContinue)) {
    Fail-Env "本机自建栈没起：先跑菜单第 8 项" @("（找不到 python，读不了资源包）")
}

$voices = [System.IO.File]::ReadAllText($VoicesPath) | ConvertFrom-Json
$roles = @($voices.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" })
$fx = [System.IO.File]::ReadAllText($FxPath) | ConvertFrom-Json
$recipes = @($fx.recipes)
$slotStarted = @{}
$pendingSlots = @()
foreach ($role in $roles) {
    foreach ($lang in $Langs) {
        if (Test-Path (Join-Path $SlotsDir (Join-Path $role (Join-Path $lang "lines.json")))) {
            $slotStarted["$role-$lang"] = $true
        } else {
            $pendingSlots += "$role-$lang"
        }
    }
}
Write-Host ("  voices.json：{0} 角色 x {1} 语言 = {2} 槽（已开工 {3} 槽，未开工 {4} 槽）" -f $roles.Count, $Langs.Count, ($roles.Count * $Langs.Count), $slotStarted.Count, $pendingSlots.Count)
Write-Host ("  voice_fx.json：{0} 条配方" -f $recipes.Count)
Write-Host ""

# ---------------- 1) 资源包内数据（show-pack.py） ----------------
$prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
# 2026-10-07 修：python 无 PYTHONIOENCODING 时按 GBK 吐字节，而本脚本按 UTF-8 解码
# ⇒ 中文显示名全成乱码（`ħ��ɨ��`）、正则匹配不上，会报出上百条**假**不一致。
$env:PYTHONIOENCODING = 'utf-8'
try { $packOut = @(& python $ShowPack 2>&1) } catch { $packOut = @() }
$pyExit = $LASTEXITCODE
$ErrorActionPreference = $prevEap
$packText = @($packOut | Where-Object { $_ -is [string] })
if ($packText.Count -eq 0) {
    Fail-Env "本机自建栈没起：先跑菜单第 8 项" @("（show-pack.py 没有输出，exit $pyExit）")
}

$packInfo = @{}
$curSlot = ""
foreach ($line in $packText) {
    $s = "$line"
    $m = [regex]::Match($s.Trim(), '^([a-z0-9_]{1,24})-(zh|en|es)-assets\.bin$')   # 不能漏 0-9：rNN 系列 SKU 的角色名带数字
    if ($m.Success) { $curSlot = $m.Groups[1].Value + "-" + $m.Groups[2].Value; $packInfo[$curSlot] = @{ wake = $null; disp = $null; lang = $null; wakes = 0 }; continue }
    if ($curSlot -eq "") { continue }
    $m = [regex]::Match($s, '^\s+language\s+:\s*(\S+)\s*$')
    if ($m.Success) { $packInfo[$curSlot].lang = $m.Groups[1].Value; continue }
    $m = [regex]::Match($s, "^\s+wake word : '(.*)' -> display '(.*)' \(([^)]*)\)\s*$")
    if ($m.Success) {
        $packInfo[$curSlot].wakes++
        if ($packInfo[$curSlot].wakes -eq 1) {
            $packInfo[$curSlot].wake = $m.Groups[1].Value
            $packInfo[$curSlot].disp = $m.Groups[2].Value
        }
        continue
    }
}

# 配方表索引：(voice, rate) -> 配方列表
$recipeMap = @{}
foreach ($r in $recipes) {
    $k = ("{0}|{1}" -f ("" + $r.voice), ("" + $r.rate))
    if (-not $recipeMap.ContainsKey($k)) { $recipeMap[$k] = New-Object System.Collections.ArrayList }
    [void]$recipeMap[$k].Add($r)
}

# ---------------- 2) 云端数据（一次全查） ----------------
$sql = ("USE {0}; SELECT a.id, a.agent_name, a.tts_model_id, a.tts_voice_id, " -f $DbName) +
       "COALESCE(v.tts_voice,''), COALESCE(v.tts_model_id,''), a.tts_rate, a.tts_pitch " +
       "FROM ai_agent a LEFT JOIN ai_tts_voice v ON a.tts_voice_id = v.id WHERE a.id LIKE 'ag\_%';"
$dbLines = Invoke-Db $sql
if ($script:DbExit -ne 0 -or @($dbLines).Count -eq 0) {
    Fail-Env "本机自建栈没起：先跑菜单第 8 项" @("（查库失败 / 一条 ag_ 智能体都没读到，mysql exit $($script:DbExit)）")
}
$db = @{}
foreach ($line in $dbLines) {
    $p = "$line" -split "`t"
    if ($p.Count -lt 8) { continue }
    $db[$p[0].Trim()] = @{
        name    = $p[1]
        model   = $p[2]
        voiceId = $p[3]
        voice   = $p[4]
        vmodel  = $p[5]
        rate    = $p[6]
        pitch   = $p[7]
    }
}
$agentCount = 0
foreach ($k in $db.Keys) { if ($k -like "ag_*") { $agentCount++ } }
if ($agentCount -eq 0) { Fail-Env "本机自建栈没起：先跑菜单第 8 项" @("（ai_agent 里没有 ag_* 智能体）") }
Write-Host ("  云端读回 {0} 个 ag_ 智能体" -f $agentCount)
Write-Host ""

# ---------------- 3) 逐槽位对账 ----------------
$rows = @()
$issues = @()
$stat = @{ slots = 0; recipeHit = 0; recipeTotal = $recipes.Count; volcLeg = 0; edgeLeg = 0; skipped = 0; packSkipped = 0 }

foreach ($role in $roles) {
    foreach ($lang in $Langs) {
        $cfg = $voices.$role.$lang
        if ($null -eq $cfg) { continue }
        $slot = "{0}-{1}" -f $role, $lang
        # 未开工的槽位（无 lines.json）：跳过 + 计数，绝不判「不一致」
        if (-not $slotStarted.ContainsKey($slot)) {
            $stat.skipped++
            Write-Host ("  {0,-16} 跳过（未开工：无 lines.json）" -f $slot)
            continue
        }
        $stat.slots++
        $agentId = "ag_{0}_{1}" -f $role, $lang

        $engine = "edge"
        if ($cfg.PSObject.Properties.Name -contains "engine" -and $cfg.engine) { $engine = [string]$cfg.engine }
        if ($engine -eq "volc") {
            $expVoice = [string]$cfg.volc_voice
            $expRate = [int]$cfg.speech_rate
            $expModel = $VolcModel
        } else {
            $expVoice = [string]$cfg.voice
            $expRate = [int]$cfg.rate
            $expModel = $EdgeModel
        }
        $expPitch = [int][Math]::Round(12.0 * [Math]::Log([double]$cfg.pitch, 2.0))
        $expName = "{0}·{1}" -f [string]$cfg.name, $LangSuffix[$lang]
        $expWake = [string]$cfg.wake
        $expDisp = [string]$cfg.wake_display
        $expLang = [string]$cfg.lang_code
        $expFx = if ($cfg.PSObject.Properties.Name -contains "fx" -and $cfg.fx) { [string]$cfg.fx } else { "" }

        # 本槽位失败项（列名）：资源包 / 唤醒词 / 音色 / 语速 / 变调 / 配方
        $bad = New-Object System.Collections.ArrayList

        # --- 1) 资源包 ---
        #  2026-10-05 起 `doll-voice\packs` 默认是空的（按需 build-pack 生成，省空间）——
        #  包不存在 = "还没生成"，**按 [skip] 计数**（与 check-profiles.ps1 同一口径），
        #  不判不一致；本槽位的"包内唤醒词/语言"一项也随之跳过。
        $packFile = Join-Path $PacksDir ("{0}-assets.bin" -f $slot)
        $packBytes = 0
        $packCell = ""
        $packOk = $false
        $packMissing = $false
        if (-not (Test-Path $packFile)) {
            $packCell = "未生成"
            $packMissing = $true
            $stat.packSkipped++
        } else {
            $packBytes = (Get-Item $packFile).Length
            if ($packBytes -le $MinPack) {
                $packCell = ("✗({0:N2}MB)" -f ($packBytes / 1MB))
                [void]$bad.Add("资源包")
                $issues += @{ slot = $slot; item = "资源包"; exp = "> 1MB"; act = ("{0} 字节（{1:N2}MB）" -f $packBytes, ($packBytes / 1MB)) }
            } else {
                $packCell = ("{0:N2}MB" -f ($packBytes / 1MB))
                $packOk = $true
            }
        }

        # --- 2) 包内唤醒词 / 语言 ---
        $pi = $packInfo[$slot]
        $inWake = ""; $inLang = ""
        $wakeOk = $false
        if ($packMissing) {
            $wakeOk = $true                     # 包没生成 —— 这一项随包一起跳过（已在上面计数）
        } elseif ($null -eq $pi) {
            [void]$bad.Add("唤醒词")
            $issues += @{ slot = $slot; item = "唤醒词"; exp = ("'{0}' / {1}" -f $expWake, $expLang); act = "show-pack.py 里没有这个包" }
        } else {
            $inWake = if ($null -eq $pi.wake) { "" } else { [string]$pi.wake }
            $inLang = if ($null -eq $pi.lang) { "" } else { [string]$pi.lang }
            $wProblems = @()
            if ($pi.wakes -ne 1) { $wProblems += ("包内唤醒词条数={0}（应为 1）" -f $pi.wakes) }
            if ($inWake -ne $expWake) { $wProblems += ("wake 期望 '{0}' 实际 '{1}'" -f $expWake, $inWake) }
            $inDisp = if ($null -eq $pi.disp) { "" } else { [string]$pi.disp }
            if ($inDisp -ne $expDisp) { $wProblems += ("display 期望 '{0}' 实际 '{1}'" -f $expDisp, $inDisp) }
            if ($inLang -ne $expLang) { $wProblems += ("language 期望 {0} 实际 {1}" -f $expLang, $inLang) }
            if ($wProblems.Count -eq 0) { $wakeOk = $true }
            else {
                [void]$bad.Add("唤醒词")
                $issues += @{ slot = $slot; item = "唤醒词/包语言"; exp = ("'{0}' / {1}" -f $expWake, $expLang); act = ($wProblems -join "; ") }
            }
        }

        # --- 3) 云端音色 / 语速 / 变调 ---
        $cl = $db[$agentId]
        $clVoice = ""; $clRate = ""; $clPitch = ""; $clModel = ""; $clName = ""
        $voiceOk = $false; $rateOk = $false; $pitchOk = $false
        if ($null -eq $cl) {
            [void]$bad.Add("音色"); [void]$bad.Add("语速"); [void]$bad.Add("变调")
            $issues += @{ slot = $slot; item = "云端智能体"; exp = $agentId; act = "库里没有这个智能体" }
        } else {
            $clVoice = [string]$cl.voice; $clRate = [string]$cl.rate; $clPitch = [string]$cl.pitch
            $clModel = [string]$cl.model; $clName = [string]$cl.name
            $vProblems = @()
            if ($clModel -ne $expModel) { $vProblems += ("tts_model_id 期望 {0} 实际 {1}" -f $expModel, $clModel) }
            if ($clVoice -ne $expVoice) { $vProblems += ("音色名 期望 {0} 实际 {1}" -f $expVoice, $(if ($clVoice -eq "") { "（悬空：tts_voice_id=$($cl.voiceId) 在 ai_tts_voice 里查不到）" } else { $clVoice })) }
            if ($clName -ne $expName) { $vProblems += ("agent_name 期望 {0} 实际 {1}" -f $expName, $clName) }
            if ($vProblems.Count -eq 0) { $voiceOk = $true }
            else {
                [void]$bad.Add("音色")
                $issues += @{ slot = $slot; item = "音色"; exp = ("{0} / {1} / {2}" -f $expModel, $expVoice, $expName); act = ($vProblems -join "; ") }
            }
            if ($clRate -eq "$expRate") { $rateOk = $true }
            else {
                [void]$bad.Add("语速")
                $issues += @{ slot = $slot; item = "语速"; exp = "$expRate"; act = "$clRate" }
            }
            if ($clPitch -eq "$expPitch") { $pitchOk = $true }
            else {
                [void]$bad.Add("变调")
                $issues += @{ slot = $slot; item = "变调"; exp = ("{0}（round(12*log2({1}))）" -f $expPitch, $cfg.pitch); act = "$clPitch" }
            }
        }

        # --- 4) 配方表 ---
        $fxProblems = @()
        $pv = @()
        if ($recipeMap.ContainsKey(("{0}|{1}" -f $expVoice, $expRate))) { $pv = $recipeMap[("{0}|{1}" -f $expVoice, $expRate)] }
        $pe = @()
        if ($engine -eq "volc") {
            $edgeVoice = [string]$cfg.voice; $edgeRate = [int]$cfg.rate
            if ($recipeMap.ContainsKey(("{0}|{1}" -f $edgeVoice, $edgeRate))) { $pe = $recipeMap[("{0}|{1}" -f $edgeVoice, $edgeRate)] }
        } else {
            $edgeVoice = [string]$cfg.voice; $edgeRate = [int]$cfg.rate
        }
        $legNames = @()
        if ($engine -eq "volc") { $legNames += "volc" }
        if ($pe.Count -gt 0) { $legNames += "edge" }
        if (@($pv).Count -eq 0 -and @($pe).Count -eq 0) {
            $fxProblems += ("查不到配方：({0}, {1})" -f $expVoice, $expRate)
        } else {
            foreach ($r in @($pv)) {
                $stat.volcLeg++
                if ([double]$r.pitch -ne [double]$cfg.pitch) { $fxProblems += ("volc 腿 pitch 期望 {0} 实际 {1}" -f $cfg.pitch, $r.pitch) }
                $rfx = if ($null -eq $r.fx) { "" } else { [string]$r.fx }
                if ($rfx -ne $expFx) { $fxProblems += ("volc 腿 fx 不一致（期望 '{0}' 实际 '{1}'）" -f $expFx, $rfx) }
            }
            foreach ($r in @($pe)) {
                $stat.edgeLeg++
                if ([double]$r.pitch -ne [double]$cfg.pitch) { $fxProblems += ("edge 腿 pitch 期望 {0} 实际 {1}" -f $cfg.pitch, $r.pitch) }
                $rfx = if ($null -eq $r.fx) { "" } else { [string]$r.fx }
                if ($rfx -ne $expFx) { $fxProblems += ("edge 腿 fx 不一致（期望 '{0}' 实际 '{1}'）" -f $expFx, $rfx) }
            }
        }
        $fxOk = ($fxProblems.Count -eq 0)
        if ($fxOk) { $stat.recipeHit += (@($pv).Count + @($pe).Count) }
        else {
            [void]$bad.Add("配方")
            $issues += @{ slot = $slot; item = "配方"; exp = ("({0}, {1}) pitch={2} fx='{3}'" -f $expVoice, $expRate, $cfg.pitch, $expFx); act = ($fxProblems -join "; ") }
        }

        # --- 控制台一行（{0}=槽位 {1}=pack {2}=唤醒词 {3}=音色 {4}=语速 {5}=变调 {6}=配方） ---
        $rows += [pscustomobject]@{
            slot = $slot; packBytes = $packBytes
            inWake = $inWake; expWake = $expWake; inLang = $inLang; expLang = $expLang
            clVoice = $clVoice; expVoice = $expVoice
            clRate = $clRate; expRate = "$expRate"
            clPitch = $clPitch; expPitch = "$expPitch"
            fx = $(if ($fxOk) { ("{0} 腿都命中，pitch/fx 一致" -f $(if ($legNames.Count -gt 0) { ($legNames -join "+") } else { "无" })) } else { ($fxProblems -join "; ") })
            bad = @($bad)
        }

        $cWake = if ($wakeOk) { "OK" } else { "✗" }
        $cVoice = if ($voiceOk) { "OK" } else { "✗" }
        $cRate = if ($rateOk) { "OK" } else { "✗" }
        $cPitch = if ($pitchOk) { "OK({0})" -f $expPitch } else { "✗({0},期望{1})" -f $clPitch, $expPitch }
        $cFx = if ($fxOk) { "OK" } else { "✗" }
        Write-Host ("  {0,-16} pack {1,9} 唤醒词{2} 音色{3} 语速{4} 变调{5} 配方{6}" -f $slot, $packCell, $cWake, $cVoice, $cRate, $cPitch, $cFx)
    }
}

# ---------------- 4) 收尾 ----------------
Write-Host ""
Write-Host "------------------------------------------------------------"
if ($issues.Count -eq 0) {
    Write-Host ("  配方表：命中 {0}/{1} 条（volc 腿 {2} + edge 腿 {3}），pitch/fx 与 voices.json 全部一致" -f $stat.recipeHit, $stat.recipeTotal, $stat.volcLeg, $stat.edgeLeg)
    if ($stat.recipeHit -lt $stat.recipeTotal) {
        Write-Host ("  [提示] voice_fx.json 里有 {0} 条配方没有任何槽位引用（可能是改 voices.json 后的残留）" -f ($stat.recipeTotal - $stat.recipeHit))
    }
} else {
    Write-Host ("  配方表：命中 {0}/{1} 条；下方 {2} 处不一致需要处理" -f $stat.recipeHit, $stat.recipeTotal, $issues.Count)
}
Write-Host "------------------------------------------------------------"
if ($stat.packSkipped -gt 0) {
    Write-Host ("  [skip] {0} 套资源包未生成（doll-voice\packs 现按需生成）—— 包内唤醒词/语言两项随之跳过；" -f $stat.packSkipped)
    Write-Host  "         要连资源包一起验：doll-voice\build-pack.ps1 -Role <角色> -Lang <语言>（约 10 秒/套）或 build-all-packs.ps1"
    Write-Host "------------------------------------------------------------"
}

if ($issues.Count -gt 0) {
    Write-Host ""
    Write-Host ("全部问题（{0} 处，槽位 + 哪一项 + 期望 vs 实际）：" -f $issues.Count)
    $i = 0
    foreach ($it in $issues) {
        $i++
        Write-Host ("  {0,2}) {1,-16} {2,-10} 期望 {3}" -f $i, $it.slot, $it.item, $it.exp)
        Write-Host ("       {0,-16} {1,-10} 实际 {2}" -f "", "", $it.act)
    }
}

# ---------------- 5) CSV ----------------
if (-not (Test-Path $CsvDir)) { New-Item -ItemType Directory -Path $CsvDir -Force | Out-Null }
$csvPath = Join-Path $CsvDir ("consistency-{0}.csv" -f (Get-Date -Format "yyyyMMdd"))
$head = @("槽位", "pack字节", "包内唤醒词", "期望唤醒词", "包语言", "期望语言",
          "云端音色", "期望音色", "云端rate", "期望rate", "云端pitch", "期望pitch", "配方", "判定")
$sb = New-Object System.Text.StringBuilder
[void]$sb.Append(($head | ForEach-Object { '"' + $_ + '"' }) -join ",")
[void]$sb.Append("`r`n")
foreach ($r in $rows) {
    if (@($r.bad).Count -eq 0) { $verdict = "一致" } else { $verdict = "不一致: " + (@($r.bad) -join ";") }
    $fields = @("$($r.slot)", "$($r.packBytes)", "$($r.inWake)", "$($r.expWake)", "$($r.inLang)", "$($r.expLang)",
                "$($r.clVoice)", "$($r.expVoice)", "$($r.clRate)", "$($r.expRate)", "$($r.clPitch)", "$($r.expPitch)",
                "$($r.fx)", "$verdict")
    $q = @()
    foreach ($f in $fields) {
        $f = $f -replace '"', '""'
        if ($f -match '[",\r\n]') { $q += ('"' + $f + '"') } else { $q += $f }
    }
    [void]$sb.Append(($q -join ","))
    [void]$sb.Append("`r`n")
}
[System.IO.File]::WriteAllText($csvPath, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
Write-Host ""
Write-Host ("  报表：{0}" -f $csvPath)

# ---------------- 6) 结论 ----------------
Write-Host ""
$total = $stat.slots
if ($issues.Count -eq 0) {
    Write-Host ("共 {0} 槽：全部一致" -f $total)
    if ($stat.skipped -gt 0) { Write-Host ("另有 {0} 套尚未开工（无 lines.json），已跳过、未纳入预检" -f $stat.skipped) }
    if ($stat.packSkipped -gt 0) { Write-Host ("另有 {0} 套资源包未生成（按需 build-pack），包内唤醒词/语言两项未纳入本次预检" -f $stat.packSkipped) }
    exit 0
} else {
    Write-Host ("有 {0} 处不一致（见上）" -f $issues.Count)
    if ($stat.skipped -gt 0) { Write-Host ("另有 {0} 套尚未开工（无 lines.json），已跳过、未纳入预检" -f $stat.skipped) }
    if ($stat.packSkipped -gt 0) { Write-Host ("另有 {0} 套资源包未生成（按需 build-pack），包内唤醒词/语言两项未纳入本次预检" -f $stat.packSkipped) }
    exit 1
}
