# ===================================================================
#  档位约定自检（触摸灵敏度）：tools\touch-levels.txt 是唯一真源，本脚本保证
#  "选档菜单 / 烧录脚本 / sdkconfig / 读数固件" 四处跟它一致。
#
#      powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\check-touch-levels.ps1
#
#  为什么要有这一支：同一组档位值以前散在四处（菜单第 15 项 / build-test-sens.bat /
#  sdkconfig.console-test-* / simple_touch 读数固件的候选列），改一处漏一处就出事 ——
#  2026-09-26 第 5 个触点被静默编译掉、2026-09-29 "看着像档3 其实不是" 都是这一类。
#  现在真源只有一份，本脚本就是那道"漏了会响"的闸。
#
#  它查什么（全部只读，不烧录、不碰串口、不写任何文件）：
#    1) 真源表格本身格式对不对（表头 + 每行 8 个字段 + 编号不重复）
#    2) build-test-sens.bat 每个档位块的 set MILLI/PAT/SENSLEVEL/DIR/SDKCONF 与表一致
#    3) 每个档位的 sdkconfig 文件在、且 CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI /
#       _SENS_LEVEL 与表一致；摇晃降敏 CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG 与
#       build-test-sens.bat 该档的 set PUSHMG= 一致（v1b=180 / v1 loud=200 /
#       v2v2s=300 / base=150 —— "降多少敏"和"烧哪一档"必须是同一个数）；
#       第 1 层播放音量 CONFIG_ESP_SPOT_OUTPUT_VOLUME / _PIN（没符号 = config.h 回退
#       70 / pin=0）与 build-test-sens.bat 该档的 set VOLUME= / set VOLPIN= 一致
#       （v1b / loud = 100 / pin=1，其余 = 70 / pin=0）—— 不然"音量拉满档"可能其实
#       编的是 70，菜单第 15 项写进 _tmp\touch-level.txt 的音量也会跟着假
#    4) 读数固件 simple_touch\main\main.c 的候选阈值 kLevels[] 含表里每一个阈值
#    5) 测试菜单（第 15/16/14 项）确实引用同一个真源文件（不是自己抄了一份表）
#    6) 已编过的 bin（<builddir>\xiaozhi.bin）里能 grep 到 threshold=<text> 与 sens level <n>
#       （bin 不在 = SKIP，不算失败 —— 没编过就没有可验的）
#    7) _tmp\touch-level.txt（第 15 项记录的本次档位）若在，必须与表一致；
#       tag=custom 是第 15 项的 4 号选项（用户自己填的阈值）—— 不在表里是**正常的**，
#       只查它的阈值在合法范围内（0.005~0.06）且与 threshold_text / builddir 自洽
#
#  退出码：0 = 全一致；1 = 有不一致（明细见输出）；2 = 真源文件缺失/读不到
# ===================================================================
param([string]$Root = "C:\AITOY", [switch]$SourceOnly)

$ErrorActionPreference = "Stop"
$bad  = 0
function Ok  ([string]$m) { Write-Host ("  [OK]   " + $m) }
function Bad ([string]$m) { Write-Host ("  [FAIL] " + $m); $script:bad++ }
function Skip([string]$m) { Write-Host ("  [skip] " + $m) }

$tablePath = Join-Path $Root "tools\touch-levels.txt"
if (-not (Test-Path -LiteralPath $tablePath)) {
    Write-Host ("[失败] 档位真源不在：" + $tablePath)
    exit 2
}

