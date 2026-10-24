# ===================================================================
#  BGM 入库：把定稿的音乐转成资源包要用的 bgm_1..3.ogg
#
#  用法：
#     powershell -NoProfile -File C:\AITOY\doll-voice\make-bgm.ps1                 # 全部 7 个角色
#     ... -Only santa,child                                                         # 只做指定角色
#     ... -SampleRate 48000 -Bitrate 64k -Loudness -22
#
#  产物：doll-voice\<角色>\bgm\bgm_1..3.ogg（+ 同目录 来源与许可.txt）
#  规格：默认 **16 kHz / 24 kbps 单声道 = 与语音包完全一致**。
#  为什么不用 48 kHz：实机验证发现 48 kHz/64 kbps（228 KB/首）播放时明显卡顿
#  （解码 + Flash 读取压力），而 16 kHz 这条规格与语音包相同、实测流畅。
#  想换回更好的音质：改 -SampleRate 48000 -Bitrate 64k 重跑本脚本，但要重新实机验证是否卡；
#        响度默认比语音包低 4 dB（语音包 -18 LUFS，音乐 -22 LUFS）——这是"音乐与台词不打架"的初值，可调。
#
#  素材（已定稿，见 音色与BGM定稿_20260926.md）：截取版已完成"掠前奏 + 淡入淡出"，本脚本只做格式转换与响度。
# ===================================================================
param(
    [string[]]$Only = @(),
    [int]$SampleRate = 16000,
    [string]$Bitrate = "24k",
    [int]$Loudness = -22,
    [string]$SrcRoot = "C:\AITOY\BGM素材",
    [string]$DollRoot = "C:\AITOY\doll-voice"
)

$ErrorActionPreference = "Stop"
if ($Only.Count -eq 1 -and $Only[0] -match ",") { $Only = $Only[0].Split(",") | ForEach-Object { $_.Trim() } }

$C = Join-Path $SrcRoot "圣诞小孩候选\clip"
$S = Join-Path $SrcRoot "圣诞组补充\clip"
$H = Join-Path $SrcRoot "万圣组候选\clip"

