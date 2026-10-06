# ===================================================================
#  音色候选试听包 - 把待定音色渲染成"一个槽位一条 mp3"供挑选
#
#  用法：
#     powershell -NoProfile -File C:\AITOY\doll-voice\make-voice-audition.ps1
#     ... -Out D:\试听 [-Force]
#
#  产物（默认 C:\AITOY\音色试听\）：
#     <角色>-<语言>.mp3     该槽位的候选依次连播（候选之间 0.7 秒静音）
#     候选对照.csv          每个候选是哪个音色/语速/变调/说明
#     README.md             怎么听、要你拍板的两个冲突
#
#  说明：候选一律用该角色的 boot 台词（幽灵槽位用临时台词，因为人设要重写）。
#  变调默认 1.0（=不变调），只有"对照组"才带旧变调，用来 A/B 对比。
# ===================================================================
param(
    [ValidateSet(1, 2, 3)][int]$Round = 1,
    [string]$Out = "",
    [switch]$Force
)

$ErrorActionPreference = "Stop"
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if ($Out -eq "") {
    $Out = switch ($Round) { 2 { "C:\AITOY\音色试听2" } 3 { "C:\AITOY\音色试听3" } default { "C:\AITOY\音色试听" } }
}
$OutFull = [System.IO.Path]::GetFullPath($Out)
$tmp = Join-Path $env:TEMP "aitoy-audition"
$GAP = 0.7

if (Test-Path $OutFull) {
    if (Test-Path (Join-Path $OutFull "voices.json")) { throw "目标目录看起来是素材目录，拒绝操作：$OutFull" }
    if (-not $Force) { throw "目标目录已存在：$OutFull （确认重写就加 -Force）" }
    Remove-Item $OutFull -Recurse -Force
}
New-Item -ItemType Directory -Path $OutFull | Out-Null
if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
New-Item -ItemType Directory -Path $tmp | Out-Null

# ---- 找一个装了 edge_tts 的 python（系统 python312 没有，3.7-32 才有）----
function Resolve-TtsPython {
    $cands = New-Object System.Collections.ArrayList
    if ($env:AITOY_TTS_PYTHON) { [void]$cands.Add($env:AITOY_TTS_PYTHON) }
    $cmd = Get-Command python -ErrorAction SilentlyContinue
    if ($cmd) { [void]$cands.Add($cmd.Source) }
    [void]$cands.Add("C:\Users\26922\AppData\Local\Programs\Python\Python37-32\python.exe")
    foreach ($c in $cands) {
        if (-not $c -or -not (Test-Path $c)) { continue }
        $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
        & $c -c "import edge_tts" 2>&1 | Out-Null
        $code = $LASTEXITCODE
        $ErrorActionPreference = $prev
        if ($code -eq 0) { return $c }
    }
    throw ("找不到带 edge_tts 的 python（试过：{0}）" -f ($cands -join ", "))
}
$py = Resolve-TtsPython
Write-Host "edge-tts python = $py"