# ---- 1) 读真源 -------------------------------------------------------
$pushMgOf = @{}          # tag -> build-test-sens.bat 该档的 set PUSHMG=（摇晃降敏的期望值）
$volOf    = @{}          # tag -> build-test-sens.bat 该档的 set VOLUME=（第 1 层播放音量）
$volPinOf = @{}          # tag -> build-test-sens.bat 该档的 set VOLPIN=（0/1，是否压过 NVS）
$rows = New-Object System.Collections.ArrayList
foreach ($ln in [System.IO.File]::ReadAllLines($tablePath)) {
    $l = $ln.Trim()
    if ($l -eq "" -or $l.StartsWith("#")) { continue }
    $f = $l -split "\|"
    if ($f[0] -eq "menuid") { continue }          # 表头行
    if ($f.Count -ne 8) {
        Bad ("真源第「$l」字段数不是 8（实际 $($f.Count)）")
        continue
    }
    if ($f[0] -notmatch '^\d+$') { Bad ("真源 menuid 不是数字：「$l」"); continue }
    [void]$rows.Add([pscustomobject]@{
        Menuid = [int]$f[0]; Tag = $f[1].Trim(); Thresh = $f[2].Trim()
        Text = $f[3].Trim(); Sens = [int]$f[4]; Builddir = $f[5].Trim()
        Sdkconf = $f[6].Trim(); Title = $f[7].Trim()
    })
}
if ($rows.Count -eq 0) { Bad "真源里一行档位都没有"; exit 1 }
$dup = @($rows | Group-Object Menuid | Where-Object { $_.Count -gt 1 })
if ($dup.Count -gt 0) { Bad ("真源 menuid 重复：" + (($dup | ForEach-Object { $_.Name }) -join ",")) } else { Ok ("真源：$($rows.Count) 个档位，编号不重复") }
$dupT = @($rows | Group-Object Tag | Where-Object { $_.Count -gt 1 })
if ($dupT.Count -gt 0) { Bad ("真源 tag 重复：" + (($dupT | ForEach-Object { $_.Name }) -join ",")) } else { Ok "真源：tag 不重复" }

# ---- 2) build-test-sens.bat ------------------------------------------
$sensPath = Join-Path $Root "build-test-sens.bat"
if (-not (Test-Path -LiteralPath $sensPath)) { Bad "build-test-sens.bat 不在" }
else {
    $bat = [System.IO.File]::ReadAllText($sensPath, [System.Text.Encoding]::GetEncoding(936))
    foreach ($r in $rows) {
        $milli = [int][Math]::Round(([double]$r.Thresh) * 1000)
        # 抓这一个档位块（if "%LEVEL%"=="<tag>" ( ... ) 中间的 set 行）
        $pat = '(?s)if\s+/i?\s*"%LEVEL%"=="' + [regex]::Escape($r.Tag) + '"\s*\((.*?)\r?\n\)'
        $m = [regex]::Match($bat, $pat)
        if (-not $m.Success) { Bad ("build-test-sens.bat 里没有档位块 %LEVEL%==$($r.Tag)"); continue }
        $badBeforeBlock = $bad
        $blk = $m.Groups[1].Value
        # 摇晃降敏的期望值不在真源表里（表是固定 8 字段），它住在 build-test-sens.bat，
        # 所以这里抓出来给第 3 步用 —— 以后加档只改 bat + 表，不用再来改本脚本。
        $mp = [regex]::Match($blk, '(?m)^\s*set\s+PUSHMG=(.*?)\s*$')
        if ($mp.Success) { $pushMgOf[$r.Tag] = $mp.Groups[1].Value.Trim() }
        else { Bad ("build-test-sens.bat 档位 $($r.Tag) 缺 set PUSHMG=（摇晃降敏的期望值）") }
        # 第 1 层播放音量同理：期望值住在 build-test-sens.bat，sdkconfig 要跟它一致（第 3 步验）
        $mv = [regex]::Match($blk, '(?m)^\s*set\s+VOLUME=(.*?)\s*$')
        if ($mv.Success) { $volOf[$r.Tag] = $mv.Groups[1].Value.Trim() }
        else { Bad ("build-test-sens.bat 档位 $($r.Tag) 缺 set VOLUME=（第 1 层播放音量）") }
        $mvp = [regex]::Match($blk, '(?m)^\s*set\s+VOLPIN=(.*?)\s*$')
        if ($mvp.Success) { $volPinOf[$r.Tag] = $mvp.Groups[1].Value.Trim() }
        else { Bad ("build-test-sens.bat 档位 $($r.Tag) 缺 set VOLPIN=（第 1 层音量是否压过 NVS）") }
        $want = @{
            MILLI     = [string]$milli
            PAT       = $r.Text
            SENSLEVEL = [string]$r.Sens
            DIR       = $r.Builddir
            SDKCONF   = "%XZ%\" + $r.Sdkconf
        }
        foreach ($k in $want.Keys) {
            $mm = [regex]::Match($blk, ('(?m)^\s*set\s+' + $k + '=(.*?)\s*$'))
            if (-not $mm.Success) { Bad ("build-test-sens.bat 档位 $($r.Tag) 缺 set $k=$($want[$k])") }
            elseif ($mm.Groups[1].Value.Trim() -ne $want[$k]) { Bad ("build-test-sens.bat 档位 $($r.Tag)：set $k=$($mm.Groups[1].Value.Trim())，真源要 $($want[$k])") }
        }
        if ($bad -eq $badBeforeBlock) { Ok ("build-test-sens.bat：档位 $($r.Tag) 的 5 个 set 与真源一致") }
    }
}

