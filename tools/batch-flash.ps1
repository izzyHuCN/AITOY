# ===================================================================
#  batch-flash.ps1 —— 批量烧录台（插一块板 -> 跑一次：烧固件 + 烧资源包 + 绑智能体 + 回读自检）
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\batch-flash.ps1
#         -> 认串口 + 认板子 MAC -> 到计划表找这块板 -> 打印「将要做什么」确认表
#            **不带 -Yes 一律不烧**（先看一遍，确认没问题再加 -Yes）
#     ... -Yes              真执行：① 烧固件 ② 烧资源包 + 绑智能体 ③ 回读校验
#     ... -DryRun           走完整流程（含云端只读检查），但两条烧录命令只打印、不烧不写
#     ... -Mac d0:cf:13:31:64:48   不探测，按这个 MAC 去计划表找行（显式优先）
#     ... -Port COM7               不探测串口（显式优先）
#     ... -AllowProtected          放行受保护的那块旧测试板（默认一律拒绝）
#
#  它自己不写任何 esptool / idf.py 命令行，全部**复用**现成脚本（唯一实现原则）：
#     串口        tools\find-com-port.ps1     （认不到就报错，绝不猜口）
#     板子 MAC    tools\find-board-mac.ps1    （从 USB 读；认不到就报错，绝不猜板子）
#     角色/语言   tools\doll-identity.ps1     （唯一真源 doll-voice\voices.json）
#     固件        build-console.bat cn|en flash <口>  /  build-test.bat flash <口>
#     资源包+绑定 flash-assets.bat <角色> <语言> <口> <MAC>
#     云端只读    docker exec xiaozhi-esp32-server-db mysql ...（只 SELECT，绝不 UPDATE）
#
#  ⚠ 旧测试板保护闸（本脚本存在的头号理由）
#     受保护 MAC 内置在这里（$ProtectedMacs，默认 d0:cf:13:31:64:4c）——那是用户插回来
#     继续测的那台：烧固件会覆盖它的生产固件、改绑定会让它听起来换了角色。
#     所以：要操作的 MAC 是它 -> 拒绝；**现在插着的板子是它** -> 也拒绝（哪怕 -Mac 指了别的）。
#     想真动它必须显式加 -AllowProtected（用户点名要动才动）。
#
#  副作用边界：真跑会写 ① 板子 flash ② ai_device 的 agent_id（由 flash-assets.bat 写）
#     ③ 本文件末尾追加一行到对账表 ④ 每块板一份日志到 _tmp\batch\。
#     -DryRun / 不带 -Yes 时：一个字都不写（连对账表都不写，免得把"没烧"记成"烧了"）。
#
#  退出码：0 = 成功（或"没带 -Yes"/-DryRun 的只打印）
#          1 = 参数不合法        2 = 计划表读不了
#          3 = 串口认不到        4 = 板子 MAC 认不到
#          5 = 受保护的那块旧测试板（拒绝）
#          6 = 这块板不在计划表里
#          7 = 计划表那一行的内容有问题（角色/语言/固件类型/资源包）
#          8 = 真跑前的检查没过（云端缺 agent / ai_device 缺行 / 连不上库 / 插错板子）
#          9 = 执行中有步骤失败
#
#  用法上的坑（都实测过）：
#    1) 点源 find-board-mac.ps1 会把它的 param 变量（-Mac / -MacList）带进本脚本作用域，
#       把本脚本的 $Mac 清空 —— 所以下面先把参数抄进 $WantMac / $WantPort 再点源。
#    2) 别把参数叫 $args：那是 PowerShell 的自动变量（函数里拿不到自己传的参数，踩过）。
#    3) 计划表是"逗号切列"的朴素 CSV：不支持引号包字段，备注里别写逗号；不要用 Excel 另存。
# ===================================================================
param(
    # 显式指定要处理的板子 MAC（不写 = 从 USB 认；认不到就报错，不猜）
    [string]$Mac = "",
    # 显式指定串口（不写 = 自动识别）
    [string]$Port = "",
    # 计划表 / 对账表
    [string]$Plan = "C:\AITOY\批量烧录计划.csv",
    [string]$Ledger = "C:\AITOY\批量烧录对账.csv",
    # 真执行的开关：不带就只打印
    [switch]$Yes,
    # 只走流程不落地：两条烧录命令换成打印，不写硬件、不写数据库、不写对账表
    [switch]$DryRun,
    # 放行受保护的那块旧测试板
    [switch]$AllowProtected
)

$ErrorActionPreference = "Continue"
$Root = "C:\AITOY"
$Tools = "$Root\tools"
$XZ = "$Root\esp-spot\example\xiaozhi_wakeword_up"

# 受保护 MAC：用户的旧测试板（插回来继续测用的那台）。默认**一律拒绝**烧/改。
# 为什么不放计划表里：计划表是数据、会被人编辑；这条是安全闸，得跟脚本一起走。
$ProtectedMacs = @("d0:cf:13:31:64:4c")

# 云端库（与 flash-assets.bat 同一套：本机自建智控台的 docker 容器）
$DbContainer = "xiaozhi-esp32-server-db"
$DbName = "xiaozhi_esp32_server"
$DbPass = "REDACTED"