# ---- 候选表 ----
# 每槽位：Role / Lang / Text(试听台词) / Candidates(Label, Voice, Rate, Pitch)
$slots = @(
    @{ Role = "santa"; Lang = "zh"; Note = "要'幽默大爷'，不要低沉"
       Text = "吼吼吼，圣诞老人来啦，小朋友！"
       Cand = @(
           @{ Label = "A 云健·原调"; Voice = "zh-CN-YunjianNeural"; Rate = -6;  Pitch = 1.0;  Desc = "现用音色，去掉 0.88 变调后明显没那么闷" },
           @{ Label = "B 云扬·稳重"; Voice = "zh-CN-YunyangNeural"; Rate = -6; Pitch = 1.0;  Desc = "'大爷'感最强（原本是新闻音色，厚实）" },
           @{ Label = "C 云希·温和"; Voice = "zh-CN-YunxiNeural";   Rate = -8; Pitch = 1.0;  Desc = "偏年轻，作为对照；若选它小熊要换别的" }
       ) },
    @{ Role = "santa"; Lang = "en"; Note = "jolly old man，不要低沉"
       Text = "Ho ho ho! Santa is here, little one."
       Cand = @(
           @{ Label = "A Christopher·原调"; Voice = "en-US-ChristopherNeural"; Rate = -6; Pitch = 1.0; Desc = "现用音色原调" },
           @{ Label = "B Brian·亲和厚重"; Voice = "en-US-BrianNeural"; Rate = -6; Pitch = 1.0; Desc = "较新的音色，温暖有厚度，最接近'和蔼大爷'" },
           @{ Label = "C Ryan·英式"; Voice = "en-GB-RyanNeural"; Rate = -6; Pitch = 1.0; Desc = "英式 Father Christmas 的味道" }
       ) },
    @{ Role = "santa"; Lang = "es"; Note = "要'幽默大爷'，不要低沉"
       Text = "¡Jo jo jo! ¡Papá Noel está aquí!"
       Cand = @(
           @{ Label = "A Jorge·原调"; Voice = "es-MX-JorgeNeural"; Rate = -6; Pitch = 1.0; Desc = "现用音色原调" },
           @{ Label = "B Alvaro·西班牙"; Voice = "es-ES-AlvaroNeural"; Rate = -6; Pitch = 1.0; Desc = "西班牙本土成熟男声" },
           @{ Label = "C Tomas·拉美年轻"; Voice = "es-AR-TomasNeural"; Rate = -4; Pitch = 1.0; Desc = "更年轻一点，对照" }
       ) },

    @{ Role = "child"; Lang = "zh"; Note = "要男童"
       Text = "我是圣诞小孩，我们一起玩好不好？"
       Cand = @(
           @{ Label = "A 云夏·原调"; Voice = "zh-CN-YunxiaNeural"; Rate = 0; Pitch = 1.0; Desc = "它本身就是男童音色，去掉 1.15 拔高后不再尖" },
           @{ Label = "B 云夏·活泼"; Voice = "zh-CN-YunxiaNeural"; Rate = 6; Pitch = 1.0; Desc = "同上但语速更快" }
       ) },
    @{ Role = "child"; Lang = "en"; Note = "要男童 —— 英文没有原生男童音色，这是三个折中方案"
       Text = "I am the Christmas Kid. Shall we play?"
       Cand = @(
           @{ Label = "A Eric·少年男声"; Voice = "en-US-EricNeural"; Rate = 0; Pitch = 1.0; Desc = "成年男声但年轻：像大孩子（8~12 岁感），pitch 1.0" },
           @{ Label = "B Thomas·英式少年"; Voice = "en-GB-ThomasNeural"; Rate = 0; Pitch = 1.0; Desc = "同上，英式" },
           @{ Label = "C Ana·破例降调"; Voice = "en-US-AnaNeural"; Rate = 0; Pitch = 0.88; Desc = "真童声但原本是女孩，用变调压成男孩：最像小孩，代价是这个槽位不能 pitch 1.0" },
           @{ Label = "D Ana·女童(现状)"; Voice = "en-US-AnaNeural"; Rate = 0; Pitch = 1.0; Desc = "对照：真童声但明显是女孩" }
       ) },
    @{ Role = "child"; Lang = "es"; Note = "你说西语可以用；这里给两个自然调版本确认"
       Text = "Soy el Niño de Navidad. ¿Jugamos?"
       Cand = @(
           @{ Label = "A Dalia·原调"; Voice = "es-MX-DaliaNeural"; Rate = 0; Pitch = 1.0; Desc = "现用音色原调（成年女声，但语气轻）" },
           @{ Label = "B Dalia·稍快"; Voice = "es-MX-DaliaNeural"; Rate = 4; Pitch = 1.0; Desc = "同上，语速快一点更有小孩感" }
       ) },

    @{ Role = "bear"; Lang = "zh"; Note = "中文太稚嫩，向英文看齐（憨厚成年男）"
       Text = "我是圣诞小熊，蜂蜜饼干分你一半。"
       Cand = @(
           @{ Label = "A 云健"; Voice = "zh-CN-YunjianNeural"; Rate = -8; Pitch = 1.0; Desc = "厚实成年男声，接近英文 Guy 的憨感" },
           @{ Label = "B 云扬"; Voice = "zh-CN-YunyangNeural"; Rate = -8; Pitch = 1.0; Desc = "更稳重，偏'熊爸爸'" },
           @{ Label = "C 云希(现状音色)"; Voice = "zh-CN-YunxiNeural"; Rate = -8; Pitch = 1.0; Desc = "对照：现音色去掉压低变调，更显年轻" }
       ) },
    @{ Role = "bear"; Lang = "es"; Note = "太低沉，向英文看齐"
       Text = "Soy el Osito de Navidad. Te doy la mitad de mis galletas."
       Cand = @(
           @{ Label = "A Jorge·原调"; Voice = "es-MX-JorgeNeural"; Rate = -6; Pitch = 1.0; Desc = "现用音色原调（比 0.86 明显不那么闷）" },
           @{ Label = "B Tomas·拉美"; Voice = "es-AR-TomasNeural"; Rate = -6; Pitch = 1.0; Desc = "更年轻温暖" },
           @{ Label = "C Alonso·美式西语"; Voice = "es-US-AlonsoNeural"; Rate = -6; Pitch = 1.0; Desc = "美式西语，厚而清楚" }
       ) },
    @{ Role = "bear"; Lang = "en"; Note = "你说很完美；但 pitch 归 1.0 会改掉它，所以给对照"
       Text = "I am the Christmas Bear. Half my honey cookies are yours."
       Cand = @(
           @{ Label = "A Guy·原调"; Voice = "en-US-GuyNeural"; Rate = -8; Pitch = 1.0; Desc = "现音色原调" },
           @{ Label = "B Brian"; Voice = "en-US-BrianNeural"; Rate = -6; Pitch = 1.0; Desc = "更厚一点，对照" },
           @{ Label = "C 现状(0.86 变调)"; Voice = "en-US-GuyNeural"; Rate = -8; Pitch = 0.86; Desc = "你已经验收的那一版，用来对比'归 1.0 后差多少'" }
       ) },

    @{ Role = "reindeer"; Lang = "zh"; Note = "太年轻，向英/西看齐（成熟温暖女声）"
       Text = "我是圣诞麋鹿，跟着我的鼻子就能回家。"
       Cand = @(
           @{ Label = "A 晓晓·原调"; Voice = "zh-CN-XiaoxiaoNeural"; Rate = 2; Pitch = 1.0; Desc = "现音色原调并放慢：最直接的'减龄'改法" },
           @{ Label = "B 晓伊·原调"; Voice = "zh-CN-XiaoyiNeural"; Rate = 0; Pitch = 1.0; Desc = "另一个女声，音色本身更成熟些" },
           @{ Label = "C 现状(1.10)"; Voice = "zh-CN-XiaoxiaoNeural"; Rate = 6; Pitch = 1.10; Desc = "对照：现版" }
       ) },
    @{ Role = "reindeer"; Lang = "en"; Note = "你说很完美；pitch 归 1.0 会改掉，给对照"
       Text = "I am the Christmas Reindeer. Follow my nose and home is that way."
       Cand = @(
           @{ Label = "A Aria·原调"; Voice = "en-US-AriaNeural"; Rate = 6; Pitch = 1.0; Desc = "现音色原调" },
           @{ Label = "B Emma·轻快"; Voice = "en-US-EmmaNeural"; Rate = 4; Pitch = 1.0; Desc = "新音色，明亮" },
           @{ Label = "C 现状(1.10)"; Voice = "en-US-AriaNeural"; Rate = 6; Pitch = 1.10; Desc = "你验收的那一版" }
       ) },
    @{ Role = "reindeer"; Lang = "es"; Note = "你说很完美；pitch 归 1.0 会改掉，给对照"
       Text = "Soy el Reno de Navidad. Sigue mi nariz y casa está por allí."
       Cand = @(
           @{ Label = "A Dalia·原调"; Voice = "es-MX-DaliaNeural"; Rate = 6; Pitch = 1.0; Desc = "现音色原调" },
           @{ Label = "B Elvira·西班牙"; Voice = "es-ES-ElviraNeural"; Rate = 4; Pitch = 1.0; Desc = "西班牙女声，更成熟" },
           @{ Label = "C 现状(1.10)"; Voice = "es-MX-DaliaNeural"; Rate = 6; Pitch = 1.10; Desc = "你验收的那一版" }
       ) },

    @{ Role = "duck"; Lang = "zh"; Note = "中文太细/太尖"
       Text = "嘎嘎，我是圣诞鸭子，刚洗完澡！"
       Cand = @(
           @{ Label = "A 晓伊·原调"; Voice = "zh-CN-XiaoyiNeural"; Rate = 8; Pitch = 1.0; Desc = "现音色去掉 1.28 拔高，不再尖细" },
           @{ Label = "B 晓晓"; Voice = "zh-CN-XiaoxiaoNeural"; Rate = 10; Pitch = 1.0; Desc = "更柔和的女声，卡通感靠语速" },
           @{ Label = "C 云夏(男童鸭)"; Voice = "zh-CN-YunxiaNeural"; Rate = 8; Pitch = 1.0; Desc = "男童声演鸭子，另一种卡通思路" }
       ) },
    @{ Role = "duck"; Lang = "en"; Note = "你说可以；pitch 归 1.0 会改掉，给对照"
       Text = "Quack! I am the Christmas Duck, fresh from the bath!"
       Cand = @(
           @{ Label = "A Jenny·原调"; Voice = "en-US-JennyNeural"; Rate = 12; Pitch = 1.0; Desc = "现音色原调" },
           @{ Label = "B Emma"; Voice = "en-US-EmmaNeural"; Rate = 10; Pitch = 1.0; Desc = "新音色，更俏皮" },
           @{ Label = "C 现状(1.28)"; Voice = "en-US-JennyNeural"; Rate = 12; Pitch = 1.28; Desc = "你验收的那一版" }
       ) },
    @{ Role = "duck"; Lang = "es"; Note = "你说可以；pitch 归 1.0 会改掉，给对照"
       Text = "¡Cuac! Soy el Patito de Navidad, ¡recién bañado!"
       Cand = @(
           @{ Label = "A Dalia·原调"; Voice = "es-MX-DaliaNeural"; Rate = 12; Pitch = 1.0; Desc = "现音色原调" },
           @{ Label = "B Elvira"; Voice = "es-ES-ElviraNeural"; Rate = 10; Pitch = 1.0; Desc = "西班牙女声，对照" },
           @{ Label = "C 现状(1.28)"; Voice = "es-MX-DaliaNeural"; Rate = 12; Pitch = 1.28; Desc = "你验收的那一版" }
       ) },

    @{ Role = "pumpkin_monster"; Lang = "zh"; Note = "★冲突1：怪物感来自 0.68 变调，归 1.0 会变普通"
       Text = "嘿嘿嘿，我是南瓜怪！我不咬人。"
       Cand = @(
           @{ Label = "A 归 1.0（严格同声）"; Voice = "zh-CN-YunjianNeural"; Rate = -6; Pitch = 1.0; Desc = "本地=云端完全同声，但失去压低变调，怪物感弱" },
           @{ Label = "B 保留 0.68（现状）"; Voice = "zh-CN-YunjianNeural"; Rate = -6; Pitch = 0.68; Desc = "你验收的那一版；云端要额外补变调才接近" }
       ) },
    @{ Role = "pumpkin_monster"; Lang = "en"; Note = "★冲突1"
       Text = "He he he, I am the Pumpkin Monster! I do not bite."
       Cand = @(
           @{ Label = "A 归 1.0"; Voice = "en-US-GuyNeural"; Rate = -6; Pitch = 1.0; Desc = "严格同声，怪物感弱" },
           @{ Label = "B 保留 0.68"; Voice = "en-US-GuyNeural"; Rate = -6; Pitch = 0.68; Desc = "现状" }
       ) },
    @{ Role = "pumpkin_monster"; Lang = "es"; Note = "★冲突1"
       Text = "Je je je, ¡soy el Monstruo Calabaza! No muerdo."
       Cand = @(
           @{ Label = "A 归 1.0"; Voice = "es-MX-JorgeNeural"; Rate = -6; Pitch = 1.0; Desc = "严格同声，怪物感弱" },
           @{ Label = "B 保留 0.68"; Voice = "es-MX-JorgeNeural"; Rate = -6; Pitch = 0.68; Desc = "现状" }
       ) },

    @{ Role = "pumpkin_pillow"; Lang = "zh"; Note = "改成万圣幽灵：轻飘飘/瘆人/空虚"
       Text = "呼——我从很远的地方飘过来，陪你待一会儿。"
       Cand = @(
           @{ Label = "A 晓晓·慢"; Voice = "zh-CN-XiaoxiaoNeural"; Rate = -10; Pitch = 1.0; Desc = "软而慢，最轻飘" },
           @{ Label = "B 晓伊·慢"; Voice = "zh-CN-XiaoyiNeural"; Rate = -10; Pitch = 1.0; Desc = "更气声一点" },
           @{ Label = "C 云扬·低沉空灵"; Voice = "zh-CN-YunyangNeural"; Rate = -12; Pitch = 1.0; Desc = "男声，空虚感更强" }
       ) },
    @{ Role = "pumpkin_pillow"; Lang = "en"; Note = "ghost: airy / eerie / hollow"
       Text = "Whoo... I drifted in from very far away. I will stay with you a while."
       Cand = @(
           @{ Label = "A Aria·慢"; Voice = "en-US-AriaNeural"; Rate = -10; Pitch = 1.0; Desc = "气声感最好" },
           @{ Label = "B Michelle·慢"; Voice = "en-US-MichelleNeural"; Rate = -10; Pitch = 1.0; Desc = "更柔和的低语感" },
           @{ Label = "C Sonia·英式低"; Voice = "en-GB-SoniaNeural"; Rate = -12; Pitch = 1.0; Desc = "英式女声压低语速，空灵" }
       ) },
    @{ Role = "pumpkin_pillow"; Lang = "es"; Note = "fantasma: aireado / inquietante / hueco"
       Text = "Uuu... vengo desde muy lejos. Me quedo contigo un rato."
       Cand = @(
           @{ Label = "A Dalia·慢"; Voice = "es-MX-DaliaNeural"; Rate = -10; Pitch = 1.0; Desc = "现音色，慢速" },
           @{ Label = "B Elvira·西班牙"; Voice = "es-ES-ElviraNeural"; Rate = -10; Pitch = 1.0; Desc = "西班牙女声" },
           @{ Label = "C Paloma·美式西语"; Voice = "es-US-PalomaNeural"; Rate = -10; Pitch = 1.0; Desc = "中性偏轻" }
       ) }
)

