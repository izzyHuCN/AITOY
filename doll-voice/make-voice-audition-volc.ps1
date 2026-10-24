# ===================================================================
#  火山（豆包）音色候选试听包 —— 任务 2 Step B
#
#  与 make-voice-audition.ps1（round 1~3，edge-tts）同一套产物结构，只换合成腿：
#     每槽位一条 <角色>-<语言>.mp3，候选依次连播（候选之间 0.7 秒静音）
#     + 候选对照.csv + README.md
#
#  合成腿 = doll-voice\volc_tts.py（与云端**同 endpoint / 同鉴权 / 同 resource_id**），
#  后期链沿用该槽位现役配方（voice_fx.json 的 fx + voices.json 的 pitch + loudnorm -18），
#  这样你听到的 = 换上火山之后娃娃大概会发出的声音（语速是初值，Step C 再逐档对齐）。
#
#  用法：
#     powershell -NoProfile -File C:\AITOY\doll-voice\make-voice-audition-volc.ps1
#     ... -Out C:\AITOY\音色试听4_火山 -Force
#     ... -Only santa-zh,bear-en        只重做某几个槽位
#     ... -NoPost                       不做变调/回声，只听音色原声
#
#  第 6 轮（2026-09-28）：给 3 个**全新角色**（gnome 侏儒 / mouse 老鼠 / kangaroo 袋鼠）出试听。
#  新角色在 voices.json 里还没有这一套、doll-voice\<角色>\<语言>\lines.json 也还不存在，
#  所以这一轮的槽位表 $CAND6 自带台词（Text）与语速（Rate）：
#     powershell -NoProfile -File C:\AITOY\doll-voice\make-voice-audition-volc.ps1 `
#         -Round 6 -Out C:\AITOY\音色试听10_新角色9槽_20260928 -KeepCandidates -Force
#  -KeepCandidates 会把每个候选**单独**留一份到 <Out>\候选\（连播文件里候选是连在一起的，
#  单份文件方便反复 A/B）。第 4/5 轮不加这个开关时，产物与以前完全一致。
#
#  第 7 轮（2026-10-05）：5 款**全新产品** × 3 语言 = 15 槽 ——
#  skeleton_r31（黑毛小鬼）/ skeleton_r32（绅士）/ bear_r33（皇家卫兵）/ dachshund_r34（腊肠犬厨师）/
#  broom_r35（魔法扫把）。候选全部从「空闲池」里挑（现役 45 套没用过的已授权音色），
#  **语速与变调都由候选自己给**（$CAND7 的 Rate / Pitch），台词在 $META7（一句短 + 一句长，连读）。
#  本轮允许个别候选合成失败（标「池外」的 5 个音色不在探测池里）—— 失败的候选**丢弃并继续**，
#  跑完在控制台汇总；其余轮次仍是「失败即 throw」。
#     powershell -NoProfile -File C:\AITOY\doll-voice\make-voice-audition-volc.ps1 `
#         -Round 7 -Out C:\AITOY\音色试听11_新角色5款15槽_20261005 -KeepCandidates -Force
#
#  第 8 轮（2026-10-05）：第 7 轮听完后的**补选** —— 只补 5 个槽（第 7 轮的其余 10 个槽已定稿，
#  见 音色试听11_新角色5款15槽_20261005\定稿_第7轮选择.csv），候选表是 $CAND8 + $META8：
#    skeleton_r32-zh 全不合格 → 要更阴柔、更怪异、渣男（轻佻、洒脱）
#    skeleton_r32-en 勉强可用（tim -4/0.95 保底）→ 仍要更阴柔怪异
#    skeleton_r32-es 全不行（太低沉刻板）→ 要活、花花公子、轻佻
#    dachshund_r34-es 全不行 → 照 zh（少年之心 10/1.02）/ en（活力教练 10/1.05）找活泼男声
#    broom_r35-zh 全不行 → 照 en（jane -8/0.85）/ es（温柔解说女 -8/0.88）找温柔成熟女声
#  语义与第 7 轮完全一致（Rate/Pitch 逐候选自带；个别候选合成失败即丢弃并继续；出 清单.csv 与
#  _撞音色核对.txt），只是**本轮是补选** —— 候选允许与第 7 轮同槽位的落选音色不同参数、也允许
#  与别的槽位复用同一把嗓子（同一角色的三语同源是设计，跨角色复用请看 _撞音色核对.txt 的占用列）。
#     powershell -NoProfile -File C:\AITOY\doll-voice\make-voice-audition-volc.ps1 `
#         -Round 8 -Out C:\AITOY\音色试听12_第8轮补选_20261005 -KeepCandidates -Force
#
#  第 9 轮（2026-10-05）：第 8 轮听完后的**第二次补选** —— 只补 2 个槽（第 8 轮其余 3 个槽已定稿：
#  见 音色试听12_第8轮补选_20261005\定稿_第7-8轮选择.csv），候选表是 $CAND9 + $META9：
#    skeleton_r32-zh 全不合格（第 7/8 轮合计 11 条全否）→ 用户指定的刀口：照 **skeleton_r32-es 定稿**
#      那把 en_male_diyuwenrounan（低语温柔男）的"味"（儒雅、阴柔、轻佻，不低沉）重新找中文嗓子。
#      这一轮第一次启用火山 2.0 的 **ICL 角色音色**（ICL_uranus_*_tob：儒雅公子 / 枕边低语 /
#      清逸苏感 / 翩翩公子 / 腹黑公子 —— 官方角色音色库），另加 uranus 常规池里没试过的
#      儒雅青年 / 温柔小哥。
#    skeleton_r32-en 全不合格 → 同方向找英文嗓子：ICL 英文角色音色（Alastor / Ethan / Michael /
#      Noah / Xavier / Zayne）+ es 定稿同嗓的英文原声（en_male_diyuwenrounan，轻佻版）做三语同源对照。
#  标「新音色」的候选是本轮第一次点名试的 ID：**合成失败即丢弃并继续**（软失败，同第 7/8 轮）。
#  定稿前已用 volc_tts.py 逐个点名试过"能出声"（假 ID 对照证明服务端没有静默回退），并用
#  --transport bi（云端用的双向流式腿）逐条验过 —— 不通过的不进候选表。
#     powershell -NoProfile -File C:\AITOY\doll-voice\make-voice-audition-volc.ps1 `
#         -Round 9 -Out C:\AITOY\音色试听13_第9轮_r32zh_en_20261005 -KeepCandidates -Force
#
#  Key 只从环境变量 AITOY_VOLC_KEY 或本机 MySQL 读，不落盘、不回显。
# ===================================================================
param(
    [ValidateSet(4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14)][int]$Round = 4,
    [string]$Out = "",
    [string[]]$Only = @(),
    [switch]$NoPost,
    [switch]$KeepCandidates,
    [switch]$Force
)

$ErrorActionPreference = "Stop"
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$VOLC = Join-Path $scriptDir "volc_tts.py"
$DOLL = "C:\AITOY\doll-voice"
$TMP = Join-Path $env:TEMP "aitoy-audition-volc"
$GAP = 0.7
$DB = "xiaozhi-esp32-server-db"
if ([string]::IsNullOrWhiteSpace($Out)) {
    $Out = switch ($Round) {
        5 { "C:\AITOY\音色试听5_火山" }
        7 { "C:\AITOY\音色试听11_新角色5款15槽_20261005" }
        8 { "C:\AITOY\音色试听12_第8轮补选_20261005" }
        9 { "C:\AITOY\音色试听13_第9轮_r32zh_en_20261005" }
        10 { "C:\AITOY\音色试听14_第10轮_bear33en_es小男孩_20261006" }
        11 { "C:\\AITOY\\音色试听15_第11轮_bear33_三语憨憨_20261007" }
        default { "C:\AITOY\音色试听4_火山" }   # 第 4/6 轮沿用老默认（第 6 轮历史上也是显式给 -Out）
    }
}

if (-not (Test-Path $VOLC)) { throw "找不到合成腿：$VOLC" }
if ($Only.Count -eq 1 -and $Only[0] -match ",") { $Only = $Only[0].Split(",") | ForEach-Object { $_.Trim() } }

# ---- 凭据（只读，不打印）----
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
if ([string]::IsNullOrWhiteSpace($key)) {
    throw "没拿到火山 Key：先启动本机自建栈（测试菜单第 8 项），或设置环境变量 AITOY_VOLC_KEY"
}
$env:AITOY_VOLC_KEY = $key
Write-Host ("[凭据] 已就绪（长度 " + $key.Length + "，不回显）")

# ---- 候选表：role-lang -> 候选音色（全部来自 2026-09-26 探测的 74 个已授权音色）----
$CAND = [ordered]@{
    "santa-zh" = @(
        @{ Voice = "zh_male_wennuanahu_uranus_bigtts"; Desc = "温暖阿虎：醇厚中年男声，最像和蔼大爷" },
        @{ Voice = "zh_male_ruyayichen_uranus_bigtts"; Desc = "儒雅逸辰：斯文，憨味少一点" },
        @{ Voice = "zh_male_m191_uranus_bigtts"; Desc = "云舟 2.0：通用男声，稳" },
        @{ Voice = "zh_female_xueayi_saturn_bigtts"; Desc = "儿童绘本：讲故事的女声（对照，看要不要换性别）" }
    )
    "santa-en" = @(
        @{ Voice = "en_male_father-christmas_uranus_bigtts"; Desc = "Father Christmas：官方圣诞老人音色，长者腔" },
        @{ Voice = "en_male_joker_uranus_bigtts"; Desc = "Joker：温暖磁性的中年男声" },
        @{ Voice = "en_male_godfather_uranus_bigtts"; Desc = "Godfather：成熟、情感真挚" },
        @{ Voice = "en_male_ronald_uranus_bigtts"; Desc = "Ronald：英式绅士（Father Christmas 的英伦味）" }
    )
    "santa-es" = @(
        @{ Voice = "es_male_dani_uranus_bigtts"; Desc = "Dani：热情健谈的叔叔（欧洲西语）" },
        @{ Voice = "mx_male_bv165narrator_uranus_bigtts"; Desc = "旁白男声：沉稳平实（拉美）" },
        @{ Voice = "es_male_guillem_uranus_bigtts"; Desc = "Guillem：随和放松、亲和" }
    )

    "child-zh" = @(
        @{ Voice = "zh_male_naiqimengwa_uranus_bigtts"; Desc = "奶气萌娃：真童声（男）" },
        @{ Voice = "saturn_zh_male_tiancaitongzhuo_tob"; Desc = "天才同桌：少年感" },
        @{ Voice = "saturn_zh_male_shuanglangshaonian_tob"; Desc = "爽朗少年：活泼男孩" },
        @{ Voice = "zh_female_xueayi_saturn_bigtts"; Desc = "儿童绘本：讲故事（女童感，对照）" }
    )
    "child-en" = @(
        @{ Voice = "en_male_motivational-coach_uranus_bigtts"; Desc = "活力大学生：英文没有童声，这是最接近的年轻男声" },
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts"; Desc = "幽默解说男：轻快" },
        @{ Voice = "en_female_jane_uranus_bigtts"; Desc = "Jane：活力年轻女孩（对照）" },
        @{ Voice = "en_male_adam-imitation_uranus_bigtts"; Desc = "随和年轻男声" }
    )
    "child-es" = @(
        @{ Voice = "es_female_ht_mx_f6_uranus_bigtts"; Desc = "Marisol：活泼热情（西语没有童声）" },
        @{ Voice = "mx_female_leslie_uranus_bigtts"; Desc = "Leslie：温柔年轻女声" }
    )

    "bear-zh" = @(
        @{ Voice = "zh_male_zhubajie_uranus_bigtts"; Desc = "猪八戒：憨厚低沉，天生憨熊感" },
        @{ Voice = "zh_male_wennuanahu_uranus_bigtts"; Desc = "温暖阿虎：醇厚（若和圣诞老人选了同一个，这里要换）" },
        @{ Voice = "zh_male_taocheng_uranus_bigtts"; Desc = "小天 2.0：温和" },
        @{ Voice = "zh_male_sunwukong_uranus_bigtts"; Desc = "猴哥：调皮（对照）" }
    )
    "bear-en" = @(
        @{ Voice = "en_male_cowboy-bob_uranus_bigtts"; Desc = "Cowboy Bob：沙哑松弛，憨憨的" },
        @{ Voice = "en_male_marcus_uranus_bigtts"; Desc = "Marcus：醇厚深沉" },
        @{ Voice = "en_male_david_uranus_bigtts"; Desc = "David：低沉厚重、语速舒缓" },
        @{ Voice = "en_male_simba_p1_uranus_bigtts"; Desc = "Simba：成熟内敛" }
    )
    "bear-es" = @(
        @{ Voice = "mx_male_marcelo_uranus_bigtts"; Desc = "Marcelo：温文尔雅的年轻人（稳重）" },
        @{ Voice = "mx_male_bv165narrator_uranus_bigtts"; Desc = "旁白男声：沉稳" },
        @{ Voice = "es_male_guillem_uranus_bigtts"; Desc = "Guillem：随和亲和" }
    )

    "reindeer-zh" = @(
        @{ Voice = "zh_female_qingxinnvsheng_uranus_bigtts"; Desc = "清新女声：干净温暖" },
        @{ Voice = "zh_female_linjianvhai_uranus_bigtts"; Desc = "邻家女孩：亲切" },
        @{ Voice = "zh_female_xueayi_saturn_bigtts"; Desc = "儿童绘本：讲故事感" },
        @{ Voice = "zh_female_liuchangnv_uranus_bigtts"; Desc = "流长女：柔" }
    )
    "reindeer-en" = @(
        @{ Voice = "en_female_allison_uranus_bigtts"; Desc = "Allison：开朗热情、温暖" },
        @{ Voice = "en_female_joanne_uranus_bigtts"; Desc = "Joanne：清脆活泼（偏年轻）" },
        @{ Voice = "en_female_rachel_p1_uranus_bigtts"; Desc = "Rachel：表现力强、明亮" },
        @{ Voice = "en_female_wenrouzhishijieshuonv_uranus_bigtts"; Desc = "温柔知识解说女：大姐姐感" }
    )
    "reindeer-es" = @(
        @{ Voice = "mx_female_leslie_uranus_bigtts"; Desc = "Leslie：温柔自然" },
        @{ Voice = "es_female_bv084_uranus_bigtts"; Desc = "bv084：理性清晰" },
        @{ Voice = "es_female_ht_mx_f6_uranus_bigtts"; Desc = "Marisol：活泼热情（拉美）" }
    )

    "duck-zh" = @(
        @{ Voice = "zh_male_sunwukong_uranus_bigtts"; Desc = "猴哥：最卡通夸张的男声" },
        @{ Voice = "zh_female_peiqi_uranus_bigtts"; Desc = "佩奇：卡通女声" },
        @{ Voice = "zh_female_popo_uranus_bigtts"; Desc = "泼泼：活泼" },
        @{ Voice = "saturn_zh_female_tiaopigongzhu_tob"; Desc = "调皮公主：俏皮" }
    )
    "duck-en" = @(
        @{ Voice = "en_male_gollum_uranus_bigtts"; Desc = "Gollum：怪声（最夸张）" },
        @{ Voice = "en_male_fernando-martinez_uranus_bigtts"; Desc = "Fernando：开朗、对话感强" },
        @{ Voice = "en_female_joanne_uranus_bigtts"; Desc = "Joanne：清脆活泼" },
        @{ Voice = "en_male_motivational-coach_uranus_bigtts"; Desc = "活力大学生：超有动感" }
    )
    "duck-es" = @(
        @{ Voice = "es_female_ht_mx_f6_uranus_bigtts"; Desc = "Marisol：活泼热情" },
        @{ Voice = "mx_female_leslie_uranus_bigtts"; Desc = "Leslie：温柔（对照）" },
        @{ Voice = "es_male_dani_uranus_bigtts"; Desc = "Dani：热情健谈（男声对照）" }
    )

    "pumpkin_pillow-zh" = @(
        @{ Voice = "zh_female_gufengshaoyu_uranus_bigtts"; Desc = "古风少御：清冷飘忽，配回声最像幽灵" },
        @{ Voice = "zh_female_liuchangnv_uranus_bigtts"; Desc = "流长女：气声柔" },
        @{ Voice = "zh_male_xuanyijieshuo_uranus_bigtts"; Desc = "玄一解说：低沉、空(旁白感)" },
        @{ Voice = "zh_female_mizai_saturn_bigtts"; Desc = "米仔：轻飘" }
    )
    "pumpkin_pillow-en" = @(
        @{ Voice = "en_male_gollum_uranus_bigtts"; Desc = "Gollum：瘆人怪声（配回声）" },
        @{ Voice = "en_male_godfather_uranus_bigtts"; Desc = "Godfather：低沉、有阴影感" },
        @{ Voice = "en_male_knightley_uranus_bigtts"; Desc = "Knightley：深沉端庄" },
        @{ Voice = "en_female_wenrouzhishijieshuonv_uranus_bigtts"; Desc = "温柔解说女：轻(对照)" }
    )
    "pumpkin_pillow-es" = @(
        @{ Voice = "mx_male_bv165narrator_uranus_bigtts"; Desc = "旁白男声：沉稳、适合空灵处理" },
        @{ Voice = "mx_female_bv065_uranus_bigtts"; Desc = "bv065：冷静干练" },
        @{ Voice = "es_female_bv084_uranus_bigtts"; Desc = "bv084：理性清晰" }
    )

    "pumpkin_monster-zh" = @(
        @{ Voice = "zh_male_zhubajie_uranus_bigtts"; Desc = "猪八戒：低沉憨厚（配 0.68 变调）" },
        @{ Voice = "zh_male_xuanyijieshuo_uranus_bigtts"; Desc = "玄一解说：低沉（配 0.68）" },
        @{ Voice = "zh_male_sunwukong_uranus_bigtts"; Desc = "猴哥：怪腔（配 0.68）" },
        @{ Voice = "zh_male_tangseng_uranus_bigtts"; Desc = "唐僧：慢条斯理（配 0.68）" }
    )
    "pumpkin_monster-en" = @(
        @{ Voice = "en_male_gollum_uranus_bigtts"; Desc = "Gollum：怪物声（配 0.68）" },
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts"; Desc = "Evil Guy：威严反派（配 0.68）" },
        @{ Voice = "en_male_knightley_uranus_bigtts"; Desc = "Knightley：深沉（配 0.68）" },
        @{ Voice = "en_male_david_uranus_bigtts"; Desc = "David：厚重（配 0.68）" }
    )
    "pumpkin_monster-es" = @(
        @{ Voice = "es_male_dani_uranus_bigtts"; Desc = "Dani：浑厚（配 0.68）" },
        @{ Voice = "mx_male_bv165narrator_uranus_bigtts"; Desc = "旁白男声：低沉（配 0.68）" },
        @{ Voice = "es_male_guillem_uranus_bigtts"; Desc = "Guillem：醇厚（配 0.68）" }
    )
}

