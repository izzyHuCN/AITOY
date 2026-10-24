# check-sensitivity.ps1 —— 玩偶线"灵敏度统一口径"门禁（只读；不用插板子）
#
# 为什么有这一支：用户第 3 条 —— "灵敏度没有统一，而且全部都是触摸词和 bgm 的灵敏度
# 太高、云端对话的触发灵敏度太低"。统一之后必须有**一个**能把五个维度一次量到底的
# 卡尺，否则下次谁改了一个数、谁又回到旧口径，都只能靠真机手感去发现。
#
# 五（七）个维度与真源：
#   ① 四个触摸点（belly/hat/hand/foot） tools\touch-profiles.txt + sdkconfig.console-<tag>
#        期望 45 milli / sens 9 / filter on / debounce 3（= v1b 口径，21 个产品档全要）
#   ② 通用档模板（sdkconfig.console 与 -en，build-console 用的那两份）
#        同一套值 + BGM hold 1000 + volume 100
#   ③ BGM 点（第 5 个触点 IO7）  config.h DOLL_BGM_TOUCH_THRESHOLD = 0.080（比四个触点钝）
#   ④ 唤醒词                    doll-voice\build-pack.ps1 [int]$Threshold = 14（= 0.140）
#        + 150 个资源包内的实际阈值（转 tools\check-wake-words.py）
#   ⑤ 上行麦克风增益            main\audio\codecs\es8311_audio_codec.cc input_gain_ = 36 dB
#   ⑥ 已编固件抽检（bin 里的字面量，不重编也能看出是不是旧固件）
#   ⑦ 云端 VAD / 流控（MySQL：threshold 0.4 / min_silence 400 / 302=60 / 105=0 / 311=true）
#
# 只读：不写任何文件、不动数据库、不动板子。真机手感（"叫一声就应"）只能靠人，
# 这一支负责"纸面上的口径到底齐没齐"。
#
# 用法：
#   powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\check-sensitivity.ps1
#   ... -Db off      # 跳过第 7 段（没起 docker 时）
#   ... -Strict      # 只要有任何 SKIP 也算失败（发版前跑这个）
# 退出码：0 = 没有 FAIL；1 = 有 FAIL；2 = 环境/真源缺失（脚本本身跑不下去）
param(
    [ValidateSet('auto', 'off')][string]$Db = 'auto',
    [switch]$Strict
)

$ErrorActionPreference = 'Continue'
$XZ = 'C:\AITOY\esp-spot\example\xiaozhi_wakeword_up'
$ROOT = 'C:\AITOY'
$Python = 'C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe'
$STAT = @{ pass = 0; fail = 0; skip = 0 }
$script:FailLines = @()

# 注意：PowerShell 变量名不区分大小写 —— 上一版这里叫 $S，下面 bin 抽检里又用 $s 存 bin 文本，
# 于是 $S 被覆盖成字符串：计数器一个都写不进去，SUMMARY 打成空值还照样 exit 0（假通过，
# 而且是在"门禁"里假通过）。计数器改叫 $STAT，bin 文本改叫 $binText，别再出现单字母 $S/$s。
function P($m) { $STAT['pass']++; Write-Host ("  PASS  " + $m) }
function F($m) { $STAT['fail']++; $script:FailLines += $m; Write-Host ("  FAIL  " + $m) }
function K($m) { $STAT['skip']++; Write-Host ("  SKIP  " + $m) }
function I($m) { Write-Host ("  info  " + $m) }
function Sec($m) { Write-Host ""; Write-Host ("[" + $m + "]") }

function Read-Text($p) {
    if (-not (Test-Path -LiteralPath $p)) { return $null }
    return [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8)
}

# sdkconfig 的取键：返回 (值) / $null（键不在）/ ''（键以 "is not set" 出现）
function Get-Cfg($lines, $key) {
    foreach ($l in $lines) {
        $t = $l.TrimEnd("`r")
        if ($t -eq ("# " + $key + " is not set")) { return '' }
        if ($t.StartsWith($key + "=")) { return $t.Substring($key.Length + 1) }
    }
    return $null
}

