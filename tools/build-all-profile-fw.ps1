# Build every product-profile firmware, one language pack at a time.
# Order matters: 'en' first (that is the new capability people are waiting for), then 'zh'.
# ASCII only. One log per tag/language. Resumable: a re-run skips nothing, but ninja
# continues from the existing build dir, so re-running after an interruption is cheap.
#   powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\build-all-profile-fw.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\build-all-profile-fw.ps1 -Force
#     -Force = rebuild even when a bin is already there (B5 改了 config.h / push.cc /
#     es8311 增益，旧 bin 不能再信）。它先把旧 bin 删掉再编 —— 编失败了 bin 就不在，
#     脚本也就不会拿一份旧固件当"成功"。
param(
    [string]$Langs = 'en,zh',
    [string]$Tags = '',         # empty = every tag in touch-profiles.txt
    [switch]$Force
)
$ErrorActionPreference = 'Continue'
$XZ = 'C:\AITOY\esp-spot\example\xiaozhi_wakeword_up'
$PROF = 'C:\AITOY\tools\touch-profiles.txt'

if ($Tags -ne '') {
    $tagList = @($Tags.Split(','))
} else {
    $tagList = @()
    foreach ($line in [System.IO.File]::ReadAllLines($PROF, [System.Text.Encoding]::UTF8)) {
        $l = $line.Trim()
        if ($l -eq '' -or $l.StartsWith('#') -or $l.StartsWith('product_tag')) { continue }
        $tagList += $l.Split('|')[0].Trim()
    }
}

Write-Host ("build-all-profile-fw: langs={0} tags={1} force={2}" -f $Langs, $tagList.Count, $Force.IsPresent)

$res = New-Object System.Collections.ArrayList
foreach ($lang in $Langs.Split(',')) {
    foreach ($t in $tagList) {
        $log = "C:\AITOY\_tmp\build-$lang-$t.log"
        $bin = if ($lang -eq 'en') { "$XZ\build-en-$t\xiaozhi.bin" } else { "$XZ\build-$t\xiaozhi.bin" }
        if ((Test-Path $bin) -and -not $Force) {
            Write-Host ("{0,-3} {1,-16} SKIP (bin already there, use -Force to rebuild)" -f $lang, $t)
            [void]$res.Add([pscustomobject]@{ lang = $lang; tag = $t; exit = 0; bin = $true; bytes = (Get-Item $bin).Length; sec = 0 })
            continue
        }
        if ($Force -and (Test-Path $bin)) {
            Remove-Item -LiteralPath $bin -Force
        }
        $sw = [Diagnostics.Stopwatch]::StartNew()
        cmd /c "C:\AITOY\build-test-profile.bat $t buildonly buildonly $lang > `"$log`" 2>&1"
        $code = $LASTEXITCODE
        $sw.Stop()
        $ok = Test-Path $bin
        $size = if ($ok) { (Get-Item $bin).Length } else { 0 }
        [void]$res.Add([pscustomobject]@{
                lang = $lang; tag = $t; exit = $code; bin = $ok; bytes = $size
                sec = [int]$sw.Elapsed.TotalSeconds
            })
        Write-Host ("{0,-3} {1,-16} exit={2,-3} bin={3,-6} {4,8} bytes  {5,4}s" -f $lang, $t, $code, $ok, $size, [int]$sw.Elapsed.TotalSeconds)
    }
}
$res | Export-Csv 'C:\AITOY\_tmp\build-profile-summary.csv' -NoTypeInformation -Encoding UTF8
$built = @($res | Where-Object { $_.bin })
Write-Host ("DONE. bins ok = {0} / {1}" -f $built.Count, $res.Count)
foreach ($b in @($res | Where-Object { -not $_.bin })) { Write-Host ("  FAIL " + $b.lang + " " + $b.tag + " exit=" + $b.exit) }