# ---- 第 5 轮候选表（2026-09-26 用户听完第 4 轮后的补找）----
# 只补三类：①需要重找的槽位（santa-zh 要更老 / child-en 要真童声 / duck-zh 要怪声）
#          ②三处"两个角色撞同一个音色"的备选（让用户在同一条文件里直接对比）
# 第 5 轮的变调**由候选自己给**（Pitch 字段，缺省 1.0），不继承 voices.json ——
# 因为这一轮要试"升调做童声 / 降调做老人和怪声"。回声/混响仍按槽位取 voice_fx.json。
$CAND5 = [ordered]@{
    "santa-zh" = @(
        @{ Voice = "zh_male_yizhipiannan_uranus_bigtts"; Desc = "译制片男：老译制片腔，最有老爷爷味" },
        @{ Voice = "zh_male_qingcang_uranus_bigtts"; Desc = "擎苍：苍劲" },
        @{ Voice = "zh_male_silang_uranus_bigtts"; Desc = "四郎" },
        @{ Voice = "zh_male_cixingjieshuonan_uranus_bigtts"; Desc = "磁性解说男声：低沉" },
        @{ Voice = "zh_male_dayi_uranus_bigtts"; Desc = "大一：成熟浑厚" },
        @{ Voice = "zh_male_zhuangzhou_uranus_bigtts"; Desc = "庄周" },
        @{ Voice = "zh_male_qingcang_uranus_bigtts"; Desc = "擎苍 + 降调 0.9（用变调做苍老）"; Pitch = 0.90 },
        @{ Voice = "zh_male_yizhipiannan_uranus_bigtts"; Desc = "译制片男 + 降调 0.92"; Pitch = 0.92 }
    )
    "child-en" = @(
        @{ Voice = "zh_male_naiqimengwa_uranus_bigtts"; Desc = "中文童声念英文（真童声，可能带点中文腔）" },
        @{ Voice = "zh_female_peiqi_uranus_bigtts"; Desc = "佩奇猪童声念英文" },
        @{ Voice = "ja_female_bv523_uranus_bigtts"; Desc = "日文小女孩念英文" },
        @{ Voice = "en_female_jane_uranus_bigtts"; Desc = "Jane 升调 1.18（年轻女声做童声）"; Pitch = 1.18 },
        @{ Voice = "en_female_joanne_uranus_bigtts"; Desc = "Joanne 升调 1.15"; Pitch = 1.15 },
        @{ Voice = "en_male_josh_uranus_bigtts"; Desc = "Josh 升调 1.22（做男孩）"; Pitch = 1.22 }
    )
    "duck-zh" = @(
        @{ Voice = "zh_male_lubanqihao_uranus_bigtts"; Desc = "鲁班七号：卡通游戏腔" },
        @{ Voice = "zh_male_xionger_uranus_bigtts"; Desc = "熊二：卡通憨怪" },
        @{ Voice = "zh_female_yingtaowanzi_uranus_bigtts"; Desc = "樱桃丸子：卡通女童" },
        @{ Voice = "zh_male_sunwukong_uranus_bigtts"; Desc = "猴哥 + 降调 0.88（更怪）"; Pitch = 0.88 },
        @{ Voice = "zh_male_zhubajie_uranus_bigtts"; Desc = "猪八戒 + 降调 0.85"; Pitch = 0.85 },
        @{ Voice = "zh_male_lubanqihao_uranus_bigtts"; Desc = "鲁班七号 + 降调 0.88"; Pitch = 0.88 }
    )
    "pumpkin_pillow-en" = @(
        @{ Voice = "en_male_gollum_uranus_bigtts"; Desc = "Gollum + 0.9（你上一轮选的，拿来对比）"; Pitch = 0.90 },
        @{ Voice = "en_male_godfather_uranus_bigtts"; Desc = "Godfather + 0.9（要避开与南瓜怪撞）"; Pitch = 0.90 },
        @{ Voice = "en_male_knightley_uranus_bigtts"; Desc = "Knightley + 0.9"; Pitch = 0.90 }
    )
    "pumpkin_pillow-es" = @(
        @{ Voice = "mx_male_bv165narrator_uranus_bigtts"; Desc = "bv165 旁白 + 0.9（你上一轮选的）"; Pitch = 0.90 },
        @{ Voice = "mx_female_bv065_uranus_bigtts"; Desc = "bv065 + 0.9"; Pitch = 0.90 },
        @{ Voice = "es_female_bv084_uranus_bigtts"; Desc = "bv084 + 0.9"; Pitch = 0.90 }
    )
    "child-es" = @(
        @{ Voice = "mx_female_leslie_uranus_bigtts"; Desc = "Leslie 升调 1.12（你选的，但与麋鹿-es 撞）"; Pitch = 1.12 },
        @{ Voice = "es_female_bv084_uranus_bigtts"; Desc = "bv084 升调 1.18（避开撞音色）"; Pitch = 1.18 },
        @{ Voice = "es_female_ht_mx_f6_uranus_bigtts"; Desc = "Marisol 升调 1.15（但与鸭子-es 撞）"; Pitch = 1.15 }
    )
    # ---- 第 8 轮（2026-09-27）：新增 8 角色的打样候选；先出 elf，其余等定稿后补齐 ----
    "elf-zh" = @(
        @{ Voice = "saturn_zh_female_tiaopigongzhu_tob"; Desc = "调皮公主：最贴「调皮、句尾上扬」" },
        @{ Voice = "saturn_zh_female_keainvsheng_tob"; Desc = "可爱女生：软糯一点，尖亮少一点" },
        @{ Voice = "zh_female_tianmeitaozi_uranus_bigtts"; Desc = "甜妹桃子：甜脆" },
        @{ Voice = "zh_female_tianmeixiaoyuan_uranus_bigtts"; Desc = "甜妹小圆：更软" },
        @{ Voice = "zh_female_jitangnv_uranus_bigtts"; Desc = "鸡汤女：元气快语速（连珠炮感）" },
        @{ Voice = "saturn_zh_female_tiaopigongzhu_tob"; Desc = "调皮公主 + 升调 1.08（要更尖就选这个）"; Pitch = 1.08 }
    )
    "elf-en" = @(
        @{ Voice = "en_female_joanne_uranus_bigtts"; Desc = "Joanne：清脆活泼，最像「铃铛加糖纸」" },
        @{ Voice = "en_female_jane_uranus_bigtts"; Desc = "Jane：活力年轻女孩" },
        @{ Voice = "en_female_allison_uranus_bigtts"; Desc = "Allison：开朗热情" },
        @{ Voice = "en_female_stokie_uranus_bigtts"; Desc = "Stokie：通用英文女声（对照）" },
        @{ Voice = "en_female_joanne_uranus_bigtts"; Desc = "Joanne + 升调 1.06（更尖一点）"; Pitch = 1.06 }
    )
    "elf-es" = @(
        @{ Voice = "mx_female_bv166dialogue_uranus_bigtts"; Desc = "★已定：bv166 dialogue 升调 1.08（墨西哥西语·活泼俏皮）" ; Pitch = 1.08 },
        @{ Voice = "mx_female_bv166emotion_uranus_bigtts"; Desc = "bv166 emotion：情绪更饱满（备选）" },
        @{ Voice = "mx_female_bv166narrator_uranus_bigtts"; Desc = "bv166 narrator：清晰平稳（备选）" },
        @{ Voice = "es_female_bv084_uranus_bigtts"; Desc = "bv084：欧洲西语·理性清晰（对照）" },
        @{ Voice = "en_female_joanne_uranus_bigtts"; Desc = "英文音色念西语：与 elf-en 同一把嗓子（口音是英文味）" }
    )

    "hat-zh" = @(
        @{ Voice = "saturn_zh_female_keainvsheng_tob"; Desc = "★推荐：可愛女生，软糯带一点尖" },
        @{ Voice = "zh_female_tianmeitaozi_uranus_bigtts"; Desc = "甜妹桃子：甜脆" },
        @{ Voice = "zh_female_tianmeixiaoyuan_uranus_bigtts"; Desc = "甜妹小圆：更软" },
        @{ Voice = "saturn_zh_female_cancan_tob"; Desc = "灿灿（saturn）：活泼" },
        @{ Voice = "zh_female_jitangnv_uranus_bigtts"; Desc = "鸡汤女：元气快" },
        @{ Voice = "saturn_zh_female_keainvsheng_tob"; Desc = "可爱女生 + 升调 1.06（要更尖）"; Pitch = 1.06 }
    )
    "hat-en" = @(
        @{ Voice = "en_female_allison_uranus_bigtts"; Desc = "★推荐：Allison，开朗热情带亮" },
        @{ Voice = "en_female_jane_uranus_bigtts"; Desc = "Jane：活力年轻女孩" },
        @{ Voice = "en_female_joanne_uranus_bigtts"; Desc = "Joanne：清脆活泼（与精灵-en 同，注意撞音色）" },
        @{ Voice = "en_female_dacey_uranus_bigtts"; Desc = "Dacey：通用英文女声" },
        @{ Voice = "en_female_stokie_uranus_bigtts"; Desc = "Stokie：通用对照" },
        @{ Voice = "en_female_allison_uranus_bigtts"; Desc = "Allison + 升调 1.06（要更尖）"; Pitch = 1.06 }
    )
    "hat-es" = @(
        @{ Voice = "mx_female_bv166emotion_uranus_bigtts"; Desc = "★推荐：bv166 emotion，情绪饱满带跳" },
        @{ Voice = "mx_female_bv166narrator_uranus_bigtts"; Desc = "bv166 narrator：清晰平稳" },
        @{ Voice = "es_female_bv084_uranus_bigtts"; Desc = "bv084：欧洲西语·理性清晰（对照）" },
        @{ Voice = "en_female_allison_uranus_bigtts"; Desc = "英文音色念西语（口音妥协，换一把独立嗓子）" },
        @{ Voice = "mx_female_bv166emotion_uranus_bigtts"; Desc = "bv166 emotion + 升调 1.06（要更尖）"; Pitch = 1.06 }
    )

    "snowman-zh" = @(
        @{ Voice = "zh_male_taocheng_uranus_bigtts"; Desc = "★推荐：小天2.0，温和圆润憨" },
        @{ Voice = "zh_male_ruyayichen_uranus_bigtts"; Desc = "儒雅逸辰：斯文清冷" },
        @{ Voice = "zh_male_dayi_uranus_bigtts"; Desc = "大一：成熟浑厚" },
        @{ Voice = "zh_male_m191_uranus_bigtts"; Desc = "云舟2.0：通用稳" },
        @{ Voice = "zh_male_yangguangqingnian_uranus_bigtts"; Desc = "阳光青年：亮一点（对照）" },
        @{ Voice = "zh_male_taocheng_uranus_bigtts"; Desc = "小天2.0 + 降调 0.92（要更憨更闷）"; Pitch = 0.92 }
    )
    "snowman-en" = @(
        @{ Voice = "en_male_valentino_uranus_bigtts"; Desc = "★Valentino：温和年轻（最贴 zh 小天2.0 的听感）" },
        @{ Voice = "en_male_adam-imitation_uranus_bigtts"; Desc = "Adam：随和自然的年轻男声" },
        @{ Voice = "en_male_josh_uranus_bigtts"; Desc = "Josh：明亮年轻、不厚重" },
        @{ Voice = "en_male_michael_uranus_bigtts"; Desc = "Michael：慵懒磁性（温柔但偏低）" },
        @{ Voice = "en_male_marcus_uranus_bigtts"; Desc = "Marcus：醇厚深沉（上一轮选中的，对照）" },
        @{ Voice = "en_male_valentino_uranus_bigtts"; Desc = "Valentino + 升调 1.04（更年轻更软）"; Pitch = 1.04 }
    )
    "snowman-es" = @(
        @{ Voice = "mx_male_marcelo_uranus_bigtts"; Desc = "★Marcelo：温文尔雅的年轻人（空闲原生，上一轮的）" },
        @{ Voice = "mx_male_marcelo_uranus_bigtts"; Desc = "Marcelo + 升调 1.05（更年轻一点）"; Pitch = 1.05 },
        @{ Voice = "es_male_guillem_uranus_bigtts"; Desc = "Guillem + 降调 0.96（随和亲和的年轻男声；与圣诞小熊-es 共用嗓子）"; Pitch = 0.96 },
        @{ Voice = "en_male_valentino_uranus_bigtts"; Desc = "英文音色念西语 Valentino（温柔年轻，代价是英文口音）" },
        @{ Voice = "en_male_adam-imitation_uranus_bigtts"; Desc = "英文音色念西语 Adam（随和年轻，独一份嗓子）" }
    )

    "rabbit-zh" = @(
        @{ Voice = "zh_female_tianmeixiaoyuan_uranus_bigtts"; Desc = "★推荐：甜妹小圆，软萌" },
        @{ Voice = "saturn_zh_female_keainvsheng_tob"; Desc = "可爱女生（跳脱一点）" },
        @{ Voice = "zh_female_mizai_saturn_bigtts"; Desc = "米仔：轻飘软" },
        @{ Voice = "zh_female_xiaohe_uranus_bigtts"; Desc = "小何：清爽" },
        @{ Voice = "zh_female_jitangnv_uranus_bigtts"; Desc = "鸡汤女：元气（节奏快）" },
        @{ Voice = "zh_female_tianmeixiaoyuan_uranus_bigtts"; Desc = "甜妹小圆 + 升调 1.08（更高更软）"; Pitch = 1.08 }
    )
    "rabbit-en" = @(
        @{ Voice = "en_female_jane_uranus_bigtts"; Desc = "★推荐：Jane，活力年轻女孩" },
        @{ Voice = "en_female_stokie_uranus_bigtts"; Desc = "Stokie：通用" },
        @{ Voice = "en_female_dacey_uranus_bigtts"; Desc = "Dacey：通用（与饼干-en 撞）" },
        @{ Voice = "en_female_allison_uranus_bigtts"; Desc = "Allison：开朗（与帽子-en 撞）" },
        @{ Voice = "en_female_joanne_uranus_bigtts"; Desc = "Joanne（与精灵-en 撞）" },
        @{ Voice = "en_female_jane_uranus_bigtts"; Desc = "Jane + 升调 1.1（更软萌）"; Pitch = 1.1 }
    )
    "rabbit-es" = @(
        @{ Voice = "mx_female_bv166narrator_uranus_bigtts"; Desc = "★推荐：bv166 narrator + 升调 1.12（清晰底子做软萌）"; Pitch = 1.12 },
        @{ Voice = "mx_female_bv166emotion_uranus_bigtts"; Desc = "bv166 emotion（与帽子-es 撞）" },
        @{ Voice = "es_female_bv084_uranus_bigtts"; Desc = "bv084 + 升调 1.12（与饼干-es 撞，靠升调区分）"; Pitch = 1.12 },
        @{ Voice = "en_female_jane_uranus_bigtts"; Desc = "英文音色念西语（与兔子-en 同一把嗓子）" },
        @{ Voice = "mx_female_bv166narrator_uranus_bigtts"; Desc = "bv166 narrator + 升调 1.18（更软萌）"; Pitch = 1.18 }
    )

    "cookie-zh" = @(
        @{ Voice = "zh_female_tianmeitaozi_uranus_bigtts"; Desc = "★推荐：甜妹桃子，甜脆" },
        @{ Voice = "zh_female_shuangkuaisisi_uranus_bigtts"; Desc = "爽快思思：干脆" },
        @{ Voice = "zh_female_xiaohe_uranus_bigtts"; Desc = "小何：清爽（与兔子-zh 撞）" },
        @{ Voice = "zh_female_popo_uranus_bigtts"; Desc = "泼泼：活泼" },
        @{ Voice = "saturn_zh_female_cancan_tob"; Desc = "灿灿：脆亮" },
        @{ Voice = "zh_female_tianmeitaozi_uranus_bigtts"; Desc = "甜妹桃子 + 升调 1.04（更脆）"; Pitch = 1.04 }
    )
    "cookie-en" = @(
        @{ Voice = "en_female_dacey_uranus_bigtts"; Desc = "★推荐：Dacey，通用清亮" },
        @{ Voice = "en_female_allison_uranus_bigtts"; Desc = "Allison（与帽子-en 撞）" },
        @{ Voice = "en_female_jane_uranus_bigtts"; Desc = "Jane（与兔子-en 撞）" },
        @{ Voice = "en_female_stokie_uranus_bigtts"; Desc = "Stokie：通用" },
        @{ Voice = "en_female_joanne_uranus_bigtts"; Desc = "Joanne（与精灵-en 撞）" },
        @{ Voice = "en_female_dacey_uranus_bigtts"; Desc = "Dacey + 升调 1.05（更甜脆）"; Pitch = 1.05 }
    )
    "cookie-es" = @(
        @{ Voice = "es_female_bv084_uranus_bigtts"; Desc = "★推荐：bv084（空闲原生，清晰干脆）" },
        @{ Voice = "mx_female_bv166narrator_uranus_bigtts"; Desc = "bv166 narrator（与兔子-es 撞）" },
        @{ Voice = "mx_female_bv166emotion_uranus_bigtts"; Desc = "bv166 emotion（与帽子-es 撞）" },
        @{ Voice = "en_female_stokie_uranus_bigtts"; Desc = "英文音色念西语（口音妥协，独一份嗓子）" },
        @{ Voice = "es_female_bv084_uranus_bigtts"; Desc = "bv084 + 升调 1.05（更甜脆）"; Pitch = 1.05 }
    )

    "skeleton-zh" = @(
        @{ Voice = "zh_male_tangseng_uranus_bigtts"; Desc = "★推荐：唐僧 + 降调 0.75（慢条斯理，正好空洞）"; Pitch = 0.75 },
        @{ Voice = "zh_male_tangseng_uranus_bigtts"; Desc = "唐僧原声（听变调前的底子）" },
        @{ Voice = "zh_male_liufei_uranus_bigtts"; Desc = "刘飞：低沉" },
        @{ Voice = "zh_male_baqiqingshu_uranus_bigtts"; Desc = "霸气情书：厚" },
        @{ Voice = "zh_male_dayi_uranus_bigtts"; Desc = "大一：浑厚（与圣诞树-zh 撞）" },
        @{ Voice = "zh_male_sunwukong_uranus_bigtts"; Desc = "猴哥 + 降调 0.78（怪腔做骨感）"; Pitch = 0.78 }
    )
    "skeleton-en" = @(
        @{ Voice = "en_male_knightley_uranus_bigtts"; Desc = "★推荐：Knightley + 降调 0.78（深沉端庄，做空洞感）"; Pitch = 0.78 },
        @{ Voice = "en_male_knightley_uranus_bigtts"; Desc = "Knightley 原声（听变调前的底子）" },
        @{ Voice = "en_male_david_uranus_bigtts"; Desc = "David：低沉厚重" },
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts"; Desc = "Evil Guy + 降调 0.75（威严反派、反差萌）"; Pitch = 0.75 },
        @{ Voice = "en_male_godfather_uranus_bigtts"; Desc = "Godfather：成熟沙哑" },
        @{ Voice = "en_male_josh_uranus_bigtts"; Desc = "Josh + 降调 0.85（年轻一点）"; Pitch = 0.85 }
    )
    "skeleton-es" = @(
        @{ Voice = "mx_male_bv165narrator_uranus_bigtts"; Desc = "【A1 复用】bv165 旁白 + 0.75 —— 与南瓜怪·es 共用嗓子" ; Pitch = 0.75 },
        @{ Voice = "es_male_dani_uranus_bigtts"; Desc = "【A2 复用】Dani + 0.78 —— 与圣诞老人·es 共用嗓子"; Pitch = 0.78 },
        @{ Voice = "en_male_knightley_uranus_bigtts"; Desc = "【B1 英文音色念西语】Knightley + 0.75 —— 独一份嗓子，带英文口音"; Pitch = 0.75 },
        @{ Voice = "en_male_david_uranus_bigtts"; Desc = "【B2 英文音色念西语】David + 0.78 —— 低沉厚重"; Pitch = 0.78 },
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts"; Desc = "【B3 英文音色念西语】Evil Guy + 0.75 —— 反差萌反派腔"; Pitch = 0.75 }
    )

    "tree-zh" = @(
        @{ Voice = "zh_male_yizhipiannan_uranus_bigtts"; Desc = "★译制片男 + 降调 0.90：最有老爷爷味（与圣诞老人·中文共用嗓子，靠降调+慢速区分）"; Pitch = 0.90 },
        @{ Voice = "zh_male_tangseng_uranus_bigtts"; Desc = "唐僧 + 降调 0.88：慢条斯理做苍老（不与任何角色撞）"; Pitch = 0.88 },
        @{ Voice = "zh_male_ruyayichen_uranus_bigtts"; Desc = "儒雅逸辰 + 降调 0.85：斯文老爷爷"; Pitch = 0.85 },
        @{ Voice = "zh_male_liufei_uranus_bigtts"; Desc = "刘飞 + 降调 0.88：低沉苍老"; Pitch = 0.88 },
        @{ Voice = "zh_male_baqiqingshu_uranus_bigtts"; Desc = "霸气情书 + 降调 0.90：厚实老树"; Pitch = 0.90 },
        @{ Voice = "zh_male_dayi_uranus_bigtts"; Desc = "大一 + 降调 0.86：浑厚老树（上一轮选中的，对照）"; Pitch = 0.86 }
    )
    "tree-en" = @(
        @{ Voice = "en_male_ronald_uranus_bigtts"; Desc = "★推荐：Ronald + 降调 0.9（英式绅士，长者味）"; Pitch = 0.9 },
        @{ Voice = "en_male_ronald_uranus_bigtts"; Desc = "Ronald 原声（听变调前的底子）" },
        @{ Voice = "en_male_father-christmas_uranus_bigtts"; Desc = "Father Christmas：长者深沉（与圣诞老人-en 撞）" },
        @{ Voice = "en_male_joker_uranus_bigtts"; Desc = "Joker：温暖磁性中年男声" },
        @{ Voice = "en_male_marcus_uranus_bigtts"; Desc = "Marcus：醇厚（与雪人-en 撞）" },
        @{ Voice = "en_male_david_uranus_bigtts"; Desc = "David + 降调 0.88（厚重缓慢）"; Pitch = 0.88 }
    )
    "tree-es" = @(
        @{ Voice = "es_male_guillem_uranus_bigtts"; Desc = "★推荐：Guillem + 降调 0.85（复用；与圣诞小熊-es 共用嗓子）"; Pitch = 0.85 },
        @{ Voice = "mx_male_marcelo_uranus_bigtts"; Desc = "Marcelo + 降调 0.9（空闲原生，年轻些）"; Pitch = 0.9 },
        @{ Voice = "es_male_guillem_uranus_bigtts"; Desc = "Guillem + 降调 0.82（更老的树爷爷）"; Pitch = 0.82 },
        @{ Voice = "en_male_marcus_uranus_bigtts"; Desc = "英文音色念西语（独一份嗓子，口音妥协）" },
        @{ Voice = "en_male_david_uranus_bigtts"; Desc = "英文音色念西语 David + 0.85（更低沉）"; Pitch = 0.85 }
    )

    "beard-zh" = @(
        @{ Voice = "zh_male_ruyayichen_uranus_bigtts"; Desc = "★推荐：儒雅逸辰 + 降调 0.95（斯文底子做毛茸茸闷声）"; Pitch = 0.95 },
        @{ Voice = "zh_male_ruyayichen_uranus_bigtts"; Desc = "儒雅逸辰原声（听变调前的底子）" },
        @{ Voice = "zh_male_taocheng_uranus_bigtts"; Desc = "小天2.0：温和（与雪人-zh 撞）" },
        @{ Voice = "zh_male_liufei_uranus_bigtts"; Desc = "刘飞：低沉" },
        @{ Voice = "zh_male_baqiqingshu_uranus_bigtts"; Desc = "霸气情书：厚" },
        @{ Voice = "zh_male_yangguangqingnian_uranus_bigtts"; Desc = "阳光青年 + 降调 0.92（闷一点）"; Pitch = 0.92 }
    )
    "beard-en" = @(
        @{ Voice = "en_male_cowboy-bob_uranus_bigtts"; Desc = "★推荐：Cowboy Bob + 降调 0.95（沙哑松弛，像被棉花包住）"; Pitch = 0.95 },
        @{ Voice = "en_male_cowboy-bob_uranus_bigtts"; Desc = "Cowboy Bob 原声（听变调前的底子）" },
        @{ Voice = "en_male_josh_uranus_bigtts"; Desc = "Josh：慵懒磁性" },
        @{ Voice = "en_male_michael_uranus_bigtts"; Desc = "Michael：慵懒磁性" },
        @{ Voice = "en_male_adam-imitation_uranus_bigtts"; Desc = "Adam：随和自然" },
        @{ Voice = "en_male_fernando-martinez_uranus_bigtts"; Desc = "Fernando：开朗（与鸭子-en 撞，对照）" }
    )
    "beard-es" = @(
        @{ Voice = "es_male_dani_uranus_bigtts"; Desc = "★推荐：Dani + 降调 0.88（复用；与圣诞老人-es 共用嗓子）"; Pitch = 0.88 },
        @{ Voice = "mx_male_marcelo_uranus_bigtts"; Desc = "Marcelo + 降调 0.95（空闲原生，年轻些）"; Pitch = 0.95 },
        @{ Voice = "es_male_dani_uranus_bigtts"; Desc = "Dani + 降调 0.85（更闷更老）"; Pitch = 0.85 },
        @{ Voice = "en_male_cowboy-bob_uranus_bigtts"; Desc = "英文音色念西语（与胡须-en 同一把嗓子）" },
        @{ Voice = "en_male_josh_uranus_bigtts"; Desc = "英文音色念西语 Josh + 0.9（独一份嗓子）"; Pitch = 0.9 }
    )
}

