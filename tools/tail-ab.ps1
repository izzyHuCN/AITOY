# ===================================================================
#  尾音对比样本：同一句渲染三个版本，供人耳判定"哪个修好了"
#
#     powershell -NoProfile -File C:\AITOY\tools\tail-ab.ps1
#     ... -Cases "reindeer-en:nose_1","santa-zh:wake"   -PadDur 0.5
#
#  三个版本（都转成 16k/48k mp3 便于电脑手机直接听）：
#     v0-原版            现行素材（末尾无静音；很多段在第一个逗号后就断了——旧收流阈值的锅）
#     v1-重合成+加垫      用修好的收流阈值重新合成，末尾追加 PadDur 秒静音
#     v2-重合成+加垫+两遍响度  v1 再把 loudnorm 从"单遍动态"改成"两遍法"（先测后套固定增益）
#
#  合成腿 = doll-voice\volc_tts.py（与云端同 endpoint/鉴权/resource_id）；Key 只从 DB 或
#  环境变量 AITOY_VOLC_KEY 读，不落盘、不回显。
# ===================================================================
param(
    [string]$OutDir = "C:\AITOY\音频尾音对比",
    [double]$PadDur = 0.5,
    [string]$Loudness = "-18:TP=-1.5:LRA=11",
    [string[]]$Cases = @("reindeer-en:nose_1", "santa-es:belly_2", "santa-zh:wake")
)

$ErrorActionPreference = "Stop"
$Root = "C:\AITOY"
$DOLL = Join-Path $Root "doll-voice"
$VOLC = Join-Path $DOLL "volc_tts.py"
$DB = "xiaozhi-esp32-server-db"
$TMP = Join-Path $env:TEMP "aitoy-tailab"

if (-not (Test-Path $VOLC)) { throw "找不到合成腿：$VOLC" }
if (Test-Path $TMP) { Remove-Item $TMP -Recurse -Force }
New-Item -ItemType Directory -Path $TMP -Force | Out-Null
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null

function Get-VolcKey {
    if (-not [string]::IsNullOrWhiteSpace($env:AITOY_VOLC_KEY)) { return $env:AITOY_VOLC_KEY.Trim() }
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $sql = "USE xiaozhi_esp32_server; SELECT JSON_UNQUOTE(JSON_EXTRACT(config_json,'$.access_token')) FROM ai_model_config WHERE id='TTS_HuoshanApiKey';"
        $raw = & docker exec $DB mysql -uroot -pREDACTED -N -B -e $sql 2>$null
        $k = ($raw | Where-Object { $_ -and $_.Trim().Length -gt 10 } | Select-Object -First 1)
        if ($k) { return $k.Trim() }
    } finally { $ErrorActionPreference = $prev }
    return ""
}
$key = Get-VolcKey
if ([string]::IsNullOrWhiteSpace($key)) { throw "没拿到火山 Key：先启动本机自建栈（测试菜单第 8 项），或设置环境变量 AITOY_VOLC_KEY" }
$env:AITOY_VOLC_KEY = $key
Write-Host ("[凭据] 已就绪（长度 " + $key.Length + "，不回显）")

$voices = [System.IO.File]::ReadAllText((Join-Path $DOLL "voices.json"), [System.Text.Encoding]::UTF8) | ConvertFrom-Json

function Ff([string[]]$argv) {
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $out = & ffmpeg @argv 2>&1
    $ErrorActionPreference = $prev
    return @{ Code = $LASTEXITCODE; Out = $out }
}
function Secs([string]$f) { return [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 $f 2>&1) }