Write-Host "=== AITOY 玩偶线 灵敏度统一口径门禁（只读，无板可跑）==="
Write-Host ("口径：触摸 45milli/sens9/filter-on/debounce3 · BGM 0.080 · 唤醒 0.140 · 上行 36dB · 本地接管v3 · 云端 VAD 0.4/400")

# ---------------------------------------------------------------- ① 产品档
Sec "1/7 四个触摸点：21 个产品档 sdkconfig（真源 tools\touch-profiles.txt）"
$profPath = Join-Path $ROOT 'tools\touch-profiles.txt'
if (-not (Test-Path -LiteralPath $profPath)) {
    Write-Host "  [ERROR] 找不到 $profPath"
    exit 2
}
$rows = @()
$profLines = [System.IO.File]::ReadAllLines($profPath, [System.Text.Encoding]::UTF8)
foreach ($l in $profLines) {
    $t = $l.Trim()
    if ($t -eq '' -or $t.StartsWith('#')) { continue }
    if ($t.StartsWith('product_tag')) { continue }
    $c = $t.Split('|')
    if ($c.Count -lt 9) { continue }
    $bgm = if ($c.Count -ge 10) { $c[9].Trim() } else { 'on' }
    $flt = if ($c.Count -ge 11) { $c[10].Trim() } else { 'off' }
    $rows += [pscustomobject]@{
        tag = $c[0].Trim(); level = $c[3].Trim(); bgm = $bgm; filter = $flt
    }
}
if ($rows.Count -eq 0) { Write-Host "  [ERROR] 产品档表里一行数据都没有"; exit 2 }
I ("表里 $($rows.Count) 个产品档；逐档核对 sdkconfig.console-<tag>")
$okRows = 0
foreach ($r in $rows) {
    $path = Join-Path $XZ ("sdkconfig.console-" + $r.tag)
    $txt = Read-Text $path
    if ($null -eq $txt) { F ("$($r.tag)：缺 sdkconfig.console-$($r.tag)"); continue }
    $lines = $txt -split "`n"
    $milli = Get-Cfg $lines 'CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI'
    $sens = Get-Cfg $lines 'CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL'
    $dbt = Get-Cfg $lines 'CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE'
    $flt = Get-Cfg $lines 'CONFIG_ESP_SPOT_TOUCH_FILTER'
    $hold = Get-Cfg $lines 'CONFIG_ESP_SPOT_BGM_HOLD_MS'
    $vol = Get-Cfg $lines 'CONFIG_ESP_SPOT_OUTPUT_VOLUME'
    $bad = @()
    if ($r.filter -eq 'on') {
        if ($flt -ne 'y') { $bad += "filter=$flt(期望 y)" }
        if ($dbt -ne '3') { $bad += "debounce=$dbt(期望 3)" }
    } else {
        if ($flt -ne $null -and $flt -ne '') { $bad += "filter=$flt(该行 filter=off，不该有这行)" }
    }
    if ($r.bgm -eq 'hold') {
        if ($hold -ne '1000') { $bad += "bgm_hold=$hold(期望 1000)" }
    } else {
        if ($hold -ne $null -and $hold -ne '0') { $bad += "bgm_hold=$hold(该行 bgm=$($r.bgm))" }
    }
    if ($milli -ne '45') { $bad += "milli=$milli(期望 45)" }
    if ($sens -ne '9') { $bad += "sens=$sens(期望 9)" }
    if ($vol -ne '100') { $bad += "volume=$vol(期望 100)" }
    if ($bad.Count -gt 0) {
        F ("$($r.tag)： " + ($bad -join ' / '))
    } else {
        $okRows++
        if ($r.level -ne 'v1b') { I ("$($r.tag)：值已是 v1b 口径，但表里档位列写的是 $($r.level)") }
    }
}
if ($okRows -eq $rows.Count) { P ("$okRows/$($rows.Count) 个产品档 = 45 / 9 / filter-on / debounce-3 / hold-1000 / volume-100") }

