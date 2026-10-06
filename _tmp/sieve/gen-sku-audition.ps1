# 临时包装：复用 C:\AITOY\tools\make-slot-audition.ps1 生成 30 SKU × 3 语 = 90 条连播 mp3。
# 唯一原因：原脚本第 46 行把工作目录写在 $env:TEMP，而本次任务的硬约束是
# 「绝不在 C:\AITOY 之外新建任何文件（含 %TEMP%）」——所以把 TEMP 指到 _tmp 下再调用它，
# 脚本本身一个字都不改，连播逻辑/顺序/间隔/编码参数全部沿用。
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$env:TEMP = "C:\AITOY\_tmp\sieve\temp"
$env:TMP  = $env:TEMP
New-Item -ItemType Directory -Path $env:TEMP -Force | Out-Null

# 30 个 SKU slug（源：C:\AITOY\选品-人设对照表_30套_20260928.csv）
$sku = @(
    "santa_r05","elf_r06","reindeer_r07","bear_r08","tree_r09",
    "gnome_r10","gnome_r11","elf_r12","gnome_r13","elf_elder_r14",
    "snowman_r15","gnome_r16","beard_r17","mouse_r18","kangaroo_r18",
    "beard_r19","gnome_r19","beard_r20","gnome_r20","tree_r21",
    "snowman_r22","pumpkin_r23","skeleton_r24","cookie_r25","rabbit_r26",
    "santa_r27","snowman_r28","beard_r29","hat_r29","santa_r30"
)
$only = @()
foreach ($r in $sku) { foreach ($l in @("zh","en","es")) { $only += "$r-$l" } }
Write-Host ("need {0} slots" -f $only.Count)

# 关键：90 个槽位拼成一个**逗号串**再传。数组直传会在 powershell.exe -File 这一层被拆开、
# 只有第 1 个元素绑进 -Only（其余落到 -Gap 上直接报类型错，2026-09-29 实测踩到）。
# make-slot-audition.ps1 第 52 行本来就支持 ", " 分隔的单串写法，走这条路最稳。
$onlyCsv = ($only -join ",")
if ($only.Count -ne ($onlyCsv.Split(",").Count)) { throw "槽位串拼装异常" }

& powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\make-slot-audition.ps1" `
    -Root "C:\AITOY\doll-voice" `
    -Out "C:\AITOY\筛选工程_交接\试听" `
    -Only "$onlyCsv" `
    -Force
if ($LASTEXITCODE -ne 0) { throw ("make-slot-audition.ps1 退出码 {0}" -f $LASTEXITCODE) }
Write-Host ("audition script exit = {0}" -f $LASTEXITCODE)
