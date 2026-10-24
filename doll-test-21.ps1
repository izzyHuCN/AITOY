# ===================================================================
#  135-variant acceptance runner (45 roles x zh/en/es; roles read from voices.json).
#
#     doll-test-21.bat                 interactive menu
#     doll-test-21.bat santa zh        run one variant directly
#
#  For every variant it: flashes that variant's assets pack (about a minute,
#  no firmware rebuild), captures 18 s of boot log, checks the two lines that
#  must appear, shows you what to listen for, and records your verdict in
#     C:\AITOY\christmas-assets\test-results-YYYYMMDD.csv
#  Boot logs are kept in  C:\AITOY\christmas-assets\captures\.
# ===================================================================
param(
    [string]$Role = "",
    [string]$Lang = "",
    # 串口：不写 = 自动识别板子（唯一实现 tools\find-com-port.ps1）；写了就用你给的（显式优先）
    [string]$Port = "",
    [switch]$NoFlash,           # rehearsal mode: skip flashing, still record verdicts
    [string]$AutoVerdict = "",  # O/F/S: skip the interactive prompts (scripted runs)
    [switch]$NoRestore          # do not offer to restore the production pack
)

$ErrorActionPreference = "Continue"

$ROOT     = $PSScriptRoot
$PACKDIR  = "C:\AITOY\doll-voice\packs"
$LOGDIR   = "C:\AITOY\christmas-assets\captures"
$CSVDIR   = "C:\AITOY\christmas-assets"
$FLASH    = Join-Path $ROOT "flash-assets.bat"
$CAPTURE  = Join-Path $ROOT "capture-serial.ps1"

# ---- 串口：-Port 显式优先；不传就自动识别（唯一实现 tools\find-com-port.ps1）----
#  135 套全程要烧包 + 抓日志，认不出就**不猜**：说清怎么办 + 非零退出，别烧错板子。
if ([string]::IsNullOrWhiteSpace($Port)) {
    . (Join-Path $ROOT "tools\find-com-port.ps1")   # 点源：只定义函数，不打印、不退出
    $Port = Find-AitoyComPort
    if (-not $Port) {
        Write-Host ""
        foreach ($l in (Format-AitoyPortHint)) { Write-Host $l }
        Write-Host "       也可以显式指定端口：doll-test-21.bat <角色> <语言> -Port COMx"
        Write-Host "       什么都没烧、没改云端绑定。"
        exit 1
    }
    Write-Host ("  串口：{0}（自动识别；要指定就加 -Port COMx）" -f $Port)
}