# ---------------------------------------------------------------- ② 通用档模板
Sec "2/7 通用档模板（build-console 用的 sdkconfig.console 与 -en）"
$wantTpl = @{
    'CONFIG_ESP_SPOT_BGM_HOLD_MS' = '1000'
    'CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI' = '45'
    'CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL' = '9'
    'CONFIG_ESP_SPOT_TOUCH_FILTER' = 'y'
    'CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE' = '3'
    'CONFIG_ESP_SPOT_OUTPUT_VOLUME' = '100'
}
foreach ($name in @('sdkconfig.console', 'sdkconfig.console-en')) {
    $txt = Read-Text (Join-Path $XZ $name)
    if ($null -eq $txt) { F "$name 不存在"; continue }
    $lines = $txt -split "`n"
    $bad = @()
    foreach ($k in $wantTpl.Keys) {
        $v = Get-Cfg $lines $k
        if ($v -ne $wantTpl[$k]) { $bad += ("$k=$v(期望 " + $wantTpl[$k] + ")") }
    }
    if ($bad.Count -gt 0) { F ("$name ： " + ($bad -join ' / ')) } else { P "$name 六项全对齐（含 volume 100）" }
}

# ---------------------------------------------------------------- ③ BGM 点
Sec "3/7 BGM 点自己的阈值（第 5 个触点 IO7）"
$cfgH = Read-Text (Join-Path $XZ 'main\boards\esp-spot\config.h')
$push = Read-Text (Join-Path $XZ 'main\boards\esp-spot\esp_spot_board_push.cc')
if ($null -eq $cfgH -or $null -eq $push) {
    F "config.h 或 esp_spot_board_push.cc 读不到"
} else {
    if ($cfgH -match '#define\s+DOLL_BGM_TOUCH_THRESHOLD\s+0\.080') { P "config.h DOLL_BGM_TOUCH_THRESHOLD = 0.080" }
    else { F "config.h 里没找到 #define DOLL_BGM_TOUCH_THRESHOLD 0.080" }
    if ($cfgH -match 'static_assert\(DOLL_BGM_TOUCH_THRESHOLD\s*==\s*0\.080') { P "static_assert 把宏和字面量钉在一起（改一个忘另一个 = 编译失败）" }
    else { F "config.h 缺 static_assert(DOLL_BGM_TOUCH_THRESHOLD == 0.080)" }
    if ($cfgH -match 'threshold=0\.080') { P "字面量 DOLL_BGM_SENS_TAG 里写的是 0.080（bin 里可 grep）" }
    else { F "DOLL_BGM_SENS_TAG 字面量里没写 threshold=0.080" }
    $mBgm = ([regex]::Matches($push, '\.channel_threshold\s*=\s*DOLL_BGM_TOUCH_THRESHOLD')).Count
    $mPad = ([regex]::Matches($push, '\.channel_threshold\s*=\s*DOLL_TOUCH_THRESHOLD')).Count
    if ($mBgm -eq 1) { P "AddBgmPad() 用 DOLL_BGM_TOUCH_THRESHOLD（1 处）" } else { F ("BGM 档用新宏的处数 = $mBgm（期望 1）") }
    if ($mPad -ge 1) { P "四个触点仍走共享 pad 配置 DOLL_TOUCH_THRESHOLD（$mPad 处，未被动过）" } else { F "找不到 .channel_threshold = DOLL_TOUCH_THRESHOLD（四个触点的注册被改坏了？）" }
    if ($push -match 'ESP_LOGW\(TAG,\s*DOLL_BGM_SENS_TAG\)') { P "开机日志打 DOLL_BGM_SENS_TAG（真机可核）" }
    else { F "AddBgmPad() 里没有 ESP_LOGW(TAG, DOLL_BGM_SENS_TAG);" }
}

