# ===================================================================
#  doll-identity.ps1 —— "这一套是谁"的唯一读取口子（.bat 与 .ps1 共用）
#
#  由来（2026-09-28）：角色名 / 中文显示名 / 唤醒词 / 语言码 这几样字面值
#  以前在 flash-assets.bat、prep-group.ps1、doll-test-21.ps1 里各抄一份，
#  抄漏一处就是一次事故：烧了 elf-zh 的资源包、云端却还绑着 ag_tree_zh，
#  用户按"圣诞树"的唤醒词说话，设备唤不醒。
#  现在只认一份真源：doll-voice\voices.json。本文件是它唯一的读取口子。
#
#  用法 A（.bat 里取身份卡；输出 KEY=VALUE，键全是 ASCII，值可能是中文）：
#      for /f "usebackq tokens=1,* delims==" %%a in (`powershell -NoProfile ^
#        -ExecutionPolicy Bypass -File C:\AITOY\tools\doll-identity.ps1 -DollRole tree -DollLang zh`) do ...
#
#  用法 B（.ps1 里复用函数，点源 = 点号+空格+路径）：
#      . C:\AITOY\tools\doll-identity.ps1
#      $bootInfo = Get-DollBootFacts -Path $log
#
#   两个坑（都实测踩过，2026-09-28）：
#   1) 点源会执行本文件的 param 块，把"同名变量"按参数类型重置到调用者作用域里：
#      param 里叫 $Role 的话，调用者的 $Role 会被清成空串；叫 $Facts 的话，
#      调用者的 $facts 会被绑成 [switch] 类型，之后 `$facts = <对象>` 直接报
#      "无法将 PSCustomObject 转换为 SwitchParameter"。
#      → 所以本文件的 CLI 参数一律带 Doll 前缀（DollRole/DollLang/DollFacts/...），
#        谁点源都不会踩到谁的变量。
#   2) 本文件不设 $ErrorActionPreference（点源会连它一起带进调用者作用域）。
# ===================================================================
param(
    [string]$DollRole = "",
    [string]$DollLang = "",
    # 排查用：解析一个已经抓好的串口日志，打印读出来的事实（配 -DollFacts）
    [string]$DollLog = "",
    [switch]$DollFacts,
    # 排查用：打印 voices.json 里所有槽位
    [switch]$DollList
)

function Get-DollRootDir {
    # 别用 $PSScriptRoot 推断：本文件既可能被 -File 跑，也可能被点源，
    # 判断"哪个目录像项目根"比"推断"可靠。
    if (Test-Path "C:\AITOY\doll-voice\voices.json") { return "C:\AITOY" }
    $here = $PSScriptRoot
    if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Path }
    $up = Split-Path -Parent $here
    if ($up -and (Test-Path (Join-Path $up "doll-voice\voices.json"))) { return $up }
    return "C:\AITOY"
}

function Get-DollVoicesPath { return (Join-Path (Get-DollRootDir) "doll-voice\voices.json") }

