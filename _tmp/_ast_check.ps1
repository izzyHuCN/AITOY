$ErrorActionPreference = 'Stop'
# 只读：对每个 .ps1 做 PowerShell 语法解析（AST），报告语法错误数。
$roots = @('C:\AITOY')
$files = @()
foreach ($r in $roots) {
    $files += Get-ChildItem -Path $r -Filter *.ps1 -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -notmatch '\\_tmp\\' -and $_.FullName -notmatch '\\esp-idf-5\.5\\' -and $_.FullName -notmatch '\\esp-adf\\' -and $_.FullName -notmatch '\\node_modules\\' -and $_.FullName -notmatch '\\managed_components\\' }
}
$bad = 0
foreach ($f in $files) {
    $errs = $null
    $null = [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errs)
    if ($errs -and $errs.Count -gt 0) {
        $bad++
        Write-Output ("FAIL {0}  errors={1}" -f $f.FullName, $errs.Count)
        foreach ($e in $errs) { Write-Output ("      line {0}: {1}" -f $e.Extent.StartLineNumber, $e.Message) }
    } else {
        Write-Output ("OK   {0}" -f $f.FullName)
    }
}
Write-Output ("TOTAL files={0} withErrors={1}" -f $files.Count, $bad)