# ===== 第二轮：西语小孩（edge 无西语童声）+ 幽灵（要更恐怖）=====
$ECHO = "aecho=0.8:0.9:200|400|650:0.5|0.35|0.2"
$slotsRound2 = @(
    @{ Role = "child"; Lang = "es"; Note = "西语没有童声音色 → 只能升调模拟（做不到男童）"
       Text = "Soy el Niño de Navidad. ¿Jugamos?"
       Cand = @(
           @{ Label = "A Dalia·升调"; Voice = "es-MX-DaliaNeural"; Rate = 0; Pitch = 1.18; Desc = "成年女声升调=女童，最接近童声" },
           @{ Label = "B Dalia·升调+快"; Voice = "es-MX-DaliaNeural"; Rate = 6; Pitch = 1.22; Desc = "更高更活泼" },
           @{ Label = "C Paloma·升调"; Voice = "es-US-PalomaNeural"; Rate = 0; Pitch = 1.15; Desc = "另一种女声升调" },
           @{ Label = "D 原版对照(1.15)"; Voice = "es-MX-DaliaNeural"; Rate = 0; Pitch = 1.15; Desc = "你第一次听时说过可以的版本" }
       ) },
    @{ Role = "pumpkin_pillow"; Lang = "zh"; Note = "幽灵：要恐怖、要万圣氛围"
       Text = "呼——我从很远的地方飘过来，陪你待一会儿。"
       Cand = @(
           @{ Label = "A 云扬·阴森低语"; Voice = "zh-CN-YunyangNeural"; Rate = -22; Pitch = 1.0; Desc = "低沉+极慢，压迫感" },
           @{ Label = "B 晓伊·气声女鬼"; Voice = "zh-CN-XiaoyiNeural"; Rate = -28; Pitch = 1.0; Desc = "女声极慢，阴冷" },
           @{ Label = "C 云健·空灵男"; Voice = "zh-CN-YunjianNeural"; Rate = -18; Pitch = 0.85; Desc = "降调=空洞、不像活人" },
           @{ Label = "D 云扬·回声幽灵"; Voice = "zh-CN-YunyangNeural"; Rate = -20; Pitch = 0.9; Fx = $ECHO; Desc = "★带回声效果，最像鬼；选它我要给云端加一个后处理补丁才能两边一致" }
       ) },
    @{ Role = "pumpkin_pillow"; Lang = "en"; Note = "ghost: scarier, Halloween mood"
       Text = "Whoo... I drifted in from very far away. I will stay with you a while."
       Cand = @(
           @{ Label = "A Christopher·low whisper"; Voice = "en-US-ChristopherNeural"; Rate = -22; Pitch = 1.0; Desc = "deep + very slow" },
           @{ Label = "B Sonia·hollow woman"; Voice = "en-GB-SoniaNeural"; Rate = -28; Pitch = 1.0; Desc = "female, very slow, cold" },
           @{ Label = "C Brian·spectral male"; Voice = "en-US-BrianNeural"; Rate = -18; Pitch = 0.85; Desc = "pitched down = hollow, not-alive" },
           @{ Label = "D Aria·reverb ghost"; Voice = "en-US-AriaNeural"; Rate = -20; Pitch = 0.9; Fx = $ECHO; Desc = "★with echo, most ghostly; needs a cloud patch to match" }
       ) },
    @{ Role = "pumpkin_pillow"; Lang = "es"; Note = "fantasma: más terrorífico"
       Text = "Uuu... vengo desde muy lejos. Me quedo contigo un rato."
       Cand = @(
           @{ Label = "A Jorge·susurro grave"; Voice = "es-MX-JorgeNeural"; Rate = -22; Pitch = 1.0; Desc = "低沉+极慢" },
           @{ Label = "B Elvira·voz hueca"; Voice = "es-ES-ElviraNeural"; Rate = -28; Pitch = 1.0; Desc = "女声极慢、阴冷" },
           @{ Label = "C Alvaro·espectral"; Voice = "es-ES-AlvaroNeural"; Rate = -18; Pitch = 0.85; Desc = "降调=空洞" },
           @{ Label = "D Dalia·con eco"; Voice = "es-MX-DaliaNeural"; Rate = -20; Pitch = 0.9; Fx = $ECHO; Desc = "★带回声，最像鬼；选它需要云端补丁" }
       ) }
)

