# 2026-10-09: latest-request replaces playback blocking and cross-pad burst blocking by user request.
# ===================================================================
#  产品档对账（一款产品一块板）：tools\touch-profiles.txt 是唯一真源，本脚本保证
#  "产品档表 <-> 生成器 build-test-profile.bat <-> 引用的档位 tag <-> 角色 slug"
#  四个地方说的是同一件事，任一处不一致就报错。
#
#      powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\check-profiles.ps1
#
#  为什么要有这一支：产品档是"这一款产品这块板四个触点答哪几条 clip"的唯一法律来源，
#  而它被四处消费（生成器写 sdkconfig / 固件开机日志 / 烧录时装资源包绑角色 / 第 16 项
#  验收）。任何一处偷偷抄了一份表、或者 slug 拼错一个字母，就会出现"烧好的小熊其实
#  答的是圣诞老人的词"这种事故 —— 本脚本就是那道"漏了会响"的闸。
#
#  它查什么（全部只读：不编译、不烧录、不碰串口、不写任何文件）：
#    1) 真源表格本身：表头在、每行 9~13 列（第 10 列 = bgm 可省缺省 on、
#       第 11 列 = filter 可省缺省 off、第 12 列 = led 可省缺省 11x1、
#       第 13 列 = sleep 可省缺省「不写」）、
#       产品 tag 不重复且只含 [A-Za-z0-9_]、
#       四个引脚取值都在枚举里、语言是 zh/en/es 之一、至少有一个引脚不是 default、
#       bgm 只能是 on（缺省）/off/hold、filter 只能是 on/off、
#       led 只能是 <GPIO>x<颗数>（GPIO 0~48、颗数 1~16）、
#       sleep 只能是 <秒数>（5~3600）或 off
#    2) 档位 tag 真的在 tools\touch-levels.txt 里，且那一档的 sdkconfig 文件在
#    3) 角色 slug 真的在 doll-voice\voices.json 里，且该角色有这一档语言
#    4) 生成器与真源一致：用 AITOY_PROFILE_PROBE=1 跑一遍 build-test-profile.bat
#       （那条路只解析、不编译、不写任何文件），把它算出来的角色/语言/档位/
#       四个引脚数值/真实映射串/第 5 个 pad 的 bgm/触摸过滤的 filter/灯环的 led/深睡的 sleep，
#       与本脚本**自己按真源算的**逐项比对
#       （bgm 与 filter 那两列生成器改用 PowerShell 读：cmd 的 for /f 在 936 代码页下
#        会被中文备注的尾字节把 | 分隔符吃掉 —— 实测；所以这条对账更不能省）
#    5) 生成器引用的是同一份真源（touch-profiles.txt + touch-levels.txt），
#       而且它那条 flash 路守住了三条底线：绝不 erase-flash、烧前先认板子 MAC、
#       受保护的那块 d0:cf:13:31:64:4c 要拒绝（菜单第 15 项就是
#       build-test-profile.bat <产品tag> flash <COMx>；本脚本只读脚本文本，不烧）
#    6) 生成过的 sdkconfig.console-<tag>（在的话）里四个 CONFIG_ESP_SPOT_PAD_IOxx_FUNC
#       与真源一致、没有把老的 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING 打开，
#       音乐点与 bgm 列一致（off 必须是 =0；on/hold 必须是一个正数通道；hold 还要有
#       CONFIG_ESP_SPOT_BGM_HOLD_MS=1000），
#       触摸过滤与 filter 列一致（on = CONFIG_ESP_SPOT_TOUCH_FILTER=y +
#       CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE=3 都在；off = 开关那行不许出现）、
#       灯环与 led 列一致（非空 = CONFIG_ESP_SPOT_LED_GPIO/_COUNT 写着那对数；
#       缺省 = 不许被改成别的数）、
#       深睡与 sleep 列一致（非空 = CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT = off->0 / <n>->n；
#       缺省 = 不查）
#    7) 已编出来的 build-<tag>\xiaozhi.bin（在的话）里 grep 得到真实映射串、
#       该档位的阈值串、sens level，以及音乐点的开机串（bgm=IO<n> / bgm=none ...；
#       bgm=hold 另加 ", bgm=hold1s" —— 非 hold 的档不许有它）；
#       filter=on 还要有整行 "touch filter: on (blank 300ms, debounce 3, cooldown
#       500ms, latest-request)"（并单独查一次 ", latest-request"—— 第 4 层
#       播放期屏蔽的证据，防它被静默摘掉），filter=off 反过来不许有这半行
#       （一行过滤代码都不许编进去）
#       led 非空还要有 ", led=IO<n> x<n>"（缺省反过来不许有 ", led=IO"）；
#       sleep 非空时查 "Deep sleep disabled (...=0) - test build" 那行的有无
#       （写 <n> 不许有，off 必须有）
#       （bin 不在 = SKIP，没编过就没有可验的）
#    8) 固件真源 main\boards\esp-spot\config.h 与真源四列（io3/io9/io13/io14）逐档一致：
#       config.h 里只有一张 DOLL_PAD_TABLE（4 行，按 IO 号，每行读同号引脚的
#       DOLL_PAD_IOxx_ID），而每行装哪个功能在编译期由该产品 sdkconfig 的
#       CONFIG_ESP_SPOT_PAD_IOxx_FUNC 折出来（0 = 该引脚的默认，见 DOLL_PAD_IOxx_DEFAULT；
#       IO13/IO14 在老开关 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING=y 下折成 hand/foot）。
#       本项先量出 config.h 的 id<->名字枚举、默认折法与引脚表接线，再把每个档的 FUNC
#       取值折成名字，与表里那四列的字符串逐档比；sdkconfig 不在 = SKIP。
#
#  退出码：0 = 全一致；1 = 有不一致（明细见输出）；2 = 真源文件缺失/读不到
# ===================================================================
param([string]$Root = "C:\AITOY", [switch]$SourceOnly)

$ErrorActionPreference = "Continue"
$bad = 0
function Ok  ([string]$m) { Write-Host ("  [OK]   " + $m) }
function Bad ([string]$m) { Write-Host ("  [FAIL] " + $m); $script:bad++ }
function Skip([string]$m) { Write-Host ("  [skip] " + $m) }

$profPath   = Join-Path $Root "tools\touch-profiles.txt"
$levelsPath = Join-Path $Root "tools\touch-levels.txt"
$genPath    = Join-Path $Root "build-test-profile.bat"
$voicesPath = Join-Path $Root "doll-voice\voices.json"
$XZ         = Join-Path $Root "esp-spot\example\xiaozhi_wakeword_up"

if (-not (Test-Path -LiteralPath $profPath)) {
    Write-Host ("[失败] 产品档真源不在：" + $profPath)
    exit 2
}

