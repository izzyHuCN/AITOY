# 只读：对 C:\AITOY 下的 .ps1 做 PowerShell 语法解析（AST），报告语法错误数。
$files = Get-ChildItem -Path 'C:/AITOY' -Filter *.ps1 -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notlike '*\_tmp\*' -and $_.FullName -notlike '*\esp-idf-5.5\*' -and $_.FullName -notlike '*\esp-adf\*' -and $_.FullName -notlike '*\node_modules\*' -and $_.FullName -notlike '*\managed_components\*' }

Write-Output ("enumerated files = {0}" -f @($files).Count)

$bad = 0
foreach ($f in $files) {
    $errs = $null
    $null = [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errs)
    if ($errs -and @($errs).Count -gt 0) {
        $bad++
        Write-Output ("FAIL {0}  errors={1}" -f $f.FullName, @($errs).Count)
        foreach ($e in $errs) { Write-Output ("      line {0}: {1}" -f $e.Extent.StartLineNumber, $e.Message) }
    }
}
Write-Output ("TOTAL files={0} withErrors={1}" -f @($files).Count, $bad)