# ---- 3) sdkconfig ----------------------------------------------------
foreach ($r in $rows) {
    $p = Join-Path $Root ("esp-spot\example\xiaozhi_wakeword_up\" + $r.Sdkconf)
    if (-not (Test-Path -LiteralPath $p)) { Bad ("档位 $($r.Tag) 的 sdkconfig 不在：$p"); continue }
    $txt = [System.IO.File]::ReadAllText($p)
    $milli = [int][Math]::Round(([double]$r.Thresh) * 1000)
    # config.h 的 #ifndef 回退值：生产 sdkconfig / v0 里没有这些符号时走的就是它们。
    # 期望值 == 回退值 -> "符号不在" 也算一致（并且明确打出来，不让人以为验过了符号本身）。
    if ($txt -match ("(?m)^CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI=" + $milli + "\s*$")) {
        Ok ("$($r.Sdkconf)：THRESHOLD_MILLI=$milli")
    } elseif ($milli -eq 60) {
        Ok ("$($r.Sdkconf)：没有 THRESHOLD_MILLI 符号 -> 走 config.h 回退 60（与真源 $($r.Thresh) 一致）")
    } else {
        Bad ("$($r.Sdkconf) 里没有 CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI=$milli")
    }
    if ($txt -match ("(?m)^CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL=" + $r.Sens + "\s*$")) {
        Ok ("$($r.Sdkconf)：SENS_LEVEL=$($r.Sens)")
    } elseif ($r.Sens -eq 0) {
        Ok ("$($r.Sdkconf)：没有 SENS_LEVEL 符号 -> 走 config.h 回退 0（与真源一致）")
    } else {
        Bad ("$($r.Sdkconf) 里没有 CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL=$($r.Sens)")
    }
    # 摇晃降敏：期望值 = build-test-sens.bat 该档的 set PUSHMG=（第 2 步解析）
    $expPush = $pushMgOf[$r.Tag]
    if (-not $expPush) {
        Skip ("档位 $($r.Tag)：没解析到 set PUSHMG=，跳过摇晃降敏这一项")
    } elseif ($expPush -eq "150") {
        # 150 = 旧值/基线：允许"符号不在"（config.h 回退 150）或显式写 150
        if ($txt -match "(?m)^CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=150\s*$" -or $txt -notmatch "(?m)^CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=") {
            Ok ("$($r.Sdkconf)：摇晃阈值 150 / 回退 150（= 不降敏，与 build-test-sens.bat 的 PUSHMG=150 一致）")
        } else {
            Bad ("$($r.Sdkconf) 该档 PUSHMG=150，sdkconfig 里却写了别的值（只能是 150 或没有这个符号）")
        }
    } else {
        if ($txt -match ("(?m)^CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=" + [regex]::Escape($expPush) + "\s*$")) {
            Ok ("$($r.Sdkconf)：摇晃阈值 PUSH_THRESHOLD_MG=$expPush（与 build-test-sens.bat 的 PUSHMG 一致）")
        } else {
            Bad ("$($r.Sdkconf) 里没有 CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=$expPush（build-test-sens.bat 该档 PUSHMG=$expPush）")
        }
    }
    # 第 1 层播放音量：期望值 = build-test-sens.bat 该档的 set VOLUME= / set VOLPIN=（第 2 步解析）。
    # 70 = 现值/生产缺省：允许"符号不在"（config.h 回退 70）或显式写 70 —— 与生产四份一致。
    $expVol = $volOf[$r.Tag]
    $expPin = $volPinOf[$r.Tag]
    if (-not $expVol -or -not $expPin) {
        Skip ("档位 $($r.Tag)：没解析到 set VOLUME= / set VOLPIN=，跳过播放音量这一项")
    } else {
        $mvol = [regex]::Match($txt, "(?m)^CONFIG_ESP_SPOT_OUTPUT_VOLUME=(\d+)\s*$")
        $pinCfg = $(if ($txt -match "(?m)^CONFIG_ESP_SPOT_OUTPUT_VOLUME_PIN=y\s*$") { "1" } else { "0" })
        $realVol = $(if ($mvol.Success) { $mvol.Groups[1].Value } else { "70" })
        $volSrc = $(if ($mvol.Success) { "CONFIG_ESP_SPOT_OUTPUT_VOLUME=" + $realVol } else { "没有这个符号 -> 走 config.h 回退 70" })
        if ($realVol -ne $expVol) {
            Bad ("$($r.Sdkconf)：第 1 层播放音量对不上 —— build-test-sens.bat 该档 set VOLUME=$expVol，sdkconfig 里是 $volSrc")
        } elseif ($pinCfg -ne $expPin) {
            Bad ("$($r.Sdkconf)：第 1 层播放音量 PIN 对不上 —— build-test-sens.bat 该档 set VOLPIN=$expPin，sdkconfig 里 pin=$pinCfg")
        } elseif ($realVol -eq "70") {
            Ok ("$($r.Sdkconf)：第 1 层播放音量 70 / pin=$expPin（= 生产现值；$volSrc）")
        } else {
            Ok ("$($r.Sdkconf)：第 1 层播放音量 $realVol / pin=$expPin（= 第 1 层拉满 + 开机压过 NVS 旧值；与 build-test-sens.bat 一致）")
        }
    }
}

# 已验收默认档除阈值之外的关键参数也必须完整一致，不能依赖旧 Kconfig 默认值。
$v1b = @($rows | Where-Object { $_.Tag -eq "v1b" })
if ($v1b.Count -ne 1 -or $v1b[0].Thresh -ne "0.045" -or $v1b[0].Sens -ne 9) {
    Bad "已验收默认 v1b 必须 threshold=0.045 / sens_level=9"
} else {
    $acceptedPath = Join-Path $Root ("esp-spot\example\xiaozhi_wakeword_up\" + $v1b[0].Sdkconf)
    if (Test-Path -LiteralPath $acceptedPath) {
        $acceptedText = [System.IO.File]::ReadAllText($acceptedPath)
        $accepted = @{
            TOUCH_CHARGE_TIMES = "234"; TOUCH_SAMPLE_PERIOD_MS = "11"
            TOUCH_FILTER = "y"; TOUCH_ACTIVE_DEBOUNCE = "3"
            BGM_TOUCH_CHANNEL = "7"; BGM_HOLD_MS = "1000"; DEEP_SLEEP_TIMEOUT = "0"
            OUTPUT_VOLUME = "100"; OUTPUT_VOLUME_PIN = "y"
            PUSH_THRESHOLD_MG = "180"; PUSH_MIN_HOLD_MS = "45"; PUSH_GYRO_GATE_DPS = "58"
            SHAKE_THRESHOLD_MG = "1900"; SHAKE_MIN_PEAKS = "3"; SHAKE_COOLDOWN_MS = "700"
            IMU_PUSH_COOLDOWN_MS = "1200"
        }
        foreach ($key in $accepted.Keys) {
            $expected = "CONFIG_ESP_SPOT_" + $key + "=" + $accepted[$key]
            if ($acceptedText -match ("(?m)^" + [regex]::Escape($expected) + "\s*$")) { Ok ("已验收 v1b：" + $expected) }
            else { Bad ("已验收 v1b 缺少或不一致：" + $expected) }
        }
    }
}

# ---- 4) 读数固件（simple_touch）的候选列 ------------------------------
$calPath = Join-Path $Root "esp-spot\example\simple_touch\main\main.c"
if (-not (Test-Path -LiteralPath $calPath)) { Bad "读数固件 main.c 不在" }
else {
    $cal = [System.IO.File]::ReadAllText($calPath)
    $lv = [regex]::Match($cal, "static const float kLevels\[[^\]]*\]\s*=\s*\{([^}]*)\}")
    if (-not $lv.Success) { Bad "读数固件里找不到 kLevels[]（表名变了就说一声）" }
    else {
        $list = @()
        foreach ($tok in ($lv.Groups[1].Value -split ",")) {
            $t = $tok.Trim().TrimEnd("f")
            if ($t -ne "") { $list += [double]$t }
        }
        foreach ($r in $rows) {
            $v = [double]$r.Thresh
            if ($list -contains $v) { Ok ("读数固件：kLevels[] 里有 $($r.Thresh)（档 $($r.Tag)）") }
            else { Bad ("读数固件 kLevels[] 里没有真源的阈值 $($r.Thresh)（档 $($r.Tag)）—— 第 14 项读数会看不到这一档") }
        }
        Write-Host ("         （读数固件候选列：" + (($list | ForEach-Object { $_.ToString("0.000") }) -join " / ") + "）")
    }
}

# ---- 5) 菜单引用同一个真源 -------------------------------------------
$menuPath = Join-Path $Root "ESP-Spot测试菜单.bat"
if (-not (Test-Path -LiteralPath $menuPath)) { Bad "测试菜单不在" }
else {
    $menu = [System.IO.File]::ReadAllText($menuPath, [System.Text.Encoding]::GetEncoding(936))
    if ($menu -match "touch-levels\.txt") { Ok "测试菜单引用 tools\touch-levels.txt（档位真源）" } else { Bad "测试菜单没引用 tools\touch-levels.txt —— 它自己抄了一份档位表？" }
    if ($menu -match "touch-level\.txt") { Ok "测试菜单写/读 C:\AITOY\_tmp\touch-level.txt（第 15 项写、第 16 项读）" } else { Bad "测试菜单里没看到 _tmp\touch-level.txt 这条交接" }
}

# ---- 6) 已编过的 bin（不在就 skip）-----------------------------------
foreach ($r in $rows) {
    if ($SourceOnly) { Skip ("档位 $($r.Tag)：SourceOnly 跳过旧构建产物"); continue }
    $bin = Join-Path $Root ("esp-spot\example\xiaozhi_wakeword_up\" + $r.Builddir + "\xiaozhi.bin")
    if (-not (Test-Path -LiteralPath $bin)) { Skip ("档位 $($r.Tag)：$($r.Builddir)\xiaozhi.bin 不在（没编过，跳过）"); continue }
    $bytes = [System.IO.File]::ReadAllBytes($bin)
    $txt = [System.Text.Encoding]::GetEncoding(28591).GetString($bytes)
    $hit1 = $txt -match ("touch sensitivity: threshold=" + [regex]::Escape($r.Text) + "(?:0)?(?=\s)")
    $hit2 = $txt.Contains("sens level " + $r.Sens + ")")
    if ($hit1 -and $hit2) { Ok ("$($r.Builddir)\xiaozhi.bin：有 threshold=$($r.Text) 与 sens level $($r.Sens)") }
    else { Bad ("$($r.Builddir)\xiaozhi.bin 里 grep 不到 threshold=$($r.Text) / sens level $($r.Sens)（这份 bin 不是这一档）") }
}

# ---- 7) 第 15 项记录的本档位 -----------------------------------------
$sel = Join-Path $Root "_tmp\touch-level.txt"
if ($SourceOnly) { Skip "SourceOnly 跳过历史 _tmp 选档记录" }
elseif (-not (Test-Path -LiteralPath $sel)) { Skip "_tmp\touch-level.txt 不在（第 15 项还没选过档）" }
else {
    $kv = @{}
    foreach ($ln in [System.IO.File]::ReadAllLines($sel)) {
        $l = $ln.Trim()
        if ($l -eq "" -or $l.StartsWith("#")) { continue }
        $i = $l.IndexOf("=")
        if ($i -gt 0) { $kv[$l.Substring(0, $i).Trim()] = $l.Substring($i + 1).Trim() }
    }
    $hit = @($rows | Where-Object { $_.Tag -eq $kv["tag"] })
    if ($kv["tag"] -eq "custom") {
        # 第 15 项的 4 号选项：阈值由用户当场填，真源表里没有这一档（也不该有）。
        # 只查输入本身自洽：阈值是合法范围内的小数，且 threshold_text / builddir 对得上。
        $tv = 0.0
        $isNum = [double]::TryParse($kv["threshold"], [ref]$tv)
        if (-not $isNum -or $tv -lt 0.005 -or $tv -gt 0.06) {
            Bad ("_tmp\touch-level.txt 是自定义档，但 threshold=「" + $kv["threshold"] + "」不是 0.005~0.06 的小数")
        } elseif ([math]::Abs([double]$kv["threshold_text"] - $tv) -gt 0.0005) {
            Bad ("_tmp\touch-level.txt 是自定义档，threshold 与 threshold_text 对不上：" + $kv["threshold"] + " vs " + $kv["threshold_text"])
        } elseif ($kv["builddir"] -ne "build-test-custom") {
            Bad ("_tmp\touch-level.txt 是自定义档，builddir 应是 build-test-custom，实际「" + $kv["builddir"] + "」")
        } else {
            Ok ("_tmp\touch-level.txt 是自定义档（第 15 项 4 号选项）：阈值 " + $kv["threshold"] + "，产物 build-test-custom\，不查真源表（自定义档本来就不在表里）")
        }
    }
    elseif ($hit.Count -ne 1) { Bad ("_tmp\touch-level.txt 的 tag=「" + $kv["tag"] + "」在真源里找不到") }
    else {
        $r = $hit[0]
        $same = ($kv["threshold"] -eq $r.Thresh) -and ($kv["sens_level"] -eq [string]$r.Sens) -and ($kv["builddir"] -eq $r.Builddir)
        if ($same) { Ok ("_tmp\touch-level.txt（第 15 项选的档）与真源一致：tag=$($r.Tag) threshold=$($r.Thresh) sens=$($r.Sens)") }
        else { Bad ("_tmp\touch-level.txt 与真源不一致：文件里 threshold=$($kv["threshold"]) sens=$($kv["sens_level"]) builddir=$($kv["builddir"])，真源 tag=$($r.Tag) threshold=$($r.Thresh) sens=$($r.Sens) builddir=$($r.Builddir)") }
        # 第 15 项顺手记下来的第 1 层播放音量也要跟该档 sdkconfig 对得上（第 16 项验收记录会用它）
        if ($kv["volume"]) {
            $sp = Join-Path $Root ("esp-spot\example\xiaozhi_wakeword_up\" + $r.Sdkconf)
            if (Test-Path -LiteralPath $sp) {
                $stxt = [System.IO.File]::ReadAllText($sp)
                $sm = [regex]::Match($stxt, "(?m)^CONFIG_ESP_SPOT_OUTPUT_VOLUME=(\d+)\s*$")
                $svol = $(if ($sm.Success) { $sm.Groups[1].Value } else { "70" })
                if ($kv["volume"] -ne $svol) {
                    Bad ("_tmp\touch-level.txt 里 volume=$($kv["volume"])，但 $($r.Sdkconf) 是 $svol —— 重跑菜单第 15 项选档（它会重写这两个数）")
                } else {
                    Ok ("_tmp\touch-level.txt 里 volume=$svol（与 $($r.Sdkconf) 一致；第 16 项只记录、不判 PASS/FAIL）")
                }
            }
        } else {
            Skip "_tmp\touch-level.txt 里没有 volume=（第 15 项是老版本写的？重跑一次第 15 项就会带上）"
        }
    }
}

Write-Host ""
if ($bad -gt 0) {
    Write-Host ("[失败] 有 $bad 处与档位真源不一致 —— 上面每条都写了哪一处、差在哪。")
    Write-Host "       改档位就改 tools\touch-levels.txt，然后把这四处对齐（菜单/build-test-sens.bat/sdkconfig/读数固件）。"
    exit 1
}
Write-Host "[OK] 档位真源与菜单、build-test-sens.bat、sdkconfig、读数固件全部一致。"
exit 0