# 固件类型 -> 用哪支 .bat、编完的 bin 在哪、这份固件的唤醒语言是什么（配包配错就永远唤不醒）
$FwMap = @{
    "生产中文" = [pscustomobject]@{
        Bat = "build-console.bat"; Args = @("cn", "flash"); Bin = "build-console\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 智控台线路（生产）"
    }
    "生产英文" = [pscustomobject]@{
        Bat = "build-console.bat"; Args = @("en", "flash"); Bin = "build-console-en\xiaozhi.bin"
        LangCode = "en"; Desc = "英文唤醒 + 智控台线路（生产）"
    }
    "测试触摸" = [pscustomobject]@{
        Bat = "build-test.bat"; Args = @("flash"); Bin = "build-test\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 智控台 + 触摸测试映射（IO13=hand_1/2、IO14=foot_1/2）"
    }
    # 2026-09-29 的档（真机反馈：隔毛绒偏钝 + 摇晃太容易触发 -> 后来又说 v2/v2s 调得太猛）：
    #   v1 0.050（晚：主推，每项只动一小步）/ base 0.060 / v2 0.035 / v2s 0.020，
    #   都从 build-test-sens.bat 出；v1 轻微降敏、v2/v2s 成倍降敏。
    #   档位真源只有一份：tools\touch-levels.txt
    #   （测试菜单第 15 项选档、第 16 项验收、第 14 项读数共用同一份）。
    #   自定义阈值请用测试菜单第 15 项 -> 4（要当场填数、要生成 sdkconfig），
    #   本表不提供 —— 计划表里没法写那个数。
    # 2026-09-29 深夜**定稿档** v1b：触摸 0.050（= v1，用户说"恰到好处"不动）、
    # 摇晃只比原始值低一点点（0.18g/45ms/58dps/1.9g/3 峰/700ms/1.2s）、第 1 层播放音量 100 拉满
    # —— 测试菜单第 15 项的默认档（回车即选它）。
    "测试灵敏度v1b" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("v1b", "flash"); Bin = "build-test-v1b\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.050 + 摇晃只比原始低一点点 + 音量100（定稿档）"
    }
    "测试灵敏度v1" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("v1", "flash"); Bin = "build-test-v1\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.050 + 摇晃轻微降敏（上一版，留作对照）"
    }
    "测试灵敏度base" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("base", "flash"); Bin = "build-test-v0\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.060（基线档）"
    }
    "测试灵敏度v2" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("v2", "flash"); Bin = "build-test-v2\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.035 + 摇晃降敏（上次那个，偏猛）"
    }
    "测试灵敏度v2s" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("v2s", "flash"); Bin = "build-test-v2s\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.020 + 摇晃降敏（更灵）"
    }
    # 旧的单变量对照三档（2026-09-29 上午编的，无摇晃降敏）：留给 A/B 对比用
    # 调低；各自编到 build-test-sN\，互不覆盖，也不碰 build-test\。
    # 先跑测试菜单第 14 项读数，再决定烧哪一档 —— 见 \C:\AITOY\触摸灵敏度调试.md
    "测试灵敏度2" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("2", "flash"); Bin = "build-test-s2\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.035（档2）"
    }
    "测试灵敏度3" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("3", "flash"); Bin = "build-test-s3\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.015（档3，含时序加灵敏）"
    }
    "测试灵敏度4" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("4", "flash"); Bin = "build-test-s4\xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.008（档4，含时序加灵敏）"
    }
}

# 两条烧录命令在控制台上只回显"看得出进度"的行；**完整输出一律进日志**
$FwFilter = 'Compiling|Linking|Writing at|Hash of data verified|Leaving|Successfully created|\[OK\]|\[ERROR\]|error:|FAILED|已烧录|烧录'
$PkFilter = 'Writing at|Hash of data verified|\[OK\]|\[失败\]|\[提示\]|\[ERROR\]|板子 MAC|资源包|绑定|esptool'

# ---- 参数先抄一份：下面点源 find-board-mac.ps1 会把它自己的 -Mac 覆盖进来 ----------
$WantMac = $Mac
$WantPort = $Port

# ---- 点源现成工具（三支都只定义函数：不打印、不退出、不碰任何硬件）------------------------
#  find-com-port.ps1   -> Find-AitoyComPort / Format-AitoyPortHint / Get-AitoyComCandidates
#  find-board-mac.ps1  -> Find-AitoyBoardMac / ConvertTo-AitoyMac / Format-AitoyMacHint
#  doll-identity.ps1   -> Get-DollSlots（角色 / 显示名 / 唤醒词 / 语言码 / agent 的唯一真源）
. "$Tools\find-com-port.ps1"
. "$Tools\find-board-mac.ps1"
. "$Tools\doll-identity.ps1"

# ---- 输出 / 日志 ----------------------------------------------------
$script:LogLines = New-Object System.Collections.ArrayList
$script:LogPath = ""
$script:CapPath = ""