# ---------------------------------------------------------------- ④ 唤醒词
Sec "4/7 唤醒词阈值（资源包，不用重编固件）"
$packPs1 = Join-Path $ROOT 'doll-voice\build-pack.ps1'
$txt = Read-Text $packPs1
if ($null -eq $txt) { F "读不到 doll-voice\build-pack.ps1" }
elseif ($txt -match '\[int\]\s*\$Threshold\s*=\s*14\b') { P "build-pack.ps1 [int]`$Threshold = 14（= 0.140，比旧的 0.220 更灵）" }
else { F "build-pack.ps1 的 `[int]`$Threshold 不是 14" }
$ck = Join-Path $ROOT 'tools\check-wake-words.py'
if ((Test-Path -LiteralPath $ck) -and (Test-Path -LiteralPath $Python)) {
    $out = & $Python $ck 2>&1 | Out-String
    if ($LASTEXITCODE -eq 0) {
        $tail = ($out.Trim() -split "`n" | Where-Object { $_ -match 'threshold|唤醒阈值' } | Select-Object -First 2) -join ' | '
        $suffix = if ($tail) { "：$tail" } else { "" }
        P ("150 个资源包的阈值实测一致（tools\check-wake-words.py exit 0）" + $suffix)
    } else { F "tools\check-wake-words.py 报错（资源包与 voices.json / 服务端表不一致）：`n$out" }
} else { K "没有 python 或 tools\check-wake-words.py，跳过资源包实测" }