if ($Round -eq 2) { $slots = $slotsRound2 }

# ===== 第三轮：幽灵中文要"女声 + 同一个回声效果" =====
$slotsRound3 = @(
    @{ Role = "pumpkin_pillow"; Lang = "zh"; Note = "幽灵中文：女声 + 回声（与 D 同样的声效）"
       Text = "呼——我从很远的地方飘过来，陪你待一会儿。"
       Cand = @(
           @{ Label = "A 晓伊·回声"; Voice = "zh-CN-XiaoyiNeural"; Rate = -20; Pitch = 0.9; Fx = $ECHO; Desc = "女声，与 D 完全同参数（D 是云扬男声）" },
           @{ Label = "B 晓晓·回声"; Voice = "zh-CN-XiaoxiaoNeural"; Rate = -20; Pitch = 0.9; Fx = $ECHO; Desc = "更柔的女声，气声感更强" },
           @{ Label = "C 晓伊·更低沉"; Voice = "zh-CN-XiaoyiNeural"; Rate = -24; Pitch = 0.82; Fx = $ECHO; Desc = "更低更慢，更瘆人一档" }
       ) }
)
if ($Round -eq 3) { $slots = $slotsRound3 }

# 静音分隔
$silence = Join-Path $tmp "silence.mp3"
& ffmpeg -y -v error -f lavfi -i "anullsrc=r=16000:cl=mono" -t $GAP -c:a libmp3lame -b:a 48k -ar 16000 -ac 1 $silence 2>&1 | Out-Null
if (-not (Test-Path $silence)) { throw "生成静音失败" }

