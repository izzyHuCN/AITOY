# ===================================================================
#  批量重建全部资源包（含该角色的 BGM；角色清单读 voices.json）—— 带逐槽位记录与失败上报
#
#  用法：powershell -NoProfile -File C:\AITOY\doll-voice\build-all-packs.ps1
#        ... -Only santa-zh,duck-en
#        ... -SummaryCsv <path>
#
#  为什么不用 build-all-packs.bat：那个 .bat 失败也只 echo 一行、最后 exit /b 0。
#  这里会解析 build-pack.ps1 的输出（OK 行里的字节数），失败记进汇总表并如实报出。
# ===================================================================
param(
    [string[]]$Only = @(),
    [string]$SummaryCsv = "C:\AITOY\doll-voice\_packs-summary.csv"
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
$total = 0
$i = 0

foreach ($role in $roles) {
    foreach ($lang in $langs) {
        $slot = "$role-$lang"
        if ($Only.Count -gt 0 -and $Only -notcontains $slot) { continue }
        $i++
        Write-Host ("[$i] $slot ...") -NoNewline
        $outFile = Join-Path $env:TEMP ("buildpack-{0}.log" -f $slot)
        $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
        & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $scriptDir "build-pack.ps1") -Role $role -Lang $lang *> $outFile
        $code = $LASTEXITCODE
        $ErrorActionPreference = $prev
        $log = @(Get-Content -LiteralPath $outFile -ErrorAction SilentlyContinue)
        $bytes = 0; $err = ""; $bgmNote = ""
        foreach ($l in $log) {
            if ("$l" -match "OK\s+(\d+) bytes") { $bytes = [int]$Matches[1] }
            if ("$l" -match "bgm: 并入 (\d+) 首") { $bgmNote = ("bgm=" + $Matches[1]) }
            if ("$l" -match "throw|Exception|missing|failed") { $err = "$l".Trim() }
        }
        $status = if ($code -eq 0 -and $bytes -gt 0) { "OK" } else { "FAIL" }
        if ($status -eq "FAIL") { [void]$failed.Add($slot) }
        $total += $bytes
        [void]$rows.Add([pscustomobject][ordered]@{
            "槽位" = $slot; "字节" = $bytes; "MB" = ("{0:N2}" -f ($bytes / 1MB)); "状态" = $status; "备注" = ($bgmNote + " " + $err).Trim()
        })
        if ($status -eq "OK") { Write-Host ("  OK  {0:N2} MB  {1}" -f ($bytes / 1MB), $bgmNote) }
        else { Write-Host ("  FAIL  {0}" -f $err) }
    }
}

$rows | Export-Csv -Path $SummaryCsv -NoTypeInformation -Encoding UTF8
$maxRow = $rows | Sort-Object 字节 -Descending | Select-Object -First 1
Write-Host ""
Write-Host ("汇总：{0} 个包，失败 {1} 个，合计 {2:N2} MB" -f $rows.Count, $failed.Count, ($total / 1MB))
if ($maxRow) { Write-Host ("  最大：{0} = {1:N2} MB（assets 分区 8 MB）" -f $maxRow.槽位, $maxRow.MB) }
if ($failed.Count -gt 0) { Write-Host ("  失败槽位：" + ($failed -join ", ")); exit 1 }
exit 0