# ---- 第 6 轮候选表（2026-09-28）：3 个全新角色 × 3 语言 = 9 槽 ----
# 约束（用户 2026-09-28 的硬要求）：
#   ① 不与现有 15 套（45 槽 / 34 个不同音色）**撞音色** —— 只从剩余的空闲音色里挑；
#   ② 每槽 5~6 个候选；③ 语速是初值（Step C 再逐档对齐），变调由候选自己给。
# 西语空闲原生男声只剩 marcelo 一个（bv166 三兄弟里 dialogue/narrator 空闲、emotion 已被
# 精灵-es 与饼干-es 用掉），所以 gnome-es / kangaroo-es 里都有 marcelo —— 若两套都选它，
# 靠变调(0.88 降 / 1.06 升)拉开，但**是同一把嗓子**，定稿时留意。
# 英文真童声不存在、西语也没有：小鼠的童声方向靠 中文童声念英/西 或 女声升调 做。
$CAND6 = [ordered]@{
    "gnome-zh" = @(
        @{ Voice = "zh_male_liufei_uranus_bigtts"; Desc = "★推荐：刘飞 + 降调 0.92 —— 低沉略哑，最贴「温和的小老头」"; Pitch = 0.92 },
        @{ Voice = "zh_male_liufei_uranus_bigtts"; Desc = "刘飞原声（听变调前的底子，判断 0.92 够不够老）" },
        @{ Voice = "zh_male_ruyayichen_uranus_bigtts"; Desc = "★推荐：儒雅逸辰 + 降调 0.92 —— 斯文老爷爷，干净、沙味少"; Pitch = 0.92 },
        @{ Voice = "zh_male_dayi_uranus_bigtts"; Desc = "大一 + 降调 0.90 —— 成熟浑厚，稳当的看家老头"; Pitch = 0.90 },
        @{ Voice = "zh_male_yangguangqingnian_uranus_bigtts"; Desc = "阳光青年 + 降调 0.86 —— 亮嗓压成老嗓，试「略哑」这一路"; Pitch = 0.86 },
        @{ Voice = "zh_male_m191_uranus_bigtts"; Desc = "云舟2.0 + 降调 0.94 —— 通用男声压老（最保守的一档）"; Pitch = 0.94 }
    )
    "gnome-en" = @(
        @{ Voice = "en_male_joker_uranus_bigtts"; Desc = "★推荐：Joker + 降调 0.93 —— 温暖磁性的中年男声压老，最像和蔼老爷爷"; Pitch = 0.93 },
        @{ Voice = "en_male_joker_uranus_bigtts"; Desc = "Joker 原声（听变调前的底子）" },
        @{ Voice = "en_male_godfather_uranus_bigtts"; Desc = "★推荐：Godfather + 降调 0.93 —— 成熟、情感真挚，底子里带一点沙"; Pitch = 0.93 },
        @{ Voice = "en_male_diyuwenrounan_uranus_bigtts"; Desc = "儒雅温和 + 降调 0.94 —— 英式绅士底子，最「温和」"; Pitch = 0.94 },
        @{ Voice = "en_male_knightley_uranus_bigtts"; Desc = "Knightley + 降调 0.92 —— 深沉端庄，偏严肃"; Pitch = 0.92 },
        @{ Voice = "en_male_michael_uranus_bigtts"; Desc = "Michael + 降调 0.93 —— 慵懒磁性（松弛感最足）"; Pitch = 0.93 }
    )
    "gnome-es" = @(
        @{ Voice = "mx_male_marcelo_uranus_bigtts"; Desc = "★推荐：Marcelo + 降调 0.88 —— 唯一的空闲原生西语男声，压低做小老头"; Pitch = 0.88 },
        @{ Voice = "mx_male_marcelo_uranus_bigtts"; Desc = "Marcelo + 降调 0.84 —— 再老一档（同一条文件里直接比年龄感）"; Pitch = 0.84 },
        @{ Voice = "mx_male_marcelo_uranus_bigtts"; Desc = "Marcelo 原声（听变调前的底子）" },
        @{ Voice = "en_male_godfather_uranus_bigtts"; Desc = "★推荐：Godfather + 降调 0.92 —— 英文音色念西语（口音妥协、独一份嗓子）"; Pitch = 0.92 },
        @{ Voice = "en_male_joker_uranus_bigtts"; Desc = "Joker + 降调 0.93 —— 英文音色念西语（温暖磁性）"; Pitch = 0.93 },
        @{ Voice = "en_male_diyuwenrounan_uranus_bigtts"; Desc = "儒雅温和 + 降调 0.94 —— 英文音色念西语（儒雅、最温和）"; Pitch = 0.94 }
    )

    "mouse-zh" = @(
        @{ Voice = "zh_female_xueayi_saturn_bigtts"; Desc = "★推荐：儿童绘本 + 升调 1.08 —— 真童声底子升一点，最「机灵小可爱」"; Pitch = 1.08 },
        @{ Voice = "saturn_zh_female_tiaopigongzhu_tob"; Desc = "★推荐：调皮公主 + 升调 1.06 —— 俏皮、句尾上扬，鼠里鼠气"; Pitch = 1.06 },
        @{ Voice = "zh_female_popo_uranus_bigtts"; Desc = "泼泼（原声）—— 活泼，机灵感的对照组"; Pitch = 1.0 },
        @{ Voice = "zh_female_shuangkuaisisi_uranus_bigtts"; Desc = "爽快思思 + 升调 1.04 —— 干脆清脆，语速感最快"; Pitch = 1.04 },
        @{ Voice = "zh_female_cancan_uranus_bigtts"; Desc = "灿灿 + 升调 1.06 —— 脆亮（比儿童绘本更「女声」）"; Pitch = 1.06 },
        @{ Voice = "zh_female_xiaohe_uranus_bigtts"; Desc = "小何 + 升调 1.08 —— 清爽清脆（不童但干净）"; Pitch = 1.08 }
    )
    "mouse-en" = @(
        @{ Voice = "en_female_joanne_uranus_bigtts"; Desc = "★推荐：Joanne + 升调 1.12 —— 清脆活泼升调做小鼠，最像「小机灵」"; Pitch = 1.12 },
        @{ Voice = "en_female_jane_uranus_bigtts"; Desc = "★推荐：Jane + 升调 1.14 —— 活力年轻女孩升到童声区（更甜）"; Pitch = 1.14 },
        @{ Voice = "en_male_adam-imitation_uranus_bigtts"; Desc = "Adam + 升调 1.18 —— 随和年轻男声升调（若小鼠是**男孩**）"; Pitch = 1.18 },
        @{ Voice = "en_female_wenrouzhishijieshuonv_uranus_bigtts"; Desc = "温柔解说女 + 升调 1.15 —— 底子干净，升调后最稳"; Pitch = 1.15 },
        @{ Voice = "zh_female_xueayi_saturn_bigtts"; Desc = "中文童声念英文 + 升调 1.02 —— **真童声**，代价是中文腔"; Pitch = 1.02 },
        @{ Voice = "en_female_joanne_uranus_bigtts"; Desc = "Joanne 原声（听升调前的底子）" }
    )
    "mouse-es" = @(
        @{ Voice = "mx_female_bv166dialogue_uranus_bigtts"; Desc = "★推荐：bv166 dialogue + 升调 1.15 —— 原生西语·对话感，升调做小可爱"; Pitch = 1.15 },
        @{ Voice = "en_female_joanne_uranus_bigtts"; Desc = "★推荐：Joanne + 升调 1.12 —— 英文音色念西语（与 mouse-en **同一把嗓子**，语言间连贯）"; Pitch = 1.12 },
        @{ Voice = "mx_female_bv166dialogue_uranus_bigtts"; Desc = "bv166 dialogue 原声（听升调前的底子）" },
        @{ Voice = "en_female_jane_uranus_bigtts"; Desc = "Jane + 升调 1.12 —— 英文音色念西语（朝气、更亮）"; Pitch = 1.12 },
        @{ Voice = "zh_female_xueayi_saturn_bigtts"; Desc = "中文童声念西语 + 升调 1.02 —— **真童声**，口音妥协"; Pitch = 1.02 },
        @{ Voice = "en_female_wenrouzhishijieshuonv_uranus_bigtts"; Desc = "温柔解说女 + 升调 1.15 —— 英文音色念西语（最稳最清楚）"; Pitch = 1.15 }
    )

    "kangaroo-zh" = @(
        @{ Voice = "saturn_zh_male_shuanglangshaonian_tob"; Desc = "★推荐：爽朗少年 + 升调 1.04 —— 最贴「活泼少年」"; Pitch = 1.04 },
        @{ Voice = "zh_male_yangguangqingnian_uranus_bigtts"; Desc = "★推荐：阳光青年 + 升调 1.02 —— 亮、有劲，正面阳光"; Pitch = 1.02 },
        @{ Voice = "saturn_zh_male_tiancaitongzhuo_tob"; Desc = "天才同桌 + 升调 1.06 —— 少年感、跳脱"; Pitch = 1.06 },
        @{ Voice = "zh_male_shaonianzixin_uranus_bigtts"; Desc = "少年之心 + 升调 1.04 —— 少年味最足的一档"; Pitch = 1.04 },
        @{ Voice = "zh_female_qingxinnvsheng_uranus_bigtts"; Desc = "清新女声 + 升调 1.06 —— 走「阳光女声」这一路"; Pitch = 1.06 },
        @{ Voice = "zh_female_linjianvhai_uranus_bigtts"; Desc = "邻家女孩 + 升调 1.06 —— 亲切阳光（不尖）"; Pitch = 1.06 }
    )
    "kangaroo-en" = @(
        @{ Voice = "en_male_valentino_uranus_bigtts"; Desc = "★推荐：Valentino + 升调 1.05 —— 温和年轻男声，蹦跳的少年感"; Pitch = 1.05 },
        @{ Voice = "en_male_motivational-coach_uranus_bigtts"; Desc = "★推荐：活力大学生 + 升调 1.06 —— 动感最足，一开口就有劲"; Pitch = 1.06 },
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts"; Desc = "幽默解说男 + 升调 1.04 —— 轻快、带笑"; Pitch = 1.04 },
        @{ Voice = "en_male_fernando-martinez_uranus_bigtts"; Desc = "Fernando + 升调 1.05 —— 开朗、对话感强"; Pitch = 1.05 },
        @{ Voice = "en_female_jane_uranus_bigtts"; Desc = "Jane + 升调 1.08 —— 走「阳光女声」这一路（与 mouse-en 候选同嗓子）"; Pitch = 1.08 },
        @{ Voice = "en_male_adam-imitation_uranus_bigtts"; Desc = "Adam + 升调 1.06 —— 随和自然的年轻男声"; Pitch = 1.06 }
    )
    "kangaroo-es" = @(
        @{ Voice = "mx_female_bv166narrator_uranus_bigtts"; Desc = "★推荐：bv166 narrator + 升调 1.08 —— 原生西语·清晰，升调做活泼"; Pitch = 1.08 },
        @{ Voice = "en_male_valentino_uranus_bigtts"; Desc = "★推荐：Valentino + 升调 1.05 —— 英文音色念西语（与 kangaroo-en **同一把嗓子**）"; Pitch = 1.05 },
        @{ Voice = "mx_female_bv166narrator_uranus_bigtts"; Desc = "bv166 narrator 原声（听升调前的底子）" },
        @{ Voice = "en_male_motivational-coach_uranus_bigtts"; Desc = "活力大学生 + 升调 1.06 —— 英文音色念西语（动感）"; Pitch = 1.06 },
        @{ Voice = "mx_male_marcelo_uranus_bigtts"; Desc = "Marcelo + 升调 1.06 —— 原生西语男声升调（袋鼠哥哥；与 gnome-es 候选同嗓子）"; Pitch = 1.06 },
        @{ Voice = "en_male_adam-imitation_uranus_bigtts"; Desc = "Adam + 升调 1.06 —— 英文音色念西语（随和年轻）"; Pitch = 1.06 }
    )
}

# 第 6 轮槽位自带的台词 / 语速（新角色还没有 lines.json、voices.json 里也还没有这一套）。
# 台词 = 一句**开机行**（短，判断日常口吻）+ 一句**代表性长句**（判断长句、气口、尾巴）。
# 语速 = 初值：地精慢一点(-6)、小鼠快一点(+8)、袋鼠跳一点(+6)；Step C 再逐档对齐。
$META6 = [ordered]@{
    "gnome-zh"      = @{ Rate = -6; Text = "哎哟，我是住在角落里的小地精。别看我胡子盖住了眼睛，家里哪儿藏了糖，我可都门儿清！"; Hint = "年龄感要「老」但别「虚」：能听出是老爷爷，又不能像讲鬼故事。" }
    "gnome-en"      = @{ Rate = -6; Text = "Ho there, little one. I am the gnome who looks after this house. My beard covers my eyes, but I can still smell the gingerbread!"; Hint = "elderly warm male：要暖、要慢，沙哑只能一点点（真沙哑的 Cowboy Bob 已被胡须-en 占用）。" }
    "gnome-es"      = @{ Rate = -6; Text = "Hola, pequeño. Soy el gnomo que cuida esta casa. ¡La barba me tapa los ojos, pero huelo las galletas!"; Hint = "空闲的原生西语男声只有 Marcelo，其余是英文音色念西语 —— 重点听口音能不能接受。" }
    "mouse-zh"      = @{ Rate = 8;  Text = "吱吱！我是小老鼠。帽子里藏的那点饼干渣，是我特意留给你的！"; Hint = "机灵小可爱：童声（儿童绘本）vs 清脆女声（泼泼/思思/灿灿），先定性别与年龄，再看语速。"; }
    "mouse-en"      = @{ Rate = 8;  Text = "Squeak squeak! I am the little mouse. I hid some cookie crumbs in my hat, just for you!"; Hint = "small cheeky：英文没有童声，听 1.12~1.18 的升调像不像小孩，以及中文童声念英文的中文腔能不能忍。" }
    "mouse-es"      = @{ Rate = 8;  Text = "¡Chui chui! Soy el ratoncito. ¡Te guardé unas migas de galleta en el gorro!"; Hint = "西语也没有童声：原生 bv166 升调 vs 英文音色念西语，二选一。"; }
    "kangaroo-zh"   = @{ Rate = 6;  Text = "嘿！我是袋鼠，蹦得比雪橇还高！要不要钻进我的口袋里，一起去送礼物？"; Hint = "活泼少年 vs 阳光女声：先定男女，再挑「跳」的程度（爽朗少年最跳，阳光青年最正）。" }
    "kangaroo-en"   = @{ Rate = 6;  Text = "G'day! I am the kangaroo, and I bounce higher than the sleigh! Hop in my pouch and off we go!"; Hint = "bouncy young：全是年轻男声与一个女声，重点听「弹跳感」和有没有用力过猛。" }
    "kangaroo-es"   = @{ Rate = 6;  Text = "¡Hola! Soy el canguro, ¡salto más alto que el trineo! ¡Súbete a mi bolsa y vamos!"; Hint = "原生女声 bv166 vs 英文音色念西语；Marcelo 升调那条与地精·es 是同嗓子，注意。" }
}

# ---- 第 7 轮候选表（2026-10-05）：5 款**全新产品** × 3 语言 = 15 槽 / 58 候选 ----
# 约束（用户 2026-10-05）：
#   ① 候选全部从「空闲池」里挑 = 2026-09-26/27 探测过的已授权音色 **减去** voices.json 已用的
#      （池内：zh 23 / en 11 / es 3），所以按表挑就不会与现役 45 套撞音色（_撞音色核对 兜底）；
#   ② 西语空闲的原生音色只剩 marcelo / bv166dialogue / bv166narrator（bv166emotion 已被
#      精灵-es 与饼干-es 用掉），其余西语候选靠「英文音色念西语」；
#   ③ **语速（Rate）与变调（Pitch）都由候选自己给** —— 第 6 轮只有 Pitch，这一轮多一个 Rate
#      （火山标度；同一槽位里不同候选可以不同语速，因为刀口就是「小鬼要快、老管家要慢」）；
#   ④ 标「池外」的 5 个音色（lubanqihao / xionger / zhuangzhou / qingcang / cixingjieshuonan）
#      不在探测池里（未登记，控制台目录里没有）—— **允许合成失败，失败即丢弃该候选并继续**，
#      跑完在控制台汇总（见文件头的第 7 轮说明）。实测这 5 个 2026-10-05 都能出声。
$CAND7 = [ordered]@{
    "skeleton_r31-zh" = @(
        @{ Voice = "zh_male_sunwukong_uranus_bigtts";      Rate = 6;   Pitch = 1.12; Desc = "猴哥·最卡通夸张男声" },
        @{ Voice = "zh_female_mizai_uranus_bigtts";        Rate = 8;   Pitch = 1.15; Desc = "米仔·轻飘（池内两把米仔，取 uranus）" },
        @{ Voice = "zh_female_popo_uranus_bigtts";         Rate = 8;   Pitch = 1.12; Desc = "泼泼·活泼" },
        @{ Voice = "zh_male_shaonianzixin_uranus_bigtts";  Rate = 6;   Pitch = 1.10; Desc = "少年之心" },
        @{ Voice = "zh_male_lubanqihao_uranus_bigtts";     Rate = 6;   Pitch = 1.10; Desc = "鲁班七号·卡通游戏腔（池外未登记，失败即丢）" },
        @{ Voice = "zh_male_xionger_uranus_bigtts";        Rate = 4;   Pitch = 1.08; Desc = "熊二·卡通憨怪（池外未登记，失败即丢）" }
    )
    "skeleton_r31-en" = @(
        @{ Voice = "en_male_tim_uranus_bigtts";                    Rate = 6; Pitch = 1.12; Desc = "通用英文·升调" },
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts";    Rate = 6; Pitch = 1.12; Desc = "幽默解说男" },
        @{ Voice = "en_male_motivational-coach_uranus_bigtts";     Rate = 6; Pitch = 1.15; Desc = "活力大学生" },
        @{ Voice = "en_female_jane_uranus_bigtts";                 Rate = 8; Pitch = 1.12; Desc = "活力年轻女孩" }
    )
    "skeleton_r31-es" = @(
        @{ Voice = "mx_male_marcelo_uranus_bigtts";                Rate = 6; Pitch = 1.15; Desc = "原生西语男·升调" },
        @{ Voice = "en_male_tim_uranus_bigtts";                    Rate = 6; Pitch = 1.12; Desc = "英文音色念西语" },
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts";    Rate = 6; Pitch = 1.12; Desc = "英文音色念西语" }
    )

    "skeleton_r32-zh" = @(
        @{ Voice = "zh_male_m191_uranus_bigtts";              Rate = -4; Pitch = 0.95; Desc = "云舟2.0·稳" },
        @{ Voice = "zh_male_ruyayichen_uranus_bigtts";        Rate = -4; Pitch = 0.96; Desc = "儒雅逸辰·斯文" },
        @{ Voice = "zh_male_dayi_uranus_bigtts";              Rate = -6; Pitch = 0.92; Desc = "大一·成熟浑厚" },
        @{ Voice = "zh_male_cixingjieshuonan_uranus_bigtts";  Rate = -6; Pitch = 0.90; Desc = "磁性解说男声（池外未登记，失败即丢）" },
        @{ Voice = "zh_male_qingcang_uranus_bigtts";          Rate = -6; Pitch = 0.92; Desc = "擎苍·苍劲（池外未登记，失败即丢）" }
    )
    "skeleton_r32-en" = @(
        @{ Voice = "en_male_marcus_uranus_bigtts";          Rate = -4; Pitch = 0.95; Desc = "醇厚深沉" },
        @{ Voice = "en_male_knightley_uranus_bigtts";       Rate = -4; Pitch = 0.94; Desc = "深沉端庄" },
        @{ Voice = "en_male_michael_uranus_bigtts";         Rate = -4; Pitch = 0.96; Desc = "慵懒磁性" },
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts";  Rate = -6; Pitch = 0.92; Desc = "威严反派反差" },
        @{ Voice = "en_male_tim_uranus_bigtts";             Rate = -4; Pitch = 0.95; Desc = "通用英文" }
    )
    "skeleton_r32-es" = @(
        @{ Voice = "mx_male_marcelo_uranus_bigtts";         Rate = -4; Pitch = 0.95; Desc = "原生西语·温文尔雅" },
        @{ Voice = "en_male_marcus_uranus_bigtts";          Rate = -4; Pitch = 0.94; Desc = "英文音色念西语" },
        @{ Voice = "en_male_knightley_uranus_bigtts";       Rate = -4; Pitch = 0.92; Desc = "英文音色念西语" }
    )

    "bear_r33-zh" = @(
        @{ Voice = "zh_male_dayi_uranus_bigtts";          Rate = -8;  Pitch = 0.94; Desc = "大一·成熟浑厚" },
        @{ Voice = "zh_male_dayi_saturn_bigtts";          Rate = -8;  Pitch = 0.94; Desc = "大一 saturn" },
        @{ Voice = "zh_male_zhuangzhou_uranus_bigtts";    Rate = -8;  Pitch = 0.95; Desc = "庄周（池外未登记，失败即丢）" },
        @{ Voice = "zh_male_qingcang_uranus_bigtts";      Rate = -10; Pitch = 0.92; Desc = "擎苍·苍劲（池外未登记，失败即丢）" }
    )
    "bear_r33-en" = @(
        @{ Voice = "en_male_marcus_uranus_bigtts";          Rate = -6; Pitch = 0.95; Desc = "醇厚深沉" },
        @{ Voice = "en_male_knightley_uranus_bigtts";       Rate = -6; Pitch = 0.94; Desc = "深沉端庄" },
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts";  Rate = -6; Pitch = 0.95; Desc = "威严反派" },
        @{ Voice = "en_male_michael_uranus_bigtts";         Rate = -6; Pitch = 0.96; Desc = "慵懒磁性" }
    )
    "bear_r33-es" = @(
        @{ Voice = "mx_male_marcelo_uranus_bigtts";         Rate = -6; Pitch = 0.96; Desc = "原生西语·温文尔雅" },
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts";  Rate = -6; Pitch = 0.95; Desc = "英文音色念西语·威严" },
        @{ Voice = "en_male_marcus_uranus_bigtts";          Rate = -6; Pitch = 0.94; Desc = "英文音色念西语·醇厚" }
    )

    "dachshund_r34-zh" = @(
        @{ Voice = "zh_female_popo_uranus_bigtts";             Rate = 10; Pitch = 1.05; Desc = "泼泼·活泼" },
        @{ Voice = "zh_male_yangguangqingnian_uranus_bigtts";  Rate = 10; Pitch = 1.02; Desc = "阳光青年" },
        @{ Voice = "zh_male_shaonianzixin_uranus_bigtts";      Rate = 10; Pitch = 1.02; Desc = "少年之心" },
        @{ Voice = "zh_female_shuangkuaisisi_uranus_bigtts";   Rate = 10; Pitch = 1.05; Desc = "爽快思思" },
        @{ Voice = "zh_female_xiaohe_uranus_bigtts";           Rate = 8;  Pitch = 1.02; Desc = "小何·清爽" }
    )
    "dachshund_r34-en" = @(
        @{ Voice = "en_male_fernando-martinez_uranus_bigtts";   Rate = 10; Pitch = 1.02; Desc = "开朗对话感" },
        @{ Voice = "en_male_motivational-coach_uranus_bigtts";  Rate = 10; Pitch = 1.05; Desc = "活力大学生" },
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts"; Rate = 10; Pitch = 1.02; Desc = "幽默解说男" },
        @{ Voice = "en_female_jane_uranus_bigtts";              Rate = 10; Pitch = 1.05; Desc = "活力年轻女孩" }
    )
    "dachshund_r34-es" = @(
        @{ Voice = "mx_female_bv166dialogue_uranus_bigtts";     Rate = 8;  Pitch = 1.05; Desc = "活泼俏皮" },
        @{ Voice = "mx_female_bv166narrator_uranus_bigtts";     Rate = 8;  Pitch = 1.05; Desc = "清晰" },
        @{ Voice = "en_male_fernando-martinez_uranus_bigtts";   Rate = 8;  Pitch = 1.02; Desc = "英文音色念西语" }
    )

    "broom_r35-zh" = @(
        @{ Voice = "zh_female_xueayi_saturn_bigtts";    Rate = -10; Pitch = 0.95; Desc = "雪阿姨·绘本老奶奶" },
        @{ Voice = "zh_female_sajiaoxuemei_uranus_bigtts"; Rate = -8; Pitch = 0.95; Desc = "萨克斯雪梅" },
        @{ Voice = "zh_female_gufengshaoyu_uranus_bigtts"; Rate = -8; Pitch = 0.96; Desc = "古风少御·清冷" },
        @{ Voice = "zh_female_xiaohe_uranus_bigtts";    Rate = -8;  Pitch = 0.97; Desc = "小何" }
    )
    "broom_r35-en" = @(
        @{ Voice = "en_female_wenrouzhishijieshuonv_uranus_bigtts"; Rate = -8; Pitch = 0.85; Desc = "温柔大姐姐·降调显年长" },
        @{ Voice = "en_female_jane_uranus_bigtts";                  Rate = -8; Pitch = 0.85; Desc = "活力·降调显年长" }
    )
    "broom_r35-es" = @(
        @{ Voice = "mx_female_bv166narrator_uranus_bigtts";          Rate = -8; Pitch = 0.92; Desc = "清晰·降调" },
        @{ Voice = "mx_female_bv166dialogue_uranus_bigtts";          Rate = -8; Pitch = 0.90; Desc = "活泼·降调" },
        @{ Voice = "en_female_wenrouzhishijieshuonv_uranus_bigtts";  Rate = -8; Pitch = 0.88; Desc = "英文音色念西语·降调" }
    )
}