$rows = New-Object System.Collections.ArrayList
foreach ($case in $Cases) {
    $parts = $case.Split(":")
    $slot = $parts[0]; $clip = $parts[1]
    $lp = $slot.Split("-")
    $role = $lp[0]; $lang = $lp[1]
    $cfg = $voices.$role.$lang
    $voice = [string]$cfg.volc_voice
    $rate = [int]$cfg.speech_rate
    $pitch = [double]$cfg.pitch
    $lines = [System.IO.File]::ReadAllText((Join-Path $DOLL (Join-Path $role (Join-Path $lang "lines.json"))), [System.Text.Encoding]::UTF8) | ConvertFrom-Json
    $text = [string]$lines.$clip
    $srcOgg = Join-Path $DOLL (Join-Path $role (Join-Path $lang (Join-Path "ogg" ($clip + ".ogg"))))
    Write-Host ""
    Write-Host ("[{0}/{1}]  {2}  语速={3} 变调={4}" -f $role, $lang, $text, $rate, $pitch)

    # ---- 重新合成（修好的收流阈值）----
    $txt = Join-Path $TMP "text.txt"
    [System.IO.File]::WriteAllText($txt, $text, (New-Object System.Text.UTF8Encoding($false)))
    $raw = Join-Path $TMP "$role-$lang-$clip-raw.mp3"
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $out = & python $VOLC --speaker $voice --text-file $txt --out $raw --format mp3 --sample-rate 24000 --speech-rate $rate 2>&1
    $ErrorActionPreference = $prev
    $resLine = @($out | Where-Object { "$_" -like "RESULT:*" }) | Select-Object -Last 1
    if (-not (Test-Path $raw)) { throw ("合成失败：{0} —— {1}" -f $case, $resLine) }
    $rawSec = Secs $raw

    # ---- v1：单遍 loudnorm（现役配方）+ 加垫 ----
    $v1 = Join-Path $OutDir ("{0}-{1}-v1-重合成加垫.mp3" -f $slot, $clip)
    $f1 = @("-y", "-v", "error", "-i", $raw, "-af", ("loudnorm=I={0},apad=pad_dur={1}" -f $Loudness, $PadDur), "-c:a", "libmp3lame", "-b:a", "48k", "-ac", "1", "-ar", "16000", $v1)
    $r1 = Ff $f1
    if ($r1.Code -ne 0) { throw ("v1 渲染失败：" + ($r1.Out -join " | ")) }

    # ---- v2：两遍 loudnorm（先测后套）+ 加垫 ----
    # 原生命令往 stderr 写 banner 是常态：PS 5.1 在 Stop 模式下会把它当致命错误 → 必须临时降级
    $prev2 = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $measure = & ffmpeg -y -v info -i $raw -af ("loudnorm=I={0}:print_format=json" -f $Loudness) -f null - 2>&1
    $ErrorActionPreference = $prev2
    $m = ($measure -join "`n")
    $mi = ""; $mtp = ""; $mlra = ""; $mth = ""; $moff = ""
    if ($m -match '"input_i"\s*:\s*"(-?[0-9.]+)"') { $mi = $Matches[1] }
    if ($m -match '"input_tp"\s*:\s*"(-?[0-9.]+)"') { $mtp = $Matches[1] }
    if ($m -match '"input_lra"\s*:\s*"(-?[0-9.]+)"') { $mlra = $Matches[1] }
    if ($m -match '"input_thresh"\s*:\s*"(-?[0-9.]+)"') { $mth = $Matches[1] }
    if ($m -match '"target_offset"\s*:\s*"(-?[0-9.]+)"') { $moff = $Matches[1] }
    $af2 = ("loudnorm=I={0}:measured_I={1}:measured_TP={2}:measured_LRA={3}:measured_thresh={4}:offset={5}:linear=true,apad=pad_dur={6}" -f $Loudness, $mi, $mtp, $mlra, $mth, $moff, $PadDur)
    $v2 = Join-Path $OutDir ("{0}-{1}-v2-两遍响度.mp3" -f $slot, $clip)
    $r2 = Ff @("-y", "-v", "error", "-i", $raw, "-af", $af2, "-c:a", "libmp3lame", "-b:a", "48k", "-ac", "1", "-ar", "16000", $v2)
    if ($r2.Code -ne 0) { throw ("v2 渲染失败：" + ($r2.Out -join " | ")) }

    # ---- v0：现行素材转 mp3（不动原文件）----
    $v0 = Join-Path $OutDir ("{0}-{1}-v0-原版.mp3" -f $slot, $clip)
    if (Test-Path $srcOgg) {
        $r0 = Ff @("-y", "-v", "error", "-i", $srcOgg, "-c:a", "libmp3lame", "-b:a", "48k", "-ac", "1", "-ar", "16000", $v0)
        $v0Sec = Secs $v0
    } else { $v0Sec = 0 }
    $v1Sec = Secs $v1
    $v2Sec = Secs $v2

    Write-Host ("  原句 {0} 字符（期望 ~{1:N2}s）" -f $text.Length, ($text.Length * $(if ($text -match "[\u4e00-\u9fff]") { 0.19 } else { 0.075 }) / (1 + $rate / 100.0)))
    Write-Host ("  v0 现行素材   {0:N2}s   <- 旧的（很多段在这里就断了）" -f $v0Sec)
    Write-Host ("  v1 重合成+加垫 {0:N2}s   （原始合成 {1:N2}s + 垫 {2:N2}s）" -f $v1Sec, $rawSec, $PadDur)
    Write-Host ("  v2 两遍响度    {0:N2}s" -f $v2Sec)
    [void]$rows.Add([pscustomobject][ordered]@{ 槽位 = $slot; 片段 = $clip; 文本 = $text; 字符 = $text.Length; 语速 = $rate
        变调 = $pitch; v0秒 = ("{0:N2}" -f $v0Sec); v1秒 = ("{0:N2}" -f $v1Sec); v2秒 = ("{0:N2}" -f $v2Sec) })
}
$rows | Export-Csv -Path (Join-Path $OutDir "对比清单.csv") -NoTypeInformation -Encoding UTF8
Write-Host ""
Write-Host ("完成：{0}" -f $OutDir)
