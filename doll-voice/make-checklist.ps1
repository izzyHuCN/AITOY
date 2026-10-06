# ===================================================================
#  Generate the printable acceptance checklist for all 135 doll variants
#  (45 roles read from voices.json x zh/en/es).
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File make-checklist.ps1
#
#  Reads voices.json (voice / wake word / display name per role+lang) and each
#  variant's lines.json (every clip it registers) and writes
#     C:\AITOY\135套验收清单.md
#  Re-run it whenever the lines or wake words change so the paper stays true.
# ===================================================================
param(
    [string]$Root = $PSScriptRoot,
    [string]$OutFile = "C:\AITOY\135套验收清单.md"
)

$ErrorActionPreference = "Stop"

$roles = @()
# 角色清单从 voices.json 动态读（唯一真源，写法同 regen-all-volc.ps1）——以后加角色不用改本脚本
$voicesJson = [System.IO.File]::ReadAllText((Join-Path $Root "voices.json"), [System.Text.Encoding]::UTF8) | ConvertFrom-Json
# voices.json 没有"家族"字段：家族只决定验收卡里用哪套云端对话话术；万圣系在这里点出来，其余按圣诞
$familyOf = @{ "pumpkin_pillow" = "halloween"; "pumpkin_monster" = "halloween"; "skeleton" = "halloween" }
foreach ($k in @($voicesJson.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" })) {
    $roleCfg = $voicesJson.PSObject.Properties[$k].Value
    $fam = "christmas"
    if ($familyOf.ContainsKey($k)) { $fam = $familyOf[$k] }
    $roles += @{ key = $k; zh = [string]$roleCfg.zh.name; family = $fam }
}
$langs = @("zh", "en", "es")

# 已开工 = 该槽位源目录里有 lines.json；还没开工的（新 SKU 文案还没写）不进清单，
# 只在末尾报一行计数。判定只认 lines.json 是否存在 —— 有 lines.json 却缺音频的套
# 照常进清单（那才是要抓的真缺失）。
$slotStarted = @{}
$pending = @()
foreach ($r in $roles) {
    foreach ($l in $langs) {
        if (Test-Path (Join-Path $Root (Join-Path $r.key (Join-Path $l "lines.json")))) {
            $slotStarted["$($r.key)/$l"] = $true
        } else {
            $pending += "$($r.key)/$l"
        }
    }
}

# 片段标签（键 = lines.json 的键）。核对表**按每套 lines.json 的键动态生成**（见 Get-ClipKeys），
# 加新部位不用改本脚本；这里只负责给出好看的中文标签，没登记的键退化成键名。
$clipLabels = [ordered]@{
    "boot"      = "开机（连上服务器后自动播）"
    "wake"      = "唤醒应答（说完唤醒词，本地先响这句）"
    "nose_1"    = "摸鼻子 IO3（短按）"
    "nose_long" = "长按鼻子 IO3"
    "hat_1"     = "摸帽子 IO9"
    "belly_1"   = "摸肚子 IO13（第 1 次）"
    "belly_2"   = "摸肚子 IO13（第 2 次）"
    "belly_3"   = "摸肚子 IO13（第 3 次）"
    "belly_4"   = "摸肚子 IO13（第 4 次）"
    "neck_1"    = "摸脖子 IO14"
    # 预留键（手/脚/头 各 2 条）：**不对应独立触摸引脚**，供硬件选型/后续映射；验收时按文件听即可
    "hand_1"    = "手（预留键：不对应独立引脚）"
    "hand_2"    = "手（预留键：不对应独立引脚）"
    "foot_1"    = "脚（预留键：不对应独立引脚）"
    "foot_2"    = "脚（预留键：不对应独立引脚）"
    "head_1"    = "头（预留键：不对应独立引脚）"
    "head_2"    = "头（预留键：不对应独立引脚）"
}

# 首选顺序（= 固件播放顺序）；lines.json 里其它键按名字排在后面，保证不漏行
$clipOrder = @("boot", "wake", "nose_1", "nose_long", "hat_1",
               "belly_1", "belly_2", "belly_3", "belly_4", "neck_1",
               "hand_1", "hand_2", "foot_1", "foot_2", "head_1", "head_2")

function Get-ClipKeys($Lines) {
    $names = @($Lines.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" })
    return @(@($clipOrder | Where-Object { $names -contains $_ }) +
             @($names | Where-Object { $clipOrder -notcontains $_ } | Sort-Object))
}

function Get-ClipLabel([string]$k) {
    if ($clipLabels.Contains($k)) { return $clipLabels[$k] }
    return $k   # 没登记过的键也要打印出来，别静默少一行
}

# Fixed dialogue script so the 135 runs are comparable.
$dialogue = @{
    "christmas" = @{
        "zh" = @("讲一个圣诞故事", "我今年想要一个拼图，你觉得呢？", "你叫什么名字？")
        "en" = @("Tell me a Christmas story.", "I would like a puzzle this year, what do you think?", "What is your name?")
        "es" = @("Cuéntame un cuento de Navidad.", "Este año quiero un rompecabezas, ¿tú qué crees?", "¿Cómo te llamas?")
    }
    "halloween" = @{
        "zh" = @("讲一个万圣节的故事", "万圣节我想要一个南瓜灯，你觉得呢？", "你叫什么名字？")
        "en" = @("Tell me a Halloween story.", "I would like a jack-o'-lantern this year, what do you think?", "What is your name?")
        "es" = @("Cuéntame un cuento de Halloween.", "Este año quiero una calabaza iluminada, ¿tú qué crees?", "¿Cómo te llamas?")
    }
}

$voices = $voicesJson   # 上面已按 UTF-8 读过一次

$md = New-Object System.Text.StringBuilder
function Add-Line([string]$s) { [void]$md.AppendLine($s) }

Add-Line ("# {0} 套角色/语言交付验收清单" -f $slotStarted.Count)
Add-Line ""
Add-Line "> 生成时间：$(Get-Date -Format 'yyyy-MM-dd HH:mm') ｜ 由 ``doll-voice\make-checklist.ps1`` 自动生成，改台词后请重新生成"
Add-Line "> 逐套切换用 **资源分区烧录**（约 1 分钟/套，不用重编固件）：``C:\AITOY\doll-test-21.bat``"
Add-Line ""
Add-Line "## 怎么用"
Add-Line ""
Add-Line "1. 双击 ``C:\AITOY\doll-test-21.bat``（或在测试菜单选第 4 项），选测试范围。"
Add-Line "2. 每套脚本会自动：清残留监视器 → 等串口（板子在深睡就敲板子/按 KEY/拔插电池）→ 烧资源包 → 抓 18 秒开机日志 → **自动核对**下面第 1、2 项。"
Add-Line "3. 剩下第 3、4、5 项由你操作，按提示录入结果（O=通过 / F=不通过 / S=跳过 / R=重测）。"
Add-Line "4. 结果写到 ``C:\AITOY\christmas-assets\test-results-<日期>.csv``，日志留在 ``christmas-assets\captures\``。"
Add-Line ""
Add-Line "## 六项验收判据"
Add-Line ""
Add-Line "| # | 项目 | 判据 | 谁核对 |"
Add-Line "|---|---|---|---|"
Add-Line "| 1 | 语音包完整 | 日志 ``DollVoice: voice pack: N/N clips present``（N = 该套 ``lines.json`` 的条数，加新部位后自动变大） | 脚本自动 |"
Add-Line "| 2 | 唤醒词注册 | 日志 ``CustomWakeWord: Command: <唤醒词>, Text: <显示名>, Action: wake`` | 脚本自动 |"
Add-Line "| 3 | 唤醒应答 | 说出唤醒词 → 先听到本地 ``wake`` 那句（语言正确），随后云端应答 | 人工 |"
Add-Line "| 4 | 触摸语音 | 摸鼻子/长按鼻子/帽子/肚子×4/脖子 → 各自出声，且不与云端抢话 | 人工 |"
Add-Line "| 5 | 云端对话 | 说下面 3 句 → 回复语言正确、口吻符合该角色 | 人工 |"
Add-Line "| 6 | 背景音乐 | 摸第 5 个触摸点（IO7）→ 3 首**随机**播、不连播同一首、不爆音；该点不播台词 | 人工 |"
Add-Line ""
Add-Line "> **云侧音色现状（2026-09-26 深夜：现役 = 火山）**：
> - **自建线**：**135 个智能体**（45 角色 × 3 语）全部用**火山（豆包）2.0 双向流式**（``TTS_HuoshanApiKey`` + ``seed-tts-2.0``）；
>   音色 = ``doll-voice\voices.json`` 的 ``volc_voice``，语速 = ``speech_rate``，变调 = ``tts_pitch`` 百分比。
>   变调/回声由云计算：``patches\aitoy_tts_fx.py``（流式回声 FIR + 火山原生 pitch）+ ``patches\voice_fx.json``
>   （由 ``doll-voice\make-voice-fx.py`` 从 voices.json **自动派生**）→ 与本地包同源；服务器日志有 ``[aitoy] 同源后期已装配 ...``。
> - 首字延迟实测（换火山前后）：中文 2560 → **744 ms**、英文 2809 → 1219 ms、西语 4706 → 2922 ms。
> - **回滚**：``voices.json`` 保留 edge 字段 + ``make-pack-tts.ps1 -Engine edge`` + 云端 ``tts_model_id`` 改回 ``TTS_EdgeTTS``。
> - **西语听懂**：阿里云百炼 Qwen3-ASR（``ASR_Qwen3Flash``，45 个 ``*_es`` 智能体）。
> - **小智官方线**：只作演示（平台音色、不与本地同源）。
>
> 第 5 项（云端对话）三语都要测；音色一致性由 ``tools\loadtest\sweep_variants.ps1`` 自动断言。
> 第 6 项（BGM）：音乐不分语言，同一角色的中/英/西三套共用同一份 ``bgm\``。"
Add-Line ""
Add-Line "## 总表（可打印，最后一列手填）"
Add-Line ""
Add-Line "| # | 角色 | 语言 | 唤醒词（说这个） | 期望显示名 | 资源包 | 结果 |"
Add-Line "|---|---|---|---|---|---|---|"

$i = 0
foreach ($r in $roles) {
    foreach ($l in $langs) {
        if (-not $slotStarted["$($r.key)/$l"]) { continue }
        $i++
        $cfg = $voices.($r.key).$l
        Add-Line ("| {0} | {1} | {2} | ``{3}`` | {4} | ``{5}-{6}-assets.bin`` | |" -f $i, $r.zh, $l, $cfg.wake, $cfg.wake_display, $r.key, $l)
    }
}
Add-Line ""

$i = 0
foreach ($r in $roles) {
    foreach ($l in $langs) {
        if (-not $slotStarted["$($r.key)/$l"]) { continue }
        $i++
        $cfg = $voices.($r.key).$l
        $lines = [System.IO.File]::ReadAllText((Join-Path $Root (Join-Path $r.key (Join-Path $l "lines.json")))) | ConvertFrom-Json
        # 本套的片段清单 = 本套 lines.json 的键（动态）；条数用在下面的自动核对文案里
        $clipKeys = @(Get-ClipKeys $lines)
        $clipCount = $clipKeys.Count

        Add-Line "---"
        Add-Line ""
        Add-Line ("## {0}. {1} · {2}（{3}）" -f $i, $r.zh, $l, $cfg.name)
        Add-Line ""
        Add-Line ("- **唤醒词**：``{0}``　显示名：**{1}**　模型：{2}" -f $cfg.wake, $cfg.wake_display, $cfg.lang_code)
        Add-Line ("- **烧录**：``C:\AITOY\flash-assets.bat {0} {1}``　资源包：``packs\{0}-{1}-assets.bin``" -f $r.key, $l)
        Add-Line ("- **自动核对**：``DollVoice: voice pack: {2}/{2} clips present`` 且 ``CustomWakeWord: Command: {0}, Text: {1}, Action: wake``" -f $cfg.wake, $cfg.wake_display, $clipCount)
        Add-Line ""
        Add-Line "**触摸语音核对表（第 4 项）**"
        Add-Line ""
        Add-Line "| 动作 | 应该听到 |"
        Add-Line "|---|---|"
        foreach ($k in $clipKeys) {
            $text = [string]$lines.$k
            Add-Line ("| {0} | {1} |" -f (Get-ClipLabel $k), $text)
        }
        Add-Line ""
        $fam = $r.family
        Add-Line "**云端对话话术（第 5 项，逐句说）**"
        Add-Line ""
        $n = 0
        foreach ($s in $dialogue[$fam][$l]) {
            $n++
            Add-Line ("{0}. ``{1}``" -f $n, $s)
        }
        Add-Line ""
        # 背景音乐（第 6 项）：音乐不分语言，同一角色三语言共用
        $bgmDir = Join-Path $Root (Join-Path $r.key "bgm")
        $bgmFiles = @()
        if (Test-Path $bgmDir) { $bgmFiles = @(Get-ChildItem -Path $bgmDir -Filter "bgm_*.ogg" | Sort-Object Name) }
        Add-Line "**背景音乐（第 6 项：摸第 5 个触摸点 IO7，随机播、不连播同一首）**"
        Add-Line ""
        if ($bgmFiles.Count -gt 0) {
            foreach ($f in $bgmFiles) { Add-Line ("- ``{0}``" -f $f.Name) }
            Add-Line ("- 来源与许可：``doll-voice\{0}\bgm\来源与许可.txt``（Pixabay Content License = 可商用、免署名）" -f $r.key)
        } else {
            Add-Line "- （该角色暂无音乐）"
        }
        Add-Line ""
        Add-Line "**结果**：唤醒应答 ☐ 通过 ☐ 不通过　｜　触摸语音 ☐ 通过 ☐ 不通过　｜　云端对话 ☐ 通过 ☐ 不通过　｜　音乐 ☐ 通过 ☐ 不通过"
        Add-Line ""
        Add-Line "备注：______________________________________________"
        Add-Line ""
    }
}

Add-Line ""
Add-Line ("另有 {0} 套尚未开工（无 lines.json），未纳入本清单：{1}" -f `
         $pending.Count, (($pending | ForEach-Object { ($_ -split "/")[0] } | Select-Object -Unique) -join "、"))

$dir = Split-Path -Parent $OutFile
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
[System.IO.File]::WriteAllText($OutFile, $md.ToString(), (New-Object System.Text.UTF8Encoding($false)))

Write-Host ("checklist written: {0}" -f $OutFile)
Write-Host ("variants: {0}  ({1} roles x zh/en/es)" -f $i, $roles.Count)
Write-Host ("未开工 {0} 套（无 lines.json），未纳入清单" -f $pending.Count)
exit 0