# 第 7 轮的试听台词（新角色还没有现役 lines.json 的那套；照第 6 轮：一句短 + 一句长，连读）。
# Rate 不在 $META7 里 —— 本轮的语速**逐候选**写在 $CAND7 的 Rate 字段。
$META7 = [ordered]@{
    "skeleton_r31-zh"  = @{ Text = "嘿，我是最小的那只骷髅，藏在角落里。你找到我啦？咯咯咯，我藏的小宝贝在沙发缝里！"; Hint = "五款里最小的黑毛小鬼：尖、滑、狡黠，要卡通夸张、不要沉稳。标「池外」的两条（鲁班七号 / 熊二）失败即丢。" }
    "skeleton_r31-en"  = @{ Text = "Heh, I am the smallest skeleton, hiding in the corner. You found me! Heh heh, my treasure is in the sofa!"; Hint = "英文没有童声/怪声：听 1.12~1.15 升调后的「小鬼感」，以及女声（Jane）念小鬼能不能接受。" }
    "skeleton_r31-es"  = @{ Text = "¡Je, je! Soy el esqueleto más pequeño, escondido en el rincón. ¡Me encontraste! Mi tesoro está en el sofá."; Hint = "西语空闲的原生男声只剩 marcelo（升调 1.15）；另两条是英文音色念西语（口音妥协）。" }
    "skeleton_r32-zh"  = @{ Text = "请把目光借给我三秒——今晚的舞会，您可不能缺席。哈哈哈，失礼了，我笑得有点大声。"; Hint = "绅士花花公子：磁性、端庄、挑逗，笑声要有反差疯批。标「池外」的两条（磁性解说男 / 擎苍）失败即丢。" }
    "skeleton_r32-en"  = @{ Text = "Lend me your eyes for three seconds: tonight's ball needs you. Haha, forgive me, I laugh too loudly."; Hint = "醇厚磁性男声：重点听「端庄」（knightley）与「慵懒」（michael）哪一路更贴礼服绅士；evil-guy 是威严反差的对照组。" }
    "skeleton_r32-es"  = @{ Text = "Préstame tres segundos: el baile de esta noche te espera. ¡Ja, ja! Perdona, río demasiado fuerte."; Hint = "全部低音路线：marcelo 原声 vs 英文音色念西语（marcus / knightley）。" }
    "bear_r33-zh"      = @{ Text = "立正——报告！卫兵小熊在岗。别怕，我的肩章很硬，心可软得很。"; Hint = "皇家卫兵熊：威严又憨厚，口令洪亮。大一两把（uranus / saturn）直接对比；标「池外」的两条（庄周 / 擎苍）失败即丢。" }
    "bear_r33-en"      = @{ Text = "Atten-tion! Report: the guard bear is on duty. Hard epaulettes, soft heart."; Hint = "低沉浑厚 + 端庄威严：marcus 醇厚 / knightley 端庄 / evil-guy 威严 / michael 慵懒。" }
    "bear_r33-es"      = @{ Text = "¡Firmes! Informe: el oso guardia está de servicio. Charreteras duras, corazón blando."; Hint = "原生 marcelo vs 英文音色念西语（evil-guy 威严 / marcus 醇厚）。" }
    "dachshund_r34-zh" = @{ Text = "汪！我是圣诞小狗厨师，围裙系好啦。刚出炉的小饼干，尝一口再说！"; Hint = "腊肠犬厨师：热情、爱做点心、口头禅「尝一口再说！」。泼泼最活泼，阳光青年/少年之心/思思/小何是不同温度的热情。" }
    "dachshund_r34-en" = @{ Text = "Woof! I am the Christmas Pup chef, apron on. Fresh biscuits: taste it first!"; Hint = "开朗有劲的年轻声：Fernando 对话感 / 活力教练动感 / 解说男轻快 / Jane 走女声路线。" }
    "dachshund_r34-es" = @{ Text = "¡Guau! Soy el perrito chef, el delantal puesto. Galletas recién hechas: ¡pruébala y me dices!"; Hint = "两条原生西语女声（dialogue 活泼 / narrator 清晰）+ 一条英文音色念西语。" }
    "broom_r35-zh"     = @{ Text = "咻……我是魔法扫把，家里的事交给我。夜里的巡逻我来走，你该睡啦。"; Hint = "老年女声管家：雪阿姨（绘本老奶奶）最老；萨克斯雪梅 / 古风少御 / 小何靠降调做年长。" }
    "broom_r35-en"     = @{ Text = "Whoosh... I am the magic broom, leave the house to me. I walk the night patrol; you sleep."; Hint = "英文只剩女声可降调：温柔大姐姐 vs 活力 Jane，都降到 0.85 显年长。" }
    "broom_r35-es"     = @{ Text = "Fium... Soy la escoba mágica, la casa es cosa mía. Yo hago la ronda de noche; tú a dormir."; Hint = "原生西语女声两条（降调 0.92 / 0.90）+ 英文温柔大姐姐降调 0.88。" }
}

# ---- 第 8 轮候选表（2026-10-05）：5 个槽位的**补选**（第 7 轮听完后的刀口）----
# 第 7 轮其余 10 个槽已定稿（见 音色试听11_新角色5款15槽_20261005\定稿_第7轮选择.csv），
# 这 5 个槽是「不合口味」的补选 —— 结构照第 7 轮（Rate / Pitch 逐候选自带；个别候选失败即丢并继续；
# 跑完出 清单.csv 与 _撞音色核对.txt），只是候选**全部是新嗓子或换形状**，每条都针对下面的刀口：
#   skeleton_r32-zh：上一轮 5 条（云舟2.0 / 儒雅逸辰 / 大一 / 磁性解说男 / 擎苍）全不合格，要
#     **更阴柔、更怪异、渣男**（轻佻、洒脱）→ 三条全新嗓（天才同桌 / 四郎 / 庄周）+ 三条换形状
#     （大一 saturn / 云舟2.0 升调 / 阳光青年升调）；标「池外未登记」的 2 条（四郎 / 庄周）失败即丢。
#   skeleton_r32-en：上一轮 5 条全是**降调**（0.92~0.96）、勉强可用的只有末位 tim(-4/0.95) 作保底，
#     仍要更阴柔怪异 → 这一轮 6 条**全部升调**（1.05~1.08），方向反过来，并补 3 把上一轮没试的嗓子。
#   skeleton_r32-es：上一轮 3 条全是低音（marcelo / marcus / knightley）→ 太低沉刻板，这一轮要**活、
#     花花公子、轻佻**：4 条**英文音色升调念西语** + 原生 marcelo 加快大升调。
#   dachshund_r34-es：上一轮 3 条（bv166 dialogue / bv166 narrator / fernando）全不行 → 照**已定稿**
#     的 zh（少年之心 10/1.02）与 en（活力大学生 10/1.05）的方向，找**活泼男声**：4 条英文音色
#     加快升调念西语（含与 en 同款的活力大学生）+ 原生 marcelo 加快升调。
#   broom_r35-zh：上一轮 4 条（雪阿姨 / 萨克斯雪梅 / 古风少御 / 小何）全不行 → 照**已定稿**的
#     en（jane -8/0.85）与 es（温柔解说女 -8/0.88）的方向，找**温柔成熟女声**（别太老、别飘）：
#     五条全是空闲池里的成熟女声（vv / sophie / 邻家女孩 / 清新女声 / 魅力女友），都用慢速 + 略降调。
# 注：本轮是**补选**，同一个角色的三语同源（如 marcelo 出现在 r32-es 与 r34-es）是设计；
#     跨角色复用同一把嗓子会在 _撞音色核对.txt 的「现有占用它的槽位」列里标出来，供你判断。
$CAND8 = [ordered]@{
    "skeleton_r32-zh" = @(
        @{ Voice = "saturn_zh_male_tiancaitongzhuo_tob";       Rate = 8; Pitch = 1.10; Desc = "天才同桌·清朗少年，升调显轻佻" },
        @{ Voice = "zh_male_silang_uranus_bigtts";             Rate = 8; Pitch = 1.08; Desc = "四郎（池外未登记，失败即丢）" },
        @{ Voice = "zh_male_zhuangzhou_uranus_bigtts";         Rate = 6; Pitch = 1.06; Desc = "庄周（池外未登记，失败即丢）" },
        @{ Voice = "zh_male_dayi_saturn_bigtts";               Rate = 6; Pitch = 1.05; Desc = "大一 saturn·升调变轻" },
        @{ Voice = "zh_male_m191_uranus_bigtts";               Rate = 6; Pitch = 1.08; Desc = "云舟2.0·升调轻佻版（换形状）" },
        @{ Voice = "zh_male_yangguangqingnian_uranus_bigtts";  Rate = 8; Pitch = 1.08; Desc = "阳光青年·升调" }
    )
    "skeleton_r32-en" = @(
        @{ Voice = "en_male_diyuwenrounan_uranus_bigtts";      Rate = 4;  Pitch = 1.05; Desc = "儒雅温和·升调轻佻" },
        @{ Voice = "en_male_michael_uranus_bigtts";            Rate = -2; Pitch = 1.05; Desc = "慵懒磁性·升调" },
        @{ Voice = "en_male_marcus_uranus_bigtts";             Rate = 0;  Pitch = 1.06; Desc = "醇厚·加快升调" },
        @{ Voice = "en_male_tim_uranus_bigtts";                Rate = 2;  Pitch = 1.08; Desc = "通用·升调（保底音的加强版）" },
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts"; Rate = 6; Pitch = 1.06; Desc = "幽默解说·轻佻" },
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts";     Rate = 0;  Pitch = 1.08; Desc = "反派·阴柔化升调" }
    )
    "skeleton_r32-es" = @(
        @{ Voice = "en_male_michael_uranus_bigtts";            Rate = 2; Pitch = 1.05; Desc = "念西语·升调" },
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts"; Rate = 4; Pitch = 1.06; Desc = "念西语·轻佻" },
        @{ Voice = "en_male_diyuwenrounan_uranus_bigtts";      Rate = 4; Pitch = 1.05; Desc = "念西语·儒雅升调" },
        @{ Voice = "en_male_tim_uranus_bigtts";                Rate = 2; Pitch = 1.08; Desc = "念西语·活" },
        @{ Voice = "mx_male_marcelo_uranus_bigtts";            Rate = 8; Pitch = 1.10; Desc = "原生西语·加快升调（轻佻版）" }
    )

    "dachshund_r34-es" = @(
        @{ Voice = "en_male_motivational-coach_uranus_bigtts";  Rate = 12; Pitch = 1.06; Desc = "= en 的选择，念西语" },
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts"; Rate = 12; Pitch = 1.05; Desc = "念西语·活泼" },
        @{ Voice = "en_male_tim_uranus_bigtts";                 Rate = 12; Pitch = 1.06; Desc = "念西语·活泼" },
        @{ Voice = "en_male_diyuwenrounan_uranus_bigtts";       Rate = 10; Pitch = 1.06; Desc = "念西语·轻快版" },
        @{ Voice = "mx_male_marcelo_uranus_bigtts";             Rate = 12; Pitch = 1.12; Desc = "原生西语·加快升调" }
    )

    "broom_r35-zh" = @(
        @{ Voice = "zh_female_vv_uranus_bigtts";              Rate = -8; Pitch = 0.88; Desc = "vivi·标准温暖" },
        @{ Voice = "zh_female_sophie_uranus_bigtts";          Rate = -8; Pitch = 0.90; Desc = "sophie·沉稳" },
        @{ Voice = "zh_female_linjianvhai_uranus_bigtts";     Rate = -6; Pitch = 0.90; Desc = "邻家女孩·亲切" },
        @{ Voice = "zh_female_qingxinnvsheng_uranus_bigtts";  Rate = -8; Pitch = 0.88; Desc = "清新女声·干净温暖" },
        @{ Voice = "zh_female_meilinvyou_uranus_bigtts";      Rate = -8; Pitch = 0.90; Desc = "魅力女友·成熟" }
    )
}

# 第 8 轮的试听台词（照第 7 轮：一句短 + 一句长，连读）。Rate 不在表里 —— 逐候选写在 $CAND8。
$META8 = [ordered]@{
    "skeleton_r32-zh"  = @{ Text = "哟，是您呀——请把目光借我三秒。今晚的舞会，您可不能缺席哦。"; Hint = "绅士花花公子（第二版）：第 7 轮 5 条全不合格 —— 要的是**阴柔、怪异、渣男**（轻佻、洒脱），不是端庄。这一轮三条全新嗓（天才同桌 / 四郎 / 庄周）+ 三条换形状（大一 saturn / 云舟2.0 升调 / 阳光青年）都是升调 1.05~1.10；标「池外」的两条（四郎 / 庄周）失败即丢。" }
    "skeleton_r32-en"  = @{ Text = "Well, hello there. Lend me three seconds of your evening, will you?"; Hint = "上一轮全是降调（0.92~0.96）→ 太沉；这一轮六条**全部升调**（1.05~1.08），听哪条能出「阴柔怪异」，第 4 条 tim +2/1.08 是保底音（上一轮末位 tim -4/0.95）的加强版。" }
    "skeleton_r32-es"  = @{ Text = "Vaya, hola. ¿Me prestas tres segundos de tu noche?"; Hint = "上一轮三条低音全不合格（太低沉刻板）；这一轮要**活、花花公子、轻佻**：四条英文音色升调念西语（michael / 解说男 / 儒雅温和 / tim）+ 原生 marcelo 加快大升调（+8/1.10）。口音能不能忍是主要判断点。" }
    "dachshund_r34-es" = @{ Text = "¡Guau! Soy el perrito chef, el delantal puesto. Galletas recién hechas: ¡pruébala y me dices!"; Hint = "腊肠犬厨师（西语补选）：照**已定稿**的 zh（少年之心 10/1.02）与 en（活力大学生 10/1.05）—— 要**活泼男声**。第 1 条就是 en 那把活力大学生念西语；四条英文音色都快（+10~+12）升调，第 5 条是原生 marcelo 加快升调。" }
    "broom_r35-zh"     = @{ Text = "哎，家里的事交给我。夜里的巡逻我来走，你可别跑远喽。"; Hint = "魔法扫把（中文补选）：照**已定稿**的 en（jane -8/0.85）与 es（温柔解说女 -8/0.88）—— 要**温柔成熟女声**，别太老、别飘。五条都是空闲池里的成熟女声（vv / sophie / 邻家女孩 / 清新女声 / 魅力女友），慢速（-6~-8）+ 略降调（0.88~0.90）。" }
}

# ---- 第 9 轮候选表（2026-10-05）：skeleton_r32 的中文 / 英文**第二次补选**（2 槽）----
# 刀口（用户 2026-10-05，听完第 8 轮后）：skeleton_r32-es 定为 en_male_diyuwenrounan +4/1.05（念西语）——
# 用户原话「就是这个味，我要的就是这种感觉」，并要求 **zh 与 en 都按这把嗓子的味道重新找**（第 7/8 轮
# 各自 11 条全否）。那把嗓子的官方描述 = **低语温柔男**（soft/whisper-gentle），落地到听感 =
# **儒雅、阴柔、轻佻，不低沉**（第 8 轮把 r32-en 全做成 1.05~1.08 升调也被否，说明"升调"本身不是解，
# 声音的质地在"温柔/气声/儒雅"这一路，所以这一轮换成新嗓子而不是调参数）。
#   skeleton_r32-zh：第一次启用火山 2.0 的 **ICL 角色音色库**（ICL_uranus_zh_male_*_tob）——
#     儒雅公子 / 枕边低语（气声最重，最贴"低语温柔男"）/ 清逸苏感 / 翩翩公子 / 腹黑公子；
#     另加 uranus 常规池里从没试过的两把：儒雅青年（注意≠第 7 轮被否的儒雅逸辰）/ 温柔小哥。
#   skeleton_r32-en：ICL 英文角色音色 6 把（Alastor 英式广播腔 / Ethan 澳洲 / Michael / Noah /
#     Xavier / Zayne）+ es 定稿同嗓的**英文原声**（en_male_diyuwenrounan，轻佻版）做三语同源对照。
# 定稿前验证（2026-10-05，volc_tts.py 逐个点名）：
#   ① 能出声 —— 且用假 ID（zh_male_zzzbogus_uranus_bigtts）做过对照：假 ID **完全不出声**，
#      证明服务端不会把陌生 ID 静默替换成别的嗓子，所以"出声"= 真授权；
#   ② 云端腿（--transport bi 双向流式）逐条出声；
#   ③ 嗓音指纹（F0/谱重心）核对过，各候选确实是不同嗓子（不是同一把换名字）。
# 标「新」= 本项目第一次点名的音色：合成失败即丢弃并继续（软失败，同第 7/8 轮；真失败会在控制台汇总）。
$CAND9 = [ordered]@{
    "skeleton_r32-zh" = @(
        @{ Voice = "ICL_uranus_zh_male_ruyagongzi_tob";     Rate = 2; Pitch = 1.04; Desc = "儒雅公子·ICL角色音色（新）——名字最贴 es 那把的儒雅，雅里带俏" },
        @{ Voice = "ICL_uranus_zh_male_zhenbiandiyu_tob";   Rate = 0; Pitch = 1.03; Desc = "枕边低语·ICL角色音色（新）——气声最重，最贴低语温柔男；先听气声/中性感能否接受" },
        @{ Voice = "ICL_uranus_zh_male_qingyisugan_tob";    Rate = 2; Pitch = 1.05; Desc = "清逸苏感·ICL角色音色（新）——苏感=撩人，渣男味最足" },
        @{ Voice = "ICL_uranus_zh_male_pianpiangongzi_tob"; Rate = 2; Pitch = 1.05; Desc = "翩翩公子·ICL角色音色（新）——风流飘逸、轻佻" },
        @{ Voice = "ICL_uranus_zh_male_fuheigongzi_tob";    Rate = 4; Pitch = 1.06; Desc = "腹黑公子·ICL角色音色（新）——坏笑、疯批反差" },
        @{ Voice = "zh_male_ruyaqingnian_uranus_bigtts";    Rate = 4; Pitch = 1.06; Desc = "儒雅青年·常规2.0池（新）——不是第7轮被否的儒雅逸辰，是另一把" },
        @{ Voice = "zh_male_wenrouxiaoge_uranus_bigtts";    Rate = 2; Pitch = 1.04; Desc = "温柔小哥·常规2.0池（新）——温柔年轻男声，音调偏高偏亮" }
    )
    "skeleton_r32-en" = @(
        @{ Voice = "ICL_uranus_en_male_alastor_tob";        Rate = 2; Pitch = 1.02; Desc = "Alastor·英式广播腔（新）——华丽、挑逗、戏剧感，疯批花花公子味最足" },
        @{ Voice = "ICL_uranus_en_male_ethan_tob";          Rate = 0; Pitch = 1.02; Desc = "Ethan·澳洲英语（新）——温和" },
        @{ Voice = "ICL_uranus_en_male_michael_tob";        Rate = 2; Pitch = 1.04; Desc = "Michael·ICL角色音色（新）" },
        @{ Voice = "ICL_uranus_en_male_noah_tob";           Rate = 0; Pitch = 1.02; Desc = "Noah·ICL角色音色（新）" },
        @{ Voice = "ICL_uranus_en_male_xavier_tob";         Rate = 2; Pitch = 1.04; Desc = "Xavier·ICL角色音色（新）" },
        @{ Voice = "ICL_uranus_en_male_zayne_tob";          Rate = 0; Pitch = 1.00; Desc = "Zayne·ICL角色音色（新）" },
        @{ Voice = "en_male_diyuwenrounan_uranus_bigtts";   Rate = 6; Pitch = 1.06; Desc = "= skeleton_r32-es 定稿同嗓的英文原声（三语同源选项，轻佻版）" }
    )
}

