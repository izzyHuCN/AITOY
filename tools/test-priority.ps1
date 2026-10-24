# ===================================================================
#  B4 打断优先级验收（用户第 2 条）
#
#    云端优先；触摸词/BGM按最新触发互相接管
#     · 云端对话权力最高：进行中，触摸词与 BGM 一律不播、也不打断云端
#     · 触摸词与BGM互相打断；不同触摸词也立即接管
#
#  用法（真机）：
#     powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\test-priority.ps1 `
#        -Seconds 150
#     ... -Port COM7        显式指定串口（不写 = 自动识别板子）
#     ... -Out xxx.log      抓到的日志存哪（缺省 _tmp\logs\priority-<时间戳>.log）
#
#  用法（离线：只对着一份已有日志做断言，不碰串口）：
#     ... -Log C:\AITOY\_tmp\logs\priority-20261007-130000.log
#
#  抓取期间请按顺序做完这 6 步手测（脚本开头会把步骤再打一遍）：
#    ① 叫玩偶名字 → 等云端开始应答 → 摸肚子（或任意触摸点）
#    ② 云端应答中 → 按音乐键（第 5 个触点）
#    ③ 摸肚子让台词响起来 → 立刻按音乐键
#    ④ 音乐正响着 → 叫玩偶名字
#
#  判据全部来自串口日志（固件里那几行是 B4 新加的），退出码：0 = 全过，1 = 有必过项失败，2 = 抓不到日志
# ===================================================================
param(
    [string]$Port = "",
    [int]$Seconds = 150,
    [string]$Out = "",
    [string]$Log = ""
)

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [Text.Encoding]::GetEncoding(936)

$Root = "C:\AITOY"

function Write-Steps {
    Write-Host ""
    Write-Host "  抓取期间请按顺序做完这 6 步（每一步的期望见下面判据）："
    Write-Host "   ① 叫玩偶名字 -> 等云端开始应答 -> 摸肚子（任意触摸点）"
    Write-Host "   ② 云端应答中   -> 按音乐键（第 5 个触点）"
    Write-Host "   ③ 摸肚子让台词响起来 -> 立刻按音乐键"
    Write-Host "   ④ 音乐正响着   -> 叫玩偶名字"
    Write-Host "   ⑤ 音乐正响着   -> 摸普通触点"
    Write-Host "   ⑥ 手的触摸词未结束 -> 摸脚"
    Write-Host ""
}

# ---- 取日志：-Log 给了就读文件（离线），否则抓串口 ----
if ([string]::IsNullOrWhiteSpace($Log)) {
    if ([string]::IsNullOrWhiteSpace($Out)) {
        $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
        $Out = Join-Path $Root ("_tmp\logs\priority-{0}.log" -f $stamp)
    }
    Write-Steps
    Write-Host ("  [capture] 开始抓 {0} 秒串口日志（做完 6 步就等着，别拔线）..." -f $Seconds)
    if ([string]::IsNullOrWhiteSpace($Port)) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root "capture-serial.ps1") -Seconds $Seconds -Out $Out
    } else {
        & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root "capture-serial.ps1") -Port $Port -Seconds $Seconds -Out $Out
    }
    $capCode = $LASTEXITCODE
    if ($capCode -ne 0 -or -not (Test-Path $Out)) {
        Write-Host ("  [capture] 没抓到日志（capture-serial.ps1 exit={0}）" -f $capCode)
        Write-Host "            板子在不在？串口被别的程序占着吗？（monitor / 菜单第 13 项都算占用）"
        exit 2
    }
    $Log = $Out
}

$text = [System.IO.File]::ReadAllText($Log, [System.Text.Encoding]::UTF8)
Write-Host ""
Write-Host ("  [log] {0}（{1} 字符）" -f $Log, $text.Length)

# ---- 判据（正则都对固件里那几行 ESP_LOGI 的字面量）----
$checks = @(
    @{ Id = "R1"; Must = $true;  Pattern = "touch clip \S+ suppressed: cloud";
       Name = "云端应答期间摸触摸：触摸词被忽略（不播、不打断云端）"; Step = "手测①" },
    @{ Id = "R2"; Must = $true;  Pattern = "bgm bgm_\d\.ogg suppressed: cloud";
       Name = "云端应答期间按音乐键：BGM 不起播"; Step = "手测②" },
    @{ Id = "R3"; Must = $true;  Pattern = "local takeover: source=3 -> 1, clip=bgm_\d\.ogg";
       Name = "触摸台词响着时长按音乐点：BGM 接管"; Step = "手测③" },
    @{ Id = "R4"; Must = $true;  Pattern = "local audio stopped: (cloud speaking|voice wake)";
       Name = "云端开口：正在响的本地音频被立刻掐掉"; Step = "手测④" },
    @{ Id = "R5"; Must = $true; Pattern = "local takeover: source=1 -> 3, clip=";
       Name = "音乐播放时触摸：触摸词接管"; Step = "手测⑤" },
    @{ Id = "R6"; Must = $true; Pattern = "start hand_\d\.ogg \(source=3\)[\s\S]*?local takeover: source=3 -> 3, clip=foot_\d\.ogg";
       Name = "手的台词未结束摸脚：脚的触摸词立即接管"; Step = "手测⑥" }
)

# 反向判据：旧行为（触摸/BGM 反过来打断云端）必须消失
$negative = @(
    @{ Id = "N1"; Pattern = "touch takes over from state";
       Name = "旧行为已消失：触摸不再抢占云端（这句日志是旧固件打的）" }
)

$fails = 0
Write-Host ""
Write-Host "  判据（必过）"
foreach ($c in $checks) {
    $hit = [regex]::IsMatch($text, $c.Pattern)
    $tag = if ($hit) { "[PASS]" } else { "[NOT_OBSERVED]" }
    if (-not $hit) { $fails++ }
    Write-Host ("    {0} {1} {2}  ({3})" -f $tag, $c.Id, $c.Name, $c.Step)
}
Write-Host ""
Write-Host "  判据（必须不出现）"
foreach ($n in $negative) {
    $hit = [regex]::IsMatch($text, $n.Pattern)
    $tag = if ($hit) { "[FAIL]" } else { "[PASS]" }
    if ($hit) { $fails++ }
    Write-Host ("    {0} {1} {2}" -f $tag, $n.Id, $n.Name)
}

# 参考信息（不算成败，用来确认"没抓到"还是"真没播"）
$bgmOk = [regex]::IsMatch($text, "bgm bgm_\d\.ogg requested")
$mute = [regex]::IsMatch($text, "local clip .+ -> upstream muted")
$pack = [regex]::Matches($text, "voice pack: (\d+)/(\d+) clips present")
Write-Host ""
Write-Host "  参考（不计成败）"
Write-Host ("    本地音频起播并静音上行 : {0}" -f $(if ($mute) { "有" } else { "无" }))
Write-Host ("    BGM 起播过             : {0}" -f $(if ($bgmOk) { "有" } else { "无" }))
if ($pack.Count -gt 0) { Write-Host ("    资源包读数             : {0}" -f $pack[$pack.Count - 1].Value) }

Write-Host ""
if ($fails -eq 0) {
    Write-Host "  [OK] B4 打断优先级：必过项全部通过"
    Write-Host "       云端优先与本地相互接管均有实测证据"
    exit 0
}
Write-Host ("  [未完成] 有 {0} 项缺少证据或存在反向行为；不能据此直接判定固件故障" -f $fails)
Write-Host "        缺哪项就回看对应手测步骤；确认固件刷的是含 B4 的版本（启动日志应有 'local arbitration revision=3'；判据缺失表示该动作尚未取得证据）"
exit 1
