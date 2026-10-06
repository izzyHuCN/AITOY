# 打包某一语言的本地语音（方案一 离线款用）成一个交付文件夹
#
#   powershell -File C:\AITOY\doll-voice\make-delivery-audio.ps1                     # 英文
#   powershell -File C:\AITOY\doll-voice\make-delivery-audio.ps1 -Lang zh
#   powershell -File C:\AITOY\doll-voice\make-delivery-audio.ps1 -Lang en -Mp3       # 另存 mp3 试听版
#   powershell -File C:\AITOY\doll-voice\make-delivery-audio.ps1 -Lang en -Out D:\x\en_audio -Force
#
# 输出：<Out>\  每角色一个文件夹（该套 lines.json 登记的全部 .ogg 生产原件）+ README.md + 音频清单.csv
#   默认 Out = C:\AITOY\交付素材_方案一_<中文语言名>音频
#
# 为什么只给 .ogg：固件按**文件名**取音频（nose_1.ogg 等），改名就取不到了。
# 为什么唤醒词不是音频：设备端唤醒词是写进资源包的**文本命令**，由片上 MultiNet 识别；
#   每套里的 wake.ogg 是「被唤醒后立刻说的那一句」（应答）。

param(
    [ValidateSet("en", "zh", "es")][string]$Lang = "en",
    [string]$Out = "",
    [switch]$Mp3,
    [switch]$Force
)

$ErrorActionPreference = "Stop"
$HERE = "C:\AITOY\doll-voice"
$LANG_LABEL = @{ en = "英文"; zh = "中文"; es = "西语" }
# 试听用 mp3：钉住原始 16 kHz 单声道，避免交付里出现第二种规格
$MP3_ARGS = @("-c:a", "libmp3lame", "-b:a", "48k", "-ac", "1", "-ar", "16000")

# 片段顺序与归类。$CLIP_ORDER = 首选顺序（固件播放顺序），$CLIP_META = 各键的中文归类/部位标签。
# 实际交付哪些片段**按该套 lines.json 的键动态取**（加新部位不用改本脚本）；
# lines.json 里多出来的键（例如以后的手/脚/头）按名字排在首选顺序之后，保证不漏交付。
$CLIP_ORDER = @("boot", "wake", "nose_1", "nose_long", "hat_1",
                "belly_1", "belly_2", "belly_3", "belly_4", "neck_1",
                "hand_1", "hand_2", "foot_1", "foot_2", "head_1", "head_2")
$CLIP_META = [ordered]@{
    "boot"      = @{ Cat = "开机问候"; Trigger = "开机时自动播放" }
    "wake"      = @{ Cat = "唤醒应答"; Trigger = "被唤醒后立刻说的一句" }
    "nose_1"    = @{ Cat = "触摸反馈"; Trigger = "鼻子（IO3）" }
    "nose_long" = @{ Cat = "触摸反馈"; Trigger = "鼻子长按（IO3）" }
    "hat_1"     = @{ Cat = "触摸反馈"; Trigger = "帽子（IO9）" }
    "belly_1"   = @{ Cat = "触摸反馈"; Trigger = "肚子（IO13）" }
    "belly_2"   = @{ Cat = "触摸反馈"; Trigger = "肚子（IO13）" }
    "belly_3"   = @{ Cat = "触摸反馈"; Trigger = "肚子（IO13）" }
    "belly_4"   = @{ Cat = "触摸反馈"; Trigger = "肚子（IO13，4 条轮换）" }
    "neck_1"    = @{ Cat = "触摸反馈"; Trigger = "脖子（IO14）" }
    # 下面 6 个是预留键（手/脚/头 各 2 条）：**不对应独立触摸引脚**，先按音频交付，等硬件选型/后续映射
    # （引脚情况见 README「触摸点对应关系」下面的说明）
    "hand_1"    = @{ Cat = "触摸反馈"; Trigger = "手（触摸点 1）" }
    "hand_2"    = @{ Cat = "触摸反馈"; Trigger = "手（触摸点 2）" }
    "foot_1"    = @{ Cat = "触摸反馈"; Trigger = "脚（触摸点 1）" }
    "foot_2"    = @{ Cat = "触摸反馈"; Trigger = "脚（触摸点 2）" }
    "head_1"    = @{ Cat = "触摸反馈"; Trigger = "头（触摸点 1）" }
    "head_2"    = @{ Cat = "触摸反馈"; Trigger = "头（触摸点 2）" }
}