function Get-DollVoices {
    if ($script:DollVoicesCache) { return $script:DollVoicesCache }
    $p = Get-DollVoicesPath
    if (-not (Test-Path -LiteralPath $p)) { return $null }
    try {
        $script:DollVoicesCache = [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
    } catch {
        return $null
    }
    return $script:DollVoicesCache
}

# 全部 45 个槽位（15 角色 x zh/en/es），每个都算好：显示名 / 唤醒词 / 语言码 / agent id / 期望固件变体
function Get-DollSlots {
    $j = Get-DollVoices
    if ($null -eq $j) { return @() }
    $out = New-Object System.Collections.ArrayList
    foreach ($pr in $j.PSObject.Properties) {
        if ($pr.Name.StartsWith("_")) { continue }
        foreach ($lg in @("zh", "en", "es")) {
            if ($pr.Value.PSObject.Properties.Name -notcontains $lg) { continue }
            $cfg = $pr.Value.$lg
            if ($null -eq $cfg) { continue }
            # lang_code = 这份包要装在"哪种唤醒语言的固件"上（zh->cn，en/es->en）
            $code = [string]$cfg.lang_code
            if ($code -ne "cn" -and $code -ne "en") {
                if ($lg -eq "zh") { $code = "cn" } else { $code = "en" }
            }
            $vc = "console-en"
            $vo = "official-en"
            if ($code -eq "cn") { $vc = "console-cn"; $vo = "official-cn" }
            $slot = [pscustomobject]@{
                Role            = [string]$pr.Name
                Lang            = $lg
                Display         = [string]$cfg.wake_display
                Wake            = [string]$cfg.wake
                Name            = [string]$cfg.name
                LangCode        = $code
                Agent           = ("ag_{0}_{1}" -f $pr.Name, $lg)
                VariantConsole  = $vc
                VariantOfficial = $vo
            }
            [void]$out.Add($slot)
        }
    }
    return @($out)
}

# 一个槽位的身份卡（.bat 与日志都用这个排版）
function Format-DollCard {
    param($Slot)
    if ($null -eq $Slot) { return "(未知角色)" }
    return ("本地={0}·{1} ｜ 云端={2} ｜ 唤醒词={3}" -f $Slot.Display, $Slot.Lang, $Slot.Agent, $Slot.Wake)
}

# 从设备启动日志里的 (wake, display) 反查"板子上现在装的是哪一套"。
# 西语/英语共用同一句英文唤醒词（santa claus / christmas kid ...），所以必须靠 display 名区分语言。
function Find-DollSlotByWake {
    param([string]$Wake = "", [string]$Display = "")
    $res = [pscustomobject]@{ Slot = $null; Candidates = @(); How = "none"; Note = "" }
    $slots = @(Get-DollSlots)
    if ($slots.Count -eq 0) { $res.Note = "读不到 voices.json"; return $res }
    if ([string]::IsNullOrWhiteSpace($Wake) -and [string]::IsNullOrWhiteSpace($Display)) { return $res }

    $cands = @()
    if (-not [string]::IsNullOrWhiteSpace($Wake)) {
        $cands = @($slots | Where-Object { $_.Wake -ieq $Wake })
        if ($cands.Count -gt 0) { $res.How = "wake" }
    }
    if ($cands.Count -eq 0 -and -not [string]::IsNullOrWhiteSpace($Display)) {
        $cands = @($slots | Where-Object { $_.Display -ceq $Display })
        if ($cands.Count -gt 0) { $res.How = "display" }
        else {
            $cands = @($slots | Where-Object { $_.Display -ieq $Display })
            if ($cands.Count -gt 0) { $res.How = "display+case" }
        }
    }
    if ($cands.Count -eq 0) { return $res }

    # 唤醒词相同（en/es 共用同一句英文）时，用 display 收窄
    if ($cands.Count -gt 1 -and -not [string]::IsNullOrWhiteSpace($Display)) {
        $exact = @($cands | Where-Object { $_.Display -ceq $Display })
        if ($exact.Count -ge 1) { $cands = $exact; $res.How = "wake+display" }
        else {
            $ci = @($cands | Where-Object { $_.Display -ieq $Display })
            if ($ci.Count -ge 1) { $cands = $ci; $res.How = "wake+display+case" }
        }
    }

    if ($cands.Count -eq 1) { $res.Slot = $cands[0]; return $res }
    $res.Candidates = $cands
    $res.Note = ("唤醒词「{0}」对应 {1} 套，无法唯一确定（显示名「{2}」没帮上忙）" -f $Wake, $cands.Count, $Display)
    return $res
}

# OTA 地址 -> 线路（自建智控台 8002 / 小智官方）
function Get-DollLineFromOtaUrl {
    param([string]$Url)
    if ([string]::IsNullOrWhiteSpace($Url)) { return "unknown" }
    if ($Url -match ":8002(/|$)") { return "console" }
    if ($Url -match "tenclass") { return "official" }
    return "unknown"
}

function Format-DollLineName {
    param([string]$Line)
    switch ($Line) {
        "console"  { return "自建智控台 8002（火山音色）" }
        "official" { return "小智官方（平台音色）" }
        default    { return "认不出来" }
    }
}

# 抓一次开机日志后，把"板子实际在跑什么"读出来：
#   1) OTA server in use -> 线路
#   2) voice pack N/10 + M bgm -> 资源包完整度
#   3) CustomWakeWord 行 -> 装的是哪一套（唤醒词 + 显示名，回查 voices.json）
#   4) name:mn7_cn / mn7_en -> **板上这份"包"的语言**（模型随包走，见下面的说明），不是固件语言
#   5) Build fst from commands / invalid command -> 用来推断**固件**编译进去的音素化语言
#      （固件语言请用 Get-DollFirmwareLang，它才是"要不要重刷固件"的依据）
function Get-DollBootFacts {
    param([string]$Path)
    $f = [pscustomobject]@{
        Path = $Path; Ok = $false; Text = ""
        OtaUrl = ""; Line = "unknown"
        ClipsFound = -1; ClipsTotal = -1; Clips = ""; Bgm = -1
        Wake = ""; WakeDisplay = ""; HasWakeLine = $false
        ModelLang = ""; ModelName = ""; FallbackLang = ""; HasCrash = $false
        NotFound = ""
    }
    if ([string]::IsNullOrWhiteSpace($Path)) { $f.NotFound = "没给日志路径"; return $f }
    if (-not (Test-Path -LiteralPath $Path)) { $f.NotFound = "日志文件不存在"; return $f }
    $t = ""
    try { $t = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8) } catch { $f.NotFound = ("日志读不出来：" + $_.Exception.Message); return $f }
    if ([string]::IsNullOrWhiteSpace($t)) { $f.NotFound = "日志是空的"; return $f }
    $f.Text = $t; $f.Ok = $true

    $m = [regex]::Match($t, "OTA server in use:\s*(\S+)")
    if ($m.Success) { $f.OtaUrl = $m.Groups[1].Value.Trim(); $f.Line = Get-DollLineFromOtaUrl $f.OtaUrl }

    $m = [regex]::Match($t, "voice pack:\s*(\d+)/(\d+)\s*clips present")
    if ($m.Success) {
        $f.ClipsFound = [int]$m.Groups[1].Value; $f.ClipsTotal = [int]$m.Groups[2].Value
        $f.Clips = ("{0}/{1}" -f $f.ClipsFound, $f.ClipsTotal)
    }
    $m = [regex]::Match($t, "voice pack:\s*(\d+)\s*bgm track")
    if ($m.Success) { $f.Bgm = [int]$m.Groups[1].Value }

    $m = [regex]::Match($t, "CustomWakeWord:\s*Command:\s*(?<w>.*?),\s*Text:\s*(?<tx>.*?),\s*Action:\s*(?<a>[A-Za-z]+)")
    if ($m.Success) {
        $f.HasWakeLine = $true
        $f.Wake = $m.Groups["w"].Value.Trim()
        $f.WakeDisplay = $m.Groups["tx"].Value.Trim()
    }

    $m = [regex]::Match($t, "name:\s*(mn7_[a-z0-9]+)")
    if ($m.Success) {
        $f.ModelName = $m.Groups[1].Value
        if ($f.ModelName -match "_cn$") { $f.ModelLang = "cn" }
        elseif ($f.ModelName -match "_en$") { $f.ModelLang = "en" }
    }

    if ($t -match "Guru Meditation Error") { $f.HasCrash = $true }

    $m = [regex]::Match($t, "Language '([^']*)' multinet not found")
    if ($m.Success) { $f.FallbackLang = $m.Groups[1].Value }
    return $f
}