# ---- 引脚功能枚举（与 main\Kconfig.projbuild + config.h 的 DOLL_PAD_FN_* 一一对应）
#      名称 -> @{ 数值 = CONFIG_ESP_SPOT_PAD_IOxx_FUNC 的取值; 条数 = 轮播条数 }
#      nose 的 2 = 短按 nose_1.ogg + 长按 nose_long.ogg（不轮播，日志里仍写 2）
$fnNum  = @{ default = 0; hand = 1; foot = 2; belly = 3; head = 4; nose = 5; hat = 6; neck = 7; off = 8 }
$fnCnt  = @{ default = -1; hand = 2; foot = 2; belly = 4; head = 2; nose = 2; hat = 1; neck = 1; off = 0 }
# default 是"按引脚"折的（= 该引脚今天在生产映射里的功能），与 config.h 的
# DOLL_PAD_IOxx_DEFAULT 逐字对应：IO3 nose / IO9 hat / IO13 belly / IO14 neck。
$pinDefault = @{ "3" = "nose"; "9" = "hat"; "13" = "belly"; "14" = "neck" }

function Resolve-Pin([string]$io, [string]$value) {
    # 返回 @{ Num; Name; Cnt }，取值不认识返回 $null
    $v = $value.ToLower()
    if (-not $fnNum.ContainsKey($v)) { return $null }
    if ($v -eq "default") {
        $name = $pinDefault[$io]
        if (-not $name) { return $null }
        return @{ Num = $fnNum["default"]; Name = $name; Cnt = $fnCnt[$name] }
    }
    return @{ Num = $fnNum[$v]; Name = $v; Cnt = $fnCnt[$v] }
}