# 角色清单从 voices.json 动态读（唯一真源，写法同 regen-all-volc.ps1 / make-checklist.ps1）：
# 45 角色 x 中/英/西 = 135 套，以后加角色不用改本脚本。
# key = voices.json 的角色键，zh = voices.json 的 name.zh
$rolesVoices = [System.IO.File]::ReadAllText((Join-Path (Join-Path $ROOT "doll-voice") "voices.json"), [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$roles = @($rolesVoices.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" } | ForEach-Object {
    $roleCfg = $rolesVoices.$_
    $n = [string]$roleCfg.zh.name
    if (-not $n) { $n = $_ }
    @{ key = $_; zh = $n }
})
$langs = @("zh", "en", "es")
# 选角色时打印的提示（跟着 $roles 走，不用手改）
$roleHint = "  角色（" + (($roles | ForEach-Object { "$($_.key)=$($_.zh)" }) -join " ") + "）"
# 片段顺序与标签。$clipOrder = 首选顺序（固件播放顺序），实际清单**按该套 lines.json 的键动态取**
# （见 Get-TouchKeys）：lines.json 里有、但不在首选表里的键按名字排在后面，加新部位不用改本脚本。
$clipOrder = @("boot", "wake", "nose_1", "nose_long", "hat_1",
               "belly_1", "belly_2", "belly_3", "belly_4", "neck_1",
               "hand_1", "hand_2", "foot_1", "foot_2", "head_1", "head_2")
$clipLabels = @{
    "boot" = "开机"; "wake" = "唤醒应答"; "nose_1" = "摸鼻子"; "nose_long" = "长按鼻子"
    "hat_1" = "摸帽子"; "belly_1" = "摸肚子1"; "belly_2" = "摸肚子2"
    "belly_3" = "摸肚子3"; "belly_4" = "摸肚子4"; "neck_1" = "摸脖子"
    # 预留键（手/脚/头 各 2 条）：**不对应独立触摸引脚**，供硬件选型/后续映射
    "hand_1" = "手1（预留，无独立引脚）"; "hand_2" = "手2（预留，无独立引脚）"
    "foot_1" = "脚1（预留，无独立引脚）"; "foot_2" = "脚2（预留，无独立引脚）"
    "head_1" = "头1（预留，无独立引脚）"; "head_2" = "头2（预留，无独立引脚）"
}

# 该套除 boot/wake 之外要念的片段（台词卡与屏幕提示用），按首选顺序排
function Get-TouchKeys($Lines) {
    $names = @($Lines.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" -and $_ -ne "boot" -and $_ -ne "wake" })
    return @(@($clipOrder | Where-Object { $names -contains $_ }) +
             @($names | Where-Object { $clipOrder -notcontains $_ } | Sort-Object))
}

function Get-ClipLabel([string]$k) {
    if ($clipLabels.ContainsKey($k)) { return $clipLabels[$k] }
    return $k   # 没登记过的键也要打印出来，别静默少一行
}

$voices = [System.IO.File]::ReadAllText((Join-Path (Join-Path $ROOT "doll-voice") "voices.json")) | ConvertFrom-Json

# Fixed three-sentence dialogue script per language, so the 135 runs compare.
# 分两个家族：万圣角色不能拿圣诞台词去测（第 5 项判"口吻像该角色"会失真）。
# 话术与 tools\loadtest\prep-group.ps1 的 $dlg 完全一致，两处别各写一套。
$dialogue = @{
    "christmas" = @{
        "zh" = @("讲一个圣诞故事", "我今年想要一个拼图，你觉得呢？", "你叫什么名字？")
        "en" = @("Tell me a Christmas story.", "I would like a puzzle this year. What do you think?", "What is your name?")
        "es" = @("Cuéntame un cuento de Navidad.", "Este año quiero un rompecabezas. ¿Tú qué crees?", "¿Cómo te llamas?")
    }
    "halloween" = @{
        "zh" = @("讲一个万圣节的故事", "万圣节我想要一个南瓜灯，你觉得呢？", "你叫什么名字？")
        "en" = @("Tell me a Halloween story.", "I would like a jack-o'-lantern this year, what do you think?", "What is your name?")
        "es" = @("Cuéntame un cuento de Halloween.", "Este año quiero una calabaza iluminada, ¿tú qué crees?", "¿Cómo te llamas?")
    }
}
foreach ($d in @($LOGDIR)) { if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d | Out-Null } }

$csvPath = Join-Path $CSVDIR ("test-results-{0}.csv" -f (Get-Date -Format "yyyyMMdd"))
$session = @()

function Get-RoleLabel([string]$key) {
    foreach ($r in $roles) { if ($r.key -eq $key) { return $r.zh } }
    return $key
}

function Read-Verdict([string]$prompt) {
    while ($true) {
        $a = Read-Host ("  " + $prompt + "  [O]通过 / [F]不通过 / [S]跳过")
        if ($a -eq "") { $a = "O" }
        $a = $a.ToUpper()
        if ($a -in @("O", "F", "S")) { return $a }
    }
}

function Invoke-OneVariant([string]$role, [string]$lang, [int]$index, [int]$total) {
    $cfg = $voices.$role.$lang
    # 万圣家族（骷髅怪/万圣幽灵/南瓜怪）走万圣话术，其余 12 个角色走圣诞话术 —— 与 prep-group.ps1 同一判定
    $family = if ($role -in @("pumpkin_pillow", "pumpkin_monster", "skeleton")) { "halloween" } else { "christmas" }
    $dialogueScripts = $dialogue[$family][$lang]
    $pack = Join-Path $PACKDIR ("{0}-{1}-assets.bin" -f $role, $lang)
    $log = Join-Path $LOGDIR ("{0}-{1}.log" -f $role, $lang)

    Write-Host ""
    Write-Host ("=" * 66)
    Write-Host ("  [{0}/{1}]  {2} · {3}   （显示名 {4}）" -f $index, $total, (Get-RoleLabel $role), $lang, $cfg.wake_display)
    Write-Host ("=" * 66)
    Write-Host ("  资源包 : {0}" -f (Split-Path -Leaf $pack))
    Write-Host ("  唤醒词 : {0}" -f $cfg.wake)

    Write-Host ""
    Write-Host "  --- 第 1 步：烧录资源分区（约 1 分钟，不要拔线）---"
    if ($NoFlash) {
        Write-Host "  (演练模式：跳过烧录，只走验收与记录流程)"
    }
    $flashLog = Join-Path $LOGDIR ("flash-{0}-{1}.txt" -f $role, $lang)
    if (-not $NoFlash) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $ROOT "tools\loadtest\prep-group.ps1") -Role $role -Lang $lang -Port $Port *> $flashLog
    }
    $flashCode = $LASTEXITCODE
    $flashText = ""
    if (Test-Path $flashLog) { $flashText = [System.IO.File]::ReadAllText($flashLog) }
    $flashOk = $NoFlash -or ($flashCode -eq 0)
    if (-not $flashOk) {
        $why = "未知"
        if ($flashText -match "没有这个资源包") { $why = "缺资源包" }
        elseif ($flashText -match "等不到串口") { $why = "等不到串口（板子在深睡）" }
        elseif ($flashText -match "写入失败") { $why = "写入失败" }
        Write-Host ("  [跳过] 烧录未完成：{0}（退出码 {1}）" -f $why, $flashCode)
        $script:session += [pscustomobject]@{
            时间 = (Get-Date -Format "HH:mm:ss"); 角色 = $role; 语言 = $lang
            自动_语音包 = "N/A"; 自动_唤醒词 = "N/A"; 唤醒应答 = "S"; 触摸语音 = "S"; 云端对话 = "S"; 音乐IO7 = "S"
            备注 = ("烧录失败: " + $why); 日志 = ""
        }
        return
    }

    Write-Host ""
    Write-Host "  --- 第 2 步：抓 18 秒开机日志并自动核对 ---"
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$CAPTURE" -Port $Port -Seconds 18 -Out "$log" | Out-Null
    $text = ""
    if (Test-Path $log) { $text = [System.IO.File]::ReadAllText($log) }

    # 判据通用化：分子==分母才算 OK。固件按 kClipNames 的条数打印 N/N，
    # 条数从 10 涨到 16 后，旧的 "10/10" 写法会**静默判成"无日志"**（所以不再写死数字）。
    $autoPack = if ($text -match "voice pack:\s*(\d+)/(\d+)\s*clips present") {
                    if ($Matches[1] -eq $Matches[2]) { "OK" } else { "FAIL($($Matches[1])/$($Matches[2]))" }
                }
                elseif ($text -match "voice pack:\s*(\d+)/(\d+)") { "FAIL($($Matches[1])/$($Matches[2]))" }
                else { "无日志" }
    $wakePattern = [regex]::Escape("Command: " + $cfg.wake + ", Text: " + $cfg.wake_display + ", Action: wake")
    # The firmware can only phonemise ONE language: Chinese packs need the
    # Chinese build (build, sdkconfig), English/Spanish packs the English one
    # (build-en, sdkconfig.en). A mismatch shows up as "invalid command".
    $badPattern = [regex]::Escape("invalid command, please check format, " + $cfg.wake)
    $fwMismatch = $text -match $badPattern
    $autoWake = if ($text -match $wakePattern -and -not $fwMismatch) { "OK" }
                elseif ($fwMismatch) { "FAIL(固件语言不匹配)" }
                elseif ($text -match "CustomWakeWord: Command:") { "FAIL(唤醒词不符)" }
                else { "无日志" }
    if ($fwMismatch) {
        Write-Host ""
        if ($lang -eq "zh") {
            Write-Host "  [!] 固件是英文唤醒版，装不下中文唤醒词。先刷中文固件："
            Write-Host "      flash-idf55.bat C:\AITOY\esp-spot\example\xiaozhi_wakeword_up   (或在测试菜单选第 5 项：只烧资源包)"
        } else {
            Write-Host "  [!] 固件是中文唤醒版，装不下英文/西语唤醒词。先刷英文固件："
            Write-Host "      C:\AITOY\build-lang-en.bat flash COMx  (约 1~2 分钟；COMx 不写就自动识别)"
        }
    }

    Write-Host ("  自动核对 1/2：语音包 {0}   唤醒词注册 {1}" -f $autoPack, $autoWake)
    if ($text -match "OTA server in use:\s*(\S+)") { Write-Host ("  当前线路 OTA：{0}" -f $Matches[1]) }

    Write-Host ""
    Write-Host "  --- 第 3~5 步：请你操作 ---"
    $linesPath = Join-Path (Join-Path (Join-Path $ROOT "doll-voice") $role) $lang
    $linesPath = Join-Path $linesPath "lines.json"
    $lines = [System.IO.File]::ReadAllText($linesPath) | ConvertFrom-Json
    # 本套要念的片段 = 本套 lines.json 的键（除 boot/wake，按首选顺序）—— 加新部位自动出现在卡上
    $touchKeys = @(Get-TouchKeys $lines)

    # A UTF-8 card: a GBK console cannot show Spanish accents (n with tilde,
    # inverted question marks) and the operator reads the lines from here.
    $card = New-Object System.Text.StringBuilder
    [void]$card.AppendLine(("验收卡  {0} · {1}   显示名 {2}" -f $role, $lang, $cfg.wake_display))
    [void]$card.AppendLine(("唤醒词（说这个）: {0}" -f $cfg.wake))
    [void]$card.AppendLine("")
    [void]$card.AppendLine("唤醒应答: " + [string]$lines.wake)
    foreach ($k in $touchKeys) {
        [void]$card.AppendLine(("{0}: {1}" -f (Get-ClipLabel $k), [string]$lines.$k))
    }
    [void]$card.AppendLine("")
    [void]$card.AppendLine(("云端对话（{0} 家族话术）:" -f $family))
    foreach ($s in $dialogueScripts) { [void]$card.AppendLine("  " + $s) }
    $cardPath = Join-Path $LOGDIR ("{0}-{1}-card.txt" -f $role, $lang)
    [System.IO.File]::WriteAllText($cardPath, $card.ToString(), (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ("  台词卡（UTF-8，控制台显示不全时看它）: {0}" -f $cardPath)
    Write-Host ("  唤醒：说 「{0}」 → 应先听到 wake：「{1}」" -f $cfg.wake, [string]$lines.wake)
    foreach ($k in $touchKeys) {
        Write-Host ("    {0,-8} → {1}" -f (Get-ClipLabel $k), [string]$lines.$k)
    }
    foreach ($s in $dialogueScripts) { Write-Host ("    对话: " + $s) }
    if ($lang -eq "es") {
        Start-Process notepad.exe $cardPath
        Write-Host "  （西语台词已用记事本打开：控制台会把 ñ ¿ 显示成 ?）"
    }

    Write-Host ""
    if ($AutoVerdict -ne "") {
        $vWake = $AutoVerdict; $vTouch = $AutoVerdict; $vTalk = $AutoVerdict; $vMusic = "-"   # 音乐点只能靠耳朵听，自动模式不猜
        $note = "自动记录（-AutoVerdict $AutoVerdict）"
        Write-Host ("  (自动记录判断: {0})" -f $AutoVerdict)
    } else {
        $vWake = Read-Verdict "唤醒应答（本地 wake 那句话）"
        $vTouch = Read-Verdict "触摸语音（鼻子/帽子/肚子/脖子）"
        $vTalk = Read-Verdict "云端对话（回复语言与人设）"
        $vMusic = Read-Verdict "背景音乐（第 5 触点 IO7，随机不连播、无爆音）"
        $note = Read-Host "  备注（可空）"
    }

    $script:session += [pscustomobject]@{
        时间 = (Get-Date -Format "HH:mm:ss"); 角色 = $role; 语言 = $lang
        自动_语音包 = $autoPack; 自动_唤醒词 = $autoWake
        唤醒应答 = $vWake; 触摸语音 = $vTouch; 云端对话 = $vTalk; 音乐IO7 = $vMusic
        备注 = $note; 日志 = (Split-Path -Leaf $log)
    }
}

function Save-Results {
    if ($script:session.Count -eq 0) { return }
    $header = "时间,角色,语言,自动_语音包,自动_唤醒词,唤醒应答,触摸语音,云端对话,音乐(IO7),备注,日志"
    $rows = @($header)
    foreach ($s in $script:session) {
        $rows += ("{0},{1},{2},{3},{4},{5},{6},{7},{8},{9},{10}" -f `
            $s.时间, $s.角色, $s.语言, $s.自动_语音包, $s.自动_唤醒词, `
            $s.唤醒应答, $s.触摸语音, $s.云端对话, $s.音乐IO7, ($s.备注 -replace ",", "，"), $s.日志)
    }
    [System.IO.File]::WriteAllLines($csvPath, $rows, (New-Object System.Text.UTF8Encoding($true)))
    Write-Host ("  结果已写入: {0}" -f $csvPath)
}

function Restore-Production {
    if ($NoRestore) { Write-Host "  (跳过恢复)"; return }
    # 2026-09-28：默认从「回车=刷回生产包」改成「回车=不刷回」——
    # 验收跑完就停在最后那套测试包上，误回车不会再把板子刷掉（要刷回必须显式输 Y）。
    # 注意：Read-Host 在"输入已到结尾"（重定向/管道跑）时返回 $null —— 这里只做 -eq 比较（PS 的
    # -eq 本身不区分大小写，$null -eq "Y" 也是 False），不要调 $ans.Trim() 这类方法，否则会抛空引用。
    $ans = Read-Host "  要刷回生产固件请输入 Y（直接回车 = 不刷回）"
    if ($ans -eq "Y") {
        & cmd /c "`"$FLASH`" santa zh $Port"
        Write-Host "  已恢复 santa/zh"
    } else {
        Write-Host "  没刷回：板子上还是刚才那套测试包（要刷回就重跑并在此输 Y）"
    }
}

# ---------------------------------------------------------------- main
if ($Role -ne "" -and $Lang -ne "") {
    # 角色/语言打错就说人话 + exit 1：以前会带着空配置一路跑到烧包那步才炸，
    # 报的又是满屏 "所在位置 / CategoryInfo"。唯一真源同样是 doll-voice\voices.json。
    $allRoles = @($voices.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" })
    if ($allRoles -notcontains $Role) {
        Write-Host ""
        Write-Host "============================================================"
        Write-Host ("  [失败] 未知角色：{0}" -f $Role)
        for ($i = 0; $i -lt $allRoles.Count; $i += 4) {
            $chunk = @($allRoles[$i..([Math]::Min($i + 3, $allRoles.Count - 1))]) -join ", "
            if ($i -eq 0) { Write-Host ("  可选角色：" + $chunk) }
            else          { Write-Host ("            " + $chunk) }   # 12 空格对齐到"可选角色："之后
        }
        Write-Host "  提示：角色名是括号外的英文词（如 beard = 圣诞胡须），不确定先跑 tools\list-roles.ps1"
        Write-Host "  没烧资源包、没写结果文件 —— 把角色名改对后重跑即可。"
        Write-Host "============================================================"
        exit 1
    }
    if ($Lang -notin $langs) {
        Write-Host ""
        Write-Host "============================================================"
        Write-Host ("  [失败] 未知语言：{0}" -f $Lang)
        Write-Host "  语言只能是 zh（中文）/ en（英文）/ es（西语）"
        Write-Host "  没烧资源包、没写结果文件 —— 改对后重跑即可。"
        Write-Host "============================================================"
        exit 1
    }
    Invoke-OneVariant $Role $Lang 1 1
    Save-Results
    Restore-Production
    exit 0
}

while ($true) {
    Clear-Host
    Write-Host "============================================================"
    Write-Host "  ESP-Spot  135 套角色/语言交付验收（45 角色 × 中/英/西）"
    Write-Host "  板子串口 $Port（自动识别；菜单外可传 -Port COMx 指定）；每套约 1~3 分钟（含烧录与操作）"
    Write-Host "============================================================"
    Write-Host ("   1. 全套 {0} 套（{1} 角色 × 中/英/西）" -f ($roles.Count * $langs.Count), $roles.Count)
    Write-Host ("   2. 按语言：中文 {0} 套" -f $roles.Count)
    Write-Host ("   3. 按语言：英文 {0} 套" -f $roles.Count)
    Write-Host ("   4. 按语言：西语 {0} 套" -f $roles.Count)
    Write-Host "   5. 按角色（选一个角色，测它的 3 种语言）"
    Write-Host "   6. 单套（指定角色+语言）"
    Write-Host "   7. 快速 3 套（圣诞老人 中/英/西）"
    Write-Host "   0. 退出"
    Write-Host "------------------------------------------------------------"
    $choice = Read-Host "请输入数字后回车"

    $list = @()
    switch ($choice) {
        "1" { foreach ($r in $roles) { foreach ($l in $langs) { $list += , @($r.key, $l) } } }
        "2" { foreach ($r in $roles) { $list += , @($r.key, "zh") } }
        "3" { foreach ($r in $roles) { $list += , @($r.key, "en") } }
        "4" { foreach ($r in $roles) { $list += , @($r.key, "es") } }
        "5" {
            $rk = Read-Host $roleHint
            if ($rk -notin ($roles | ForEach-Object { $_.key })) {
                Write-Host ("  [提示] 没有这个角色：{0}  —— 输括号外的英文词（例如 beard = 圣诞胡须）" -f $rk)
                Start-Sleep -Seconds 2
                continue
            }
            foreach ($l in $langs) { $list += , @($rk, $l) }
        }
        "6" {
            $rk = Read-Host $roleHint
            if ($rk -notin ($roles | ForEach-Object { $_.key })) {
                Write-Host ("  [提示] 没有这个角色：{0}  —— 输括号外的英文词（例如 beard = 圣诞胡须）" -f $rk)
                Start-Sleep -Seconds 2
                continue
            }
            $lk = Read-Host "  语言（zh/en/es）"
            if ($lk -notin $langs) {
                Write-Host ("  [提示] 语言只能是 zh / en / es，不是「{0}」" -f $lk)
                Start-Sleep -Seconds 2
                continue
            }
            $list += , @($rk, $lk)
        }
        "7" { foreach ($l in $langs) { $list += , @("santa", $l) } }
        "0" { Save-Results; Restore-Production; exit 0 }
        default { continue }
    }

    $i = 0
    foreach ($item in $list) {
        $i++
        Invoke-OneVariant $item[0] $item[1] $i ($list.Count)
        $again = Read-Host "  [回车] 下一套 / [R] 重测本套 / [Q] 结束本次"
        if ($again.ToUpper() -eq "R") { Invoke-OneVariant $item[0] $item[1] $i ($list.Count) }
        if ($again.ToUpper() -eq "Q") { break }
    }

    Save-Results
    $ok = ($session | Where-Object { $_.唤醒应答 -eq "O" -and $_.触摸语音 -eq "O" }).Count
    Write-Host ""
    Write-Host ("  本次已测 {0} 套，其中唤醒+触摸通过 {1} 套。结果文件：{2}" -f $session.Count, $ok, $csvPath)
    Restore-Production
    Read-Host "  按回车回到菜单"
}