# ---------------------------------------------------------------- ⑤ 上行增益
Sec "5/7 上行麦克风增益（叫名字云端听不听得见）"
$es = Read-Text (Join-Path $XZ 'main\audio\codecs\es8311_audio_codec.cc')
if ($null -eq $es) { F "读不到 es8311_audio_codec.cc" }
else {
    if ($es -match 'input_gain_\s*=\s*36\s*;') { P "es8311 input_gain_ = 36 dB（旧值 30，+6dB）" }
    else { F "es8311 的 input_gain_ 不是 36" }
    if ($es -match 'input_gain_\s*=\s*30\s*;') { F "es8311 里还留着 input_gain_ = 30" }
    $others = @(
        @('box_audio_codec.cc', '30'), @('es8374_audio_codec.cc', '30'),
        @('es8388_audio_codec.cc', '24'), @('es8389_audio_codec.cc', '40'))
    $drift = @()
    foreach ($o in $others) {
        $t2 = Read-Text (Join-Path $XZ ("main\audio\codecs\" + $o[0]))
        if ($null -ne $t2 -and $t2 -notmatch ("input_gain_\s*=\s*" + $o[1] + "\s*;")) { $drift += $o[0] }
    }
    if ($drift.Count -eq 0) { P "别的板子的 codec 一个没动（box/es8374 30、es8388 24、es8389 40）" }
    else { F ("这些 codec 的增益被改动了，玩偶线不该带它们：" + ($drift -join ', ')) }
}

# ---------------------------------------------------------------- ⑥ bin 抽检
Sec "6/7 已编固件抽检（bin 里的字面量；不重编也能看出旧固件）"
$binSeen = 0; $binStale = 0; $binMissing = 0
foreach ($r in $rows) {
    foreach ($lang in @('zh', 'en')) {
        $dir = if ($lang -eq 'en') { "build-en-" + $r.tag } else { "build-" + $r.tag }
        $bin = Join-Path $XZ ($dir + '\xiaozhi.bin')
        if (-not (Test-Path -LiteralPath $bin)) { $binMissing++; continue }
        try {
            $bytes = [System.IO.File]::ReadAllBytes($bin)
        } catch { K ("$dir\xiaozhi.bin 读不动（正在编译？）：" + $_.Exception.Message); continue }
        $binText = [System.Text.Encoding]::GetEncoding(28591).GetString($bytes)
        $binSeen++
        if ($r.bgm -eq 'hold') {
            if ($binText.Contains('bgm touch sensitivity: threshold=0.080')) { }
            else { $binStale++; F ("$dir\xiaozhi.bin 里没有 BGM 阈值字面量 —— 旧固件，要重编") }
        }
        if (-not $binText.Contains('local arbitration revision=3:')) { $binStale++; F ("$dir\xiaozhi.bin 缺少已验收本地接管v3") }
        if (-not $binText.Contains('touch sensitivity: threshold=0.045 milli=45 (sens level 9)') -or -not $binText.Contains('latest-request')) { $binStale++; F ("$dir\xiaozhi.bin 缺少0.045/latest-request参数标识") }
        if (-not $binText.Contains('touch pads ready (profile)')) { $binStale++; F ("$dir\xiaozhi.bin 里没有产品档映射日志 —— 不是产品档固件？") }
    }
}
if ($binMissing -gt 0) { K ("还有 $binMissing 个 bin 没编出来（tools\build-all-profile-fw.ps1 -Force 正在跑的话正常）") }
if ($binSeen -gt 0 -and $binStale -eq 0) { P ("抽检 $binSeen 个 bin，全部带 0.080 字面量 + 产品档映射日志") }
elseif ($binSeen -eq 0) { K "一个 bin 都没抽到（都还没编）" }

# ---------------------------------------------------------------- ⑦ 云端
Sec "7/7 云端 VAD / 流控（MySQL，走 b3-apply-server-params.py 的 dry-run）"
if ($Db -eq 'off') {
    K "-Db off：跳过云端参数核对"
} else {
    $apply = Join-Path $ROOT 'xiaozhi-server\b3-apply-server-params.py'
    if (-not (Test-Path -LiteralPath $apply)) { F "读不到 xiaozhi-server\b3-apply-server-params.py" }
    elseif (-not (Test-Path -LiteralPath $Python)) { K "没有 python，跳过云端参数核对" }
    else {
        $out = & $Python $apply 2>&1 | Out-String
        $code = $LASTEXITCODE
        if ($out -match 'mysql 失败' -or ($code -ne 0 -and $out -notmatch '将要做')) {
            K ("连不上数据库（docker 没起？）：" + (($out.Trim() -split "`n")[0]))
        } elseif ($out -match 'UPDATE ') {
            F ("库里的值与口径不一致：`n" + (($out -split "`n" | Where-Object { $_ -match 'UPDATE' }) -join "`n"))
        } else {
            P "库里 sys_params 302=60 / 105=0 / 311=true 与 VAD 0.4/400 都已是口径值"
        }
    }
}

# ---------------------------------------------------------------- 汇总
Write-Host ""
Write-Host ("SUMMARY: PASS {0} / FAIL {1} / SKIP {2}" -f $STAT['pass'], $STAT['fail'], $STAT['skip'])
if ($STAT['pass'] -eq 0) {
    Write-Host "一条检查都没跑成（计数器全 0）—— 门禁自己坏了，别把它当「通过」。"
    exit 2
}
if ($STAT['fail'] -gt 0) {
    Write-Host "有 FAIL —— 灵敏度口径没齐，先把上面 FAIL 的行改掉再谈真机手感。"
    exit 1
}
if ($Strict -and $STAT['skip'] -gt 0) {
    Write-Host "-Strict：有 SKIP 也不算过（发版前把 docker / python / 固件批次都备齐再跑）。"
    exit 1
}
Write-Host "口径齐了。真机手感（叫一声就应 / 摸着不误触）只能靠人跑一遍："
Write-Host "  菜单第 15 项（烧产品档整机测试）/ 第 16 项（灵敏度阶梯）/ 第 18 项（打断优先级）"
exit 0