# 日志里所有"音素化失败"的命令词（去重；一次重启会刷一遍，去重后才是个数）
function Get-DollInvalidCommands {
    param([string]$Text)
    $out = New-Object System.Collections.ArrayList
    if ([string]::IsNullOrWhiteSpace($Text)) { return @() }
    foreach ($m in [regex]::Matches($Text, "invalid command, please check format,\s*([^(\r\n]+)")) {
        $c = $m.Groups[1].Value.Trim()
        if ($c -eq "") { continue }
        if (-not $out.Contains($c)) { [void]$out.Add($c) }
    }
    return @($out)
}

# 固件编译进去的"音素化语言"到底是什么？
#
#  ── 为什么不能拿 name:mn7_xx 当固件语言（2026-09-28 实测纠正）──
#  esp-sr 的 multinet 模型是**随资源包走**的：packs\<角色>-<语言>-assets.bin 里就带着
#  mn7_cn 或 mn7_en（python 扫包可见），日志里的 name:mn7_xx 来自这份包 ——
#  所以它只说明"板上的包是哪种语言"，换包就变，跟固件没关系。
#  固件里编译进去的只是**音素化器**（esp_mn_speech_commands.c）：
#     CONFIG_SR_MN_EN_MULTINET7_QUANT=y -> flite_g2p（英文），invalid 行会带 "(音素)"
#     否则（CN 版）                      -> 字符串当拼音直连，invalid 行不带括号
#  两条可靠证据：
#     A. 命令词全部通过（日志里 0 条 invalid）且 fst 建好了 -> 固件语言 == 包语言
#     B. 有 invalid 行 -> 看括号：带 "(...)" = 英文固件；不带 = 中文固件
#  （另：语言不匹配时会附送 Guru Meditation 崩溃 —— 见 HasCrash）
function Get-DollFirmwareLang {
    param($Facts)
    $res = [pscustomobject]@{
        Lang = ""; How = ""; Invalids = @(); WithPhonemes = $false; FstBuilt = $false; Crash = $false
    }
    if ($null -eq $Facts -or -not $Facts.Ok) { return $res }
    $res.FstBuilt = ($Facts.Text -match "Build fst from commands")
    $res.Crash = [bool]$Facts.HasCrash
    $res.Invalids = @(Get-DollInvalidCommands -Text $Facts.Text)
    $res.WithPhonemes = ($Facts.Text -match "invalid command, please check format,\s*.+\([^)]*\)\.")
    if ($res.Invalids.Count -eq 0) {
        if ($res.FstBuilt -and $Facts.HasWakeLine -and $Facts.ModelLang -ne "") {
            $res.Lang = $Facts.ModelLang
            $res.How = ("命令词全部音素化通过（0 条 invalid）-> 固件语言 == 包语言 {0}" -f $Facts.ModelLang)
        } else {
            $res.How = "日志里没有 fst/invalid 行，推断不出固件语言"
        }
        return $res
    }
    if ($res.WithPhonemes) {
        $res.Lang = "en"
        $res.How = "invalid 行带 (音素) = flite_g2p 分支 -> 固件是英文版（console-en / official-en）"
    } else {
        $res.Lang = "cn"
        $res.How = "invalid 行不带括号 = 拼音直连分支 -> 固件是中文版（console-cn / official-cn）"
    }
    return $res
}