function Get-ProfileMap($r) {
    # 与生成器/固件同一句格式：touch pads ready (profile): IO3=x(n) IO9=x(n) ...
    return ("touch pads ready (profile): IO3={0}({1}) IO9={2}({3}) IO13={4}({5}) IO14={6}({7})" -f `
        $r.Io3.Name, $r.Io3.Cnt, $r.Io9.Name, $r.Io9.Cnt, $r.Io13.Name, $r.Io13.Cnt, $r.Io14.Name, $r.Io14.Cnt)
}

# ---- 1) 读真源 -------------------------------------------------------
$rows = New-Object System.Collections.ArrayList
$lineNo = 0
$sawHeader = $false
foreach ($ln in [System.IO.File]::ReadAllLines($profPath)) {
    $lineNo++
    $l = $ln.Trim()
    if ($l -eq "" -or $l.StartsWith("#")) { continue }
    $f = $l -split "\|"
    if ($f[0].Trim() -eq "product_tag") { $sawHeader = $true; continue }   # 表头行
    if ($f.Count -lt 9 -or $f.Count -gt 13) {
        Bad ("产品档表第 $lineNo 行字段数不是 9~13（实际 $($f.Count)）：「$l」")
        continue
    }
    $tag = $f[0].Trim()
    if ($tag -notmatch '^[A-Za-z0-9_]+$') { Bad ("产品档 tag「$tag」不合法：只许 A-Za-z0-9_（要进文件名与 sdkconfig 名）"); continue }
    # 第 10 列 bgm（可省，缺省 on）：on = 音乐点（第 5 个 pad）照旧（点一下就放）；
    # off = 关掉它；hold = 音乐点长按 1 秒才放（生成器写 CONFIG_ESP_SPOT_BGM_HOLD_MS=1000）。
    $bgm = "on"
    if ($f.Count -ge 10 -and $f[9].Trim() -ne "") { $bgm = $f[9].Trim() }
    # 第 11 列 filter（可省，缺省 off）：on = 编四层触摸过滤；off = 一行过滤代码都不编。
    $filter = "off"
    if ($f.Count -ge 11 -and $f[10].Trim() -ne "") { $filter = $f[10].Trim() }
    # 第 12 列 led（可省，缺省 = 11x1 板载单颗）：状态灯/灯环的数据脚与颗数，
    # 格式 <GPIO>x<颗数>（如 45x12 = IO45 上挂 12 颗 WS2812 环）。缺省 = 生成器不写
    # CONFIG（Kconfig 默认 11/1，与加这一列之前逐字节一样）。
    $led = ""
    if ($f.Count -ge 12 -and $f[11].Trim() -ne "") { $led = $f[11].Trim() }
    # 第 13 列 sleep（可省，缺省 = 不写）：待机 <秒数> 没动作进深睡；off = 显式 0（不睡）。
    $sleep = ""
    if ($f.Count -ge 13 -and $f[12].Trim() -ne "") { $sleep = $f[12].Trim() }
    $r = [pscustomobject]@{
        Tag = $tag; Role = $f[1].Trim(); Lang = $f[2].Trim(); Level = $f[3].Trim()
        Io3 = $null; Io9 = $null; Io13 = $null; Io14 = $null
        Raw3 = $f[4].Trim(); Raw9 = $f[5].Trim(); Raw13 = $f[6].Trim(); Raw14 = $f[7].Trim()
        Remark = $f[8].Trim(); Bgm = $bgm; Filter = $filter; Led = $led; Sleep = $sleep
    }
    [void]$rows.Add($r)
}
if (-not $sawHeader) { Bad "产品档表里没有表头行（product_tag|role_slug|lang|level_tag|io3|io9|io13|io14|remark）" }
if ($rows.Count -eq 0) { Bad "产品档表里一行产品都没有"; exit 1 }

$dup = @($rows | Group-Object Tag | Where-Object { $_.Count -gt 1 })
if ($dup.Count -gt 0) { Bad ("产品档 tag 重复：" + (($dup | ForEach-Object { $_.Name }) -join ",")) }
else { Ok ("真源：$($rows.Count) 个产品档，tag 不重复") }

# 四个引脚取值
foreach ($r in $rows) {
    $r.Io3  = Resolve-Pin "3"  $r.Raw3
    $r.Io9  = Resolve-Pin "9"  $r.Raw9
    $r.Io13 = Resolve-Pin "13" $r.Raw13
    $r.Io14 = Resolve-Pin "14" $r.Raw14
    $badPins = @()
    foreach ($p in @(@("IO3", $r.Raw3, $r.Io3), @("IO9", $r.Raw9, $r.Io9), @("IO13", $r.Raw13, $r.Io13), @("IO14", $r.Raw14, $r.Io14))) {
        if ($null -eq $p[2]) { $badPins += ("{0}=「{1}」" -f $p[0], $p[1]) }
    }
    if ($badPins.Count -gt 0) {
        Bad ("产品档 $($r.Tag)：引脚取值不在枚举里（" + ($badPins -join " ") + "）—— 只能是 default/hand/foot/belly/head/nose/hat/neck/off")
        continue
    }
    $allDefault = ($r.Io3.Num -eq 0 -and $r.Io9.Num -eq 0 -and $r.Io13.Num -eq 0 -and $r.Io14.Num -eq 0)
    if ($allDefault) { Bad ("产品档 $($r.Tag)：四个引脚全是 default = 今天的生产映射，那不是产品档（开机日志也不会走 (profile) 那条）—— 至少一个引脚要显式指定") }
    if ($r.Lang -notin @("zh", "en", "es")) { Bad ("产品档 $($r.Tag)：语言「$($r.Lang)」不在 zh/en/es 里") }
    if ($r.Bgm -notin @("on", "off", "hold")) { Bad ("产品档 $($r.Tag)：第 10 列 bgm「$($r.Bgm)」不合法 —— 只能是 on（缺省，音乐点照旧）/ off（关掉音乐点）/ hold（长按 1 秒才放）") }
    if ($r.Filter -notin @("on", "off")) { Bad ("产品档 $($r.Tag)：第 11 列 filter「$($r.Filter)」不合法 —— 只能是 on（编四层触摸过滤）/ off（缺省，一行过滤代码都不编）") }
    # 第 12 列 led（可省，缺省 = 11x1 板载单颗）：<GPIO>x<颗数>，如 45x12。
    if ($r.Led -ne "") {
        if ($r.Led -notmatch '^[0-9]{1,2}x[0-9]{1,2}$') {
            Bad ("产品档 $($r.Tag)：第 12 列 led「$($r.Led)」格式不对 —— 要 <GPIO>x<颗数>，如 45x12（IO45 上挂 12 颗环）")
            continue
        }
        $lg = [int](($r.Led -split "x")[0]); $lc = [int](($r.Led -split "x")[1])
        if ($lg -lt 0 -or $lg -gt 48 -or $lc -lt 1 -or $lc -gt 16) {
            Bad ("产品档 $($r.Tag)：第 12 列 led「$($r.Led)」超范围 —— GPIO 0~48、颗数 1~16")
            continue
        }
    }
    # 第 13 列 sleep（可省）：<秒数> 5~3600 或 off（显式 0 = 不睡）。
    if ($r.Sleep -ne "") {
        if ($r.Sleep -notmatch '^(off|[0-9]{1,4})$') {
            Bad ("产品档 $($r.Tag)：第 13 列 sleep「$($r.Sleep)」格式不对 —— 要 <秒数>（5~3600，如 120）或 off（= 0 不睡）")
            continue
        }
        if ($r.Sleep -ne "off") {
            $sv = [int]$r.Sleep
            if ($sv -lt 5 -or $sv -gt 3600) {
                Bad ("产品档 $($r.Tag)：第 13 列 sleep「$($r.Sleep)」超范围 —— 5~3600 秒")
                continue
            }
        }
    }
}

# ---- 2) 引用的档位 tag 必须真的存在（真值在那一档的 sdkconfig 里）----
$levels = @{}
if (-not (Test-Path -LiteralPath $levelsPath)) {
    Bad ("档位真源不在：" + $levelsPath)
} else {
    foreach ($ln in [System.IO.File]::ReadAllLines($levelsPath)) {
        $l = $ln.Trim()
        if ($l -eq "" -or $l.StartsWith("#")) { continue }
        $f = $l -split "\|"
        if ($f.Count -ne 8) { continue }
        if ($f[0].Trim() -eq "menuid") { continue }
        $levels[$f[1].Trim()] = [pscustomobject]@{
            Menuid = $f[0].Trim(); Tag = $f[1].Trim(); Thresh = $f[2].Trim()
            Text = $f[3].Trim(); Sens = $f[4].Trim(); Builddir = $f[5].Trim()
            Sdkconf = $f[6].Trim(); Title = $f[7].Trim()
        }
    }
    Ok ("档位真源：$($levels.Count) 档（tools\touch-levels.txt）")
}
foreach ($r in $rows) {
    $lv = $levels[$r.Level]
    if (-not $lv) { Bad ("产品档 $($r.Tag)：档位 tag「$($r.Level)」在 tools\touch-levels.txt 里找不到"); continue }
    $sp = Join-Path $XZ $lv.Sdkconf
    if (-not (Test-Path -LiteralPath $sp)) { Bad ("产品档 $($r.Tag)：档位 $($r.Level) 的 sdkconfig 不在：$sp") }
    else { Ok ("产品档 $($r.Tag)：档位 $($r.Level) 存在（阈值 $($lv.Thresh) / sens level $($lv.Sens) / sdkconfig $($lv.Sdkconf)）") }
}

# ---- 3) 角色 slug / 语言必须在 voices.json 里 -------------------------
if (-not (Test-Path -LiteralPath $voicesPath)) {
    Bad ("角色真源不在：" + $voicesPath)
} else {
    $vj = Get-Content -LiteralPath $voicesPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $roleCount = 0
    foreach ($p in $vj.PSObject.Properties) { if ($p.Name -notlike "_*") { $roleCount++ } }
    Ok ("角色真源：doll-voice\voices.json 里 $roleCount 个角色")
    foreach ($r in $rows) {
        $role = $vj.PSObject.Properties[$r.Role]
        if ($null -eq $role) {
            Bad ("产品档 $($r.Tag)：角色 slug「$($r.Role)」不在 doll-voice\voices.json 里（烧资源包/绑智能体会找不到它）")
            continue
        }
        $langs = @($role.Value.PSObject.Properties | ForEach-Object { $_.Name })
        if ($langs -notcontains $r.Lang) {
            Bad ("产品档 $($r.Tag)：角色 $($r.Role) 没有「$($r.Lang)」这一档语言（它有：" + ($langs -join "/") + "）")
        } else {
            $nm = $role.Value.$($r.Lang).name
            Ok ("产品档 $($r.Tag)：角色 $($r.Role) / 语言 $($r.Lang) 存在（$nm）")
        }
    }
}

# ---- 4) 生成器与真源一致（探针：只解析、不编译、不写文件）------------
if (-not (Test-Path -LiteralPath $genPath)) {
    Bad ("生成器不在：" + $genPath)
} else {
    $genTxt = [System.IO.File]::ReadAllText($genPath, [System.Text.Encoding]::GetEncoding(936))
    if ($genTxt -match "touch-profiles\.txt") { Ok "生成器读的是同一份产品档真源（tools\touch-profiles.txt）" }
    else { Bad "生成器没引用 tools\touch-profiles.txt —— 它自己抄了一份产品档表？" }
    if ($genTxt -match "touch-levels\.txt") { Ok "生成器读的是同一份档位真源（tools\touch-levels.txt）" }
    else { Bad "生成器没引用 tools\touch-levels.txt —— 阈值/摇晃/音量的真值必须在档位表里" }
    # 烧录那一条只看**真命令行**（REM 注释里会提到"本脚本不烧录/没有 esptool"，
    # 那种句子不能算 —— 否则这条检查永远红）。
    # 生成器**可以**带 flash 这条路（菜单第 15 项跑的就是 build-test-profile.bat
    # <产品tag> flash <COMx>），但它必须守住三条底线，本脚本就查这三条：
    #   a) 绝不 erase-flash：只覆盖 app 分区，设备里的配网与 NVS 原样留着
    #      （"不 erase-flash"这种**否定句**写在 echo 里是给人看的，不算 —— 只有
    #        idf.py/esptool 真的带 erase-flash、或整行就是 erase-flash 才算）
    #   b) 烧之前先认板子 MAC（tools\find-board-mac.ps1），受保护的那块
    #      d0:cf:13:31:64:4c 要拒绝（AITOY_ALLOW_PROTECTED=1 才放行）
    #   c) 认不出板子 MAC / 认不到串口就别烧（绝不猜是哪一块、绝不猜口）
    # 检查可执行代码；注释和 echo 的说明文字不算烧录命令。
    $genCmdLines = @(($genTxt -split "\r?\n") | Where-Object { $_ -notmatch '^\s*(REM\b|::|@?echo\b)' })
    $genCmd = $genCmdLines -join "`n"
    $hasSafeFlash = $genCmd -match '(?im)^\s*powershell[^\r\n]*-File\s+"[^"\r\n]*flash-app-safe\.ps1"[^\r\n]*-Port\s+[^\r\n]+-App\s+'
    $hasIdfFlash = $genCmd -match '(?im)idf\.py[^\r\n]*\bflash\b'
    $erases = ($genCmd -match "(?m)(idf\.py|esptool)[^\r\n]*\berase[-_]flash\b") -or ($genCmd -match "(?m)^\s*erase[-_]flash\b")
    $helperPath = Join-Path $Root "tools\flash-app-safe.ps1"
    $helperCmd = ""
    if (Test-Path -LiteralPath $helperPath) {
        $helperText = [IO.File]::ReadAllText($helperPath)
        $helperCmd = @(($helperText -split "\r?\n") | Where-Object { $_ -notmatch '^\s*#' }) -join "`n"
    }
    $helperErases = $helperCmd -match '\berase[-_]flash\b'
    $hasMacGate = ($helperCmd -match "d0:cf:13:31:64:4c") -and
                  ($helperCmd -match "read_mac") -and
                  ($helperCmd -match 'if\s*\(-not\s+\$match\.Success\)\s*\{\s*throw') -and
                  ($helperCmd -match 'if\s*\(\$protected\s+-and\s+\$env:AITOY_ALLOW_PROTECTED\s+-ne\s+''1''\)\s*\{\s*throw')
    $hasAppOnly = ($helperCmd -match "flash-app-safe-layout\.py") -and
                  ($helperCmd -match 'Invoke-Esp @\(''read_flash'',\$offset') -and
                  ($helperCmd -match 'Invoke-Esp @\(''write_flash'',\$offset,\$App\)') -and
                  ($helperCmd -match 'Invoke-Esp @\(''verify_flash'',\$offset,\$App\)')
    if ($erases -or $helperErases) { Bad "生成器/helper 中有 erase-flash 命令，拒绝" }
    elseif ($hasIdfFlash) { Bad "生成器仍执行 idf.py flash，会覆盖资源或 OTA 状态，必须走 flash-app-safe.ps1" }
    elseif (-not $hasSafeFlash) { Bad "生成器未调用 flash-app-safe.ps1 -Port ... -App ..." }
    elseif (-not $hasMacGate) { Bad "安全 helper 缺真实 MAC 读取失败拒绝或受保护 MAC 拒绝闸" }
    elseif (-not $hasAppOnly) { Bad "安全 helper 缺活动应用布局判断、原应用备份、写入或校验" }
    else { Ok "生成器：使用安全应用烧录 helper；真实 MAC 保护、活动应用备份写入校验齐全，无 idf.py flash/擦除命令" }

    foreach ($r in $rows) {
        $env:AITOY_PROFILE_PROBE = "1"
        $probe = @()
        try { $probe = @(& cmd.exe /c "`"$genPath`" $($r.Tag)" 2>&1) }
        finally { Remove-Item Env:\AITOY_PROFILE_PROBE -ErrorAction SilentlyContinue }
        $kv = @{}
        foreach ($p in $probe) {
            $s = [string]$p
            $i = $s.IndexOf("=")
            if ($i -gt 0) { $kv[$s.Substring(0, $i).Trim()] = $s.Substring($i + 1).Trim() }
        }
        if (-not $kv.ContainsKey("MAP")) {
            Bad ("产品档 $($r.Tag)：生成器探针没给出结果（$($probe.Count) 行输出）—— 生成器跑不起来或解析失败")
            foreach ($p in $probe) { Write-Host ("         | " + [string]$p) }
            continue
        }
        $lv = $levels[$r.Level]
        $wantNum = "$($r.Io3.Num),$($r.Io9.Num),$($r.Io13.Num),$($r.Io14.Num)"
        $wantMap = Get-ProfileMap $r
        $checks = @(
            @("ROLE",     $r.Role,                          "角色 slug"),
            @("LANG",     $r.Lang,                          "语言"),
            @("LTAG",     $r.Level,                         "档位 tag"),
            @("LSDKCONF", $(if ($lv) { $lv.Sdkconf } else { "" }), "档位的 sdkconfig"),
            @("NUM",      $wantNum,                         "四个引脚的 Kconfig 取值"),
            @("MAP",      $wantMap,                         "真实映射串"),
            @("BGM",      $r.Bgm,                           "第 5 个 pad（音乐点）的 bgm 列"),
            @("BGMHOLD",  $(if ($r.Bgm -eq "hold") { "1000" } else { "" }), "音乐点长按毫秒数（hold 档 = 1000，别的档为空）"),
            @("FILTER",   $r.Filter,                        "第 11 列 filter（触摸过滤）"),
            @("LED",      $r.Led,                           "第 12 列 led（状态灯/灯环：<GPIO>x<颗数>，缺省为空 = 11x1）"),
            @("SLEEP",    $r.Sleep,                         "第 13 列 sleep（深睡秒数 / off；缺省为空 = 继承档位值）")
        )
        $thisBad = 0
        foreach ($c in $checks) {
            $got = $kv[$c[0]]
            if ($null -eq $got) { $got = "" }
            if ($got -ne $c[1]) {
                Bad ("产品档 $($r.Tag)：生成器解析出的 $($c[2])（$($c[0])）=「$got」，真源要「$($c[1])」")
                $thisBad++
            }
        }
        if ($thisBad -eq 0 -and $lv) {
            Ok ("产品档 $($r.Tag)：生成器解析与真源一致（$($r.Role)/$($r.Lang)/$($r.Level) 引脚 $wantNum / bgm $($r.Bgm)）")
            if ($kv["LTHRESH"] -ne $lv.Thresh -or $kv["LTEXT"] -ne $lv.Text -or $kv["LSENS"] -ne $lv.Sens) {
                Bad ("产品档 $($r.Tag)：生成器报的档位数值（$($kv["LTHRESH"])/$($kv["LTEXT"])/$($kv["LSENS"])）与档案位表（$($lv.Thresh)/$($lv.Text)/$($lv.Sens)）不一致")
            }
        }
    }
}

# ---- 5) 生成过的 sdkconfig / 编出来的 bin（不在就 skip）---------------
foreach ($r in $rows) {
    $lv = $levels[$r.Level]
    if (-not $lv) { continue }
    # 第 12 列 led（<GPIO>x<颗数>）：下面 section 5/6 都用它
    $lxp = @()
    if ($r.Led -ne "") { $lxp = $r.Led -split "x" }
    $dst = Join-Path $XZ ("sdkconfig.console-" + $r.Tag)
    if (-not (Test-Path -LiteralPath $dst)) {
        Skip ("产品档 $($r.Tag)：$dst 还没生成过（先跑 build-test-profile.bat $($r.Tag)）")
    } else {
        $txt = [System.IO.File]::ReadAllText($dst)
        $pinOk = $true
        foreach ($p in @(@("IO3", $r.Io3.Num), @("IO9", $r.Io9.Num), @("IO13", $r.Io13.Num), @("IO14", $r.Io14.Num))) {
            if ($txt -notmatch ("(?m)^CONFIG_ESP_SPOT_PAD_" + $p[0] + "_FUNC=" + $p[1] + "\s*$")) {
                Bad ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里没有 CONFIG_ESP_SPOT_PAD_$($p[0])_FUNC=$($p[1])")
                $pinOk = $false
            }
        }
        if ($txt -match "(?m)^CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING=y\s*$") {
            Bad ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里把老测试映射开关打开了（它只属于旧测试档）")
            $pinOk = $false
        }
        if ($r.Bgm -eq "off") {
            if ($txt -match "(?m)^CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0\s*$") {
                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里音乐点已关（CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0）")
            } else {
                Bad ("产品档 $($r.Tag)：第 10 列 bgm=off，但 sdkconfig.console-$($r.Tag) 里没有 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=0（第 5 个 pad 没关掉）")
                $pinOk = $false
            }
        } else {
            if ($txt -match "(?m)^CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=([1-9][0-9]*)\s*$") {
                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里音乐点开着（CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=$($Matches[1]) = IO$($Matches[1])）")
            } else {
                Bad ("产品档 $($r.Tag)：第 10 列 bgm=on/hold，但 sdkconfig.console-$($r.Tag) 里没有 CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=<正数>（音乐点被关/写错）")
                $pinOk = $false
            }
        }
        # 第 10 列 bgm=hold：sdkconfig 里必须有 CONFIG_ESP_SPOT_BGM_HOLD_MS=1000（音乐点
        # 长按 1 秒才放）；on/off 反过来 —— 不许有非 0 的值（长按代码一行都不编）。
        if ($r.Bgm -eq "hold") {
            if ($txt -match "(?m)^CONFIG_ESP_SPOT_BGM_HOLD_MS=1000\s*$") {
                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里音乐点是长按档（CONFIG_ESP_SPOT_BGM_HOLD_MS=1000）")
            } else {
                Bad ("产品档 $($r.Tag)：第 10 列 bgm=hold，但 sdkconfig.console-$($r.Tag) 里没有 CONFIG_ESP_SPOT_BGM_HOLD_MS=1000（长按没打开）")
                $pinOk = $false
            }
        } else {
            if ($txt -match "(?m)^CONFIG_ESP_SPOT_BGM_HOLD_MS=([1-9][0-9]*)\s*$") {
                Bad ("产品档 $($r.Tag)：第 10 列 bgm=$($r.Bgm)，但 sdkconfig.console-$($r.Tag) 里写着 CONFIG_ESP_SPOT_BGM_HOLD_MS=$($Matches[1])（长按被打开了）")
                $pinOk = $false
            } else {
                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里音乐点不是长按档（bgm=$($r.Bgm)）")
            }
        }
        # 第 11 列 filter：on = 两行都在（开关 + 毛刺过滤次数 3）；
        #               off = 开关那行不许出现（一行过滤代码都不编，bin 才可能逐字节不变）。
        if ($r.Filter -eq "on") {
            if (($txt -match "(?m)^CONFIG_ESP_SPOT_TOUCH_FILTER=y\s*$") -and ($txt -match "(?m)^CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE=3\s*$")) {
                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里触摸过滤已开（CONFIG_ESP_SPOT_TOUCH_FILTER=y + CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE=3）")
            } else {
                Bad ("产品档 $($r.Tag)：第 11 列 filter=on，但 sdkconfig.console-$($r.Tag) 里缺 CONFIG_ESP_SPOT_TOUCH_FILTER=y 或 CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE=3（过滤没有真的打开）")
                $pinOk = $false
            }
        } else {
            if ($txt -match "(?m)^CONFIG_ESP_SPOT_TOUCH_FILTER=y\s*$") {
                Bad ("产品档 $($r.Tag)：第 11 列 filter=off（缺省），但 sdkconfig.console-$($r.Tag) 里写着 CONFIG_ESP_SPOT_TOUCH_FILTER=y（过滤被打开了）")
                $pinOk = $false
            } else {
                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里触摸过滤没开（filter=off）")
            }
        }
        # 第 12 列 led：非空 = sdkconfig 里必须写着 <GPIO>/<颗数>；缺省 = 反过来 ——
        # 不许被改成别的值（缺省 11/1 会被 idf.py 按 Kconfig 默认补进文件，所以缺省档
        # 只查"没被打开成别的数"）。
        if ($r.Led -ne "") {
            if (($txt -match ("(?m)^CONFIG_ESP_SPOT_LED_GPIO=" + $lxp[0] + "\s*$")) -and ($txt -match ("(?m)^CONFIG_ESP_SPOT_LED_COUNT=" + $lxp[1] + "\s*$"))) {
                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里灯环已写（CONFIG_ESP_SPOT_LED_GPIO=$($lxp[0]) / _COUNT=$($lxp[1])）")
            } else {
                Bad ("产品档 $($r.Tag)：第 12 列 led=$($r.Led)，但 sdkconfig.console-$($r.Tag) 里没有 CONFIG_ESP_SPOT_LED_GPIO=$($lxp[0]) 或 CONFIG_ESP_SPOT_LED_COUNT=$($lxp[1])（灯环没写进去）")
                $pinOk = $false
            }
        } else {
            $badLedG = $null; $badLedC = $null
            if ($txt -match "(?m)^CONFIG_ESP_SPOT_LED_GPIO=((?!11\s*$)[0-9]+)\s*$") { $badLedG = $Matches[1] }
            if ($txt -match "(?m)^CONFIG_ESP_SPOT_LED_COUNT=((?!1\s*$)[0-9]+)\s*$") { $badLedC = $Matches[1] }
            if ($null -ne $badLedG -or $null -ne $badLedC) {
                Bad ("产品档 $($r.Tag)：第 12 列 led 缺省（= 11x1 板载单颗），但 sdkconfig.console-$($r.Tag) 里写着 GPIO=$badLedG / COUNT=$badLedC（灯环被打开了）")
                $pinOk = $false
            } else {
                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里灯环保持缺省（11x1 板载单颗状态灯）")
            }
        }
        # 第 13 列 sleep：非空 = sdkconfig 里 CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT 必须是
        #   off->0 / <n>->n；空 = 不查（继承档位 sdkconfig 的值）。
        if ($r.Sleep -ne "") {
            $sleepEff = if ($r.Sleep -eq "off") { "0" } else { $r.Sleep }
            if ($txt -match ("(?m)^CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=" + $sleepEff + "\s*$")) {
                $sleepNote = if ($sleepEff -eq "0") { "（不睡）" } else { "（待机这么久进深睡；唤醒词叫不醒，只能摇/敲/按 KEY）" }
                Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里深睡超时 = $sleepEff 秒$sleepNote")
            } else {
                Bad ("产品档 $($r.Tag)：第 13 列 sleep=$($r.Sleep)，但 sdkconfig.console-$($r.Tag) 里没有 CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=$sleepEff")
                $pinOk = $false
            }
        }
        if ($pinOk) { Ok ("产品档 $($r.Tag)：sdkconfig.console-$($r.Tag) 里四个引脚功能与真源一致，老测试映射开关是关的") }

        $bin = Join-Path $XZ ("build-" + $r.Tag + "\xiaozhi.bin")
        if ($SourceOnly) {
            Skip ("产品档 $($r.Tag)：SourceOnly 跳过旧构建产物")
        } elseif (-not (Test-Path -LiteralPath $bin)) {
            Skip ("产品档 $($r.Tag)：build-$($r.Tag)\xiaozhi.bin 不在（还没编过）")
        } else {
            $bytes = [System.IO.File]::ReadAllBytes($bin)
            $btxt = [System.Text.Encoding]::GetEncoding(28591).GetString($bytes)
            $m = Get-ProfileMap $r
            $okMap = $btxt.Contains($m)
            $okThr = $btxt.Contains("touch sensitivity: threshold=" + $lv.Text)
            $okSens = $btxt.Contains("sens level " + $lv.Sens + ")")
            $okRevision = $btxt.Contains("local arbitration revision=3: cloud first; touch/bgm latest request wins")
            $okGuard = $btxt.Contains("touch fault guard enabled: measurement timeout=4194303, repeated faults isolated per pad")
            # 第 5 个 pad：off = 开机日志那行必须是 bgm=none (BGM pad disabled by config)；
            #           on  = 必须是 bgm=IO<正整数>（通道号就是 IO 号）。
            if ($r.Bgm -eq "off") { $okBgm = $btxt.Contains("bgm=none (BGM pad disabled by config)") }
            else { $okBgm = ($btxt -match " bgm=IO[0-9]") }
            # 第 10 列 bgm=hold：bin 里要有开机日志后缀 ", bgm=hold1s"（长按档的证据）；
            # 非 hold 反过来 —— 不许有这半行（一行长按代码都没编，老档 bin 才逐字节不变）。
            if ($r.Bgm -eq "hold") { $okHold = $btxt.Contains(", bgm=hold1s") }
            else { $okHold = -not $btxt.Contains(", bgm=hold") }
            # 第 11 列 filter：on = 整行 "touch filter: on (blank 300ms, debounce 3,
            #   cooldown 500ms, latest-request)" 必须在（与 config.h 的
            #   DOLL_TOUCH_FILTER_TAG 一字不差），且 ", latest-request" 单独也要在
            #   （本地最新请求接管标识，防旧播放期屏蔽固件混入）；
            #   off = "touch filter: on (" 这半行不许出现（一行过滤代码都不许编进去）。
            if ($r.Filter -eq "on") {
                $okFilter = $btxt.Contains("touch filter: on (blank 300ms, debounce 3, cooldown 500ms, latest-request)") `
                            -and $btxt.Contains(", latest-request")
            }
            else { $okFilter = -not $btxt.Contains("touch filter: on (") }
            # 第 12 列 led：非空 = bin 里必须有开机日志后缀 ", led=IO45 x12"（与 config.h 的
            #   DOLL_LED_TAG 一字不差）；缺省 = 反过来 —— 不许出现 ", led=IO"（那一行不变）。
            if ($r.Led -ne "") { $okLed = $btxt.Contains(", led=IO" + $lxp[0] + " x" + $lxp[1]) }
            else { $okLed = -not $btxt.Contains(", led=IO") }
            # 第 13 列 sleep：写 <n>（>0）时 bin 里不许有 "Deep sleep disabled (...=0) - test
            #   build" 那行（它只活在 =0 的分支里）；off（=0）时反过来必须在；空 = 不查。
            if ($r.Sleep -ne "") {
                $disabledLine = $btxt.Contains("Deep sleep disabled (CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0) - test build")
                if ($r.Sleep -eq "off") { $okSleep = $disabledLine } else { $okSleep = -not $disabledLine }
            } else { $okSleep = $true }
            if ($okMap -and $okThr -and $okSens -and $okBgm -and $okFilter -and $okHold -and $okLed -and $okSleep -and $okRevision -and $okGuard) {
                Ok ("产品档 $($r.Tag)：build-$($r.Tag)\xiaozhi.bin 里有真实映射串、threshold=$($lv.Text)、sens level $($lv.Sens)、音乐点串（bgm=$($r.Bgm)）、音乐点长按串、触摸过滤串（filter=$($r.Filter)）、灯环串（led=$($r.Led)）与深睡串（sleep=$($r.Sleep)）")
            } else {
                $miss = @()
                if (-not $okRevision) { $miss += "本地接管 v3" }
                if (-not $okGuard) { $miss += "触摸测量超时隔离保护" }
                if (-not $okMap) { $miss += "真实映射串" }
                if (-not $okThr) { $miss += "threshold=$($lv.Text)" }
                if (-not $okSens) { $miss += "sens level $($lv.Sens)" }
                if (-not $okBgm) { $miss += "音乐点串（bgm=$($r.Bgm)）" }
                if (-not $okHold) { $miss += "音乐点长按串（bgm=$($r.Bgm)）" }
                if (-not $okFilter) { $miss += "触摸过滤（filter=$($r.Filter)）" }
                if (-not $okLed) { $miss += "灯环串（led=$($r.Led)）" }
                if (-not $okSleep) { $miss += "深睡串（sleep=$($r.Sleep)：开机日志里 'Deep sleep disabled' 那行的有无不对）" }
                Bad ("产品档 $($r.Tag)：build-$($r.Tag)\xiaozhi.bin 里 grep 不到 " + ($miss -join " / ") + "（这份 bin 不是这一档）")
            }
        }
    }
}

# ---- 8) 固件真源 config.h 的 DOLL_PAD_TABLE 与真源四列一致（逐档）-------
#  config.h 里只有一张 DOLL_PAD_TABLE（4 行，按 IO 号 3/9/13/14），每行读哪个引脚的
#  功能由 DOLL_PAD_IOxx_ID 决定，而它在编译期是由该产品 sdkconfig 的
#  CONFIG_ESP_SPOT_PAD_IOxx_FUNC 折出来的（0 = 该引脚的默认，见 DOLL_PAD_IOxx_DEFAULT；
#  IO13/IO14 在老开关 CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING=y 下折成 hand/foot）。
#  所以逐档比对要先把固件真源的枚举与默认折法量出来，再把每个档的 sdkconfig 取值折成
#  功能名字，与真源表 io3/io9/io13/io14 四列的字符串比。
$cfgPath = Join-Path $XZ "main\boards\esp-spot\config.h"
if (-not (Test-Path -LiteralPath $cfgPath)) {
    Bad ("固件真源不在：" + $cfgPath)
} else {
    $cfgTxt = [System.IO.File]::ReadAllText($cfgPath)
    # 8a) id -> 名字（DOLL_PAD_FN_NAME_<id> "hand"）：固件写进开机日志的就是这个字
    $fnName = @{}
    foreach ($m in [regex]::Matches($cfgTxt, '(?m)^\s*#define\s+DOLL_PAD_FN_NAME_([0-9])\s+"([^"]*)"\s*$')) {
        $fnName[[int]$m.Groups[1].Value] = $m.Groups[2].Value
    }
    # 8b) 名字 -> id（DOLL_PAD_FN_HAND 1）：DOLL_PAD_IOxx_DEFAULT 是按名字写的
    $fnId = @{}
    foreach ($m in [regex]::Matches($cfgTxt, '(?m)^\s*#define\s+DOLL_PAD_FN_([A-Z]+)\s+([0-9])\s*($|/\*)')) {
        $fnId[$m.Groups[1].Value] = [int]$m.Groups[2].Value
    }
    $enumOk = $true
    foreach ($nm in @($fnNum.Keys)) {
        $up = $nm.ToUpper()
        if (-not $fnId.ContainsKey($up)) {
            Bad ("config.h 里没有 DOLL_PAD_FN_${up} 的数值 —— 固件认不出真源第 5~11 列的取值「${nm}」")
            $enumOk = $false
            continue
        }
        if ($fnId[$up] -ne $fnNum[$nm]) {
            Bad ("config.h 的 DOLL_PAD_FN_${up} = $($fnId[$up])，真源枚举里 ${nm} = $($fnNum[$nm])（两边不是同一个 id）")
            $enumOk = $false
        }
        if ($nm -ne "default") {
            $id = $fnNum[$nm]
            if (-not $fnName.ContainsKey($id)) {
                Bad ("config.h 里没有 DOLL_PAD_FN_NAME_${id}（id ${id} 该是「${nm}」）")
                $enumOk = $false
            } elseif ($fnName[$id] -ne $nm) {
                Bad ("config.h 的 DOLL_PAD_FN_NAME_${id} = 「$($fnName[$id])」，真源枚举里 id ${id} = 「${nm}」")
                $enumOk = $false
            }
        }
    }
    if ($enumOk) {
        Ok ("config.h：功能 id 的名字与真源枚举逐个对应（1=hand 2=foot 3=belly 4=head 5=nose 6=hat 7=neck 8=off）")
    }
    # 8c) DOLL_PAD_TABLE 的接线：第 1 个字段是引脚号，第 2 个字段是它读的功能来源，
    #     两者必须同号（IO9 那行接 DOLL_PAD_IO9_ID），四个引脚一个都不能少。
    $tblOpen = $cfgTxt.IndexOf("#define DOLL_PAD_TABLE(X)")
    $tblClose = $cfgTxt.IndexOf("#define DOLL_PAD_NUM")
    if ($tblOpen -lt 0 -or $tblClose -le $tblOpen) {
        Bad ("config.h 里找不到 DOLL_PAD_TABLE(X) 这一段（$tblOpen .. $tblClose）—— 固件真源变了")
    } else {
        $tblTxt = $cfgTxt.Substring($tblOpen, $tblClose - $tblOpen)
        $tblPins = @()
        foreach ($m in [regex]::Matches($tblTxt, 'X\(\s*([0-9]+)\s*,\s*DOLL_PAD_IO([0-9]+)_ID\b')) {
            $rowIo = $m.Groups[1].Value
            $macIo = $m.Groups[2].Value
            $tblPins += $rowIo
            if ($rowIo -ne $macIo) {
                Bad ("config.h 的 DOLL_PAD_TABLE：IO${rowIo} 那行读的是 DOLL_PAD_IO${macIo}_ID —— 行号与功能来源不同号，会把别个引脚的功能装到 IO${rowIo} 上")
            }
        }
        $missPin = @()
        foreach ($io in @("3", "9", "13", "14")) {
            if ($tblPins -notcontains $io) { $missPin += ("IO" + $io) }
        }
        if ($missPin.Count -gt 0) {
            Bad ("config.h 的 DOLL_PAD_TABLE 里没有 " + ($missPin -join " / ") + " 的行（真源表有这一列，固件却不管它）")
        } elseif ($tblPins.Count -eq 4) {
            Ok ("config.h：DOLL_PAD_TABLE 的 4 行（IO3/IO9/IO13/IO14）每行读的都是同号引脚的 DOLL_PAD_IOxx_ID")
        }
    }
    # 8d) 每个引脚的默认功能（DOLL_PAD_IOxx_DEFAULT）：真源表写 default 的行按 $pinDefault
    #     解释，所以这里的名字必须与 $pinDefault 一致，否则 default 行两边说的不是一回事。
    $pinDefId = @{}
    $pinDefName = @{}
    $defOk = $true
    foreach ($io in @("3", "9", "13", "14")) {
        $m = [regex]::Match($cfgTxt, '(?m)^\s*#define\s+DOLL_PAD_IO' + $io + '_DEFAULT\s+DOLL_PAD_FN_([A-Z]+)\s*$')
        if (-not $m.Success) {
            Bad ("config.h 里没有 DOLL_PAD_IO${io}_DEFAULT（该引脚的默认功能读不出来，真源表写 default 的行没法比）")
            $defOk = $false
            continue
        }
        $tok = $m.Groups[1].Value
        if (-not $fnId.ContainsKey($tok)) {
            Bad ("config.h 的 DOLL_PAD_IO${io}_DEFAULT 指向 DOLL_PAD_FN_${tok}，但那个数值没定义")
            $defOk = $false
            continue
        }
        $pinDefId[$io] = $fnId[$tok]
        if ($fnName.ContainsKey($fnId[$tok])) { $pinDefName[$io] = $fnName[$fnId[$tok]] } else { $pinDefName[$io] = "" }
        if ($pinDefName[$io] -ne $pinDefault[$io]) {
            Bad ("config.h 的 DOLL_PAD_IO${io}_DEFAULT = 「$($pinDefName[$io])」，而真源把该引脚的默认当「$($pinDefault[$io])」—— 表里写 default 的行会对不上")
            $defOk = $false
        }
    }
    if ($defOk) {
        Ok ("config.h：四个引脚的默认功能（IO3=$($pinDefName["3"]) IO9=$($pinDefName["9"]) IO13=$($pinDefName["13"]) IO14=$($pinDefName["14"])）与真源表 default 的折法一致")
    }
    # 8e) 逐档折一遍：sdkconfig 的 FUNC 取值（0 = 默认）折成功能名字，与真源表四列比。
    foreach ($r in $rows) {
        if ($null -eq $r.Io3 -or $null -eq $r.Io9 -or $null -eq $r.Io13 -or $null -eq $r.Io14) {
            Skip ("产品档 $($r.Tag)：四列取值还没解析成功（见上面第 1 项），config.h 比对跳过")
            continue
        }
        $dst = Join-Path $XZ ("sdkconfig.console-" + $r.Tag)
        if (-not (Test-Path -LiteralPath $dst)) {
            Skip ("产品档 $($r.Tag)：$dst 不在，config.h 真源比对跳过（先跑 build-test-profile.bat $($r.Tag)）")
            continue
        }
        $stxt = [System.IO.File]::ReadAllText($dst)
        $testMap = ($stxt -match "(?m)^CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING=y\s*$")
        $badHere = @()
        foreach ($p in @(@("IO3", "3", $r.Raw3, $r.Io3.Name), @("IO9", "9", $r.Raw9, $r.Io9.Name), @("IO13", "13", $r.Raw13, $r.Io13.Name), @("IO14", "14", $r.Raw14, $r.Io14.Name))) {
            $m = [regex]::Match($stxt, "(?m)^CONFIG_ESP_SPOT_PAD_" + $p[0] + "_FUNC=([0-9]+)\s*$")
            if (-not $m.Success) {
                $badHere += ("$($p[0])：sdkconfig 里没有 CONFIG_ESP_SPOT_PAD_$($p[0])_FUNC（config.h 的守卫会直接 #error）")
                continue
            }
            $raw = [int]$m.Groups[1].Value
            if ($raw -gt 8) {
                $badHere += ("$($p[0])：CONFIG_ESP_SPOT_PAD_$($p[0])_FUNC=$raw 超出 0~8（config.h 的守卫会直接 #error）")
                continue
            }
            $fid = $raw
            if ($raw -eq 0) {
                # 与 config.h 同一条折法：老测试映射开关下 IO13/IO14 折成 hand/foot，其余按引脚默认
                if ($testMap -and $p[0] -eq "IO13") { $fid = $fnId["HAND"] }
                elseif ($testMap -and $p[0] -eq "IO14") { $fid = $fnId["FOOT"] }
                elseif ($pinDefId.ContainsKey($p[1])) { $fid = $pinDefId[$p[1]] }
            }
            $fwName = ""
            if ($fnName.ContainsKey($fid)) { $fwName = $fnName[$fid] }
            if ($fwName -ne $p[3]) {
                $badHere += ("$($p[0])：固件折出来是「${fwName}」（id ${fid}，sdkconfig FUNC=$raw），真源表写的是「$($p[2])」=「$($p[3])」")
            }
        }
        if ($badHere.Count -eq 0) {
            Ok ("产品档 $($r.Tag)：config.h 的 DOLL_PAD_TABLE 折出来的四列（IO3=$($r.Io3.Name) IO9=$($r.Io9.Name) IO13=$($r.Io13.Name) IO14=$($r.Io14.Name)）与真源表一致")
        } else {
            foreach ($h in $badHere) { Bad ("产品档 $($r.Tag)：config.h 的 DOLL_PAD_TABLE 与真源表不一致 —— " + $h) }
        }
    }
}

# 源码门禁同时检查本地接管修订与测量超时保护；SourceOnly 也执行。
$sourceMarkers = @(
    @{ File = "main\doll_voice.cc"; Marker = "local arbitration revision=3: cloud first; touch/bgm latest request wins"; Name = "本地接管 v3" },
    @{ File = "main\boards\esp-spot\esp_spot_board_push.cc"; Marker = "touch fault guard enabled: measurement timeout=4194303, repeated faults isolated per pad"; Name = "触摸测量超时隔离保护" },
    @{ File = "main\boards\esp-spot\config.h"; Marker = '"ms, latest-request)"'; Name = "latest-request 标记" }
)
foreach ($entry in $sourceMarkers) {
    $sourceFile = Join-Path $XZ $entry.File
    if ((Test-Path -LiteralPath $sourceFile) -and [IO.File]::ReadAllText($sourceFile).Contains($entry.Marker)) { Ok ("源码门禁：" + $entry.Name) }
    else { Bad ("源码缺已验收功能：" + $entry.Name) }
}

Write-Host ""
if ($bad -gt 0) {
    Write-Host ("[失败] 有 $bad 处不一致 —— 上面每条都写了哪一处、差在哪。")
    Write-Host "       改产品档就改 tools\touch-profiles.txt，再重跑 build-test-profile.bat <产品tag>。"
    exit 1
}
Write-Host "[OK] 产品档真源与生成器、档位表（touch-levels.txt）、角色表（voices.json）全部一致。"
exit 0