# 角色 -> 3 首（用户 2026-09-26 定稿）
$PLAN = [ordered]@{
    santa = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells - Free Music Archive/Pixabay" },
        @{ f = (Join-Path $C "Christmas Upbeat (Happy New Year Background).mp3");               a = "DELOSound";        t = "Christmas Upbeat (Happy New Year Background)" },
        @{ f = (Join-Path $S "Merry Christmas (JoyInSound).mp3");                               a = "JoyInSound";       t = "Merry Christmas" }
    )
    child = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells" },
        @{ f = (Join-Path $C "Kids Christmas - Christmas Background.mp3");                      a = "The_Mountain";     t = "Kids Christmas - Christmas Background" },
        @{ f = (Join-Path $S "Magical Christmas Merry Holiday Bells.mp3");                      a = "alex-morgan";      t = "Magical Christmas Merry Holiday Bells" }
    )
    bear = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells" },
        @{ f = (Join-Path $C "Playful Christmas - Holiday Classical Kids Optimistic.mp3");      a = "Sonican";          t = "Playful Christmas - Holiday, Classical, Kids, Optimistic" },
        @{ f = (Join-Path $S "We Wish You A Merry Christmas (NastelBom).mp3");                  a = "NastelBom";        t = "We Wish You A Merry Christmas" }
    )
    reindeer = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells" },
        @{ f = (Join-Path $C "Christmas - Winter Days (51Sec).mp3");                            a = "tape-echo";        t = "Christmas - Winter Days (51Sec)" },
        @{ f = (Join-Path $S "Christmas Party Time.mp3");                                       a = "BFCMUSIC";         t = "Christmas Party Time" }
    )
    duck = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells" },
        @{ f = (Join-Path $C "Christmas Magic Story.mp3");                                      a = "ZhenyaVegasMusic"; t = "Christmas Magic Story" },
        @{ f = (Join-Path $S "Merry Christmas (leberch).mp3");                                  a = "leberch";          t = "Merry Christmas" }
    )
    pumpkin_pillow = @(
        @{ f = (Join-Path $H "Halloween - Halloween Music.mp3");                                a = "Tatamusic";        t = "Halloween - Halloween Music" },
        @{ f = (Join-Path $H "Halloween (horror scene).mp3");                                   a = "SolarFLEX";        t = "Halloween (horror scene)" },
        @{ f = (Join-Path $H "Spooky Halloween Background.mp3");                                a = "BFCMUSIC";         t = "Spooky Halloween Background" }
    )
    pumpkin_monster = @(
        @{ f = (Join-Path $H "Halloween - Halloween Music.mp3");                                a = "Tatamusic";        t = "Halloween - Halloween Music" },
        @{ f = (Join-Path $H "Spooky Halloween (SOULFULJAMTRACKS).mp3");                        a = "SOULFULJAMTRACKS"; t = "Spooky Halloween" },
        @{ f = (Join-Path $H "Spooky Halloween (The_Mountain).mp3");                            a = "The_Mountain";     t = "Spooky Halloween" }
    )
    # ---- 2026-09-27 新增 8 角色（用户指定的复用映射；曲目的 f/a/t 原样照抄参考角色）----
    #      树·胡须←圣诞老人 ｜ 兔子←鸭子 ｜ 精灵←麋鹿 ｜ 雪人←小孩 ｜ 帽子·饼干←小熊 ｜ 骷髅怪←南瓜怪
    tree = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells - Free Music Archive/Pixabay" },
        @{ f = (Join-Path $C "Christmas Upbeat (Happy New Year Background).mp3");               a = "DELOSound";        t = "Christmas Upbeat (Happy New Year Background)" },
        @{ f = (Join-Path $S "Merry Christmas (JoyInSound).mp3");                               a = "JoyInSound";       t = "Merry Christmas" }
    )
    beard = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells - Free Music Archive/Pixabay" },
        @{ f = (Join-Path $C "Christmas Upbeat (Happy New Year Background).mp3");               a = "DELOSound";        t = "Christmas Upbeat (Happy New Year Background)" },
        @{ f = (Join-Path $S "Merry Christmas (JoyInSound).mp3");                               a = "JoyInSound";       t = "Merry Christmas" }
    )
    rabbit = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells" },
        @{ f = (Join-Path $C "Christmas Magic Story.mp3");                                      a = "ZhenyaVegasMusic"; t = "Christmas Magic Story" },
        @{ f = (Join-Path $S "Merry Christmas (leberch).mp3");                                  a = "leberch";          t = "Merry Christmas" }
    )
    elf = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells" },
        @{ f = (Join-Path $C "Christmas - Winter Days (51Sec).mp3");                            a = "tape-echo";        t = "Christmas - Winter Days (51Sec)" },
        @{ f = (Join-Path $S "Christmas Party Time.mp3");                                       a = "BFCMUSIC";         t = "Christmas Party Time" }
    )
    snowman = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells" },
        @{ f = (Join-Path $C "Kids Christmas - Christmas Background.mp3");                      a = "The_Mountain";     t = "Kids Christmas - Christmas Background" },
        @{ f = (Join-Path $S "Magical Christmas Merry Holiday Bells.mp3");                      a = "alex-morgan";      t = "Magical Christmas Merry Holiday Bells" }
    )
    hat = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells" },
        @{ f = (Join-Path $C "Playful Christmas - Holiday Classical Kids Optimistic.mp3");      a = "Sonican";          t = "Playful Christmas - Holiday, Classical, Kids, Optimistic" },
        @{ f = (Join-Path $S "We Wish You A Merry Christmas (NastelBom).mp3");                  a = "NastelBom";        t = "We Wish You A Merry Christmas" }
    )
    cookie = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells" },
        @{ f = (Join-Path $C "Playful Christmas - Holiday Classical Kids Optimistic.mp3");      a = "Sonican";          t = "Playful Christmas - Holiday, Classical, Kids, Optimistic" },
        @{ f = (Join-Path $S "We Wish You A Merry Christmas (NastelBom).mp3");                  a = "NastelBom";        t = "We Wish You A Merry Christmas" }
    )
    skeleton = @(
        @{ f = (Join-Path $H "Halloween - Halloween Music.mp3");                                a = "Tatamusic";        t = "Halloween - Halloween Music" },
        @{ f = (Join-Path $H "Spooky Halloween (SOULFULJAMTRACKS).mp3");                        a = "SOULFULJAMTRACKS"; t = "Spooky Halloween" },
        @{ f = (Join-Path $H "Spooky Halloween (The_Mountain).mp3");                            a = "The_Mountain";     t = "Spooky Halloween" }
    )
    # ---- 2026-10-05 新增 5 款产品（r31–r35）的 BGM 复用 ----
    #  用户口径（2026-10-05 原话）：这五款里**三个是万圣系**（骷髅黑毛小鬼款 / 骷髅绅士款 / 魔法扫把），
    #  **两个是圣诞系**（皇家卫兵熊 / 腊肠犬厨师）—— BGM 不许串：
    #    骷髅两款 ← 骷髅怪（万圣组 $H 三首）｜魔法扫把 ← 南瓜怪（同一套万圣组 $H 三首）
    #    皇家卫兵熊 ← 圣诞小熊（圣诞组 $C/$S）｜腊肠犬厨师 ← 圣诞鸭子（圣诞组 $C/$S）
    skeleton_r31 = @(
        @{ f = (Join-Path $H "Halloween - Halloween Music.mp3");                                a = "Tatamusic";        t = "Halloween - Halloween Music" },
        @{ f = (Join-Path $H "Spooky Halloween (SOULFULJAMTRACKS).mp3");                        a = "SOULFULJAMTRACKS"; t = "Spooky Halloween" },
        @{ f = (Join-Path $H "Spooky Halloween (The_Mountain).mp3");                            a = "The_Mountain";     t = "Spooky Halloween" }
    )
    skeleton_r32 = @(
        @{ f = (Join-Path $H "Halloween - Halloween Music.mp3");                                a = "Tatamusic";        t = "Halloween - Halloween Music" },
        @{ f = (Join-Path $H "Spooky Halloween (SOULFULJAMTRACKS).mp3");                        a = "SOULFULJAMTRACKS"; t = "Spooky Halloween" },
        @{ f = (Join-Path $H "Spooky Halloween (The_Mountain).mp3");                            a = "The_Mountain";     t = "Spooky Halloween" }
    )
    broom_r35 = @(
        @{ f = (Join-Path $H "Halloween - Halloween Music.mp3");                                a = "Tatamusic";        t = "Halloween - Halloween Music" },
        @{ f = (Join-Path $H "Spooky Halloween (SOULFULJAMTRACKS).mp3");                        a = "SOULFULJAMTRACKS"; t = "Spooky Halloween" },
        @{ f = (Join-Path $H "Spooky Halloween (The_Mountain).mp3");                            a = "The_Mountain";     t = "Spooky Halloween" }
    )
    bear_r33 = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells" },
        @{ f = (Join-Path $C "Playful Christmas - Holiday Classical Kids Optimistic.mp3");      a = "Sonican";          t = "Playful Christmas - Holiday, Classical, Kids, Optimistic" },
        @{ f = (Join-Path $S "We Wish You A Merry Christmas (NastelBom).mp3");                  a = "NastelBom";        t = "We Wish You A Merry Christmas" }
    )
    dachshund_r34 = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells" },
        @{ f = (Join-Path $C "Christmas Magic Story.mp3");                                      a = "ZhenyaVegasMusic"; t = "Christmas Magic Story" },
        @{ f = (Join-Path $S "Merry Christmas (leberch).mp3");                                  a = "leberch";          t = "Merry Christmas" }
    )
    # ---- 2026-10-22 新增三人设（r36–r38）----
    #  圣诞女孩 / 圣诞小丑 ← 圣诞组（$C/$S）；万圣红眼木头骷髅杯 ← 万圣组（$H）。BGM 不许串。
    girl_r36 = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells" },
        @{ f = (Join-Path $C "Playful Christmas - Holiday Classical Kids Optimistic.mp3");      a = "Sonican";          t = "Playful Christmas - Holiday, Classical, Kids, Optimistic" },
        @{ f = (Join-Path $S "We Wish You A Merry Christmas (NastelBom).mp3");                  a = "NastelBom";        t = "We Wish You A Merry Christmas" }
    )
    clown_r37 = @(
        @{ f = (Join-Path $C "Jingle Bells.mp3");                                              a = "brolefilmer";      t = "Jingle Bells" },
        @{ f = (Join-Path $C "Christmas Magic Story.mp3");                                      a = "ZhenyaVegasMusic"; t = "Christmas Magic Story" },
        @{ f = (Join-Path $S "Merry Christmas (leberch).mp3");                                  a = "leberch";          t = "Merry Christmas" }
    )
    skull_cup_r38 = @(
        @{ f = (Join-Path $H "Halloween - Halloween Music.mp3");                                a = "Tatamusic";        t = "Halloween - Halloween Music" },
        @{ f = (Join-Path $H "Spooky Halloween (SOULFULJAMTRACKS).mp3");                        a = "SOULFULJAMTRACKS"; t = "Spooky Halloween" },
        @{ f = (Join-Path $H "Spooky Halloween (The_Mountain).mp3");                            a = "The_Mountain";     t = "Spooky Halloween" }
    )
}