function Write-Line([string]$m = "") {
    [void]$script:LogLines.Add($m)
    Write-Host $m
}
function Write-LogOnly([string]$m) { [void]$script:LogLines.Add($m) }
function Flush-BatchLog {
    if (-not $script:LogPath) { return }
    try {
        [System.IO.File]::WriteAllText($script:LogPath, (($script:LogLines -join "`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
    } catch { }
}
function Stop-Batch([int]$code) { Flush-BatchLog; exit $code }

function Format-Size([object]$n) {
    if ($null -eq $n) { return "" }
    return ("{0:N0}" -f [int64]$n)
}

# ---- 云端：只读查询（这条口子永远只跑 SELECT）------------------------------------------------
function Test-DbReady {
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { return $false }
    $out = & docker exec $DbContainer mysql -uroot "-p$DbPass" -N -B --default-character-set=utf8mb4 -e "SELECT 1" 2>&1
    return ($LASTEXITCODE -eq 0 -and (@($out | ForEach-Object { "$_" }) -join "`n") -match '1')
}
function Invoke-DbRead([string]$sql) {
    $out = @(& docker exec $DbContainer mysql -uroot "-p$DbPass" -N -B --default-character-set=utf8mb4 $DbName -e $sql 2>&1)
    $code = $LASTEXITCODE
    $lines = @()
    foreach ($l in $out) {
        $s = "$l"
        if ($s -match 'Using a password on the command line') { continue }
        if ($s.Trim() -eq '') { continue }
        $lines += $s.Trim()
    }
    return [pscustomobject]@{ Ok = ($code -eq 0); Code = $code; Lines = $lines }
}

# ---- 计划表：读 + 找这一行 ---------------------------------------------------------------
function Import-BatchPlan([string]$path) {
    $res = [pscustomobject]@{ Ok = $false; Why = ""; Header = ""; Rows = @() }
    if (-not (Test-Path -LiteralPath $path)) { $res.Why = "计划表不存在：$path"; return $res }
    $rows = New-Object System.Collections.ArrayList
    $seenHeader = $false
    $ln = 0
    foreach ($raw in [System.IO.File]::ReadAllLines($path, [System.Text.Encoding]::UTF8)) {
        $ln++
        $line = $raw.TrimStart([char]0xFEFF).Trim()      # 去 BOM 与两头空白
        if ($line -eq "") { continue }
        if ($line.StartsWith("#")) { continue }           # 说明行 / 模板行 / 注释掉的板子
        if (-not $seenHeader) {
            $seenHeader = $true
            $res.Header = $line
            if (-not $line.StartsWith("板子MAC")) {
                $res.Why = ("计划表第一行（表头）不对：应以「板子MAC,角色slug,语言,固件类型,备注」开头，实际是「{0}」" -f $line)
                return $res
            }
            continue
        }
        $parts = $line -split ',', 5                      # 只切前 4 个逗号：备注里的逗号不切
        $f0 = $parts[0].Trim()
        if ($f0 -eq "") { continue }                      # 空壳行（只写了备注）跳过
        $m = ConvertTo-AitoyMac $f0
        if ($null -eq $m) {
            $hint = ""
            if ($line -match '，') { $hint = "（这一行里有全角逗号「，」—— 列分隔符必须是英文逗号「,」）" }
            $res.Why = ("计划表第 {0} 行的「板子MAC」不是合法 MAC：「{1}」{2}" -f $ln, $f0, $hint)
            return $res
        }
        if (@($rows | Where-Object { $_.Mac -eq $m }).Count -gt 0) {
            $res.Why = ("计划表里 MAC {0} 出现了不止一次（第 {1} 行又写了一遍）—— 同一块板写两行时本脚本不替你挑，请删掉一行" -f $m, $ln)
            return $res
        }
        $role = ""; $lang = ""; $ftype = ""; $note = ""
        if ($parts.Count -gt 1) { $role = $parts[1].Trim() }
        if ($parts.Count -gt 2) { $lang = $parts[2].Trim().ToLower() }
        if ($parts.Count -gt 3) { $ftype = $parts[3].Trim() }
        if ($parts.Count -gt 4) { $note = $parts[4].Trim() }
        [void]$rows.Add([pscustomobject]@{ Line = $ln; Mac = $m; Role = $role; Lang = $lang; FwType = $ftype; Note = $note })
    }
    if (-not $seenHeader) { $res.Why = "计划表里一行内容都没有（连表头都没读到）：$path"; return $res }
    $res.Ok = $true
    $res.Rows = @($rows)
    return $res
}

# ---- 对账表：本批（今天）累计 -----------------------------------------------------------
function Get-LedgerToday([string]$path) {
    $res = [pscustomobject]@{ Total = 0; Ok = 0; Bad = 0 }
    if (-not (Test-Path -LiteralPath $path)) { return $res }
    $today = (Get-Date -Format "yyyy-MM-dd")
    foreach ($line in [System.IO.File]::ReadAllLines($path, [System.Text.Encoding]::UTF8)) {
        $l = $line.TrimStart([char]0xFEFF).Trim()
        if ($l -eq "" -or $l.StartsWith("#")) { continue }
        $p = $l -split ',', 9
        if ($p.Count -lt 8) { continue }
        if (-not $p[0].Trim().StartsWith($today)) { continue }   # 表头第一列是「时间」，不会以今天日期开头
        $res.Total++
        if ($p[5].Trim() -eq "OK" -and $p[6].Trim() -eq "OK" -and $p[7].Trim() -eq "OK") { $res.Ok++ } else { $res.Bad++ }
    }
    return $res
}
function Add-LedgerRow([string]$path, [string[]]$Fields) {
    if (-not (Test-Path -LiteralPath $path)) {
        [System.IO.File]::WriteAllText($path, "时间,板子MAC,角色,语言,固件类型,固件结果,资源包结果,绑定结果,备注`r`n", (New-Object System.Text.UTF8Encoding($true)))
    }
    $line = ($Fields -join ',') + "`r`n"
    [System.IO.File]::AppendAllText($path, $line, (New-Object System.Text.UTF8Encoding($true)))
    return $line
}

# ---- 跑一条 .bat：输出**原样**落进 capture 文件（GBK 字节），边跑边按 GBK 解出来 ----
#  为什么不直接 `& cmd /c` 抓管道：.bat 打的是 GBK 字节，走 PowerShell 管道要靠控制台
#  代码页去解，换个终端就可能把中文变成问号；让 cmd 自己重定向到文件，字节就是它写的字节，
#  读回来按 GBK 解一定对（这也是每块板日志里中文不乱的原因）。
function Invoke-Step([string]$bat, [string[]]$ArgList, [string]$ShowFilter) {
    if (Test-Path -LiteralPath $script:CapPath) { Remove-Item -LiteralPath $script:CapPath -Force }
    $q = [char]34
    $inner = $q + "$Root\$bat" + $q + ' ' + ($ArgList -join ' ') + ' > ' + $q + $script:CapPath + $q + ' 2>&1'
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = "cmd.exe"
    $psi.Arguments = '/c ' + $q + $inner + $q
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $p = [System.Diagnostics.Process]::Start($psi)

    $off = 0
    $pending = ""
    $enc = [System.Text.Encoding]::GetEncoding(936)     # GBK
    while (-not $p.HasExited) {
        Start-Sleep -Milliseconds 500
        if (-not (Test-Path -LiteralPath $script:CapPath)) { continue }
        $fs = $null
        try {
            $fs = New-Object System.IO.FileStream($script:CapPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
            if ($fs.Length -gt $off) {
                [void]$fs.Seek($off, [System.IO.SeekOrigin]::Begin)
                $buf = New-Object byte[] 65536
                $n = $fs.Read($buf, 0, $buf.Length)
                if ($n -gt 0) { $off += $n; $pending += $enc.GetString($buf, 0, $n) }
            }
        } catch { } finally { if ($fs) { $fs.Dispose() } }
        $parts = $pending -split "`r?`n"
        if ($parts.Count -gt 1) {
            for ($i = 0; $i -lt $parts.Count - 1; $i++) {
                Write-LogOnly $parts[$i]
                if ($parts[$i] -match $ShowFilter) { Write-Host ("      | " + $parts[$i]) }
            }
            $pending = $parts[$parts.Count - 1]
        }
    }
    if ($pending.Trim() -ne "") {
        Write-LogOnly $pending
        if ($pending -match $ShowFilter) { Write-Host ("      | " + $pending) }
    }
    return $p.ExitCode
}

# ===================================================================
#  正文
# ===================================================================
Write-Line "============================================================"
Write-Line "  批量烧录台 —— 插一块、跑一次：固件 + 资源包 + 绑定 + 回读自检"
Write-Line "============================================================"
Write-Line ("  计划表：{0}" -f $Plan)
Write-Line ""

# --- 0) 串口（显式优先；不写 = 自动识别，认不到就停，绝不猜）--------------------------------
. "$Tools\find-com-port.ps1"
if ([string]::IsNullOrWhiteSpace($WantPort)) {
    $Port = [string](Find-AitoyComPort)
    if ([string]::IsNullOrWhiteSpace($Port)) {
        Write-Line "[失败] 没找到板子的串口 —— 不猜，先停下。"
        foreach ($l in (Format-AitoyPortHint)) { Write-Line $l }
        Write-Line "       也可以显式指定：-Port COM7"
        Stop-Batch 3
    }
    Write-Line ("  串口    ：{0}（自动识别；要指定就加 -Port COMx）" -f $Port)
} else {
    $Port = $WantPort.Trim().ToUpper()
    if ($Port -notmatch '^COM\d+$') {
        Write-Line ("[失败] -Port 给的不是个串口名：{0}（应形如 COM7）" -f $WantPort)
        Stop-Batch 1
    }
    $here = @(Get-AitoyComCandidates | Where-Object { $_.Port -eq $Port })
    if ($here.Count -eq 0) {
        Write-Line ("  [注意] -Port {0} 现在不在系统里（板子在深睡时 USB 口会整个消失）—— 按你指定的口继续，成不成看那一步的输出" -f $Port)
    } else {
        Write-Line ("  串口    ：{0}（你指定的）" -f $Port)
    }
}

# --- 1) 板子 MAC（显式优先；不写 = 从 USB 认，认不到就停，绝不猜）--------------------------
. "$Tools\find-board-mac.ps1"
$detected = [string](Find-AitoyBoardMac)
$macWhy = $script:AitoyMacWhy
if ([string]::IsNullOrWhiteSpace($WantMac)) {
    if ([string]::IsNullOrWhiteSpace($detected)) {
        Write-Line "[失败] 认不出现在插着的是哪块板子 —— 不猜，先停下。"
        foreach ($l in (Format-AitoyMacHint)) { Write-Line $l }
        Write-Line "       （USB 插好、别用纯充电线、同时只插一块板；也可以 -Mac d0:cf:13:31:64:48 显式指定）"
        Stop-Batch 4
    }
    $Mac = $detected
    Write-Line ("  板子 MAC：{0}（从 USB 认出来的）" -f $Mac)
} else {
    $fixed = ConvertTo-AitoyMac $WantMac
    if ($null -eq $fixed) {
        Write-Line ("[失败] -Mac 给的不是个合法 MAC：{0}" -f $WantMac)
        Write-Line "       应形如 d0:cf:13:31:64:48（12 位十六进制；冒号/横杠/不写分隔符都认）"
        Stop-Batch 1
    }
    $Mac = $fixed
    Write-Line ("  板子 MAC：{0}（你指定的）" -f $Mac)
}

# --- 2) 旧测试板保护闸（第一道，也是最重要的一道）------------------------------------------
$macProtected = ($ProtectedMacs -contains $Mac)
$detProtected = ($detected -ne "" -and ($ProtectedMacs -contains $detected))
if ($macProtected -or $detProtected) {
    if (-not $AllowProtected) {
        Write-Line ""
        Write-Line "============================================================"
        Write-Line "  [拒绝] 这是你的旧测试板 —— 按你的要求不烧、不改绑定"
        Write-Line "============================================================"
        if ($macProtected) { Write-Line ("  要操作的板子：{0}  正好是受保护的那块（{1}）" -f $Mac, ($ProtectedMacs -join ' / ')) }
        if ($detProtected) { Write-Line ("  现在插着的板子：{0}  也正好是受保护的那块（{1}）" -f $detected, ($ProtectedMacs -join ' / ')) }
        Write-Line ""
        Write-Line "  这块是你插回来继续测的那台（DB 里 dev_d0cf1331644c，现绑 ag_santa_zh）："
        Write-Line "    烧固件会把它的生产固件覆盖掉；改绑定会让它听起来换了个角色。"
        Write-Line ""
        Write-Line "  确实要动它（比如真要把测试固件烧给它）—— 显式点名，加 -AllowProtected："
        Write-Line "     powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\batch-flash.ps1 -AllowProtected"
        Write-Line "  只是想烧别的板子、它恰好在旁边插着 —— 拔掉它，插上要烧的那块，再跑本脚本。"
        Stop-Batch 5
    }
    Write-Line ""
    Write-Line ("  [已放行] -AllowProtected 生效：受保护的那块旧测试板（{0}）—— 出了事是你点名要动的。" -f ($ProtectedMacs -join ' / '))
}

# 插着的板子与要操作的板子不是同一块：真跑会拦下（免得"以为在烧新板、其实把旧板覆了"）
$mismatch = ($detected -ne "" -and $detected -ne $Mac)
if ($mismatch) {
    Write-Line ""
    Write-Line ("  [注意] 现在插着的是 {0}，而这次要操作的是 {1} —— 两块不是同一块。" -f $detected, $Mac)
    Write-Line "         真跑（-Yes）会被拦下，免得烧错板子；要烧哪块就把哪块插上再跑。"
} elseif ($detected -eq "" -and $WantMac -ne "") {
    Write-Line ("  [注意] 没认出 USB 上插着哪块板（{0}）—— 按 -Mac 指定的继续。" -f $macWhy)
}

# --- 3) 到计划表里找这块板 -----------------------------------------------------------------
$planRes = Import-BatchPlan $Plan
if (-not $planRes.Ok) {
    Write-Line ""
    Write-Line ("[失败] 计划表读不了：{0}" -f $planRes.Why)
    Stop-Batch 2
}
$hit = @($planRes.Rows | Where-Object { $_.Mac -eq $Mac })
if ($hit.Count -eq 0) {
    Write-Line ""
    Write-Line "============================================================"
    Write-Line ("  [失败] 这块板不在计划表里：{0}" -f $Mac)
    Write-Line "============================================================"
    Write-Line ("  计划表：{0}（现在共 {1} 块板）" -f $Plan, $planRes.Rows.Count)
    if ($planRes.Rows.Count -gt 0) {
        Write-Line "  表里已有的板子："
        foreach ($r in $planRes.Rows) {
            Write-Line ("     {0}   {1}/{2}   {3}   {4}" -f $r.Mac, $r.Role, $r.Lang, $r.FwType, $r.Note)
        }
    }
    Write-Line ""
    Write-Line "  下一步（二选一）："
    Write-Line "    1) 新板：先按流程让它配网 -> 联网跑一次（云端会自动在 ai_device 给它建行），"
    Write-Line "       再把它的 MAC 加进计划表：复制表里「# 模板」那一行，去掉开头的 #，填好 5 列存盘。"
    Write-Line "    2) 加过行的：核对 MAC 写法（脚本比对的是小写冒号那种：d0:cf:13:31:64:48）。"
    Write-Line "  一个字都没烧、一个字都没改。"
    Stop-Batch 6
}
$row = $hit[0]
Write-Line ("  计划表行：第 {0} 行 —— {1} / {2} / {3}" -f $row.Line, $row.Role, $row.Lang, $row.FwType)

# --- 4) 这一行能不能烧（角色 / 语言 / 固件类型 / 资源包 / 固件与包的语言搭配）-----------------
$problems = New-Object System.Collections.ArrayList   # 拦路问题：真跑前必须先解决
$warns = New-Object System.Collections.ArrayList      # 只提醒

$allSlots = @(Get-DollSlots)
$slot = $null
if ($allSlots.Count -eq 0) {
    [void]$problems.Add("读不到 doll-voice\voices.json（角色/唤醒词/语言的唯一真源）—— 先确认这个文件在")
} else {
    $slot = @($allSlots | Where-Object { $_.Role -ceq $row.Role -and $_.Lang -ieq $row.Lang })[0]
}

if ($row.Role -eq "") { [void]$problems.Add("计划表第 $($row.Line) 行的「角色slug」是空的") }
if ($row.Lang -eq "") { [void]$problems.Add("计划表第 $($row.Line) 行的「语言」是空的") }
elseif (@("zh", "en", "es") -notcontains $row.Lang) { [void]$problems.Add(("语言「{0}」不认（只能是 zh / en / es）" -f $row.Lang)) }
if ($row.FwType -eq "") { [void]$problems.Add("计划表第 $($row.Line) 行的「固件类型」是空的") }
elseif (-not $FwMap.ContainsKey($row.FwType)) { [void]$problems.Add(("固件类型「{0}」不认（只能是 生产中文 / 生产英文 / 测试触摸 / 测试灵敏度v1b / 测试灵敏度v1 / 测试灵敏度base / 测试灵敏度v2 / 测试灵敏度v2s / 测试灵敏度2 / 测试灵敏度3 / 测试灵敏度4）" -f $row.FwType)) }
if ($allSlots.Count -gt 0 -and $row.Role -ne "" -and $row.Lang -ne "" -and $null -eq $slot) {
    $roles = @($allSlots | ForEach-Object { $_.Role } | Select-Object -Unique)
    [void]$problems.Add(("角色/语言这一对在 voices.json 里没有：「{0}/{1}」—— 可选角色：{2}" -f $row.Role, $row.Lang, ($roles -join ', ')))
}

$packPath = "$Root\doll-voice\packs\{0}-{1}-assets.bin" -f $row.Role, $row.Lang
if ($row.Role -ne "" -and $row.Lang -ne "" -and -not (Test-Path -LiteralPath $packPath)) {
    [void]$problems.Add(("资源包不存在：{0}（先生成：powershell -File C:\AITOY\doll-voice\build-pack.ps1 -Role {1} -Lang {2}）" -f $packPath, $row.Role, $row.Lang))
}

$fw = $null
$fwBinPath = ""
if ($FwMap.ContainsKey($row.FwType)) {
    $fw = $FwMap[$row.FwType]
    $fwBinPath = Join-Path $XZ $fw.Bin
    # 固件唤醒语言 与 包的语言码 必须同源：不然唤醒词注册得上、却永远唤不醒（最贵的那种错）
    if ($null -ne $slot -and $slot.LangCode -ne $fw.LangCode) {
        [void]$problems.Add(("固件类型「{0}」是 {1} 唤醒的固件，而 {2}/{3} 这份包的固件语言是 {4} —— 这两个配一起永远唤不醒" -f `
            $row.FwType, $fw.LangCode, $row.Role, $row.Lang, $slot.LangCode))
    }
    if ($row.FwType.StartsWith("测试") -and $row.Lang -ne "zh") {
        [void]$problems.Add(("固件类型是「{1}」，而语言是 {0} —— 这些测试固件都是**中文唤醒**的，只对 zh 有意义" -f $row.Lang, $row.FwType))
    }
    if (-not (Test-Path -LiteralPath $fwBinPath)) {
        [void]$warns.Add(("现在还没有编好的 {0}（{1}）—— 真跑时那一步会先编译再烧，时间会长一点（约 3~5 分钟）" -f $fw.Bin, $fwBinPath))
    }
}

# --- 5) 云端只读检查：agent 在不在、这块板的行在不在（都不写，只 SELECT）---------------------
$agent = ""
if ($null -ne $slot) { $agent = $slot.Agent }
elseif ($row.Role -ne "" -and $row.Lang -ne "") { $agent = "ag_{0}_{1}" -f $row.Role, $row.Lang }

$dbReady = Test-DbReady
$agentCnt = ""
$devCnt = ""
if (-not $dbReady) {
    [void]$problems.Add("连不上云端库（docker 容器 $DbContainer 没起？先跑测试菜单第 8 项）—— 回读校验做不了，这次不烧")
} else {
    if ($agent -ne "") {
        $q1 = Invoke-DbRead ("SELECT COUNT(*) FROM ai_agent WHERE id='{0}'" -f $agent)
        if ($q1.Lines.Count -gt 0) { $agentCnt = $q1.Lines[0] }
        if ($agentCnt -ne "1") { [void]$problems.Add(("云端没有智能体 {0}（查库结果：{1}）—— 先跑测试菜单第 1 项（选 {2}+{3}）或第 12 项（音色矩阵同步）把它建出来" -f $agent, $(if ($agentCnt -eq "") { "查不到" } else { $agentCnt }), $row.Role, $row.Lang)) }
    }
    $q2 = Invoke-DbRead ("SELECT COUNT(*) FROM ai_device WHERE mac_address='{0}'" -f $Mac)
    if ($q2.Lines.Count -gt 0) { $devCnt = $q2.Lines[0] }
    if ($devCnt -ne "1") {
        [void]$problems.Add(("ai_device 里还没有这块板子的行（MAC {0}）—— 新板要先配网、上电联网跑一次，云端才会自动给它建行；建完再回来跑本脚本" -f $Mac))
    }
}
if ($mismatch) { [void]$problems.Add(("-Mac 指定的板子（{0}）和现在插着的板子（{1}）不是同一块 —— 要烧哪块就把哪块插上" -f $Mac, $detected)) }

# --- 5b) 日志文件先定名（确认表里要打出来；此刻只是算路径，不建文件）--------------------------
#  <MAC 12 位>-<时间戳>.log —— ai_device 那种带冒号的 MAC 写法不能进文件名（Windows 不允许）
$mac12 = ($Mac -replace '[^0-9a-f]', '')
$batchDir = "$Root\_tmp\batch"
if (-not (Test-Path -LiteralPath $batchDir)) { New-Item -ItemType Directory -Path $batchDir -Force | Out-Null }
$script:CapPath = Join-Path $batchDir ("_step-" + $mac12 + ".cap")
$script:LogPath = Join-Path $batchDir ("{0}-{1}.log" -f $mac12, (Get-Date -Format "yyyyMMdd-HHmmss"))
$runStamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$logHead = New-Object System.Collections.ArrayList
# 注意：方法调用的括号里逗号是"参数分隔符"，所以 -f 的整个表达式必须再套一层括号，
#       否则 -f 只拿到第一个参数，报"索引必须小于参数列表大小"（踩过）。
[void]$logHead.Add(("=== 批量烧录台 {0} ===" -f $runStamp))
[void]$logHead.Add(("板子MAC={0} 串口={1} 角色={2} 语言={3} 固件类型={4} 计划表第{5}行" -f $Mac, $Port, $row.Role, $row.Lang, $row.FwType, $row.Line))
[void]$logHead.Add(("模式={0}" -f $(if ($DryRun) { "-DryRun（不烧不写）" } elseif (-not $Yes) { "只打印（没带 -Yes）" } else { "真执行（-Yes）" })))
[void]$logHead.Add(("日志={0}" -f $script:LogPath))
[void]$logHead.Add("")
$script:LogLines.InsertRange(0, $logHead)

# --- 6) 确认表 -----------------------------------------------------------------------------
Write-Line ""
Write-Line "============================================================"
Write-Line "  将要做什么（这一块板）"
Write-Line "============================================================"
Write-Line ("  板子 MAC    ：{0}   {1}" -f $Mac, $(if ($WantMac -eq "") { "（从 USB 认出来的）" } else { "（你指定的）" }))
Write-Line ("  串口        ：{0}" -f $Port)
Write-Line ("  受保护闸    ：通过（受保护的是 {0}；要动它得显式加 -AllowProtected）" -f ($ProtectedMacs -join ' / '))
Write-Line ("  角色 / 语言 ：{0} / {1}{2}" -f $row.Role, $row.Lang, $(if ($null -ne $slot) { "   （" + $slot.Display + " · " + $slot.Lang + "，唤醒词 " + $slot.Wake + "）" } else { "" }))
Write-Line ("  固件类型    ：{0}" -f $row.FwType)
if ($null -ne $fw) {
    Write-Line ("  要烧的固件  ：{0} {1}" -f $fw.Bat, (($fw.Args + @($Port)) -join ' '))
    Write-Line ("                -> {0}" -f $fw.Desc)
    if (Test-Path -LiteralPath $fwBinPath) {
        $fi = Get-Item -LiteralPath $fwBinPath
        Write-Line ("                bin：{0}（{1} 字节，{2}）" -f $fwBinPath, (Format-Size $fi.Length), $fi.LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss"))
    } else {
        Write-Line ("                bin：{0}（现在还没有，真跑时先编译）" -f $fwBinPath)
    }
}
Write-Line ("  要烧的资源包：{0}" -f $packPath)
if (Test-Path -LiteralPath $packPath) {
    $pi = Get-Item -LiteralPath $packPath
    Write-Line ("                {0} 字节，{1}" -f (Format-Size $pi.Length), $pi.LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss"))
}
Write-Line ("  烧完绑的 agent：{0}{1}" -f $agent, $(if ($agentCnt -eq "1") { "（云端已有这个智能体）" } elseif ($dbReady) { "（云端查不到这个智能体）" } else { "（连不上库，没查）" }))
Write-Line ("  回读校验    ：SELECT agent_id FROM ai_device WHERE mac_address='{0}'  应为 {1}" -f $Mac, $agent)
Write-Line ("  计划表备注  ：{0}" -f $row.Note)
Write-Line ("  完整日志    ：{0}" -f $script:LogPath)
Write-Line "------------------------------------------------------------"
if ($problems.Count -eq 0) {
    Write-Line "  [OK] 没有拦路的问题 —— 加 -Yes 就能开烧。"
} else {
    Write-Line ("  [真跑前得先解决 {0} 件事]" -f $problems.Count)
    $i = 0
    foreach ($p in $problems) { $i++; Write-Line ("   {0}) {1}" -f $i, $p) }
}
foreach ($w in $warns) { Write-Line ("  [提醒] {0}" -f $w) }
Write-Line "============================================================"

# --- 7) 只打印不执行：-DryRun / 没带 -Yes ---------------------------------------------------
if ($DryRun -or (-not $Yes)) {
    $why = if ($DryRun) { "-DryRun" } else { "没带 -Yes" }
    Write-Line ""
    Write-Line "------------------------------------------------------------"
    Write-Line ("  [{0}] 只打印，不执行 —— 下面两条命令就是真跑时会敲的" -f $why)
    Write-Line "------------------------------------------------------------"
    if ($null -ne $fw) {
        Write-Line ("  [1/3] 烧固件（约 3~5 分钟：先编译再烧）")
        Write-Line ("        cmd /c `"{0}\{1}`" {2}" -f $Root, $fw.Bat, (($fw.Args + @($Port)) -join ' '))
    }
    Write-Line ("  [2/3] 烧资源包 + 绑智能体（约 1 分钟）")
    Write-Line ("        cmd /c `"{0}\flash-assets.bat`" {1} {2} {3} {4}" -f $Root, $row.Role, $row.Lang, $Port, $Mac)
    Write-Line ("  [3/3] 回读校验（只读）")
    Write-Line ("        SELECT agent_id FROM ai_device WHERE mac_address='{0}'   应为 {1}" -f $Mac, $agent)
    Write-Line ""
    Write-Line ("  真跑：把 {0} 去掉、加上 -Yes —— 两个字都没写：没烧固件、没烧包、没改绑定、没写对账表。" -f $why)
    if ($problems.Count -gt 0) {
        Write-Line ("  （上面那 {0} 件事没解决之前，真跑会被拦下 —— 这是故意的）" -f $problems.Count)
    }
    Write-Line ""
    Write-Line "  下一块怎么插：拔掉这块 -> 插上下一块新板 -> 先配网、等它联网建行 -> 再跑一次本脚本（先不加 -Yes 看一遍，再加 -Yes 烧）。"
    Stop-Batch 0
}

# --- 8) 真跑前最后一道：拦路的问题没解决就先停下 ---------------------------------------------
if ($problems.Count -gt 0) {
    Write-Line ""
    Write-Line ("[失败] 真跑前的检查没过（{0} 件事）—— 一个字都没烧、一个字都没改。" -f $problems.Count)
    Stop-Batch 8
}

# --- 9) 执行 -------------------------------------------------------------------------------
Write-Line ""
Write-Line ("  日志：{0}（本次完整输出都在里面）" -f $script:LogPath)
Write-Line ""

$fwResult = "未执行"
$pkResult = "未执行"
$bindResult = "未执行"
$failed = New-Object System.Collections.ArrayList

# ① 固件
Write-Line "------------------------------------------------------------"
Write-Line ("  [1/3] 烧固件：{0} {1}（先编译再烧，约 3~5 分钟；板子会自己重启一次）" -f $fw.Bat, (($fw.Args + @($Port)) -join ' '))
Write-Line "------------------------------------------------------------"
$code = Invoke-Step $fw.Bat ($fw.Args + @($Port)) $FwFilter
$txt = ""
if (Test-Path -LiteralPath $script:CapPath) { $txt = [System.IO.File]::ReadAllText($script:CapPath, [System.Text.Encoding]::GetEncoding(936)) }
if ($code -eq 0 -and $txt -match '\[OK\]\s*已烧录') {
    $fwResult = "OK"
    Write-Line ("  [OK] 固件烧完（exit 0）—— {0}" -f $fw.Desc)
} elseif ($code -eq 0) {
    $fwResult = "未确证"
    [void]$failed.Add("固件")
    Write-Line "  [失败] 退出码是 0，但输出里没见到「[OK] 已烧录」—— 不敢算成功，请重跑一次（完整输出见日志）。"
} else {
    $fwResult = ("失败(exit {0})" -f $code)
    [void]$failed.Add("固件")
    Write-Line ("  [失败] 固件这一步没成功（exit {0}）—— 常见原因：板子在深睡（敲一下 / 按 KEY）、串口被监视器占着、USB 线接触不良。" -f $code)
    Write-Line "         修好后重跑本脚本即可；后面两步这次不再往下跑（免得留下「固件换了一半」的板子）。"
}

# ② 资源包 + 绑定（只在固件成功之后做）
if ($fwResult -eq "OK") {
    Write-Line ""
    Write-Line "------------------------------------------------------------"
    Write-Line ("  [2/3] 烧资源包 + 绑智能体：flash-assets.bat {0} {1} {2} {3}（约 1 分钟）" -f $row.Role, $row.Lang, $Port, $Mac)
    Write-Line "------------------------------------------------------------"
    $pkArgs = @($row.Role, $row.Lang, $Port, $Mac)
    $code = Invoke-Step "flash-assets.bat" $pkArgs $PkFilter
    $txt = ""
    if (Test-Path -LiteralPath $script:CapPath) { $txt = [System.IO.File]::ReadAllText($script:CapPath, [System.Text.Encoding]::GetEncoding(936)) }
    if ($code -eq 0 -and $txt -match '\[OK\]\s*资源包已写入') {
        $pkResult = "OK"
        Write-Line "  [OK] 资源包已写入（exit 0）"
    } else {
        $pkResult = ("失败(exit {0})" -f $code)
        [void]$failed.Add("资源包")
        Write-Line ("  [失败] 资源包这一步没成功（exit {0}）—— 完整输出见日志；常见原因：板子深睡 / 串口被占 / 资源包缺失 / 写入没通过校验。" -f $code)
    }
}

# ③ 回读校验（只读 SELECT）
Write-Line ""
Write-Line "------------------------------------------------------------"
Write-Line "  [3/3] 回读校验（只读）"
Write-Line "------------------------------------------------------------"
$q = Invoke-DbRead ("SELECT agent_id FROM ai_device WHERE mac_address='{0}'" -f $Mac)
$readBack = ""
if ($q.Lines.Count -gt 0) { $readBack = $q.Lines[0] }
if ($readBack -eq $agent -and $agent -ne "") {
    $bindResult = "OK"
    Write-Line ("  [OK] 云端绑定 = {0}（回读确认）" -f $readBack)
} else {
    $bindResult = ("失败(回读={0})" -f $(if ($readBack -eq "") { "空" } else { $readBack }))
    [void]$failed.Add("绑定")
    Write-Line ("  [失败] 云端绑定对不上：回读 = {0}（应为 {1}）" -f $(if ($readBack -eq "") { "空（这一行可能不在 ai_device 里）" } else { $readBack }), $agent)
    Write-Line ("         手工修：docker exec {0} mysql -uroot -p{1} -N -B --default-character-set=utf8mb4 {2} -e `"UPDATE ai_device SET agent_id='{3}' WHERE mac_address='{4}'`"" -f $DbContainer, $DbPass, $DbName, $agent, $Mac)
}

# --- 10) 对账表 + 汇总 ---------------------------------------------------------------------
$note = $row.Note
$logName = Split-Path -Leaf $script:LogPath
if ($note -eq "") { $note = "日志=_tmp\batch\$logName" } else { $note = "{0} ｜ 日志=_tmp\batch\{1}" -f $note, $logName }
$ledgerLine = Add-LedgerRow $Ledger @($runStamp, $Mac, $row.Role, $row.Lang, $row.FwType, $fwResult, $pkResult, $bindResult, $note)
Write-Line ""
Write-Line ("  对账表追加一行 -> {0}" -f $Ledger)
Write-Line ("     {0}" -f $ledgerLine.TrimEnd())

$led = Get-LedgerToday $Ledger
Write-Line ""
Write-Line "============================================================"
Write-Line "  本批汇总"
Write-Line "============================================================"
if ($failed.Count -eq 0) {
    Write-Line ("  这块板：成功 —— 固件 {0} / 资源包 {1} / 绑定 {2}" -f $fwResult, $pkResult, $bindResult)
} else {
    Write-Line ("  这块板：失败 —— 没过的步骤：{0}" -f ($failed -join '、'))
    Write-Line ("           固件 {0} / 资源包 {1} / 绑定 {2}" -f $fwResult, $pkResult, $bindResult)
}
Write-Line ("  今天累计（对账表）：共 {0} 块 —— 成功 {1} / 失败 {2}" -f $led.Total, $led.Ok, $led.Bad)
Write-Line ("  日志：{0}" -f $script:LogPath)
Write-Line "------------------------------------------------------------"
Write-Line "  下一块怎么插：拔掉这块 -> 插上下一块新板 -> 先配网、等它联网建行 -> 再跑一次本脚本"
Write-Line "               （先不加 -Yes 看一遍确认表，再加 -Yes 烧）。"
Write-Line "============================================================"

if (Test-Path -LiteralPath $script:CapPath) { Remove-Item -LiteralPath $script:CapPath -Force -ErrorAction SilentlyContinue }
Flush-BatchLog
if ($failed.Count -eq 0) { exit 0 } else { exit 9 }
