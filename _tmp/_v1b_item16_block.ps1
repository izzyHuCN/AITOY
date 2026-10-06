$Lv = @{ Tag = ""; Thresh = ""; Text = ""; Sens = ""; Builddir = ""; Src = ""; Volume = ""; VolPin = "" }
$LvDefault = $false
if ($LevelFile -and (Test-Path -LiteralPath $LevelFile)) {
    foreach ($ln in [System.IO.File]::ReadAllLines($LevelFile)) {
        $l = $ln.Trim()
        if ($l -eq "" -or $l.StartsWith("#")) { continue }
        $i = $l.IndexOf("=")
        if ($i -le 0) { continue }
        $k = $l.Substring(0, $i).Trim(); $v = $l.Substring($i + 1).Trim()
        switch ($k.ToLower()) {
            "tag"            { $Lv.Tag = $v }
            "threshold"      { $Lv.Thresh = $v }
            "threshold_text" { $Lv.Text = $v }
            "sens_level"     { $Lv.Sens = $v }
            "builddir"       { $Lv.Builddir = $v }
            "volume"         { $Lv.Volume = $v }
            "volume_pin"     { $Lv.VolPin = $v }
        }
    }
    $Lv.Src = $LevelFile
}
if ([string]::IsNullOrWhiteSpace($Lv.Tag)) {
    $LvDefault = $true
    $Lv.Src = "（没有 $LevelFile -> 按默认档 v1b 判定）"
    $Lv.Tag = "v1b"; $Lv.Thresh = "0.050"; $Lv.Text = "0.050"; $Lv.Sens = "9"; $Lv.Builddir = "build-test-v1b"
    $Lv.Volume = "100"; $Lv.VolPin = "1"
}
Say ("  [档位] {0}   阈值 {1}   sens level {2}   产物 {3}\xiaozhi.bin" -f $Lv.Tag, $Lv.Thresh, $Lv.Sens, $Lv.Builddir)
if ($Lv.Volume -ne "") { Say ("  [音量] 第 1 层播放音量 = {0} / 100（pin={1}；第 15 项记录的那个数；只记录、不参与 PASS/FAIL）" -f $Lv.Volume, $(if ($Lv.VolPin -eq "") { "?" } else { $Lv.VolPin })) }
Say ("         来源：{0}" -f $Lv.Src)
if ($LvDefault) { Say "         注意：第 15 项没记录档位，上面这一行是默认值 —— A1d 会按它判，别当成板上真的是 v1b。" }