$af = ("loudnorm=I={0}:TP=-1.5:LRA=11" -f $Loudness)
$totalAll = 0
foreach ($role in $PLAN.Keys) {
    if ($Only.Count -gt 0 -and $Only -notcontains $role) { continue }
    $bgmDir = Join-Path $DollRoot (Join-Path $role "bgm")
    New-Item -ItemType Directory -Force -Path $bgmDir | Out-Null
    $i = 0
    $roleBytes = 0
    $lines = New-Object System.Collections.ArrayList
    [void]$lines.Add("$role 的背景音乐（触摸专用引脚播放，随机挑一首）")
    [void]$lines.Add("许可：Pixabay Content License —— 可商用、免署名；不可把原曲当素材转售或再分发。")
    [void]$lines.Add("素材来自 Pixabay（逐首来源见下），截取版已做掠前奏 + 淡入淡出，本目录为资源包用格式。")
    [void]$lines.Add("")
    foreach ($track in $PLAN[$role]) {
        $i++
        if (-not (Test-Path $track.f)) { throw ("缺少素材：{0}" -f $track.f) }
        $out = Join-Path $bgmDir ("bgm_{0}.ogg" -f $i)
        & ffmpeg -y -v error -i $track.f -af $af -c:a libopus -b:a $Bitrate -ac 1 -ar $SampleRate -frame_duration 60 $out 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $out)) { throw ("ffmpeg 失败：{0}" -f $track.f) }
        $bytes = (Get-Item $out).Length
        $secs = [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 $out 2>&1)
        $roleBytes += $bytes
        Write-Host ("  {0,-16} bgm_{1}.ogg  {2,7:N0} B  {3,5:N1}s   <- {4} / {5}" -f $role, $i, $bytes, $secs, $track.a, $track.t)
        [void]$lines.Add(("bgm_{0}.ogg  {1}  ——  作者 {2}，Pixabay" -f $i, $track.t, $track.a))
    }
    [System.IO.File]::WriteAllText((Join-Path $bgmDir "来源与许可.txt"), ($lines -join "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
    $totalAll += $roleBytes
    Write-Host ("  -> {0}：3 首合计 {1:N0} B（{2:N0} KB）" -f $role, $roleBytes, ($roleBytes / 1KB))
}
Write-Host ""
Write-Host ("合计 {0:N0} KB（{1} 个角色）" -f ($totalAll / 1KB), $PLAN.Keys.Count)
Write-Host ("规格：{0} Hz / {1} 单声道 / 响度 {2} LUFS" -f $SampleRate, $Bitrate, $Loudness)