$rows = New-Object System.Collections.ArrayList
$slotDone = 0
$total = $slots.Count

foreach ($slot in $slots) {
    $role = $slot.Role; $lang = $slot.Lang; $text = $slot.Text
    $slotName = "{0}-{1}" -f $role, $lang
    Write-Host ("[{0}/{1}] {2}  ({3})" -f (++$slotDone), $total, $slotName, $slot.Note)

    $listFile = Join-Path $tmp "list.txt"
    $entries = New-Object System.Collections.ArrayList
    $idx = 0
    foreach ($cand in $slot.Cand) {
        $idx++
        $raw = Join-Path $tmp ("{0}-{1:D2}-raw.mp3" -f $slotName, $idx)
        $norm = Join-Path $tmp ("{0}-{1:D2}.mp3" -f $slotName, $idx)
        $rateArg = "{0}{1}%" -f $(if ([int]$cand.Rate -ge 0) { "+" } else { "" }), [int]$cand.Rate

        $ttsCode = 1
        for ($try = 1; $try -le 3; $try++) {
            if (Test-Path $raw) { Remove-Item $raw -Force }
            $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
            & $py -m edge_tts --voice $cand.Voice "--rate=$rateArg" --text $text --write-media $raw 2>&1 | Out-Null
            $ttsCode = $LASTEXITCODE
            $ErrorActionPreference = $prev
            if ($ttsCode -eq 0 -and (Test-Path $raw) -and (Get-Item $raw).Length -gt 1024) { break }
            Start-Sleep -Seconds 2
        }
        if ($ttsCode -ne 0 -or -not (Test-Path $raw)) { throw ("edge-tts 失败：{0} {1}" -f $slotName, $cand.Voice) }

        # 变调（只有对照组不为 1.0）+ 统一响度，与量产链一致
        $filters = @()
        if ($cand.Fx) { $filters += [string]$cand.Fx }
        if ([double]$cand.Pitch -ne 1.0) { $filters += ("rubberband=pitch={0}:formant=shifted" -f $cand.Pitch) }
        $filters += "loudnorm=I=-18:TP=-1.5:LRA=11"
        $filterStr = $filters -join ","
        $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
        & ffmpeg -y -v error -i $raw -af $filterStr -c:a libmp3lame -b:a 48k -ac 1 -ar 16000 $norm 2>&1 | Out-Null
        $ffCode = $LASTEXITCODE
        $ErrorActionPreference = $prev
        if ($ffCode -ne 0 -or -not (Test-Path $norm)) { throw ("ffmpeg 失败：{0} 候选 {1}" -f $slotName, $idx) }

        $secs = 0.0
        $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
        $secs = [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 $norm 2>&1)
        $ErrorActionPreference = $prev

        [void]$entries.Add(("file '{0}'" -f ($norm -replace '\\', '/')))
        if ($idx -lt $slot.Cand.Count) { [void]$entries.Add(("file '{0}'" -f ($silence -replace '\\', '/'))) }

        [void]$rows.Add([pscustomobject][ordered]@{
            "槽位"     = $slotName
            "角色"     = $role
            "语言"     = $lang
            "候选"     = $cand.Label
            "音色"     = $cand.Voice
            "语速%"    = $cand.Rate
            "变调"     = $cand.Pitch
            "时长(秒)" = ("{0:N2}" -f $secs)
            "说明"     = $cand.Desc
            "试听台词" = $text
        })
        Write-Host ("    {0,-24} {1,-28} rate={2,4} pitch={3}  {4:N2}s" -f $cand.Label, $cand.Voice, $cand.Rate, $cand.Pitch, $secs)
    }

    [System.IO.File]::WriteAllLines($listFile, $entries, (New-Object System.Text.UTF8Encoding($false)))
    $slotOut = Join-Path $OutFull ("{0}.mp3" -f $slotName)
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    & ffmpeg -y -v error -f concat -safe 0 -i $listFile -c copy $slotOut 2>&1 | Out-Null
    $concatCode = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($concatCode -ne 0) { throw ("拼接失败：{0}" -f $slotName) }
}