# 第 9 轮的试听台词（**故意沿用第 8 轮同一句**，方便和第 8 轮直接 A/B）。Rate 不在表里 —— 逐候选写在 $CAND9。
$META9 = [ordered]@{
    "skeleton_r32-zh"  = @{ Text = "哟，是您呀——请把目光借我三秒。今晚的舞会，您可不能缺席哦。"; Hint = "绅士花花公子（第三版）：第 7/8 轮合计 11 条全否。这一轮照 **skeleton_r32-es 定稿那把（en_male_diyuwenrounan，低语温柔男）** 的味道找中文嗓子：儒雅、阴柔、轻佻、**不低沉**。五条 ICL 角色音色是本项目第一次用（火山 2.0 角色音色库），另加两把常规池新嗓子。枕边低语气声最重、最贴「低语温柔」；清逸苏感/腹黑公子偏「渣男/疯批」；儒雅公子/翩翩公子偏「雅」。标「新」的合成失败会自动丢弃。" }
    "skeleton_r32-en"  = @{ Text = "Well, hello there. Lend me three seconds of your evening, will you?"; Hint = "英文补选（第二版）：第 8 轮六条升调全否 —— 说明要的不是「升调」而是**嗓子本身的儒雅阴柔气声**。这一轮六条 ICL 英文角色音色（Alastor 英式广播腔最华丽挑逗、Ethan 澳洲温和，Michael/Noah/Xavier/Zayne 各一路）+ 第 7 条是 **es 定稿同一把嗓子的英文原声**（选它=三语同源最连贯）。" }
}

# 第 10 轮（2026-10-06，用户 m02035 + m02087）：**圣诞小熊·皇家卫兵款 en/es 改小男孩音色**。
# 前提（脚本 L1164 的限制条款）：英文池和西语池里**都没有真童声**，只能靠变调做（rubberband formant=shifted）。
#   - 升调逐候选给（1.10 温和 → 1.22 最童）；第 7 轮验证过 1.12~1.15 出「小鬼感」；
#   - 语速全部转正（+4~+8）：现役 bear_r33 en/es 都是 -6（低沉老成），小男孩要快要跳；
#   - 候选全部来自**空闲池**（yangguangjieshuonan / knightley / evil-guy-oxley / fernando-martinez + ICL 5 把
#     + 西语原生 bv166dialogue），不撞现役任何条目（撞音色核对会拦）；
#   - 台词与第 7 轮 bear_r33 的 en/es 试听句**逐字相同**，方便和现役 michael / marcus 直接 A/B。
$CAND10 = [ordered]@{
    "bear_r33-en" = @(
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts";      Rate = 6; Pitch = 1.10; Desc = "阳光少年·中度升调 1.10——底子最明亮的年轻男声，先听这一条" }
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts";      Rate = 8; Pitch = 1.16; Desc = "阳光少年·重度升调 1.16——同嗓子顶到最「小男孩」的位置，听会不会太尖" }
        @{ Voice = "en_male_knightley_uranus_bigtts";                Rate = 6; Pitch = 1.12; Desc = "英式端庄·升调年轻化 1.12——卫兵口吻保留最多的一条" }
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts";           Rate = 4; Pitch = 1.14; Desc = "反派嗓·升调 1.14——尖细带坏笑，最像小捣蛋鬼" }
        @{ Voice = "ICL_uranus_en_male_noah_tob";                    Rate = 6; Pitch = 1.12; Desc = "ICL Noah·升调 1.12——角色音色底子，本身偏年轻" }
        @{ Voice = "ICL_uranus_en_male_xavier_tob";                  Rate = 6; Pitch = 1.12; Desc = "ICL Xavier·升调 1.12" }
        @{ Voice = "ICL_uranus_en_male_zayne_tob";                   Rate = 6; Pitch = 1.10; Desc = "ICL Zayne·中度升调 1.10" }
        @{ Voice = "ICL_uranus_en_male_michael_tob";                 Rate = 6; Pitch = 1.12; Desc = "ICL Michael·升调 1.12——与现役同名不同库（现役是常规池 michael）" }
        @{ Voice = "ICL_uranus_en_male_alastor_tob";                 Rate = 6; Pitch = 1.10; Desc = "ICL Alastor·升调 1.10——英式广播腔升调，华丽小孩" }
    )
    "bear_r33-es" = @(
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts";      Rate = 6; Pitch = 1.10; Desc = "阳光少年念西语·中度升调 1.10——与英文第 1 条同嗓，便于三语同源" }
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts";      Rate = 8; Pitch = 1.16; Desc = "阳光少年念西语·重度升调 1.16——同嗓子最童" }
        @{ Voice = "en_male_fernando-martinez_uranus_bigtts";        Rate = 6; Pitch = 1.12; Desc = "拉丁底子念西语·升调 1.12——西语母语感最自然的一条" }
        @{ Voice = "en_male_fernando-martinez_uranus_bigtts";        Rate = 8; Pitch = 1.16; Desc = "拉丁底子念西语·重度升调 1.16——最童" }
        @{ Voice = "en_male_knightley_uranus_bigtts";                Rate = 6; Pitch = 1.12; Desc = "英式念西语·升调 1.12" }
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts";           Rate = 4; Pitch = 1.14; Desc = "反派嗓念西语·升调 1.14——小捣蛋鬼" }
        @{ Voice = "ICL_uranus_en_male_noah_tob";                    Rate = 6; Pitch = 1.12; Desc = "ICL Noah 念西语·升调 1.12" }
        @{ Voice = "mx_female_bv166dialogue_uranus_bigtts";          Rate = 8; Pitch = 1.22; Desc = "西语原生女声·大幅升调 1.22——性别模糊的小小孩对照（原生念西语最顺）" }
    )
}

# 第 10 轮试听台词：与第 7 轮 bear_r33 的 en/es 台词逐字相同（现役 michael / marcus 听的也是这两句）。
$META10 = [ordered]@{
    "bear_r33-en" = @{ Text = "Atten-tion! Report: the guard bear is on duty. Hard epaulettes, soft heart."; Hint = "皇家卫兵改**小男孩**（英文）：现役是 en_male_michael 念 -6/0.96（低沉老成），这一轮全部升调+加速。英文没有真童声（脚本限制条款写明），听到的是「年轻底子+升调」的童声感：1.10 温和、1.16 最童。先在**同一条嗓子的两个变调之间**定档位，再决定要不要换底子。" }
    "bear_r33-es" = @{ Text = "¡Firmes! Informe: el oso guardia está de servicio. Charreteras duras, corazón blando."; Hint = "皇家卫兵改**小男孩**（西语）：现役是 en_male_marcus 念 -6/0.94（低沉老成）。西语原生男声里没有空闲的（dani/guillem 已被现役占用），所以候选主要是**英文嗓子念西语 + 升调**（这些嗓子念西语在本项目已逐条验证出声）。" }
}

# ===================================================================
#  第 11 轮：bear_r33（圣诞小熊·皇家卫兵）三语换「憨憨笨笨」音色（B7 / 用户第 7 条）
#
#  现役三语都偏「低沉老成」：zh qingcang -10/0.92、en michael -6/0.96、es marcus -6/0.94。
#  用户要的是**憨憨笨笨**：不是更深，而是「厚一点、慢一点、有点呆但很暖」。
#  配方方向：语速压在 -4 ~ -8（慢 = 憨），变调 0.92 ~ 1.02（不升调、也不压到沉闷），
#  再用一两条「活泼 / 捣蛋」（+1.02）做对照，看憨和跳哪个更像卫兵熊。
#
#  台词用**娃娃真实台词**（doll-voice\bear_r33\<lang>\lines.json 的 boot + belly_1），
#  这一轮听到的就是换上这把嗓子后娃娃开机第一句 + 摸肚子的那句。
#
#  候选全部取自**空闲池**（voices.json 现役 54 把没用过的），本表应当 0 撞；
#  es 第 1/2 条是 B7 新发现的**西语原生男声** mx_male_marcelo（空闲、能出声、支持双向流式）。
# ===================================================================
$CAND11 = [ordered]@{
    "bear_r33-zh" = @(
        @{ Voice = "zh_male_yangguangqingnian_uranus_bigtts"; Rate = -6; Pitch = 0.98; Desc = "阳光青年·微压 0.98——底子最暖的一条，憨厚但不闷" }
        @{ Voice = "zh_male_dayi_uranus_bigtts";              Rate = -8; Pitch = 0.96; Desc = "大义·慢 0.96——四平八稳的憨，像站岗站到发呆" }
        @{ Voice = "zh_male_m191_uranus_bigtts";              Rate = -8; Pitch = 0.94; Desc = "M191·慢 0.94——更沉一档，听会不会又回到现役那种老成" }
        @{ Voice = "zh_male_ruyayichen_uranus_bigtts";        Rate = -6; Pitch = 1.00; Desc = "儒雅亦辰·原调 1.00——憨而不呆，口齿最清楚" }
        @{ Voice = "zh_male_sunwukong_uranus_bigtts";         Rate = -4; Pitch = 1.02; Desc = "孙悟空·略提 1.02——最跳的一条，憨态可掬那一挂" }
        @{ Voice = "saturn_zh_male_tiancaitongzhuo_tob";      Rate = -6; Pitch = 1.00; Desc = "天财童卓（saturn 系）·原调——换一条产线的底子做对照" }
    )
    "bear_r33-en" = @(
        @{ Voice = "en_male_knightley_uranus_bigtts";         Rate = -6; Pitch = 0.96; Desc = "英式端庄·微压 0.96——一本正经的憨卫兵，与造型最贴（推荐先听）" }
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts"; Rate = -6; Pitch = 0.98; Desc = "阳光少年·微压 0.98——年轻暖底子，憨得干净" }
        @{ Voice = "en_male_fernando-martinez_uranus_bigtts"; Rate = -8; Pitch = 0.94; Desc = "拉丁暖嗓·慢 0.94——憨厚感最强的一条" }
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts";    Rate = -4; Pitch = 1.02; Desc = "反派嗓·略提 1.02——呆萌捣蛋，最不正经的一条" }
        @{ Voice = "ICL_uranus_en_male_noah_tob";             Rate = -6; Pitch = 0.96; Desc = "ICL Noah·微压 0.96——角色音色库的年轻底子" }
        @{ Voice = "ICL_uranus_en_male_michael_tob";          Rate = -6; Pitch = 0.96; Desc = "ICL Michael·微压 0.96——与现役同名不同库，直接 A/B 现役 michael" }
    )
    "bear_r33-es" = @(
        @{ Voice = "mx_male_marcelo_uranus_bigtts";           Rate = -6; Pitch = 0.98; Desc = "西语原生男声·微压 0.98——B7 新发现的空闲原生嗓子，念西语最顺（推荐先听）" }
        @{ Voice = "mx_male_marcelo_uranus_bigtts";           Rate = -8; Pitch = 0.92; Desc = "西语原生男声·慢压 0.92——同一把嗓子最憨的一档" }
        @{ Voice = "en_male_fernando-martinez_uranus_bigtts"; Rate = -8; Pitch = 0.94; Desc = "拉丁底子念西语·慢 0.94——与 en 第 3 条同嗓，可选三语同源" }
        @{ Voice = "en_male_knightley_uranus_bigtts";         Rate = -6; Pitch = 0.96; Desc = "英式念西语·微压 0.96——与 en 第 1 条同嗓" }
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts"; Rate = -6; Pitch = 0.98; Desc = "阳光少年念西语·微压 0.98——与 en 第 2 条同嗓" }
        @{ Voice = "ICL_uranus_en_male_noah_tob";             Rate = -6; Pitch = 0.96; Desc = "ICL Noah 念西语·微压 0.96" }
    )
}

# 第 11 轮试听台词：娃娃真实台词（lines.json 的 boot + belly_1），听得就是真机那两句。
$META11 = [ordered]@{
    "bear_r33-zh" = @{ Text = "嗯……我是圣诞小熊，来抱抱。肚子上的金扣子，擦得亮闪闪。"; Hint = "皇家卫兵改**憨憨笨笨**（中文）：现役 zh_male_qingcang 念 -10/0.92（低沉老成，像长辈）。这一轮全部**不压音高**（0.94~1.02）、**放慢**（-4~-8），听的是「厚而暖、有点呆」而不是「深沉」。候选 1~3 走憨厚路线（越往下越沉，第 3 条可能又变老成），4 是口齿清楚的憨，5 是活泼憨，6 是另一条产线的底子。" }
    "bear_r33-en" = @{ Text = "Mmm, I am the Christmas Bear. Come here. My gold buttons are polished and bright."; Hint = "皇家卫兵改**憨憨笨笨**（英文）：现役 en_male_michael 念 -6/0.96（低沉老成）。英文池里没有真童声，这一轮也**不升调**（0.94~1.02）——憨靠「慢 + 暖底子」，不是靠变调。第 1 条英式端庄最贴卫兵造型，第 4 条反派嗓偏捣蛋，第 6 条可以和现役 michael 直接 A/B。" }
    "bear_r33-es" = @{ Text = "Mmm, soy el Osito de Navidad. Ven aquí. Mis botones dorados brillan mucho."; Hint = "皇家卫兵改**憨憨笨笨**（西语）：现役 en_male_marcus 念 -6/0.94（英文嗓子念西语）。前两条是**西语原生男声 mx_male_marcelo**（B7 才发现的空闲原生嗓子），念西语最自然；3~6 是英文嗓子念西语，其中 3/4/5 与英文槽同嗓——选它们 = 三语同源，听感更连贯。" }
}
# ---- 第 12 轮候选表（2026-10-12）：万圣节 5 个**全新角色** × 3 语 = 15 槽 ----
# 角色：荧光蜘蛛（glow_spider）/ 独眼门铃怪（one_eye_doorbell）/ 高帽巫婆（witch_tallhat）/
#       绿袍巫婆（witch_green）/ 绷带怪（mummy）。
# 候选全部从空闲池挑（现役 150 套未引用）；西语沿用既定妥协路线（mx 三把 + 英文音色念西语）。
# 结构照第 7 轮：Rate/Pitch 逐候选自带，台词在 $META12（一句短 + 一句长，连读）；
# 跨角色/跨槽复用同一把嗓子会在 _撞音色核对.txt 标出，供用户判断。
$CAND12 = [ordered]@{
    "glow_spider-zh" = @(
        @{ Voice = "zh_female_mizai_uranus_bigtts";        Rate = 2;  Pitch = 1.06; Desc = "黑猫侦探咪仔·阴柔灵巧（蜘蛛感首选）" },
        @{ Voice = "zh_female_tianmeitaozi_uranus_bigtts"; Rate = 2;  Pitch = 1.04; Desc = "甜美桃子·甜里带坏" },
        @{ Voice = "zh_female_linjianvhai_uranus_bigtts";  Rate = 0;  Pitch = 1.03; Desc = "邻家女孩·清爽邻家" },
        @{ Voice = "zh_female_tianmeixiaoyuan_uranus_bigtts"; Rate = 2; Pitch = 1.04; Desc = "甜美小源·软甜" }
    )
    "glow_spider-en" = @(
        @{ Voice = "en_female_dacey_uranus_bigtts";    Rate = 2; Pitch = 1.03; Desc = "Dacey·轻巧女声" },
        @{ Voice = "en_female_stokie_uranus_bigtts";   Rate = 2; Pitch = 1.04; Desc = "Stokie·灵动女声" },
        @{ Voice = "en_female_anna_mars_bigtts";       Rate = 4; Pitch = 1.02; Desc = "Anna·清亮" },
        @{ Voice = "en_female_sarah_mars_bigtts";      Rate = 2; Pitch = 1.03; Desc = "Sarah·柔和" }
    )
    "glow_spider-es" = @(
        @{ Voice = "mx_female_bv166dialogue_uranus_bigtts"; Rate = 2; Pitch = 1.04; Desc = "原生西语·活泼" },
        @{ Voice = "mx_female_bv166narrator_uranus_bigtts"; Rate = 2; Pitch = 1.03; Desc = "原生西语·清晰" },
        @{ Voice = "en_female_stokie_uranus_bigtts";        Rate = 2; Pitch = 1.04; Desc = "英文音色念西语" }
    )

    "one_eye_doorbell-zh" = @(
        @{ Voice = "zh_male_sunwukong_uranus_bigtts";     Rate = 8; Pitch = 1.08; Desc = "猴哥·最卡通夸张（门铃警报腔）" },
        @{ Voice = "zh_male_zhubajie_uranus_bigtts";      Rate = 8; Pitch = 1.05; Desc = "猪八戒·憨滑嘴碎（在役·撞南瓜怪，供判断）" },
        @{ Voice = "zh_male_tangseng_uranus_bigtts";      Rate = 8; Pitch = 1.04; Desc = "唐僧·一本正经的滑稽" },
        @{ Voice = "zh_male_dayi_uranus_bigtts";          Rate = 8; Pitch = 1.04; Desc = "大一·浑厚升调反差" },
        @{ Voice = "zh_male_taocheng_uranus_bigtts";      Rate = 8; Pitch = 1.05; Desc = "小天·清爽小哥" }
    )
    "one_eye_doorbell-en" = @(
        @{ Voice = "en_male_tim_uranus_bigtts";                 Rate = 8; Pitch = 1.06; Desc = "Tim·通用升调做贫" },
        @{ Voice = "en_male_knightley_uranus_bigtts";           Rate = 8; Pitch = 1.04; Desc = "knightley·正经升调反差" },
        @{ Voice = "en_male_fernando-martinez_uranus_bigtts";   Rate = 8; Pitch = 1.04; Desc = "开朗对话感（在役·撞腊肠犬，供判断）" },
        @{ Voice = "en_male_motivational-coach_uranus_bigtts";  Rate = 8; Pitch = 1.06; Desc = "活力教练（在役·撞骷髅小鬼，供判断）" },
        @{ Voice = "en_male_yangguangjieshuonan_uranus_bigtts"; Rate = 8; Pitch = 1.04; Desc = "幽默解说男（在役，供判断）" }
    )
    "one_eye_doorbell-es" = @(
        @{ Voice = "mx_male_marcelo_uranus_bigtts"; Rate = 8; Pitch = 1.06; Desc = "原生西语男·加快升调" },
        @{ Voice = "en_male_jackson_mars_bigtts";   Rate = 8; Pitch = 1.05; Desc = "英文音色念西语" },
        @{ Voice = "en_male_smith_mars_bigtts";     Rate = 8; Pitch = 1.04; Desc = "英文音色念西语" }
    )

    "witch_tallhat-zh" = @(
        @{ Voice = "zh_female_popo_uranus_bigtts";         Rate = -8; Pitch = 0.90; Desc = "婆婆·天然老声（高帽巫婆首选）" },
        @{ Voice = "zh_female_jitangnv_uranus_bigtts";     Rate = -8; Pitch = 0.92; Desc = "鸡汤女·降调做老" },
        @{ Voice = "zh_female_wanwanxiaohe_moon_bigtts";   Rate = -8; Pitch = 0.90; Desc = "湾湾小何·降调唠唠叨叨" }
    )
    "witch_tallhat-en" = @(
        @{ Voice = "en_female_dacey_uranus_bigtts";    Rate = -8; Pitch = 0.88; Desc = "Dacey·降到最老" },
        @{ Voice = "en_female_stokie_uranus_bigtts";   Rate = -8; Pitch = 0.88; Desc = "Stokie·降调年长" },
        @{ Voice = "en_female_amanda_mars_bigtts";     Rate = -8; Pitch = 0.90; Desc = "Amanda·沉稳" }
    )
    "witch_tallhat-es" = @(
        @{ Voice = "mx_female_bv166narrator_uranus_bigtts"; Rate = -8; Pitch = 0.90; Desc = "原生西语女·降调年长" },
        @{ Voice = "mx_female_bv166dialogue_uranus_bigtts"; Rate = -8; Pitch = 0.90; Desc = "原生西语女·降调" },
        @{ Voice = "en_female_dacey_uranus_bigtts";         Rate = -8; Pitch = 0.88; Desc = "英文音色念西语" }
    )

    "witch_green-zh" = @(
        @{ Voice = "zh_female_meilinvyou_uranus_bigtts";   Rate = 0;  Pitch = 1.04; Desc = "魅力女友·妖气轻佻" },
        @{ Voice = "zh_female_gaolengyujie_moon_bigtts";   Rate = -2; Pitch = 1.02; Desc = "高冷御姐·冷艳妖异" },
        @{ Voice = "zh_female_yuanqinvyou_moon_bigtts";    Rate = 0;  Pitch = 1.06; Desc = "撒娇学妹·甜妖" },
        @{ Voice = "zh_female_sajiaonvyou_moon_bigtts";    Rate = 0;  Pitch = 1.04; Desc = "柔美女友·软糯" }
    )
    "witch_green-en" = @(
        @{ Voice = "en_female_stokie_uranus_bigtts";  Rate = 0;  Pitch = 1.03; Desc = "Stokie·灵动妖气" },
        @{ Voice = "en_female_dacey_uranus_bigtts";   Rate = -2; Pitch = 1.02; Desc = "Dacey·冷一点" },
        @{ Voice = "en_female_sarah_mars_bigtts";     Rate = 0;  Pitch = 1.03; Desc = "Sarah·柔" },
        @{ Voice = "en_female_anna_mars_bigtts";      Rate = 0;  Pitch = 1.02; Desc = "Anna·清亮" }
    )
    "witch_green-es" = @(
        @{ Voice = "mx_female_bv166dialogue_uranus_bigtts"; Rate = 0;  Pitch = 1.04; Desc = "原生西语女·活泼妖" },
        @{ Voice = "en_female_stokie_uranus_bigtts";        Rate = 0;  Pitch = 1.03; Desc = "英文音色念西语" },
        @{ Voice = "en_female_dacey_uranus_bigtts";         Rate = -2; Pitch = 1.02; Desc = "英文音色念西语" }
    )

    "mummy-zh" = @(
        @{ Voice = "zh_male_wennuanahu_uranus_bigtts";   Rate = -8; Pitch = 0.92; Desc = "温暖阿虎·憨厚闷（绷带闷哑首选）" },
        @{ Voice = "zh_male_yuanboxiaoshu_moon_bigtts";  Rate = -8; Pitch = 0.92; Desc = "渊博小叔·慢悠悠" },
        @{ Voice = "zh_male_haoyuxiaoge_moon_bigtts";    Rate = -6; Pitch = 0.92; Desc = "浩宇小哥·降调放缓" }
    )
    "mummy-en" = @(
        @{ Voice = "en_male_tim_uranus_bigtts";            Rate = -8; Pitch = 0.90; Desc = "Tim·降到闷哑" },
        @{ Voice = "en_male_knightley_uranus_bigtts";      Rate = -8; Pitch = 0.90; Desc = "knightley·端庄降调" },
        @{ Voice = "en_male_marcus_uranus_bigtts";         Rate = -8; Pitch = 0.90; Desc = "醇厚深沉（在役·撞骷髅绅士，供判断）" },
        @{ Voice = "en_male_michael_uranus_bigtts";        Rate = -8; Pitch = 0.92; Desc = "慵懒磁性（在役，供判断）" },
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts"; Rate = -8; Pitch = 0.88; Desc = "威严反派降调反差（在役，供判断）" }
    )
    "mummy-es" = @(
        @{ Voice = "mx_male_marcelo_uranus_bigtts"; Rate = -8; Pitch = 0.90; Desc = "原生西语男·降调闷" },
        @{ Voice = "en_male_adam_mars_bigtts";      Rate = -8; Pitch = 0.90; Desc = "英文音色念西语" },
        @{ Voice = "en_male_dryw_mars_bigtts";      Rate = -6; Pitch = 0.92; Desc = "英文音色念西语" }
    )
}

