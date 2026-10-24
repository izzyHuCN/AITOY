# ===================================================================
#  批量重生：全部语音包（角色 × 中/英/西，角色清单读 voices.json），引擎取 voices.json 的 engine（现役=volc）
#
#  用法：powershell -NoProfile -File C:\AITOY\doll-voice\regen-all-volc.ps1
#        ... -Only santa-zh,duck-en      只重做指定槽位
#        ... -Engine edge                整批回滚到 edge 腿
#
#  为什么不用 make-all-packs.bat：那个 .bat 失败也只 echo 一行、最后 exit /b 0，
#  调用方拿不到失败；这里失败会记进汇总表并在结尾如实报出，还顺带收集时长数据
#  （时长表给"逐槽位调语速"和 verify-packs 用）。
# ===================================================================
param(
    [string[]]$Only = @(),
    [ValidateSet("auto", "edge", "volc")][string]$Engine = "auto",
    [string]$OutCsv = "C:\AITOY\doll-voice\_regen-summary.csv"
)

$ErrorActionPreference = "Stop"
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
# 角色清单从 voices.json 动态读（唯一真源）——以后加角色不用改本脚本
$voicesJson = [System.IO.File]::ReadAllText((Join-Path $scriptDir "voices.json"), [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$roles = @($voicesJson.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" })
$langs = @("zh", "en", "es")
if ($Only.Count -eq 1 -and $Only[0] -match ",") { $Only = $Only[0].Split(",") | ForEach-Object { $_.Trim() } }

$rows = New-Object System.Collections.ArrayList
$failed = New-Object System.Collections.ArrayList
$i = 0
$total = $roles.Count * $langs.Count

foreach ($role in $roles) {
    foreach ($lang in $langs) {
        $slot = "$role-$lang"
        if ($Only.Count -gt 0 -and $Only -notcontains $slot) { continue }
        $i++
        Write-Host ("[$i] $slot ...") -NoNewline

        $outFile = Join-Path $env:TEMP ("regen-{0}.log" -f $slot)
        $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
        & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $scriptDir "make-pack-tts.ps1") -Role $role -Lang $lang -Engine $Engine *> $outFile
        $code = $LASTEXITCODE
        $ErrorActionPreference = $prev
        $log = @(Get-Content -LiteralPath $outFile -ErrorAction SilentlyContinue)
        $clips = 0; $bytes = 0; $over = 0; $maxSec = 0.0; $err = ""
        foreach ($l in $log) {
            if ("$l" -match "^clips=(\d+)\s+total=(\d+)\s+bytes\s+over_6s=(\d+)") { $clips = [int]$Matches[1]; $bytes = [int]$Matches[2]; $over = [int]$Matches[3] }
            # 逐片段行：make-pack-tts 现在输出「<名字>  <字节> bytes  语音 X.XXs + 尾垫 Y.YYs」
            # 用 \S+ 匹配中间那个中文标签（日志编码可能是 GBK，别写死中文）
            if ("$l" -match "^\s+[a-z0-9_]+\s+\d+ bytes\s+\S+\s+([0-9.]+)s") { $d = [double]$Matches[1]; if ($d -gt $maxSec) { $maxSec = $d } }
            if ("$l" -match "TTS failed|ffmpeg failed|throw|Exception") { $err = "$l".Trim() }
        }
        # 2026-10-07 修：每套现在是 16 段（2026-09-28 起 10 -> 16），这里还写 10 ⇒ 全部误判 FAIL。
# 2026-10-13 修（万圣批 12 段）：片段数门槛从写死 16 改为按 lines.json 非 _ 键数（动态）。
        $wantPath = Join-Path (Join-Path $scriptDir (Join-Path $role $lang)) "lines.json"
        $wantClips = @(([IO.File]::ReadAllText($wantPath, [Text.Encoding]::UTF8) | ConvertFrom-Json).PSObject.Properties | Where-Object { $_.Name -notlike "_*" }).Count
        $status = if ($code -eq 0 -and $clips -eq $wantClips) { "OK" } else { "FAIL" }
        if ($status -eq "FAIL") { [void]$failed.Add($slot) }

        [void]$rows.Add([pscustomobject][ordered]@{
            "槽位" = $slot; "片段" = $clips; "总字节" = $bytes; "最长秒" = ("{0:N2}" -f $maxSec); "超6秒" = $over; "状态" = $status; "备注" = $err
        })
        if ($status -eq "OK") { Write-Host ("  OK  {0} 段 {1:N1} KB 最长 {2:N2}s 超6秒 {3}" -f $clips, ($bytes / 1KB), $maxSec, $over) }
        else { Write-Host ("  FAIL  {0}" -f $err) }
    }
}

$rows | Export-Csv -Path $OutCsv -NoTypeInformation -Encoding UTF8
Write-Host ""
Write-Host ("汇总：{0} 套，失败 {1} 套" -f $rows.Count, $failed.Count)
if ($failed.Count -gt 0) { Write-Host ("  失败槽位：" + ($failed -join ", ")) }
Write-Host ("  明细：" + $OutCsv)
if ($failed.Count -gt 0) { exit 1 }
exit 0