$rows | Export-Csv -Path (Join-Path $OutFull "候选对照.csv") -NoTypeInformation -Encoding UTF8

$md = New-Object System.Collections.ArrayList
[void]$md.Add("# 音色候选试听包")
[void]$md.Add("")
[void]$md.Add("每个文件 = 一个槽位的候选**依次连播**（候选之间 0.7 秒静音）。对照 `候选对照.csv` 看第几个是谁。")
[void]$md.Add("")
[void]$md.Add("## 怎么听")
[void]$md.Add("")
[void]$md.Add("1. 按 `角色-语言.mp3` 逐个听，记下每个槽位要哪个候选（A/B/C…）。")
[void]$md.Add("2. 变调一律 1.0（=不变调），只有标着「现状」的对照组保留旧变调 —— 那就是「归 1.0 之后差多少」的直观对比。")
[void]$md.Add("3. 把结果一次发我（例如：santa-zh=B, bear-en=A, 幽灵-en=A …），我据此定稿并全量重做。")
[void]$md.Add("")
[void]$md.Add("## 必须你拍板的两个冲突")
[void]$md.Add("")
[void]$md.Add("1. **南瓜怪**：它的「怪物感」来自 0.68 变调。A=归 1.0（本地=云端完全同声，但怪物感变弱）；B=保留 0.68（保住音色，但云端要额外补变调、只能近似）。")
[void]$md.Add("2. **小孩英文**：edge 音色库里**没有男童**（只有女孩 Ana/Maisie）。A/B=用少年男声（像大孩子，pitch 1.0）；C=破例给这一个槽位保留变调，把女孩压成男孩（最像小孩）；D=维持女童。")
[void]$md.Add("")
[void]$md.Add("## 其他说明")
[void]$md.Add("")
[void]$md.Add("- 中文只有 6 个大陆音色（无老年男声）→ 「幽默大爷」只能逼近，我不会假装能做到一模一样。")
[void]$md.Add("- 你已验收的英/西套（小熊/麋鹿/鸭子）也在包里放了「现状」对照：选它=保留你听惯的那版（该槽位就不满足 pitch 1.0），选 A/B=严格同声但音色会变。")
[void]$md.Add("- 幽灵槽位用的是临时台词（人设要重写），只听音色不看内容。")
[void]$md.Add("")
[void]$md.Add(("生成：`doll-voice\make-voice-audition.ps1`（{0} 个槽位 / {1} 个候选）" -f $slots.Count, $rows.Count))
[System.IO.File]::WriteAllText((Join-Path $OutFull "README.md"), ($md -join "`r`n"), (New-Object System.Text.UTF8Encoding($false)))

Remove-Item $tmp -Recurse -Force

Write-Host ""
Write-Host ("完成：{0}" -f $OutFull)
Write-Host ("槽位 {0} 个 / 候选 {1} 个" -f $slots.Count, $rows.Count)