# 第 12 轮的试听台词（万圣 5 新角色；一句短 + 一句长，连读）。Rate 逐候选写在 $CAND12。
$META12 = [ordered]@{
    "glow_spider-zh"       = @{ Text = "嘘……我在角落里织网呢。别怕，我的网会发光，晚上像挂了一串小星星——你要不要摸一下？"; Hint = "荧光蜘蛛：甜甜的小坏、灵巧轻飘，不要吓人。" }
    "glow_spider-en"       = @{ Text = "Shh... I am weaving in the corner. Do not be scared: my web glows like little stars at night. Want to touch it?"; Hint = "英文女声四条：听哪把最灵巧。" }
    "glow_spider-es"       = @{ Text = "Shh... estoy tejiendo en el rincón. No tengas miedo: mi telaraña brilla como estrellitas. ¿La quieres tocar?"; Hint = "原生西语女两条 + 英文音色念西语一条。" }
    "one_eye_doorbell-zh"  = @{ Text = "叮咚——！我是独眼门铃，谁来了我都第一个知道！客人一到门口，我这一只眼睛就瞪得比谁都圆！"; Hint = "独眼门铃：警报腔、热心、滑稽，要能说会道不刺耳。" }
    "one_eye_doorbell-en"  = @{ Text = "Ding-dong! I am the one-eyed doorbell. I know who is coming before anyone! When a guest arrives, my one eye goes wide open!"; Hint = "英文男声四条：选最贫最精神的。" }
    "one_eye_doorbell-es"  = @{ Text = "¡Ding-dong! Soy el timbre de un solo ojo. ¡Sé quién llega antes que nadie! Cuando llega una visita, ¡mi ojo se abre grandote!"; Hint = "原生西语男 + 英文音色念西语。" }
    "witch_tallhat-zh"     = @{ Text = "咕嘟咕嘟……高帽里的药汤快好啦。小宝贝，要不要来闻一闻？闻一下，鼻子会说话哦。"; Hint = "高帽巫婆：唠叨老辣微阴森，婆婆(popo)是天然老声首选。" }
    "witch_tallhat-en"     = @{ Text = "Bubble, bubble... the potion in my tall hat is almost ready. Little one, come and have a sniff! One sniff and your nose will start to talk."; Hint = "英文女声降调做老：0.88 是底线，别太糊。" }
    "witch_tallhat-es"     = @{ Text = "Burbujea, burbujea... la poción de mi sombrero ya casi está. Pequeñín, ¿quieres olerla? ¡Con solo olerla, tu nariz hablará!"; Hint = "原生西语女降调 + 英文音色念西语。" }
    "witch_common-zh"      = @{ Text = "咕嘟咕嘟……高帽里的药汤快好啦。小宝贝，要不要来闻一闻？闻一下，鼻子会说话哦。"; Hint = "两巫婆共用音色重选：要老、妖、魔、恐怖；男声实验项若被接受即两巫婆同为该声。" }
    "witch_common-en"      = @{ Text = "Bubble, bubble... the potion in my tall hat is almost ready. Little one, come and have a sniff! One sniff and your nose will start to talk."; Hint = "同上（两巫婆共用）。" }
    "witch_common-es"      = @{ Text = "Burbujea, burbujea... la poción de mi sombrero ya casi está. Pequeñín, ¿quieres olerla? ¡Con solo olerla, tu nariz hablará!"; Hint = "同上（两巫婆共用）。" }
    "witch_green-zh"       = @{ Text = "嘻嘻嘻……绿袍子飘呀飘，我是夜里飞得最轻的那个。你看见我的绿光了吗？——就在你背后哟。"; Hint = "绿袍巫婆：妖异轻佻的年轻巫婆，要媚不要凶。" }
    "witch_green-en"       = @{ Text = "Hehehe... my green robe floats and floats. I am the lightest flyer of the night. Did you see my green glow? It is right behind you."; Hint = "英文女声四条：选最妖的。" }
    "witch_green-es"       = @{ Text = "Je, je, je... mi túnica verde flota y flota. Soy la que vuela más ligero de la noche. ¿Viste mi luz verde? Está justo detrás de ti."; Hint = "原生西语女活泼 + 英文音色念西语。" }
    "mummy-zh"             = @{ Text = "唔……我动作慢，别急。绷带缠得紧，可我心里软乎——你要不要，慢慢抱一下？"; Hint = "绷带怪：闷哑慢吞吞但暖，别做成恐怖片。" }
    "mummy-en"             = @{ Text = "Mmm... I am slow, no rush. My bandages are tight, but my heart is soft. Would you like a slow, warm hug?"; Hint = "英文男声降调做闷：0.88~0.92。" }
    "mummy-es"             = @{ Text = "Mmm... soy lento, sin prisa. Mis vendas aprietan, pero mi corazón es blando. ¿Me das un abrazo despacito?"; Hint = "原生西语男降调 + 英文音色念西语。" }
}

# ---- 第 13 轮候选表（2026-10-12）：第 12 轮试听后按用户反馈的**重选批** ----
# 用户反馈（原话要点）：
#   glow_spider 设计逻辑错——"蜘蛛的网里套了一个骷髅"，要**骷髅类声音：瘆人、恐怖、沙哑**（非女声）→ 3 语全重选。
#   两个巫婆全部不通过（不够老/妖/魔/恐怖）——**两巫婆共用一个音色** → 出 witch_common 共用槽（选定后两角色共用）。
#   mummy-zh 太温柔——**要凶一点狠一点** → 重选。
# 台词沿用 $META12 对应条目（照第 9 轮先例：同句便于 A/B）。
$CAND13 = [ordered]@{
    "glow_spider-zh" = @(
        @{ Voice = "zh_male_baqiqingshu_uranus_bigtts";  Rate = -6; Pitch = 0.90; Desc = "霸气青叔·低哑沙（在役·撞骷髅怪，骷髅系声底）" },
        @{ Voice = "zh_male_xuanyijieshuo_uranus_bigtts"; Rate = -4; Pitch = 0.92; Desc = "悬疑解说·最瘆（在役·撞万圣幽灵，骷髅系声底）" },
        @{ Voice = "zh_male_m191_uranus_bigtts";          Rate = -6; Pitch = 0.92; Desc = "云舟·沉稳低音" },
        @{ Voice = "zh_male_liufei_uranus_bigtts";        Rate = -6; Pitch = 0.90; Desc = "刘飞·低哑" }
    )
    "glow_spider-en" = @(
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts"; Rate = -6; Pitch = 0.90; Desc = "威严反派·最瘆（在役，供判断）" },
        @{ Voice = "en_male_marcus_uranus_bigtts";         Rate = -6; Pitch = 0.92; Desc = "醇厚低沉（在役）" },
        @{ Voice = "en_male_michael_uranus_bigtts";        Rate = -6; Pitch = 0.92; Desc = "慵懒磁性（在役）" },
        @{ Voice = "en_male_knightley_uranus_bigtts";      Rate = -6; Pitch = 0.92; Desc = "深沉端庄（在役）" }
    )
    "glow_spider-es" = @(
        @{ Voice = "mx_male_marcelo_uranus_bigtts";        Rate = -6; Pitch = 0.90; Desc = "原生西语男·低哑" },
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts"; Rate = -6; Pitch = 0.90; Desc = "英文音色念西语·反派" },
        @{ Voice = "en_male_marcus_uranus_bigtts";         Rate = -6; Pitch = 0.92; Desc = "英文音色念西语·低沉" }
    )

    "witch_common-zh" = @(
        @{ Voice = "zh_female_popo_uranus_bigtts";       Rate = -10; Pitch = 0.85; Desc = "婆婆·更低更慢（上轮 0.90 不够老）" },
        @{ Voice = "zh_male_baqiqingshu_uranus_bigtts";  Rate = -8;  Pitch = 0.88; Desc = "霸气青叔·男声老妖实验（恐怖方向）" },
        @{ Voice = "zh_male_xuanyijieshuo_uranus_bigtts"; Rate = -8; Pitch = 0.90; Desc = "悬疑解说·男声阴森实验（恐怖方向）" },
        @{ Voice = "zh_female_jitangnv_uranus_bigtts";   Rate = -10; Pitch = 0.88; Desc = "鸡汤女·降到底" }
    )
    "witch_common-en" = @(
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts"; Rate = -8; Pitch = 0.85; Desc = "威严反派·最魔（首选实验）" },
        @{ Voice = "en_female_stokie_uranus_bigtts";       Rate = -10; Pitch = 0.85; Desc = "Stokie·女声降到最老最慢" },
        @{ Voice = "en_female_dacey_uranus_bigtts";        Rate = -10; Pitch = 0.85; Desc = "Dacey·降到底" },
        @{ Voice = "en_male_marcus_uranus_bigtts";         Rate = -8;  Pitch = 0.88; Desc = "醇厚低音·男声实验" }
    )
    "witch_common-es" = @(
        @{ Voice = "mx_female_bv166dialogue_uranus_bigtts"; Rate = -10; Pitch = 0.85; Desc = "原生西语女·降到底" },
        @{ Voice = "mx_female_bv166narrator_uranus_bigtts"; Rate = -10; Pitch = 0.85; Desc = "原生西语女·降到底" },
        @{ Voice = "en_male_evil-guy-oxley_uranus_bigtts";  Rate = -8;  Pitch = 0.85; Desc = "英文音色念西语·反派" }
    )

    "mummy-zh" = @(
        @{ Voice = "zh_male_baqiqingshu_uranus_bigtts";  Rate = -6; Pitch = 0.88; Desc = "霸气青叔·凶狠低音（首选）" },
        @{ Voice = "zh_male_xuanyijieshuo_uranus_bigtts"; Rate = -6; Pitch = 0.90; Desc = "悬疑解说·阴森" },
        @{ Voice = "zh_male_dayi_uranus_bigtts";          Rate = -6; Pitch = 0.90; Desc = "大一·浑厚压嗓" },
        @{ Voice = "zh_male_m191_uranus_bigtts";          Rate = -8; Pitch = 0.90; Desc = "云舟·沉稳低音" }
    )
}

# ---- 第 14 轮候选表（2026-10-12）：巫婆共用音色的 zh/es 二轮补选 ----
# 用户口径：en 定 dacey（-10/0.85，女声降到最老最慢）"非常适合"；zh/es 参照该方向补选。
$CAND14 = [ordered]@{
    "witch_common-zh" = @(
        @{ Voice = "zh_female_popo_uranus_bigtts";       Rate = -12; Pitch = 0.80; Desc = "婆婆·极限压老（比上轮更低更慢）" },
        @{ Voice = "zh_female_sophie_uranus_bigtts";     Rate = -10; Pitch = 0.85; Desc = "魅力苏菲·成熟压老" },
        @{ Voice = "zh_female_cancan_uranus_bigtts";     Rate = -10; Pitch = 0.85; Desc = "知性灿灿·压老" },
        @{ Voice = "zh_female_jitangnv_uranus_bigtts";   Rate = -12; Pitch = 0.82; Desc = "鸡汤女·极限压老" }
    )
    "witch_common-es" = @(
        @{ Voice = "mx_female_bv166narrator_uranus_bigtts"; Rate = -12; Pitch = 0.80; Desc = "原生西语女·极限压老" },
        @{ Voice = "mx_female_bv166dialogue_uranus_bigtts"; Rate = -12; Pitch = 0.80; Desc = "原生西语女·极限压老 B" },
        @{ Voice = "mx_male_marcelo_uranus_bigtts";         Rate = -10; Pitch = 0.85; Desc = "原生西语男·低哑（对照）" },
        @{ Voice = "mx_male_marcelo_uranus_bigtts";         Rate = -12; Pitch = 0.82; Desc = "原生西语男·更低（对照）" }
    )
}

$META = [ordered]@{}
if ($Round -eq 5) { $CAND = $CAND5 }
if ($Round -eq 6) { $CAND = $CAND6; $META = $META6 }
if ($Round -eq 7) { $CAND = $CAND7; $META = $META7 }
if ($Round -eq 8) { $CAND = $CAND8; $META = $META8 }
if ($Round -eq 9) { $CAND = $CAND9; $META = $META9 }
if ($Round -eq 10) { $CAND = $CAND10; $META = $META10 }
if ($Round -eq 11) { $CAND = $CAND11; $META = $META11 }
if ($Round -eq 12) { $CAND = $CAND12; $META = $META12 }
if ($Round -eq 13) { $CAND = $CAND13; $META = $META12 }
if ($Round -eq 14) { $CAND = $CAND14; $META = $META12 }