# 固件变体名 -> 唤醒语言（console-cn -> cn / official-en -> en）；认不出来返回空串
function Get-DollVariantLang {
    param([string]$Variant)
    if ([string]::IsNullOrWhiteSpace($Variant)) { return "" }
    $v = $Variant.Trim().ToLower()
    if ($v -match "^(console|official)-(cn|en)$") { return $Matches[2] }
    return ""
}

# 固件变体名 -> 线路（console / official）；认不出来返回空串
function Get-DollVariantLine {
    param([string]$Variant)
    if ([string]::IsNullOrWhiteSpace($Variant)) { return "" }
    $v = $Variant.Trim().ToLower()
    if ($v -match "^(console|official)-(cn|en)$") { return $Matches[1] }
    return ""
}

# .flashed-firmware.txt 读出来（只读，不写；写文件的规矩见 prep-group.ps1）
function Get-DollFlashedState {
    param([string]$Path)
    $s = [pscustomobject]@{ Path = $Path; Exists = $false; Raw = ""; Variant = ""; Lang = ""; Line = ""; Valid = $false }
    if ([string]::IsNullOrWhiteSpace($Path)) { return $s }
    if (-not (Test-Path -LiteralPath $Path)) { return $s }
    $s.Exists = $true
    try { $s.Raw = ([System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)).Trim() } catch { return $s }
    $s.Variant = $s.Raw
    $s.Lang = Get-DollVariantLang $s.Raw
    $s.Line = Get-DollVariantLine $s.Raw
    if ($s.Lang -ne "") { $s.Valid = $true }
    return $s
}

# 日志里有没有"这个唤醒词音素化失败"（固件唤醒语言与包不匹配的铁证）
function Test-DollInvalidWake {
    param([string]$Text, [string]$Wake)
    if ([string]::IsNullOrWhiteSpace($Text) -or [string]::IsNullOrWhiteSpace($Wake)) { return $false }
    return ($Text -match ("invalid command, please check format,\s*" + [regex]::Escape($Wake) + "(?![A-Za-z0-9])"))
}