# 该套实际要交付的片段清单（键 = lines.json 的键；lines.json 读不到就退回首页那 10 条固定清单）
function Get-ClipList {
    param($Lines)
    $keys = @()
    if ($null -ne $Lines) { $keys = @($Lines.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" }) }
    if ($keys.Count -eq 0) { $keys = @($CLIP_ORDER[0..9]) }   # 兜底 = 旧版固定 10 条
    $ordered = @($CLIP_ORDER | Where-Object { $keys -contains $_ }) +
               @($keys | Where-Object { $CLIP_ORDER -notcontains $_ } | Sort-Object)
    $out = New-Object System.Collections.ArrayList
    foreach ($k in $ordered) {
        $meta = $CLIP_META[$k]
        # 没登记过的键也要交付（宁可标签粗一点，也不能静默漏掉一条音频）
        if ($null -eq $meta) { $meta = @{ Cat = "触摸反馈"; Trigger = "（新增键，部位标签待补）" } }
        [void]$out.Add([pscustomobject]@{ Name = $k; Cat = $meta.Cat; Trigger = $meta.Trigger })
    }
    return @($out)
}

# 条数文案：各角色一致就写数字，不一致就写 "最小~最大"（从不假装统一）
function Format-CountRange {
    param([int[]]$Values)
    if ($Values.Count -eq 0) { return "0" }
    $mn = ($Values | Measure-Object -Minimum).Minimum
    $mx = ($Values | Measure-Object -Maximum).Maximum
    if ($mn -eq $mx) { return "$mn" }
    return ("{0}~{1}" -f $mn, $mx)
}

if ($Out -eq "") { $Out = Join-Path "C:\AITOY" ("交付素材_方案一_{0}音频" -f $LANG_LABEL[$Lang]) }
$OutFull = [System.IO.Path]::GetFullPath($Out)

$voices = (Get-Content (Join-Path $HERE "voices.json") -Raw -Encoding UTF8) | ConvertFrom-Json
$roles = @($voices.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" })

# 先算清单、再删、再写：源目录还没开工（没有 lines.json）的角色不交付、直接跳过；
# 一笔可交付的都没有时**在删除任何目录之前**就退出 ——
# 绝不能先删掉上一版好包、再倒在半路上（.bat 的 zip 步骤照样会跑，好包就被换成残缺包）。
# 判定口径（2026-09-28 收口）：**没有 lines.json、或一条 ogg 都还没有** ⇒ 视为"尚未开工"跳过；
# 有音频但缺某几条片段的套**不算未开工**，照样走完整流程 —— 那才是要抓的真缺失。
# （只判 lines.json 不够：SKU 是"先写文案、后合成音频"，中间态会把空目录写进交付包。）
$deliverable = New-Object System.Collections.ArrayList
$pending = New-Object System.Collections.ArrayList
foreach ($role in $roles) {
    if ($role -notmatch "^[a-z][a-z0-9_]{0,31}$") { throw "voices.json 里角色名异常：$role" }
    if ($null -eq $voices.$role.$Lang) { throw ("角色 {0} 没有 {1} 版本" -f $role, $Lang) }
    $linesPath = Join-Path $HERE (Join-Path $role (Join-Path $Lang "lines.json"))
    $oggDir = Join-Path $HERE (Join-Path $role (Join-Path $Lang "ogg"))
    $hasAudio = (Test-Path $oggDir) -and (@(Get-ChildItem -Path $oggDir -Filter "*.ogg" -ErrorAction SilentlyContinue).Count -gt 0)
    if ((-not (Test-Path $linesPath)) -or (-not $hasAudio)) {
        [void]$pending.Add($role)
        continue
    }
    [void]$deliverable.Add($role)
}
if ($deliverable.Count -eq 0) {
    throw ("没有可交付的角色：{0} 个角色都还没有 lines.json 或还没有任何音频（尚未开工），拒绝删除/覆盖 {1}" -f $roles.Count, $OutFull)
}

# 目标目录：已存在就要 -Force；绝不允许指向素材目录（防手滑删到源文件）
if (Test-Path $OutFull) {
    if (Test-Path (Join-Path $OutFull "voices.json")) { throw "目标目录看起来是素材目录，拒绝操作：$OutFull" }
    if (-not $Force) { throw "目标目录已存在：$OutFull （确认要重写就加 -Force）" }
    Remove-Item $OutFull -Recurse -Force
}
New-Item -ItemType Directory -Path $OutFull | Out-Null


function Get-Duration([string]$file) {
    # ffprobe 报错走 stderr，PS 5.1 会把它当致命错误，这里按输出判定
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $out = & ffprobe -v error -show_entries format=duration -of csv=p=0 $file 2>&1
    $ErrorActionPreference = $prev
    $txt = ($out | Where-Object { $_ -is [string] }) -join ""
    $val = 0.0
    if ([double]::TryParse($txt.Trim(), [ref]$val)) { return $val }
    return $null
}

$rows = New-Object System.Collections.ArrayList
$summary = New-Object System.Collections.ArrayList
$speechCounts = New-Object System.Collections.ArrayList   # 每个角色的语音段数（README 里的"每套 N 段"按实际算）
$mp3Count = 0
$totalSec = 0.0
$totalBytes = 0

foreach ($role in $deliverable) {
    if ($role -notmatch "^[a-z][a-z0-9_]{0,31}$") { throw "voices.json 里角色名异常：$role" }
    $spec = $voices.$role.$Lang
    if ($null -eq $spec) { throw ("角色 {0} 没有 {1} 版本" -f $role, $Lang) }

    $nameEn = $spec.name
    $nameZh = $voices.$role.zh.name
    $label = if ($nameZh -and $nameZh -ne $nameEn) { "{0}（{1}）" -f $nameEn, $nameZh } `
             elseif ($nameZh) { $nameZh } else { $nameEn }
    $roleDir = Join-Path $OutFull $label
    New-Item -ItemType Directory -Path $roleDir | Out-Null

    $lines = (Get-Content (Join-Path $HERE (Join-Path $role (Join-Path $Lang "lines.json"))) -Raw -Encoding UTF8) | ConvertFrom-Json
    $oggDir = Join-Path $HERE (Join-Path $role (Join-Path $Lang "ogg"))
    $roleSec = 0.0
    $roleKB = 0.0
    $roleFiles = 0
    $roleSpeech = 0

    # 该套实际要交付的语音片段 = 该套 lines.json 里登记的键（读不到才退回旧版固定 10 条）
    $clipList = Get-ClipList $lines
    foreach ($clip in $clipList) {
        $src = Join-Path $oggDir ($clip.Name + ".ogg")
        if (-not (Test-Path $src)) { Write-Warning ("缺文件：{0}" -f $src); continue }
        $dst = Join-Path $roleDir ($clip.Name + ".ogg")
        Copy-Item $src $dst -Force
        $fi = Get-Item $dst
        $dur = Get-Duration $dst
        if ($dur) { $roleSec += $dur; $totalSec += $dur }
        $roleKB += ($fi.Length / 1024)
        $totalBytes += $fi.Length
        $roleFiles++
        $roleSpeech++

        $lineText = ""
        if ($lines.PSObject.Properties.Name -contains $clip.Name) { $lineText = $lines.($clip.Name) }

        [void]$rows.Add([pscustomobject][ordered]@{
            "角色"                   = if ($nameZh) { $nameZh } else { $role }
            "名称(该语言)"           = $nameEn
            "唤醒词(设备端注册文本)" = $spec.wake
            "类别"                   = $clip.Cat
            "触发部位"               = $clip.Trigger
            "文件名"                 = $clip.Name + ".ogg"
            "时长(秒)"               = if ($dur) { "{0:N2}" -f $dur } else { "" }
            "大小(KB)"               = "{0:N1}" -f ($fi.Length / 1024)
            "台词"                   = $lineText
        })

        if ($Mp3) {
            $mp3Dir = Join-Path $roleDir "mp3"
            New-Item -ItemType Directory -Path $mp3Dir -Force | Out-Null
            $prev = $ErrorActionPreference
            $ErrorActionPreference = "Continue"
            & ffmpeg -y -v error -i $dst @MP3_ARGS (Join-Path $mp3Dir ($clip.Name + ".mp3")) 2>&1 | Out-Null
            $code = $LASTEXITCODE
            $ErrorActionPreference = $prev
            if ($code -eq 0) { $mp3Count++ } else { Write-Warning ("mp3 转码失败：{0}" -f $clip.Name) }
        }
    }
    # 背景音乐：该角色的 3 首（音乐不分语言，中/英/西三份交付包内容相同）。
    # 放在角色目录下的 bgm\，并把逐首来源与许可一起带过去。
    $bgmSrc = Join-Path $HERE (Join-Path $role "bgm")
    if (Test-Path $bgmSrc) {
        $bgmFiles = @(Get-ChildItem -Path $bgmSrc -Filter "bgm_*.ogg" | Sort-Object Name)
        if ($bgmFiles.Count -gt 0) {
            $bgmDst = Join-Path $roleDir "bgm"
            New-Item -ItemType Directory -Path $bgmDst -Force | Out-Null
            foreach ($bf in $bgmFiles) {
                $dst = Join-Path $bgmDst $bf.Name
                Copy-Item $bf.FullName $dst -Force
                $dur = Get-Duration $dst
                if ($dur) { $roleSec += $dur; $totalSec += $dur }
                $roleKB += ($bf.Length / 1024)
                $totalBytes += $bf.Length
                $roleFiles++
                [void]$rows.Add([pscustomobject][ordered]@{
                    "角色"                   = if ($nameZh) { $nameZh } else { $role }
                    "名称(该语言)"           = $nameEn
                    "唤醒词(设备端注册文本)" = $spec.wake
                    "类别"                   = "背景音乐"
                    "触发部位"               = "音乐专用触摸点（第 5 个点，随机播放）"
                    "文件名"                 = "bgm\" + $bf.Name
                    "时长(秒)"               = if ($dur) { "{0:N2}" -f $dur } else { "" }
                    "大小(KB)"               = "{0:N1}" -f ($bf.Length / 1024)
                    "台词"                   = "（纯音乐，无台词；音乐不分语言，中/英/西三份包内相同）"
                })
                if ($Mp3) {
                    $bgmMp3 = Join-Path $bgmDst "mp3"
                    New-Item -ItemType Directory -Path $bgmMp3 -Force | Out-Null
                    $prev = $ErrorActionPreference
                    $ErrorActionPreference = "Continue"
                    & ffmpeg -y -v error -i $dst @MP3_ARGS (Join-Path $bgmMp3 ($bf.BaseName + ".mp3")) 2>&1 | Out-Null
                    $code = $LASTEXITCODE
                    $ErrorActionPreference = $prev
                    if ($code -eq 0) { $mp3Count++ } else { Write-Warning ("bgm mp3 转码失败：{0}" -f $bf.Name) }
                }
            }
            $lic = Join-Path $bgmSrc "来源与许可.txt"
            if (Test-Path $lic) { Copy-Item $lic (Join-Path $bgmDst "来源与许可.txt") -Force }
        }
    }

    [void]$summary.Add([pscustomobject]@{ Label = $label; Files = $roleFiles; Speech = $roleSpeech; Sec = $roleSec; KB = $roleKB })
    [void]$speechCounts.Add($roleSpeech)
}

# 清单（Export-Csv 在 PS 5.1 写 UTF-8 BOM，Excel 直接可读）
$csvPath = Join-Path $OutFull "音频清单.csv"
$rows | Export-Csv -Path $csvPath -NoTypeInformation -Encoding UTF8

# README
# 段数文案按**实际交付的条数**算（不再是写死的 10）：各角色一致就写数字，不一致写 "最小~最大"
$clipText  = Format-CountRange -Values @($speechCounts)
$touchText = Format-CountRange -Values @($speechCounts | ForEach-Object { [Math]::Max(0, $_ - 2) })
$md = New-Object System.Collections.ArrayList
[void]$md.Add("# 方案一（离线款）· $($LANG_LABEL[$Lang])版 本地语音音频包")
[void]$md.Add("")
[void]$md.Add("> 一个角色一个文件夹，每套 **$($clipText) 段**：1 段开机问候 + 1 段唤醒应答 + $($touchText) 段触摸反馈。")
[void]$md.Add("> 全部是可直接量产的原件，文件名**不要改**——固件按文件名取音频。")
[void]$md.Add("")
[void]$md.Add("## 关于「唤醒词」：它是文字，不是音频")
[void]$md.Add("")
[void]$md.Add("设备端唤醒词是写进资源包的**文本命令**，由片上 MultiNet 模型识别，**没有唤醒词音频文件**。")
[void]$md.Add("每个角色文件夹里的 ``wake.ogg`` 是**被唤醒之后娃娃立刻说的那一句**（应答），不是唤醒词本身。")
[void]$md.Add("")
[void]$md.Add("| 角色 | 名称(该语言) | 唤醒词（设备端注册文本） | 语音段数 | BGM 首数 | 总时长 |")
[void]$md.Add("|---|---|---|---|---|---|")
foreach ($role in $deliverable) {
    $spec = $voices.$role.$Lang
    $nameZh = $voices.$role.zh.name
    $s = $summary | Where-Object { $_.Label -like ($spec.name + "*") } | Select-Object -First 1
    [void]$md.Add(("| {0} | {1} | ``{2}`` | {3} | {4} | {5:N1} 秒 |" -f $nameZh, $spec.name, $spec.wake, $s.Speech, ($s.Files - $s.Speech), $s.Sec))
}
[void]$md.Add("")
if ($Lang -ne "zh") {
    [void]$md.Add("- $($LANG_LABEL[$Lang])版唤醒词走 **英语 MultiNet 模型** → 娃娃必须烧**英文唤醒固件**（中文固件识别不了）。")
    if ($Lang -eq "es") { [void]$md.Add("- 西语没有 MultiNet 模型，故西语套沿用英文唤醒词（见上表）。") }
}
[void]$md.Add("")
[void]$md.Add("## 音频规格（量产口径）")
[void]$md.Add("")
[void]$md.Add("| 项 | 值 |")
[void]$md.Add("|---|---|")
[void]$md.Add("| 容器/编码 | **Opus in OGG** |")
[void]$md.Add("| 声道 | 单声道 |")
[void]$md.Add("| 原始采样率 | **16 kHz**（Opus 解码端按 48 kHz 输出） |")
[void]$md.Add("| 帧长 | 60 ms |")
[void]$md.Add("| 响度 | 约 −18 LUFS（与其他本地音一致） |")
[void]$md.Add("| 单段时长 | 约 3~5.5 秒 |")
[void]$md.Add("")
[void]$md.Add("## 触摸点对应关系")
[void]$md.Add("")
[void]$md.Add("| 触摸部位 | 板级引脚 | 音频文件 |")
[void]$md.Add("|---|---|---|")
[void]$md.Add("| 鼻子 | IO3 | ``nose_1.ogg``（点触）、``nose_long.ogg``（长按） |")
[void]$md.Add("| 帽子 | IO9 | ``hat_1.ogg`` |")
[void]$md.Add("| 肚子 | IO13 | ``belly_1.ogg`` ~ ``belly_4.ogg``（**4 条轮换**，避免重复感） |")
[void]$md.Add("| 脖子 | IO14 | ``neck_1.ogg`` |")
[void]$md.Add("| **音乐（第 5 个点）** | **IO7**（需要另接一个触摸点） | ``bgm\bgm_1.ogg`` ~ ``bgm_3.ogg``（**随机播放，不连播同一首**；该点只放音乐，不说台词） |")
[void]$md.Add("")
[void]$md.Add("> 说明：``hand_1/2``、``foot_1/2``、``head_1/2`` 这 6 条（手/脚/头 各 2 条）**暂时没有对应的独立触摸引脚**，先按音频一并交付，供选型/后续映射使用；接线方案定下来后直接补到上表即可，音频文件名不用改。")
[void]$md.Add("")
[void]$md.Add("## 背景音乐（bgm\）")
[void]$md.Add("")
[void]$md.Add("- 每个角色 3 首、每首 30 秒（掠前奏、带淡入淡出），**音乐不分语言**：中/英/西三份包里的 bgm\ 是同一套。")
[void]$md.Add("- 规格：Opus/OGG、**48 kHz 单声道、64 kbps**、响度 −22 LUFS（比人声低 4 dB，避免音乐压过台词）。")
[void]$md.Add("- 来源：Pixabay（**Pixabay Content License：可商用、免署名**，不可把原曲当素材转售或再分发）；逐首来源与作者见 ``bgm\来源与许可.txt``。")
[void]$md.Add("")
[void]$md.Add("## 逐条台词")
[void]$md.Add("")
[void]$md.Add("见同目录 ``音频清单.csv``（Excel 可直接打开，含台词、时长、大小）。")
[void]$md.Add("")
[void]$md.Add("## 合计")
[void]$md.Add("")
[void]$md.Add(("- 角色 {0} 个 ×（{1} 段语音 + 各角色 ``bgm\`` 里 3 首音乐）= **{2} 个音频文件**，总时长 {3:N1} 秒，共 {4:N1} MB。" -f $deliverable.Count, $clipText, $rows.Count, $totalSec, ($totalBytes / 1MB)))
if ($mp3Count -gt 0) {
    [void]$md.Add("- 各角色 ``mp3/`` 子目录是**仅供试听/转发**的 MP3 副本（$mp3Count 个）；固件请用 .ogg 原件。")
}
[void]$md.Add("")
[void]$md.Add("---")
[void]$md.Add("")
[void]$md.Add(("生成：``doll-voice\make-delivery-audio.ps1 -Lang {0}{1}``（源素材 ``doll-voice\<角色>\{0}\``）" -f $Lang, $(if ($mp3Count -gt 0) { " -Mp3" } else { "" })))
[System.IO.File]::WriteAllText((Join-Path $OutFull "README.md"), ($md -join "`r`n"), (New-Object System.Text.UTF8Encoding($false)))

Write-Host ""
Write-Host ("输出目录: {0}" -f $OutFull)
Write-Host ("角色 {0} 个 / 片段 {1} 段 / 总时长 {2:N1} 秒 / 共 {3:N1} MB{4}" -f `
    $deliverable.Count, $rows.Count, $totalSec, ($totalBytes / 1MB), $(if ($mp3Count -gt 0) { " / mp3 $mp3Count 个" } else { "" }))
if ($pending.Count -gt 0) {
    Write-Host ("跳过 {0} 套（尚未开工：没有 lines.json 或还没有任何音频）：{1}" -f $pending.Count, ($pending -join "、"))
}
Write-Host ("清单: {0}" -f $csvPath)