# ---- 台词与配方：直接取该槽位的现役素材（听得就是这一套的那句话）----
$voices = [System.IO.File]::ReadAllText((Join-Path $DOLL "voices.json"), [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$fxJson = [System.IO.File]::ReadAllText("C:\AITOY\xiaozhi-server\patches\voice_fx.json", [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$fxMap = @{}
foreach ($r in $fxJson.recipes) { $fxMap[("{0}|{1}" -f $r.role, $r.lang)] = [string]$r.fx }

# ---- 输出目录 ----
$OutFull = [System.IO.Path]::GetFullPath($Out)
if (Test-Path $OutFull) {
    if (Test-Path (Join-Path $OutFull "voices.json")) { throw "目标目录看起来是素材目录，拒绝操作：$OutFull" }
    if (-not $Force) { throw "目标目录已存在：$OutFull （确认重写就加 -Force）" }
    Remove-Item $OutFull -Recurse -Force
}
New-Item -ItemType Directory -Path $OutFull | Out-Null
if (Test-Path $TMP) { Remove-Item $TMP -Recurse -Force }
New-Item -ItemType Directory -Path $TMP | Out-Null

$silence = Join-Path $TMP "silence.mp3"
$prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
& ffmpeg -y -v error -f lavfi -i "anullsrc=r=16000:cl=mono" -t $GAP -c:a libmp3lame -b:a 48k -ar 16000 -ac 1 $silence 2>&1 | Out-Null
$ErrorActionPreference = $prev
if (-not (Test-Path $silence)) { throw "生成静音失败（ffmpeg 在不在 PATH？）" }

$rows = New-Object System.Collections.ArrayList
$dropped = New-Object System.Collections.ArrayList   # 第 7 轮：合成失败被丢弃的候选（其余轮次失败即 throw，用不到）
$slotDone = 0
$slotNames = @($CAND.Keys)
if ($Only.Count -gt 0) { $slotNames = $slotNames | Where-Object { $Only -contains $_ } }
$total = @($slotNames).Count
if ($total -eq 0) { throw "没有匹配的槽位（-Only 写了什么？可选：$($CAND.Keys -join ', ')）" }

foreach ($slotName in $slotNames) {
    $parts = $slotName -split "-"
    $role = $parts[0]; $lang = $parts[1]
    $cands = @($CAND[$slotName])
    $slotDone++

    # 第 6 轮起：槽位表可以自带台词（新角色在 doll-voice\<角色>\<语言>\ 下还没有 lines.json）。
    # 变量名注意：PowerShell 变量**不分大小写** —— 槽位元数据不能叫 $meta，会和 $META 变成同一个变量。
    $slotMeta = $null
    if ($META.Contains($slotName)) { $slotMeta = $META[$slotName] }

    if ($null -ne $slotMeta -and -not [string]::IsNullOrWhiteSpace($slotMeta.Text)) {
        $text = "$($slotMeta.Text)".Trim()
    } else {
        $linesPath = Join-Path (Join-Path $DOLL $role) (Join-Path $lang "lines.json")
        if (-not (Test-Path $linesPath)) { throw ("{0} 没有 lines.json，试听表里也没写 Text" -f $slotName) }
        $lines = [System.IO.File]::ReadAllText($linesPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
        $text = "$($lines.boot)".Trim()
    }
    if ([string]::IsNullOrWhiteSpace($text)) { throw ("{0} 的 lines.json 里没有 boot 台词" -f $slotName) }

    $cfg = $null
    if ($voices.PSObject.Properties.Name -contains $role) { $cfg = $voices.$role.$lang }
    if ($null -eq $cfg) {
        # 全新角色：voices.json 里还没有这一套 → 语速初值由试听表给，变调基线 1.0（逐候选由 Pitch 覆盖）
        $slotPitch = 1.0
        $rate = if ($null -ne $slotMeta -and $null -ne $slotMeta.Rate) { [int]$slotMeta.Rate } else { 0 }
    } else {
        # 第 5 轮不继承 voices.json 的变调：这一轮就是要试升调/降调，基线 1.0
        $slotPitch = if ($Round -eq 5) { 1.0 } else { [double]$cfg.pitch }
        # 语速字段的取法必须与 make-pack-tts.ps1 完全一致，否则"试听听到的快慢"和量产不一致：
        #   engine=volc 用火山原生 speech_rate；只有 edge 回滚腿才用 rate
        $engine = "edge"
        if ($cfg.PSObject.Properties.Name -contains "engine" -and $cfg.engine) { $engine = [string]$cfg.engine }
        $rate = if ($engine -eq "volc") { [int]$cfg.speech_rate } else { [int]$cfg.rate }
    }
    # 期望时长下限：中文 ~0.28 s/字、英西 ~0.095 s/字符（本项目实测口径），取 0.35 倍再按语速缩放。
    # 只用来拦**明显**截断（2026-09-27 beard-es 出现过 0.51 s 的半截音频；主因已修在
    # volc_tts.py 的 IDLE_STOP_SECONDS）。取太严会误伤"同一句话被读得快"的正常片段。
    # 这两个下限**逐候选**算（$candExpectedMin / $candMinSpeech，见候选循环）：第 7 轮起语速
    # 可以由候选自己给（$CAND7 的 Rate），第 4/5/6 轮没这个字段、值就等于槽位语速。
    $isCjk = ($text -match "[\u4e00-\u9fff]")
    $perChar = if ($isCjk) { 0.28 } else { 0.095 }
    $fx = ""
    if ($fxMap.ContainsKey(("{0}|{1}" -f $role, $lang))) { $fx = $fxMap[("{0}|{1}" -f $role, $lang)] }

    Write-Host ("[{0}/{1}] {2}  台词：{3}" -f $slotDone, $total, $slotName, $text)
    $textFile = Join-Path $TMP ("text-{0}.txt" -f $slotName)
    [System.IO.File]::WriteAllText($textFile, $text, (New-Object System.Text.UTF8Encoding($false)))

    $entries = New-Object System.Collections.ArrayList
    $keptFiles = New-Object System.Collections.ArrayList   # 合成成功的候选（丢掉的候选不进连播）
    $idx = 0
    foreach ($pick in $cands) {
        $idx++
        $raw = Join-Path $TMP ("{0}-{1:D2}-raw.mp3" -f $slotName, $idx)
        $norm = Join-Path $TMP ("{0}-{1:D2}.mp3" -f $slotName, $idx)

        # 候选级语速（第 7 轮起）：候选给了 Rate 就用它，否则用槽位语速（旧轮次全走这条）。
        $candRate = if ($null -ne $pick.Rate) { [int]$pick.Rate } else { $rate }
        $candExpectedMin = [double]($text.Length * $perChar * 0.35 * (1.0 + ($candRate / 100.0)))
        if ($candExpectedMin -lt 0.6) { $candExpectedMin = 0.6 }
        # 收流下限：句子中间停顿不算说完（见 make-pack-tts.ps1 同处注释）
        $candMinSpeech = [math]::Round(0.6 * $text.Length * $perChar / (1.0 + ($candRate / 100.0)), 2)
        # 候选级变调（成功后才用得上；丢弃记录里也要写，所以先算）
        $candPitch = if ($null -ne $pick.Pitch) { [double]$pick.Pitch } else { $slotPitch }

        $ok = $false
        $err = ""
        for ($try = 1; $try -le 3; $try++) {
            if (Test-Path $raw) { Remove-Item $raw -Force }
            $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
            $out = & python $VOLC --speaker $pick.Voice --text-file $textFile --out $raw --format mp3 --sample-rate 24000 --speech-rate $candRate --min-speech $candMinSpeech 2>&1
            $code = $LASTEXITCODE
            $ErrorActionPreference = $prev
            $resLine = @($out | Where-Object { "$_" -like "RESULT:*" }) | Select-Object -Last 1
            $sizeOk = ((Test-Path $raw) -and (Get-Item $raw).Length -gt 1024)
            # 还要能解码，而且不能太短：偶发会拿到截断的 mp3（收流判定过早就切）→ 两者任一不满足就重合成
            $probeOk = $false
            $rawSec = 0.0
            if ($sizeOk) {
                $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
                $d = & ffprobe -v error -show_entries format=duration -of csv=p=0 $raw 2>&1
                $ErrorActionPreference = $prev
                if ($d -and "$d" -match "^[0-9.]+$" -and [double]$d -gt 0.2) { $probeOk = $true; $rawSec = [double]$d }
            }
            $lenOk = ($probeOk -and $rawSec -ge $candExpectedMin)
            if ($code -eq 0 -and $sizeOk -and $probeOk -and $lenOk) { $ok = $true; break }
            if ($resLine -and $resLine -match '"error":\s*"([^"]*)"') { $err = $Matches[1] }
            if (-not $probeOk) { $err = (("原始 mp3 不可解码") + $(if ($err) { " / " + $err } else { "" })) }
            elseif (-not $lenOk) { $err = ("音频疑似被截断（{0:N2}s < 下限 {1:N2}s）" -f $rawSec, $candExpectedMin) }
            # 失败时把原始输出留痕（合成腿的 traceback / 服务端报错都在这里）
            Write-Host ("      [第 {0} 次尝试失败] 参数：--speaker {1} --speech-rate {2}" -f $try, $pick.Voice, $candRate)
            foreach ($l in (@($out) | Select-Object -Last 4)) { Write-Host ("        | " + $l) }
            # 退避：连开 session 会被服务端瞬时限流（实测 3 次 2 秒间隔全失败，等一会儿就好）
            Start-Sleep -Seconds @(2, 5, 10)[[Math]::Min($try - 1, 2)]
        }
        if (-not $ok) {
            if ($Round -ge 7) {
                # 第 7/8/9 轮：允许个别候选合成失败（标「池外」/「新音色」的音色 + 服务端偶发）——
                # 丢弃该候选、继续后面的候选与槽位，跑完在控制台汇总（其余轮次仍是失败即 throw）。
                Write-Host ("    [丢弃] 候选 {0}（{1}）合成失败：{2}" -f $idx, $pick.Voice, $(if ($err) { $err } else { "未知" }))
                [void]$dropped.Add([pscustomobject][ordered]@{
                    "槽位" = $slotName; "候选" = $idx; "音色ID" = $pick.Voice
                    "语速" = $candRate; "变调" = $candPitch; "原因" = $(if ($err) { $err } else { "未知" })
                })
                continue
            }
            throw ("火山合成失败：{0} 候选 {1}（{2}）{3}" -f $slotName, $idx, $pick.Voice, $(if ($err) { " - " + $err } else { "" }))
        }

        # 候选级变调：候选给了 Pitch 就用它，否则用槽位基线
        $pitch = $candPitch

        # 后期链（与量产/云端同序）：fx -> rubberband 变调 -> loudnorm -> 尾音垫
        $filters = @()
        if (-not $NoPost) {
            if ($fx -ne "") { $filters += $fx }
            if ([math]::Abs($pitch - 1.0) -gt 1e-9) { $filters += ("rubberband=pitch={0}:formant=shifted" -f $pitch) }
        }
        $filters += "loudnorm=I=-18:TP=-1.5:LRA=11"
        # 尾音垫：与 make-pack-tts.ps1 一致（真机端会吃掉贴字结尾的片段，见那边的注释）
        $filters += "apad=pad_dur=0.5"
        $filterStr = $filters -join ","
        $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
        $ffOut = & ffmpeg -y -v warning -i $raw -af $filterStr -c:a libmp3lame -b:a 48k -ac 1 -ar 16000 $norm 2>&1
        $ffCode = $LASTEXITCODE
        $ErrorActionPreference = $prev
        if ($ffCode -ne 0 -or -not (Test-Path $norm)) {
            Write-Host ("      [ffmpeg 失败] 滤镜：" + $filterStr)
            foreach ($l in (@($ffOut) | Select-Object -Last 5)) { Write-Host ("        | " + $l) }
            throw ("ffmpeg 失败：{0} 候选 {1}" -f $slotName, $idx)
        }

        $secs = 0.0
        $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
        $secs = [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 $norm 2>&1)
        $ErrorActionPreference = $prev

        # -KeepCandidates：每个候选单独留一份到 <Out>\候选\（连播文件里候选是连着的，单份便于 A/B）
        $candOut = ""
        if ($KeepCandidates) {
            $candDir = Join-Path $OutFull "候选"
            if (-not (Test-Path $candDir)) { New-Item -ItemType Directory -Path $candDir | Out-Null }
            $candOut = Join-Path $candDir ("{0}-{1:D2}-{2}.mp3" -f $slotName, $idx, $pick.Voice)
            Copy-Item $norm $candOut -Force
        }

        [void]$keptFiles.Add($norm)

        [void]$rows.Add([pscustomobject][ordered]@{
            "槽位"     = $slotName
            "角色"     = $role
            "语言"     = $lang
            "候选"     = $idx
            "音色ID"   = $pick.Voice
            "语速"     = $candRate
            "变调"     = $pitch
            "时长(秒)" = ("{0:N2}" -f $secs)
            "说明"     = $pick.Desc
            "试听台词" = $text
            "候选文件" = $candOut
            "连播文件" = (Join-Path $OutFull ("{0}.mp3" -f $slotName))
        })
        Write-Host ("    {0}. {1,-46} pitch={2}  {3:N2}s  {4}" -f $idx, $pick.Voice, $pitch, $secs, $pick.Desc)
        Start-Sleep -Milliseconds 400   # 候选之间留间隔，避免服务端瞬时限流
    }

    # 连播清单：只串**合成成功**的候选（丢掉的候选不占位置，也不留多余的静音间隔）。
    for ($k = 0; $k -lt $keptFiles.Count; $k++) {
        [void]$entries.Add(("file '{0}'" -f ($keptFiles[$k] -replace '\\', '/')))
        if ($k -lt $keptFiles.Count - 1) { [void]$entries.Add(("file '{0}'" -f ($silence -replace '\\', '/'))) }
    }
    if ($keptFiles.Count -eq 0) {
        Write-Host ("    [跳过] {0} 一个候选都没合成成功，不产出连播文件" -f $slotName)
        continue
    }

    $listFile = Join-Path $TMP ("list-{0}.txt" -f $slotName)
    [System.IO.File]::WriteAllLines($listFile, $entries, (New-Object System.Text.UTF8Encoding($false)))
    $slotOut = Join-Path $OutFull ("{0}.mp3" -f $slotName)
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    & ffmpeg -y -v error -f concat -safe 0 -i $listFile -c copy $slotOut 2>&1 | Out-Null
    $concatCode = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($concatCode -ne 0) { throw ("拼接失败：{0}" -f $slotName) }
    Write-Host ("    -> {0}" -f $slotOut)
}

$rows | Export-Csv -Path (Join-Path $OutFull "候选对照.csv") -NoTypeInformation -Encoding UTF8

# 下面两块只在第 6/7/8 轮（新角色 / 补选）跑：第 4/5 轮的候选表**故意**放"与现役撞音色"的候选供对比，
# 加这两项会让老轮次重跑失败、产物也变样，所以严格按轮次隔离。
if ($Round -eq 6 -or $Round -eq 7 -or $Round -eq 8 -or $Round -eq 9 -or $Round -eq 10 -or $Round -eq 11) {
    # 清单.csv：照着听用的瘦表（槽位 / 候选音色 / 特征 / 文件路径）
    $清单 = foreach ($r in $rows) {
        [pscustomobject][ordered]@{
            "槽位"     = $r.槽位
            "角色"     = $r.角色
            "语言"     = $r.语言
            "候选"     = $r.候选
            "候选音色" = $r.音色ID
            "特征"     = $r.说明
            "语速"     = $r.语速
            "变调"     = $r.变调
            "时长秒"   = $r.'时长(秒)'
            "试听台词" = $r.试听台词
            "候选文件" = $r.候选文件
            "连播文件" = $r.连播文件
        }
    }
    $清单 | Export-Csv -Path (Join-Path $OutFull "清单.csv") -NoTypeInformation -Encoding UTF8

    # ---- 撞音色核对：本轮候选 vs 现役 voices.json（新角色不许与现有角色共用一把嗓子）----
    # 产物 _撞音色核对.txt 是"没撞"的证据；真有撞的，直接把本次运行判失败，免得用户挑到。
    $usedNow = [ordered]@{}
    $slotTotal = 0
    foreach ($rn in $voices.PSObject.Properties.Name) {
        if ($rn -like "_*") { continue }
        foreach ($lg in $voices.$rn.PSObject.Properties.Name) {
            $slotTotal++
            $uv = [string]$voices.$rn.$lg.volc_voice
            if (-not $usedNow.Contains($uv)) { $usedNow[$uv] = New-Object System.Collections.ArrayList }
            [void]$usedNow[$uv].Add(("{0}-{1}" -f $rn, $lg))
        }
    }
    $clip = New-Object System.Collections.ArrayList
    [void]$clip.Add(("撞音色核对：本轮 {0} 个候选 vs voices.json 里的**全部**条目（{1} 个条目 / {2} 槽 / {3} 个不同音色）" -f $rows.Count, @($voices.PSObject.Properties.Name | Where-Object { $_ -notlike "_*" }).Count, $slotTotal, $usedNow.Count))
    if ($Round -eq 6) {
        [void]$clip.Add("说明：条目里含 15 套定稿 + rNN 修订快照 + 新角色占位（gnome_*/mouse_*/kangaroo_*，")
        [void]$clip.Add("      _todo 标注为「占位音色，等音色试听定稿后替换」）。本表对**全部**条目做严格比对：")
        [void]$clip.Add("      只要有 1 个候选撞上任何条目用过的音色，本次运行直接判失败。")
    } elseif ($Round -eq 7) {
        [void]$clip.Add("说明：条目里含 15 套定稿 + rNN 修订快照 + gnome/mouse/kangaroo/elf_elder 系。本表的候选")
        [void]$clip.Add("      全部来自「空闲池」（现役 45 套没用过的已授权音色），对**全部**条目做严格比对：")
        [void]$clip.Add("      只要有 1 个候选撞上任何条目用过的音色，本次运行直接判失败。")
    } elseif ($Round -eq 8) {
        [void]$clip.Add("说明：第 8 轮是**补选**（只补第 7 轮的 5 个槽；其余 10 槽已定稿）。候选里既有空闲池的")
        [void]$clip.Add("      新嗓子，也有和别的槽位同源的嗓子（同一角色的三语同源是设计，跨角色复用看最后一列）")
        [void]$clip.Add("      与标「池外未登记」的 2 条。仍对**全部**条目做严格比对：只要有 1 个候选撞上任何")
        [void]$clip.Add("      条目用过的音色，本次运行直接判失败（最后一列会标出是哪个槽位占着）。")
    } elseif ($Round -eq 10) {
        [void]$clip.Add("说明：第 10 轮是**单角色换声**（只重选 bear_r33 的 en / es：皇家卫兵改小男孩音色）。候选全部取自")
        [void]$clip.Add("      **空闲池**（yangguangjieshuonan / knightley / evil-guy-oxley / fernando-martinez + ICL 5 把 +")
        [void]$clip.Add("      西语原生 bv166dialogue），所以本表应当 0 撞；有撞 = 我选错了池子，请拦下。")
    } elseif ($Round -eq 11) {
        [void]$clip.Add("说明：第 11 轮是**单角色三语换声**（bear_r33 的 zh / en / es 改「憨憨笨笨」）。候选全部取自")
        [void]$clip.Add("      **空闲池**（现役 54 把没用过的嗓子：zh 男声 5 把 + saturn 1 把、en 4 把 + ICL 2 把、")
        [void]$clip.Add("      西语原生男声 mx_male_marcelo + 英文嗓子念西语 4 把），所以本表应当 0 撞；有撞 = 我选错了池子，请拦下。")
    } else {
        [void]$clip.Add("说明：第 9 轮是**第二次补选**（只补 skeleton_r32 的中文/英文 2 个槽；第 8 轮另外 3 槽已定稿）。")
        [void]$clip.Add("      这一轮候选来自火山 2.0 的 ICL 角色音色库（ICL_uranus_*_tob，第一次启用）与 uranus")
        [void]$clip.Add("      常规池里没试过的嗓子；en 槽含 es 定稿同嗓（en_male_diyuwenrounan）的英文原声做三语同源")
        [void]$clip.Add("      对照。仍对**全部**条目做严格比对：只要有 1 个候选撞上任何现役条目用过的音色，")
        [void]$clip.Add("      本次运行直接判失败（最后一列会标出是哪个槽位占着）。")
    }
    [void]$clip.Add("")
    [void]$clip.Add("槽位,候选,音色ID,是否已被现有条目使用,现有占用它的槽位")
    $hit = 0
    foreach ($r in $rows) {
        $isUsed = "否"; $occ = ""
        if ($usedNow.Contains([string]$r.音色ID)) { $isUsed = "是"; $occ = ($usedNow[[string]$r.音色ID] -join " "); $hit++ }
        [void]$clip.Add(("{0},{1},{2},{3},{4}" -f $r.槽位, $r.候选, $r.音色ID, $isUsed, $occ))
    }
    [void]$clip.Add("")
    [void]$clip.Add(("结论：{0} 个候选里，撞上已有音色的有 {1} 个。" -f $rows.Count, $hit))
    [System.IO.File]::WriteAllText((Join-Path $OutFull "_撞音色核对.txt"), ($clip -join "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
    if ($hit -gt 0) { throw ("有 {0} 个候选音色与现役槽位撞了，见 _撞音色核对.txt" -f $hit) }
    Write-Host ("[撞音色核对] {0} 个候选，撞已有音色的 {1} 个 -> _撞音色核对.txt" -f $rows.Count, $hit)
}

$md = New-Object System.Collections.ArrayList
[void]$md.Add("# 火山（豆包）音色候选试听包")
[void]$md.Add("")
[void]$md.Add("每个文件 = 一个槽位的候选**依次连播**（候选之间 0.7 秒静音）。")
if ($Round -eq 6 -or $Round -eq 7 -or $Round -eq 8 -or $Round -eq 9 -or $Round -eq 10 -or $Round -eq 11) {
    [void]$md.Add("候选序号（1/2/3…）对照 `清单.csv`（槽位/候选音色/特征/文件路径）或 `候选对照.csv` 的「候选」列。")
} else {
    [void]$md.Add("候选序号（1/2/3/4）对照 `候选对照.csv` 的「候选」列。")
}
if ($KeepCandidates) { [void]$md.Add("``候选\`` 文件夹里是**每个候选单独**的一份（同一音色不同变调会有多份），方便反复 A/B。") }
[void]$md.Add("")
[void]$md.Add("## 怎么听")
[void]$md.Add("")
[void]$md.Add(("1. 按 ``角色-语言.mp3`` 逐个听（共 {0} 个文件），记下每个槽位要第几个候选。" -f $total))
if ($Round -eq 7) {
    [void]$md.Add("2. 台词 = 试听表（META7，见脚本里的第 7 轮候选表）里的一句**短句** + 一句**长句**，两句连读 —— 短句听口吻，长句听气口与尾巴。")
} elseif ($Round -eq 8) {
    [void]$md.Add("2. 台词 = 试听表（META8，见脚本里的第 8 轮候选表）里的一句**短句** + 一句**长句**，两句连读 —— 短句听口吻，长句听气口与尾巴。")
} elseif ($Round -eq 9) {
    [void]$md.Add("2. 台词 = 试听表（META9，见脚本里的第 9 轮候选表）里的一句**短句** + 一句**长句**，两句连读 —— 短句听口吻，长句听气口与尾巴。")
    [void]$md.Add("   这一轮特意沿用**第 8 轮同一句话**（skeleton_r32 的中/英台词），方便和第 8 轮直接 A/B。")
} elseif ($Round -eq 11) {
    [void]$md.Add("2. 台词用的是**娃娃真实台词**（``lines.json`` 的 boot + belly_1，见试听表 META11）：开机第一句 + 摸肚子那句，")
    [void]$md.Add("   所以这一轮听到的就是换上这把嗓子后真机的两句话（前几轮用的是临时试听句）。")
} elseif ($META.Count -gt 0) {
    [void]$md.Add("2. 台词 = 该角色的一句**开机行** + 一句**代表性长句**（新角色还没有现役 lines.json，台词写在试听表里），一句话里同时听得出口吻和长句气口。")
} else {
    [void]$md.Add("2. 台词用的是**该套自己的开场白**（boot），所以听到的就是娃娃开门第一句话。")
}
if ($Round -eq 6) {
    [void]$md.Add("3. 后期链与量产同一条（loudnorm -18 + 尾音垫；变调按候选自己给的值走）。3 个新角色在 ``voice_fx.json`` 里还没有配方，所以这一轮**没有回声类效果**。")
} elseif ($Round -eq 7) {
    [void]$md.Add("3. 后期链与量产同一条（loudnorm -18 + 尾音垫；**变调按候选自己给的值走**）。5 个新款在 ``voice_fx.json`` 里还没有配方，所以这一轮**没有回声类效果**。")
} elseif ($Round -eq 8) {
    [void]$md.Add("3. 后期链与量产同一条（loudnorm -18 + 尾音垫；**变调逐候选**走 清单.csv 的「变调」列）。这 5 个槽在 ``voice_fx.json`` 里还没有配方，所以这一轮**没有回声类效果**。")
} elseif ($Round -eq 9) {
    [void]$md.Add("3. 后期链与量产同一条（loudnorm -18 + 尾音垫；**变调逐候选**走 清单.csv 的「变调」列）。skeleton_r32 在 ``voice_fx.json`` 里还没有配方，所以这一轮**没有回声类效果**。")
} elseif ($Round -eq 10) {
    [void]$md.Add("3. 后期链与量产同一条（loudnorm -18 + 尾音垫；**变调逐候选**走 清单.csv 的「变调」列，rubberband formant=shifted）。bear_r33 在 ``voice_fx.json`` 里有配方，所以这一轮**带回声类效果**——听到的≈换上这把嗓子后娃娃真机发出的声音。")
} elseif ($Round -eq 11) {
    [void]$md.Add("3. 后期链与量产同一条（loudnorm -18 + 尾音垫；**变调逐候选**走 清单.csv 的「变调」列，rubberband formant=shifted）。bear_r33 在 ``voice_fx.json`` 里有配方，所以这一轮**带回声类效果**——听到的≈换上这把嗓子后娃娃真机发出的声音。")
} else {
    [void]$md.Add("3. 后期链跟量产一致（幽灵带回声、南瓜怪带 0.68 变调），所以听到的≈换上火山后娃娃的声音。")
}
[void]$md.Add("4. 把结果一次发我（例如：santa-zh=1, bear-en=3, 幽灵-es=2 …），我据此写回 voices.json 并全量重做。")
[void]$md.Add("")
[void]$md.Add("## 先看这三条限制（避免挑到用不了的）")
[void]$md.Add("")
[void]$md.Add("1. **英文/西语没有真童声**：英文 27 个可用音色里没有童声；西语原生 11 个（2026-09-27 扩池后：8 + 3 个 bv166 系）里也没有童声；")
[void]$md.Add("   中文有（奶气萌娃 / 儿童绘本 / 佩奇）。英文和西语的童声只能靠变调做。")
[void]$md.Add("2. **这三个音色不支持云端用的双向流式**，已从候选表剔除：")
[void]$md.Add("   mx_male_felipe / en_male_josh_coery / en_male_bill_jones_corey。")
if ($Round -eq 6) {
    [void]$md.Add("3. **语速是初值**：地精 -6 / 小鼠 +8 / 袋鼠 +6（写在试听表的 META6 里，火山的语速标度与 edge 不同），")
} elseif ($Round -eq 7) {
    [void]$md.Add("3. **语速逐候选写在候选表里**（``清单.csv`` 的「语速」列，火山的语速标度与 edge 不同）：本轮每个候选的语速")
    [void]$md.Add("   是按造型给的初值（小鬼快 +6~+8 / 绅士慢 -4~-6 / 卫兵更慢 -6~-10 / 厨师更快 +8~+10 / 扫把最慢 -8~-10），")
} elseif ($Round -eq 8) {
    [void]$md.Add("3. **语速逐候选写在候选表里**（``清单.csv`` 的「语速」列，火山的语速标度与 edge 不同）：这一轮是补选，语速按刀口走")
    [void]$md.Add("   （r32 升调做轻佻 +4~+8 / r34-es 活泼 +10~+12 / r35-zh 温柔成熟 -6~-8），")
} elseif ($Round -eq 9) {
    [void]$md.Add("3. **语速逐候选写在候选表里**（``清单.csv`` 的「语速」列，火山的语速标度与 edge 不同）：这一轮是第二次补选，")
    [void]$md.Add("   语速都压在 **0~+6**（不慢不快、略轻佻）、变调 1.00~1.06（轻提，不夸张）——")
} elseif ($Round -eq 11) {
    [void]$md.Add("3. **语速逐候选写在候选表里**（``清单.csv`` 的「语速」列，火山的语速标度与 edge 不同）：这一轮是换声，")
    [void]$md.Add("   语速整体**放慢到 -4~-8**（慢 = 憨），变调压在 0.94~1.02（不升调、也不压到沉闷）——")
} else {
    [void]$md.Add("3. **语速是初值**：火山的语速标度与 edge 不同，这里用的还是 voices.json 的百分比，")
}
[void]$md.Add("   Step C 会逐档试听对齐（只影响快慢，不影响音色）。")
[void]$md.Add("")
if ($Round -eq 6) {
    [void]$md.Add("## 这一轮怎么听（3 个新角色 · 9 槽）")
    [void]$md.Add("")
    [void]$md.Add("每个槽位先按四个维度各打个印象分，最后再挑整体最顺的那条：")
    [void]$md.Add("")
    [void]$md.Add("| 维度 | 听什么 | 这一轮的刻度 |")
    [void]$md.Add("|---|---|---|")
    [void]$md.Add("| 年龄感 | 听起来像几岁 | 地精要「老」、小鼠要「小」、袋鼠要「少年」 |")
    [void]$md.Add("| 性别 | 男 / 女 | 小鼠、袋鼠**先定男女**，再挑具体音色 |")
    [void]$md.Add("| 沙哑度 | 干净 ↔ 沙 | 地精要一点点沙，但不能像讲鬼故事 |")
    [void]$md.Add("| 语速/弹性 | 快慢、句尾弹不弹 | 语速是初值（地精 -6 / 小鼠 +8 / 袋鼠 +6），定稿后还能整体调 |")
    [void]$md.Add("")
    [void]$md.Add("### 每槽我的推荐（★ = 候选表里带星的那条。**推荐 ≠ 定稿，等你拍**）")
    [void]$md.Add("")
    foreach ($slotName in $slotNames) {
        $hint = ""
        if ($META.Contains($slotName) -and $META[$slotName].Hint) { $hint = $META[$slotName].Hint }
        [void]$md.Add(("- **{0}**：{1}" -f $slotName, $hint))
        foreach ($r in @($rows | Where-Object { $_.槽位 -eq $slotName -and "$($_.说明)" -like "★*" })) {
            [void]$md.Add(("  - 候选 {0}. ``{1}`` —— {2}" -f $r.候选, $r.音色ID, ("$($r.说明)" -replace "^★推荐：", "")))
        }
    }
    [void]$md.Add("")
    [void]$md.Add("### 挑之前先看这两条")
    [void]$md.Add("")
    [void]$md.Add("1. **本轮候选全部避开了 voices.json 里已被占用的 34 个音色**（含 15 套定稿、rNN 修订快照、以及 gnome_*/mouse_*/kangaroo_* 那些「占位音色」）；逐个候选的核对表在 ``_撞音色核对.txt``，脚本跑完会自动比对，撞上就判失败。")
    [void]$md.Add("2. **同一把嗓子被两个新角色共用的地方**：gnome-es 与 kangaroo-es 都有 ``mx_male_marcelo``（西语空闲的原生男声只有这一个）、mouse-en 与 kangaroo-en 都有 ``jane``/``adam``。")
    [void]$md.Add("   同一个角色的三种语言共用一把嗓子**没问题**（反而连贯）；**不同角色之间**请避开这两处。")
    [void]$md.Add("")
    [void]$md.Add("## 每个槽位的试听台词")
    [void]$md.Add("")
    foreach ($slotName in $slotNames) {
        $t0 = ($rows | Where-Object { $_.槽位 -eq $slotName } | Select-Object -First 1).试听台词
        [void]$md.Add(("- ``{0}``：{1}" -f $slotName, $t0))
    }
    [void]$md.Add("")
}

if ($Round -eq 7) {
    [void]$md.Add("## 这一轮怎么听（5 个新款 · 15 槽）")
    [void]$md.Add("")
    [void]$md.Add("每个槽位一条 mp3（里面是 2~6 个候选依次连播），先按四个维度各打个印象分，再挑整体最顺的那条：")
    [void]$md.Add("")
    [void]$md.Add("| 维度 | 听什么 | 这一轮的刻度 |")
    [void]$md.Add("|---|---|---|")
    [void]$md.Add("| 年龄感 | 听起来像几岁 | r31 小鬼最小、r34 厨师年轻、r35 扫把最老 |")
    [void]$md.Add("| 性别 | 男 / 女 | r31/r32/r33 全男、r34 男女都在候选里、r35 全女 |")
    [void]$md.Add("| 尖 / 厚 | 尖滑 ↔ 浑厚 | r31 要尖、r32 要磁性、r33 要浑厚 |")
    [void]$md.Add("| 语速 / 弹性 | 快慢、句尾弹不弹 | 语速逐候选写在表里，定稿后还能整体调 |")
    [void]$md.Add("")
    [void]$md.Add("### 每槽的听音重点")
    [void]$md.Add("")
    foreach ($slotName in $slotNames) {
        $hint = ""
        if ($META.Contains($slotName) -and $META[$slotName].Hint) { $hint = $META[$slotName].Hint }
        [void]$md.Add(("- **{0}**：{1}" -f $slotName, $hint))
    }
    [void]$md.Add("")
    [void]$md.Add("### 挑之前先看这三条")
    [void]$md.Add("")
    [void]$md.Add("1. **本轮候选全部来自「空闲池」**：现役 45 套没用过的已授权音色（zh 23 / en 11 / es 3）；逐个候选的核对表在 ``_撞音色核对.txt``（撞上任何现役条目就整轮判失败）。")
    [void]$md.Add("2. **同一把嗓子会在多处复用**：空闲池里西语原生只剩 marcelo / bv166dialogue / bv166narrator，所以 r32-es / r33-es 都有 marcelo、r34-es / r35-es 都有 bv166。同一个角色的三语同源是设计；**不同角色之间**请听一下会不会太像同一人。")
    [void]$md.Add("3. 标「池外」的 5 个候选（鲁班七号 / 熊二 / 磁性解说男 / 擎苍 / 庄周）不在探测池里（未登记）：**合成失败就自动丢弃**，丢弃清单跑完打在控制台。")
    [void]$md.Add("")
    [void]$md.Add("## 每个槽位的试听台词")
    [void]$md.Add("")
    foreach ($slotName in $slotNames) {
        $t0 = ($rows | Where-Object { $_.槽位 -eq $slotName } | Select-Object -First 1).试听台词
        [void]$md.Add(("- ``{0}``：{1}" -f $slotName, $t0))
    }
    [void]$md.Add("")
}

if ($Round -eq 8) {
    [void]$md.Add("## 这一轮怎么听（第 8 轮补选 · 5 槽）")
    [void]$md.Add("")
    [void]$md.Add("第 7 轮的 15 槽里 10 槽已定稿（``音色试听11_新角色5款15槽_20261005\定稿_第7轮选择.csv``）；这一轮只补")
    [void]$md.Add("**不合口味**的那 5 槽。每个槽位一条 mp3（里面是 5~6 个候选依次连播），先听整体，再回 ``候选\`` 单条 A/B：")
    [void]$md.Add("")
    [void]$md.Add("| 槽位 | 上一轮为什么不选 | 这一轮的方向 |")
    [void]$md.Add("|---|---|---|")
    [void]$md.Add("| skeleton_r32-zh | 5 条全不合格（太端庄） | 更**阴柔、怪异、渣男**（轻佻、洒脱） |")
    [void]$md.Add("| skeleton_r32-en | 勉强可用（末位 tim -4/0.95 保底） | 仍要更阴柔怪异 —— 这一轮改走**升调** |")
    [void]$md.Add("| skeleton_r32-es | 全不行（太低沉、太刻板） | **活、花花公子、轻佻** |")
    [void]$md.Add("| dachshund_r34-es | 全不行 | 照已定稿的 zh/en 找**活泼男声** |")
    [void]$md.Add("| broom_r35-zh | 全不行 | 照已定稿的 en/es 找**温柔成熟女声**（别太老、别飘） |")
    [void]$md.Add("")
    [void]$md.Add("### 每槽的听音重点")
    [void]$md.Add("")
    foreach ($slotName in $slotNames) {
        $hint = ""
        if ($META.Contains($slotName) -and $META[$slotName].Hint) { $hint = $META[$slotName].Hint }
        [void]$md.Add(("- **{0}**：{1}" -f $slotName, $hint))
    }
    [void]$md.Add("")
    [void]$md.Add("### 挑之前先看这三条")
    [void]$md.Add("")
    [void]$md.Add("1. **这 5 个槽还没进 voices.json**（第 7 轮的 skeleton_r32 / dachshund_r34 / broom_r35 还是试听态），所以本轮候选里")
    [void]$md.Add("   没有「自己撞自己」；逐个候选的核对表在 ``_撞音色核对.txt``（撞上现役任何条目就整轮判失败）。")
    [void]$md.Add("2. **音色复用是这轮刻意的**：r32-es 与 dachshund_r34-es 都有 ``mx_male_marcelo``（空闲池里唯一的原生西语男声）、")
    [void]$md.Add("   r32-en 与 r32-es 共用 michael / 解说男 / 儒雅温和 / tim（同一角色的三语同源=设计，连贯）；")
    [void]$md.Add("   跨角色之间若有重复，核对表的最后一列会标出是哪个槽位占着，定稿时留意。")
    [void]$md.Add("3. 标「池外」的 2 个候选（四郎 / 庄周）不在探测池里（未登记）：**合成失败就自动丢弃**，丢弃清单跑完打在控制台。")
    [void]$md.Add("")
    [void]$md.Add("## 每个槽位的试听台词")
    [void]$md.Add("")
    foreach ($slotName in $slotNames) {
        $t0 = ($rows | Where-Object { $_.槽位 -eq $slotName } | Select-Object -First 1).试听台词
        [void]$md.Add(("- ``{0}``：{1}" -f $slotName, $t0))
    }
    [void]$md.Add("")
}

if ($Round -eq 9) {
    [void]$md.Add("## 这一轮怎么听（第 9 轮补选 · 2 槽：skeleton_r32 的中文 / 英文）")
    [void]$md.Add("")
    [void]$md.Add("第 7/8 轮 15 槽里 13 槽已定稿（**全部记录在**")
    [void]$md.Add("``音色试听11_新角色5款15槽_20261005\定稿_第7-8轮选择.csv``，含第 8 轮那 3 条）。这一轮只补 **skeleton_r32 的 zh / en** ——")
    [void]$md.Add("你在第 8 轮听过 skeleton_r32-es 之后说「**就是这个味**」，那把是 ``en_male_diyuwenrounan``（低语温柔男）")
    [void]$md.Add("念西语 +4/1.05：**儒雅、阴柔、轻佻，不低沉**。这一轮的中/英候选全部照这个味道找。")
    [void]$md.Add("")
    [void]$md.Add("| 槽位 | 听什么 |")
    [void]$md.Add("|---|---|")
    [void]$md.Add("| skeleton_r32-zh | 儒雅 + 阴柔 + 轻佻：ICL 角色音色（儒雅公子 / 枕边低语 / 清逸苏感 / 翩翩公子 / 腹黑公子）第一次启用；枕边低语气声最重、最贴「低语温柔」那个味 |")
    [void]$md.Add("| skeleton_r32-en | 同一路味道的英文嗓子：Alastor 是英式广播腔（华丽、挑逗、疯批感最足）；第 7 条是 es 定稿**同一把嗓子**的英文原声（三语同源选项） |")
    [void]$md.Add("")
    [void]$md.Add("### 每槽的听音重点")
    [void]$md.Add("")
    foreach ($slotName in $slotNames) {
        $hint = ""
        if ($META.Contains($slotName) -and $META[$slotName].Hint) { $hint = $META[$slotName].Hint }
        [void]$md.Add(("- **{0}**：{1}" -f $slotName, $hint))
    }
    [void]$md.Add("")
    [void]$md.Add("### 挑之前先看这三条")
    [void]$md.Add("")
    [void]$md.Add("1. **这 2 个槽还没进 voices.json**（第 7 轮的 skeleton_r32 中/英还是试听态），本轮候选里没有「自己撞自己」；")
    [void]$md.Add("   逐个候选的核对表在 ``_撞音色核对.txt``（撞上现役任何条目就整轮判失败）。")
    [void]$md.Add("2. **这批 ICL 角色音色是本项目第一次用**（ICL_uranus_*_tob，官方角色音色库）。定稿前已逐条点名验证过：")
    [void]$md.Add("   ① 能出声（用假 ID 做过对照 —— 服务端不会把陌生 ID 静默替换成别的嗓子）；② 云端用的**双向流式腿也能出声**。")
    [void]$md.Add("3. **en 第 7 条是 es 定稿同嗓**（en_male_diyuwenrounan）：选它 = 三语同源（同一个角色的中英西是同一把嗓子，最连贯）；")
    [void]$md.Add("   不选也行 —— 中/英各自挑更贴的嗓子也合理，只是三个语种听感会略有差异。")
    [void]$md.Add("")
    [void]$md.Add("## 每个槽位的试听台词")
    [void]$md.Add("")
    foreach ($slotName in $slotNames) {
        $t0 = ($rows | Where-Object { $_.槽位 -eq $slotName } | Select-Object -First 1).试听台词
        [void]$md.Add(("- ``{0}``：{1}" -f $slotName, $t0))
    }
    [void]$md.Add("")
}

if ($Round -eq 10) {
    [void]$md.Add("## 这一轮怎么听（第 10 轮换声 · 单角色两语：bear_r33 的 en / es 改小男孩）")
    [void]$md.Add("")
    [void]$md.Add("你要的是**小男孩音色**，英文和西语都要。先说清一件事：**已授权的英文池和西语池里都没有真童声**")
    [void]$md.Add("（脚本自己的限制条款：中文有奶气萌娃/儿童绘本/佩奇，英西没有）。所以英西的小男孩只能**用变调做**——")
    [void]$md.Add("把年轻的英文男声升调（pitch 1.10~1.22 + formant=shifted），第 7 轮验证过 1.12~1.15 能出「小鬼感」。")
    [void]$md.Add("")
    [void]$md.Add("现役：en = ``en_male_michael`` **-6 / 0.96**，es = ``en_male_marcus`` **-6 / 0.94**（都低沉老成）——")
    [void]$md.Add("这一轮 17 条候选全部**升调 + 加速**，台词与第 7 轮**逐字相同**，可以直接和现役对比听。")
    [void]$md.Add("")
    [void]$md.Add("| 候选 | 语种 | 音色 | 配方 | 听什么 |")
    [void]$md.Add("|---|---|---|---|---|")
    [void]$md.Add("| 1 | en | 阳光少年 | +6 / 1.10 | 底子最亮的年轻男声，中度升调（推荐先听） |")
    [void]$md.Add("| 2 | en | 阳光少年 | +8 / 1.16 | 同一把嗓子顶到最童——听会不会太尖 |")
    [void]$md.Add("| 3 | en | knightley | +6 / 1.12 | 英式端庄升调，卫兵口吻保留最多 |")
    [void]$md.Add("| 4 | en | evil-guy-oxley | +4 / 1.14 | 反派嗓升调，最像小捣蛋鬼 |")
    [void]$md.Add("| 5-9 | en | ICL Noah/Xavier/Zayne/Michael/Alastor | +6 / 1.10~1.12 | 火山 2.0 角色音色库升调 |")
    [void]$md.Add("| 1 | es | 阳光少年 | +6 / 1.10 | 与 en 第 1 条同嗓（选它 = 英西同源） |")
    [void]$md.Add("| 2 | es | 阳光少年 | +8 / 1.16 | 同嗓子最童 |")
    [void]$md.Add("| 3-4 | es | fernando-martinez（拉丁底子） | +6/1.12 · +8/1.16 | 西语母语感最自然的一条 |")
    [void]$md.Add("| 5-6 | es | knightley / evil-guy-oxley | +6/1.12 · +4/1.14 | 英式、捣蛋鬼 |")
    [void]$md.Add("| 7 | es | ICL Noah | +6 / 1.12 | 角色音色念西语 |")
    [void]$md.Add("| 8 | es | mx_female_bv166dialogue（西语原生） | +8 / 1.22 | 大幅升调的小小孩对照（原生念西语最顺） |")
    [void]$md.Add("")
    [void]$md.Add("### 挑的时候先看这三条")
    [void]$md.Add("")
    [void]$md.Add("1. **英西都没有真童声**：候选全是「年轻底子+升调」。如果听下来都觉得像鸭子叫，那不是候选没挑好，")
    [void]$md.Add("   而是变调路线的上限——告诉我，我们再谈换路线（换供应商 / 加授权童声）。")
    [void]$md.Add("2. 候选**全部来自空闲池**（现役 54 把没用过的），所以不撞任何现有角色；逐个候选的核对表在 ``_撞音色核对.txt``。")
    [void]$md.Add("3. 定稿只改 ``voices.json`` 里 bear_r33 的 en / es 两行的 ``volc_voice``/``speech_rate``/``pitch`` + 重打这两个包；")
    [void]$md.Add("   中文不动（现役 qingcang）。")
    [void]$md.Add("")
    [void]$md.Add("## 每个槽位的试听台词")
    [void]$md.Add("")
    foreach ($slotName in $slotNames) {
        $t0 = ($rows | Where-Object { $_.槽位 -eq $slotName } | Select-Object -First 1).试听台词
        [void]$md.Add(("- ``{0}``：{1}" -f $slotName, $t0))
    }
    [void]$md.Add("")
}
if ($Round -eq 11) {
    [void]$md.Add("## 这一轮怎么听（第 11 轮换声 · 单角色三语：bear_r33 改「憨憨笨笨」）")
    [void]$md.Add("")
    [void]$md.Add("现役三语都偏**低沉老成**：zh = ``zh_male_qingcang`` **-10 / 0.92**、en = ``en_male_michael`` **-6 / 0.96**、")
    [void]$md.Add("es = ``en_male_marcus`` **-6 / 0.94**（西语用英文嗓子念）。你要的是**憨憨笨笨**，不是更深——")
    [void]$md.Add("所以这一轮**一个都不升调**：憨靠「慢 + 暖底子」，语速放慢到 -4~-8、变调压在 0.94~1.02。")
    [void]$md.Add("")
    [void]$md.Add("台词换成**娃娃的真实台词**（``lines.json`` 的 boot + belly_1）：开机第一句 + 摸肚子那句，")
    [void]$md.Add("听到的就是装上这把嗓子后真机的声音（bear_r33 在 ``voice_fx.json`` 里有配方，回声类效果照旧带上）。")
    [void]$md.Add("")
    [void]$md.Add("| 候选 | 语种 | 音色 | 配方 | 听什么 |")
    [void]$md.Add("|---|---|---|---|---|")
    [void]$md.Add("| 1 | zh | 阳光青年 | -6 / 0.98 | 底子最暖，憨厚不闷（推荐先听） |")
    [void]$md.Add("| 2-3 | zh | 大义 / M191 | -8 / 0.96 · -8 / 0.94 | 越往下越沉：听第 3 条会不会又回到「老成」 |")
    [void]$md.Add("| 4 | zh | 儒雅亦辰 | -6 / 1.00 | 憨而不呆，口齿最清楚 |")
    [void]$md.Add("| 5 | zh | 孙悟空 | -4 / 1.02 | 最跳的一条：憨态可掬 |")
    [void]$md.Add("| 6 | zh | 天财童卓（saturn 系） | -6 / 1.00 | 另一条产线的底子 |")
    [void]$md.Add("| 1 | en | knightley | -6 / 0.96 | 英式端庄 = 一本正经的憨卫兵（推荐先听） |")
    [void]$md.Add("| 2 | en | 阳光少年 | -6 / 0.98 | 年轻暖底子 |")
    [void]$md.Add("| 3 | en | fernando-martinez | -8 / 0.94 | 憨厚感最强 |")
    [void]$md.Add("| 4 | en | evil-guy-oxley | -4 / 1.02 | 呆萌捣蛋，最不正经 |")
    [void]$md.Add("| 5-6 | en | ICL Noah / ICL Michael | -6 / 0.96 | 角色音色库；第 6 条直接 A/B 现役 michael |")
    [void]$md.Add("| 1-2 | es | **mx_male_marcelo（西语原生）** | -6 / 0.98 · -8 / 0.92 | 首次启用的空闲原生男声，念西语最顺（推荐先听） |")
    [void]$md.Add("| 3-5 | es | fernando / knightley / 阳光少年 | -8 / 0.94 · -6 / 0.96 · -6 / 0.98 | 英文嗓子念西语；与 en 的 3/1/2 条**同嗓** ⇒ 选它们 = 三语同源 |")
    [void]$md.Add("| 6 | es | ICL Noah | -6 / 0.96 | 角色音色念西语 |")
    [void]$md.Add("")
    [void]$md.Add("### 挑的时候先看这三条")
    [void]$md.Add("")
    [void]$md.Add("1. **憨 ≠ 低沉**：候选里 1~3（zh）/ 1~3（en）是「厚一点、慢一点」，4~5（zh）/ 4（en）是「跳一点」。")
    [void]$md.Add("   如果听下来觉得「都不憨，只是变慢了」，告诉我，我们就往语气词 / 台词写法那边想办法（台词也可以为憨改）。")
    [void]$md.Add("2. 候选**全部来自空闲池**（现役 54 把没用过的），不撞任何现有角色；逐个候选的核对表在 ``_撞音色核对.txt``。")
    [void]$md.Add("3. 定稿只改 ``voices.json`` 里 bear_r33 的三行 ``volc_voice``/``speech_rate``/``pitch`` + 重打这 3 个包；")
    [void]$md.Add("   想要「三语同源」就挑 en/es 里成对的那几条（en 1↔es 4、en 2↔es 5、en 3↔es 3）。")
    [void]$md.Add("")
    [void]$md.Add("## 每个槽位的试听台词")
    [void]$md.Add("")
    foreach ($slotName in $slotNames) {
        $t0 = ($rows | Where-Object { $_.槽位 -eq $slotName } | Select-Object -First 1).试听台词
        [void]$md.Add(("- ``{0}``：{1}" -f $slotName, $t0))
    }
    [void]$md.Add("")
}

[void]$md.Add("## 其他")
[void]$md.Add("")
[void]$md.Add("- 候选来自 ``C:\AITOY\火山探测_20260926\``（74 个已授权音色）与 ``火山探测_20260927\``（西语扩池：3 个新原生音色 + 中英音色念西语的交叉结果）。")
if ($Round -eq 7) {
    [void]$md.Add("- 本轮候选取自**空闲池** = 上述探测结果**减去** voices.json 已用的音色（zh 23 / en 11 / es 3），所以 5 个新款与现役 45 套不共用嗓子；")
    [void]$md.Add("  标「池外」的 5 个音色不在探测池里（未登记，控制台目录里也没有），只作尝试 —— 合成失败就丢弃。")
} elseif ($Round -eq 8) {
    [void]$md.Add("- 本轮是**补选**：只有 5 个槽（第 7 轮的 skeleton_r32 三语 / dachshund_r34-es / broom_r35-zh），候选里既有空闲池的")
    [void]$md.Add("  新嗓子，也有与别的槽位同源的嗓子（同一角色的三语同源 = 设计）；标「池外」的 2 个（四郎 / 庄周）未登记，合成失败就丢弃。")
    [void]$md.Add("- 定稿时请对照上一轮的选择：``音色试听11_新角色5款15槽_20261005\定稿_第7轮选择.csv``（其中 10 槽已定）。")
} elseif ($Round -eq 9) {
    [void]$md.Add("- 本轮是**第二次补选**：只有 2 个槽（skeleton_r32 的 zh / en）。候选的一半来自火山 2.0 的 **ICL 角色音色库**")
    [void]$md.Add("  （第一次启用：儒雅公子 / 枕边低语 / 清逸苏感 / 翩翩公子 / 腹黑公子 / Alastor / Ethan / Michael / Noah / Xavier / Zayne），")
    [void]$md.Add("  另一半是 uranus 常规池（儒雅青年 / 温柔小哥）与 es 定稿同嗓的英文原声；标「新音色」的候选若合成失败就丢弃。")
    [void]$md.Add("- 定稿时请对照前两轮的选择：``音色试听11_..._20261005\定稿_第7轮选择.csv`` 与 ``音色试听12_第8轮补选_20261005``（13 槽已定）。")
}
if ($Round -eq 11) {
    [void]$md.Add("- 本轮是**单角色三语换声**：只有 3 个槽（bear_r33 的 zh / en / es）。候选来自空闲池：")
    [void]$md.Add("  zh 男声 5 把 + saturn 系 1 把、en 4 把 + ICL 2 把、**西语原生男声 mx_male_marcelo**（本轮首次启用）")
    [void]$md.Add("  + 英文嗓子念西语 4 把。台词用娃娃真实台词（boot + belly_1），后期链与量产一致。")
}
[void]$md.Add("- 幽灵/南瓜怪的变调与回声沿用现役配方；若你觉得配了变调之后不像，可以告诉我改配方（只动 voice_fx.json，不用动逻辑）。")
[void]$md.Add("")
[void]$md.Add(("生成：`doll-voice\make-voice-audition-volc.ps1`（{0} 个槽位 / {1} 个候选）" -f $total, $rows.Count))
[System.IO.File]::WriteAllText((Join-Path $OutFull "README.md"), ($md -join "`r`n"), (New-Object System.Text.UTF8Encoding($false)))

Remove-Item $TMP -Recurse -Force

if ($Round -eq 7 -or $Round -eq 8 -or $Round -eq 9 -or $Round -eq 10 -or $Round -eq 11) {
    if ($dropped.Count -gt 0) {
        Write-Host ""
        Write-Host ("[丢弃候选] {0} 个（合成失败，已从连播与两张 CSV 里剔除）：" -f $dropped.Count)
        foreach ($d in $dropped) { Write-Host ("  - {0} 候选 {1}：{2}（{3}）" -f $d.槽位, $d.候选, $d.音色ID, $d.原因) }
    } else {
        Write-Host ""
        Write-Host "[丢弃候选] 无：本轮全部候选都合成成功"
    }
}

Write-Host ""
Write-Host ("完成：{0}" -f $OutFull)
Write-Host ("槽位 {0} 个 / 候选 {1} 个" -f $total, $rows.Count)