# ---------------- main（只有被当成脚本跑才执行；点源时不执行）----------------
function Invoke-DollIdentityMain {
    $script:DollRc = 0

    if ($DollFacts) {
        $f = Get-DollBootFacts -Path $DollLog
        if (-not $f.Ok) {
            Write-Output "FACTS_OK=0"
            Write-Output ("ERROR={0}" -f $f.NotFound)
            $script:DollRc = 1
            return
        }
        Write-Output "FACTS_OK=1"
        Write-Output ("OTA={0}" -f $f.OtaUrl)
        Write-Output ("LINE={0}" -f $f.Line)
        Write-Output ("CLIPS={0}" -f $f.Clips)
        Write-Output ("BGM={0}" -f $f.Bgm)
        Write-Output ("PACK_LANG={0}" -f $f.ModelLang)
        Write-Output ("MODEL_NAME={0}" -f $f.ModelName)
        Write-Output ("WAKE={0}" -f $f.Wake)
        Write-Output ("DISPLAY={0}" -f $f.WakeDisplay)
        Write-Output ("FALLBACK_LANG={0}" -f $f.FallbackLang)
        Write-Output ("CRASH={0}" -f $(if ($f.HasCrash) { 1 } else { 0 }))
        $inv = 0
        if (Test-DollInvalidWake -Text $f.Text -Wake $f.Wake) { $inv = 1 }
        Write-Output ("INVALID_OWN_WAKE={0}" -f $inv)
        $fw = Get-DollFirmwareLang -Facts $f
        Write-Output ("FW_LANG={0}" -f $fw.Lang)
        Write-Output ("FW_WHY={0}" -f $fw.How)
        Write-Output ("INVALID_CMDS={0}" -f $fw.Invalids.Count)
        if ($fw.Invalids.Count -gt 0) {
            Write-Output ("INVALID_SAMPLE={0}" -f (($fw.Invalids | Select-Object -First 3) -join " / "))
        }
        $r = Find-DollSlotByWake -Wake $f.Wake -Display $f.WakeDisplay
        if ($null -ne $r.Slot) {
            Write-Output ("SLOT={0}-{1}" -f $r.Slot.Role, $r.Slot.Lang)
            Write-Output ("HOW={0}" -f $r.How)
        } else {
            Write-Output "SLOT="
            Write-Output ("HOW={0}" -f $r.How)
            if ($r.Note) { Write-Output ("NOTE={0}" -f $r.Note) }
        }
        return
    }

    if ($DollList) {
        $slots = @(Get-DollSlots)
        Write-Output ("SLOTS={0}" -f $slots.Count)
        foreach ($s in $slots) {
            Write-Output ("{0}-{1} | display={2} | wake={3} | lang_code={4} | agent={5} | fw={6}" -f `
                $s.Role, $s.Lang, $s.Display, $s.Wake, $s.LangCode, $s.Agent, $s.VariantConsole)
        }
        return
    }

    $slots = @(Get-DollSlots)
    if ($slots.Count -eq 0) {
        Write-Output "OK=0"
        Write-Output ("ERROR=读不到 {0}" -f (Get-DollVoicesPath))
        $script:DollRc = 1
        return
    }
    $hit = @($slots | Where-Object { $_.Role -ceq $DollRole -and $_.Lang -ieq $DollLang })
    if ($hit.Count -eq 0) {
        Write-Output "OK=0"
        Write-Output ("ERROR=voices.json 里没有 {0}/{1}（角色清单：tools\list-roles.ps1）" -f $DollRole, $DollLang)
        $script:DollRc = 1
        return
    }
    $s = $hit[0]
    Write-Output "OK=1"
    Write-Output ("ROLE={0}" -f $s.Role)
    Write-Output ("LANG={0}" -f $s.Lang)
    Write-Output ("DISPLAY={0}" -f $s.Display)
    Write-Output ("WAKE={0}" -f $s.Wake)
    Write-Output ("LANGCODE={0}" -f $s.LangCode)
    Write-Output ("AGENT={0}" -f $s.Agent)
    Write-Output ("VARIANT_CONSOLE={0}" -f $s.VariantConsole)
    Write-Output ("VARIANT_OFFICIAL={0}" -f $s.VariantOfficial)
    Write-Output ("CARD={0}" -f (Format-DollCard $s))
    return
}

# 被当成脚本跑（-File / & 路径）时执行 main；被点源（. 路径）时只提供函数。
# 判断依据：点源时 $MyInvocation.InvocationName 就是 "."。
if ($MyInvocation.InvocationName -ne ".") {
    Invoke-DollIdentityMain
    exit $script:DollRc
}
