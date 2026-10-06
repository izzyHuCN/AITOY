# -*- coding: utf-8 -*-
# 生成 tools\touch-test-verify.ps1（UTF-8 BOM + LF，与 tools 下其它 .ps1 一致）
content = r'''# ===================================================================
#  玩偶触摸测试 · 自动验收（测试菜单第 16 项）
#
#     powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\touch-test-verify.ps1
#     ... -Port COM7              显式指定串口（不写 = 自动识别板子）
#     ... -BootSeconds 25         开机日志窗口（默认 25 秒，会复位板子）
#     ... -ActionSeconds 90       动作窗口（默认 90 秒，不再复位板子）
#     ... -Role santa -Lang zh    要验收的那一套（默认 santa·zh）
#     ... -SkipDocker             不查云端（本机没起 Docker 时用）
#     ... -Quiet                  抓串口时不实时刷屏（日志照样写文件）
#
#  它做什么：把菜单第 15 项那份"靠人肉对日志"的验收，变成一键跑完的 14 条判据 ——
#     A0   云端绑定回读（SQL 只读；**不看身份卡**，身份卡是静态拼的）
#     A1a  开机日志：资源包完整度（16/16 clips + 3 bgm）
#     A1b  开机日志：这确实是测试映射固件（两行 TOUCH TEST MAPPING / touch pads ready）
#     A1c  开机日志：板子身份与线路（CustomWakeWord 回查 voices.json + OTA server in use）
#     A2   唤醒（Wake word detected -> play wake.ogg -> 方案B 上行静音窗 >= wake.ogg 时长）
#     A3a  IO13 肚子点 -> hand_1 / hand_2 轮播
#     A3b  IO14 脖子点 -> foot_1 / foot_2 轮播
#     A3c  IO3  鼻子点短按 -> nose_1
#     A3d  IO3  鼻子点长按 -> nose_long
#     A3e  IO9  帽子点 -> hat_1
#     A3f  IO7  音乐点 -> bgm pad + bgm_N
#     A4   摇晃（IMU push -> 上行唤醒 ҉up -> play wake.ogg；本版口径：不播手势专属语音）
#     A5   云端对话（串口 >> ASR / << 回复 + docker [aitoy] 同源后期已装配 voice=<本套音色>）
#     A6   反向项：本地台词**不应**逐字出现在云端 ASR 里（方案B 生效的判据）
#
#  每条都把**原始日志行**打出来当证据（不是只给结论）；有 FAIL 时给常见原因。
#  验收记录写到 C:\AITOY\christmas-assets\touch-test-verify-<时间戳>.md。
#
#  退出码：0 = 全部 PASS；1 = 有 FAIL；2 = 无 FAIL 但有条目没观察到；3 = 串口认不到 / 打不开
#  本文件只"看"：抓串口、读日志、SELECT 数据库 —— 不烧录、不改绑定、不写设备。
#  没验到的一律写"未观察到"，不猜、不编。
# ===================================================================
param(
    [string]$Port = "",
    [int]$BootSeconds = 25,
    [int]$ActionSeconds = 90,
    [int]$LeadSeconds = 10,
    [string]$Role = "santa",
    [string]$Lang = "zh",
    [string]$DeviceId = "d0:cf:13:31:64:4c",
    [string]$Root = "C:\AITOY",
    [string]$OutDir = "",
    [switch]$SkipDocker,
    [switch]$NoReset,
    [string]$BootLog = "",
    [string]$ActionLog = "",
    [switch]$Quiet,
    [switch]$NoReport
)

$ErrorActionPreference = "Continue"
. (Join-Path $Root "tools\doll-identity.ps1")

if ([string]::IsNullOrWhiteSpace($OutDir)) { $OutDir = Join-Path $Root "christmas-assets" }
$Stamp    = Get-Date -Format "yyyyMMdd-HHmmss"
$Bar      = "============================================================"
$Bar2     = "------------------------------------------------------------"
$UpWake   = ("{0}up" -f [char]0x0489)   # 上行唤醒占位词（BOOT 键 / 摇晃），见 board kUplinkWakeWord
$Slot     = ("{0}-{1}" -f $Role, $Lang)
$Agent    = ("ag_{0}_{1}" -f $Role, $Lang)

$script:Checks = New-Object System.Collections.ArrayList
$script:Fail   = $false

function Say([string]$m) { Write-Host $m }
function Add-Check {
    param([string]$Id, [string]$Name, [string]$State, $Evidence = @(), [string]$Why = "")
    [void]$script:Checks.Add([pscustomobject]@{ Id = $Id; Name = $Name; State = $State; Evidence = @($Evidence); Why = $Why })
    if ($State -eq "FAIL") { $script:Fail = $true }
}
function Format-State([string]$s) {
    switch ($s) {
        "PASS" { return "[PASS]" }
        "FAIL" { return "[FAIL]" }
        default { return "[未观察到]" }
    }
}
function Read-LogText([string]$p) {
    if ([string]::IsNullOrWhiteSpace($p)) { return "" }
    if (-not (Test-Path -LiteralPath $p)) { return "" }
    try { return [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8) } catch { return "" }
}
# 取"整行"匹配（返回原始行，当证据用）
function Get-MatchedLines {
    param([string]$Text, [string]$Pattern)
    $out = New-Object System.Collections.ArrayList
    if ([string]::IsNullOrEmpty($Text)) { return @() }
    foreach ($m in [regex]::Matches($Text, $Pattern)) { [void]$out.Add($m.Value.Trim()) }
    return @($out)
}
# 取捕获组 1..N（每次匹配一行）
function Get-Captured {
    param([string]$Text, [string]$Pattern, [int]$Group = 1)
    $out = New-Object System.Collections.ArrayList
    if ([string]::IsNullOrEmpty($Text)) { return @() }
    foreach ($m in [regex]::Matches($Text, $Pattern)) { [void]$out.Add($m.Groups[$Group].Value.Trim()) }
    return @($out)
}

# ---- 方案B：本地音频播放期间的"上行静音窗"（成对：playing->muted / finished->resumed）----
function Get-MuteWindows([string]$Text) {
    $ev = New-Object System.Collections.ArrayList
    $pat = '(?m)^\s*[IWEDV]\s*\((\d+)\).*?local clip (playing|finished) -> upstream (muted|resumed)'
    foreach ($m in [regex]::Matches($Text, $pat)) {
        [void]$ev.Add([pscustomobject]@{ Ms = [int]$m.Groups[1].Value; State = $m.Groups[2].Value })
    }
    $win = New-Object System.Collections.ArrayList
    $open = $null
    foreach ($e in $ev) {
        if ($e.State -eq "playing") { $open = $e.Ms; continue }
        if ($e.State -eq "finished" -and $null -ne $open) {
            [void]$win.Add([pscustomobject]@{
                StartMs = $open; EndMs = $e.Ms
                Seconds = [math]::Round(($e.Ms - $open) / 1000.0, 2)
            })
            $open = $null
        }
    }
    return @($win)
}
# wake.ogg 等片段的期望总时长（秒）：从 christmas-assets\clip-audit-final.csv 取；取不到返回 -1（不判时长）
function Get-ClipSeconds([string]$SlotName, [string]$Clip) {
    $p = Join-Path $OutDir "clip-audit-final.csv"
    if (-not (Test-Path -LiteralPath $p)) { return -1.0 }
    try {
        foreach ($r in @(Import-Csv -LiteralPath $p -Encoding UTF8)) {
            if (([string]$r.'槽位').Trim() -eq $SlotName -and ([string]$r.'片段').Trim() -eq $Clip) {
                $v = 0.0
                if ([double]::TryParse(([string]$r.'总时长'), [ref]$v)) { return $v }
            }
        }
    } catch { }
    return -1.0
}
# 只留落在 [From,To] 里的 docker 行（行首是 YYMMDD HH:MM:SS，容器与本机同一时钟）
function Get-DockerWindowLines {
    param([string]$Text, [datetime]$From, [datetime]$To)
    $out = New-Object System.Collections.ArrayList
    if ([string]::IsNullOrEmpty($Text)) { return @() }
    foreach ($ln in ($Text -split "\r?\n")) {
        $m = [regex]::Match($ln, '^(\d{2})(\d{2})(\d{2}) (\d{2}):(\d{2}):(\d{2})')
        if (-not $m.Success) { continue }
        try {
            $t = Get-Date -Year (2000 + [int]$m.Groups[1].Value) -Month ([int]$m.Groups[2].Value) -Day ([int]$m.Groups[3].Value) `
                           -Hour ([int]$m.Groups[4].Value) -Minute ([int]$m.Groups[5].Value) -Second ([int]$m.Groups[6].Value)
        } catch { continue }
        if ($t -ge $From -and $t -le $To) { [void]$out.Add($ln) }
    }
    return @($out)
}

Say ""
Say $Bar
Say ("  玩偶触摸测试 · 自动验收      {0}   （菜单第 16 项）" -f (Format-DollCard (@(Get-DollSlots) | Where-Object { $_.Role -ceq $Role -and $_.Lang -ieq $Lang })[0]))
Say $Bar

# ===================================================================
#  0) 串口：-Port 显式优先；不写 = 自动识别（唯一实现 tools\find-com-port.ps1）
#     认不出口就不猜：说清怎么办 + exit 3
# ===================================================================
if ([string]::IsNullOrWhiteSpace($Port)) {
    . (Join-Path $Root "tools\find-com-port.ps1")
    $Port = [string](Find-AitoyComPort)
    if ([string]::IsNullOrWhiteSpace($Port)) {
        Say ""
        foreach ($l in (Format-AitoyPortHint)) { Say $l }
        Say "       也可以显式指定端口：-Port COMx"
        Say "       本次没抓日志、没改任何东西。"
        exit 3
    }
    Say ("  [串口] 自动识别到 {0}（要指定就加 -Port COMx）" -f $Port)
} else {
    Say ("  [串口] 用你指定的 {0}" -f $Port)
}

$bootPath   = if ($BootLog)   { $BootLog }   else { Join-Path $OutDir ("touch-test-verify-{0}.boot.log"   -f $Stamp) }
$actionPath = if ($ActionLog) { $ActionLog } else { Join-Path $OutDir ("touch-test-verify-{0}.action.log" -f $Stamp) }
$dockerPath = Join-Path $OutDir ("touch-test-verify-{0}.docker.log" -f $Stamp)
$reportPath = Join-Path $OutDir ("touch-test-verify-{0}.md" -f $Stamp)

# ===================================================================
#  A0  云端绑定：SQL **只读**回读（身份卡是按 voices.json 静态拼的，不能当验收依据）
# =============================
