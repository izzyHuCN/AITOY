<#
  auto-flash.ps1 —— 插上板子就能烧：认口 → 读 MAC → 查登记表 → 四步烧录 → 回读验证

  为什么需要它（用户 2026-10-07 第 1 条）：
    换一块板子插上来，以前要先想清楚「这块板是哪个角色、该烧哪份固件、烧完绑哪个 agent」，
    想错了就烧错（今晨 64:4c 被烧成中文固件 + 英文包，日志里 49 个 invalid command + Guru Meditation）。
    这里的规则很简单，而且只有两条：
      · 板子 MAC 在 tools\board-registry.csv 里登记过 → 自动烧它登记的那一份，全程不用你选；
      · 没登记 → 直接拒绝（exit 3），并告诉你怎么登记。绝不猜、绝不烧错。
    受保护板（台账里 protected=yes，目前是 d0:cf:13:31:64:4c 台架板）默认拒绝（exit 4），
    要显式加 -ForceUnprotected 或设 AITOY_ALLOW_PROTECTED=1 才继续。

  它自己不实现烧录，只做「识别 + 闸门 + 串起来 + 回读」——烧固件/烧包/写绑定全部复用
  tools\loadtest\prep-group.ps1（那条链已经有四步哨兵），避免出现第二套实现。

  用法：
    powershell -ExecutionPolicy Bypass -File tools\auto-flash.ps1                 # 认口 + 认板 + 烧
    powershell -ExecutionPolicy Bypass -File tools\auto-flash.ps1 -DryRun         # 只认口认板查表，不烧
    powershell -ExecutionPolicy Bypass -File tools\auto-flash.ps1 -Check          # 只核对登记表与台账是否一致
    powershell -ExecutionPolicy Bypass -File tools\auto-flash.ps1 -Port COM7      # 显式指定串口
    powershell -ExecutionPolicy Bypass -File tools\auto-flash.ps1 -Mac d0:cf:... # 不读板，按给定 MAC 查表

  退出码：0 成功 / 2 认不到串口 / 3 板子未登记 / 4 受保护板 / 5 四步没有全过 / 6 脚本异常
#>
param(
  [string]$Port = "",
  [string]$Mac = "",
  [switch]$DryRun,
  [switch]$Check,
  [switch]$ForceUnprotected
)

$ErrorActionPreference = "Stop"
try { [Console]::OutputEncoding = [Text.Encoding]::GetEncoding(936) } catch { }

$Root     = Split-Path -Parent (Split-Path -Parent $PSCommandPath)
$Registry = Join-Path $Root "tools\board-registry.csv"
$Ledger   = Join-Path $Root "测试板台账.md"
$Prep     = Join-Path $Root "tools\loadtest\prep-group.ps1"
$LogDir   = Join-Path $Root "tools\loadtest\logs"

function Norm-Mac([string]$m) {
  if (-not $m) { return "" }
  $hex = ($m -replace '[^0-9A-Fa-f]', '').ToLower()
  if ($hex.Length -ne 12) { return ($m.Trim().ToLower()) }
  return (($hex -split '(.{2})' | Where-Object { $_ }) -join ':')
}

function Get-Registry {
  if (-not (Test-Path -LiteralPath $Registry)) { throw "找不到登记表 $Registry" }
  $rows = @(Import-Csv -LiteralPath $Registry -Encoding UTF8)
  foreach ($r in $rows) { $r.mac = Norm-Mac $r.mac }
  return $rows
}

function Get-LedgerMacs {
  # 从人读台账里抽出 MAC→slug，用于 -Check 对照（台账仍是给人看的文档，不改它）
  $out = @{}
  if (-not (Test-Path -LiteralPath $Ledger)) { return $out }
  $txt = [IO.File]::ReadAllText($Ledger, [Text.Encoding]::UTF8)
  foreach ($line in ($txt -split "`r?`n")) {
    if ($line -notmatch '`(d0:cf:[0-9a-f:]{11})`') { continue }
    $mac = Norm-Mac $Matches[1]
    $slug = ""
    if ($line -match '`([a-z_0-9]+)`\s*\|\s*`ag_') { $slug = $Matches[1] }
    if (-not $slug -and $line -match '`ag_[a-z_0-9]+`') { $slug = "" }
    $out[$mac] = $slug
  }
  return $out
}

if ($Check) {
  Write-Output "=== 登记表 vs 测试板台账.md 对照 ==="
  $reg = Get-Registry
  $led = Get-LedgerMacs
  $bad = 0
  foreach ($r in $reg) {
    $slug = $led[$r.mac]
    if (-not $slug) { Write-Output ("  [缺] 登记表有 {0}（{1}），台账里找不到这一行" -f $r.mac, $r.role); $bad++; continue }
    if ($slug -ne $r.role) { Write-Output ("  [不一致] {0}：登记表={1} 台账={2}" -f $r.mac, $r.role, $slug); $bad++; continue }
    Write-Output ("  [OK] {0}  {1,-12} {2}" -f $r.mac, $r.role, $r.board_name)
  }
  foreach ($mac in $led.Keys) {
    if (-not ($reg | Where-Object { $_.mac -eq $mac })) { Write-Output ("  [缺] 台账有 {0}，登记表里没有" -f $mac); $bad++ }
  }
  if ($bad -gt 0) { Write-Output ("[FAIL] {0} 处不一致 —— 先改 tools\board-registry.csv 或 测试板台账.md" -f $bad); exit 5 }
  Write-Output ("[OK] 登记表与台账一致（{0} 块板）" -f $reg.Count)
  exit 0
}

$logLines = New-Object System.Collections.ArrayList
function Say([string]$s) { Write-Output $s; [void]$logLines.Add($s) }

try {
  # ---- [1/6] 认口 ----------------------------------------------------------
  if (-not $Port) {
    Say "[1/6] 认串口（不写 -Port 就自动认）…"
    . (Join-Path $Root "tools\find-com-port.ps1")
    $Port = Find-AitoyComPort
    if (-not $Port) {
      Say ("[FAIL] 认不到串口。" + $script:AitoyPortWhy)
      Say "      插好 USB、确认板子已上电，或显式 -Port COMx。"
      exit 2
    }
  } else {
    Say "[1/6] 串口 = $Port（显式指定）"
  }
  Say "      串口 = $Port"

  # ---- [2/6] 认板（读 MAC）------------------------------------------------
  if (-not $Mac) {
    Say "[2/6] 读板子 MAC（不写 -Mac 就当场从 USB 读，只认 VID_303A&PID_1001 复合设备的实例名）…"
    . (Join-Path $Root "tools\find-board-mac.ps1")
    $Mac = [string](Find-AitoyBoardMac)
    if (-not $Mac) { Say ("      读 MAC 失败原因：" + $script:AitoyMacWhy) }
  }
  $Mac = Norm-Mac $Mac
  if (-not $Mac -or $Mac -notmatch '^([0-9a-f]{2}:){5}[0-9a-f]{2}$') {
    Say "[FAIL] 读不到 MAC（拿到的是 '$Mac'）。深睡板先按一下复位，或显式 -Mac。"; exit 2
  }
  Say "[2/6] 板子 MAC = $Mac"

  # ---- [3/6] 查登记表 ------------------------------------------------------
  $reg = Get-Registry
  $row = $reg | Where-Object { $_.mac -eq $Mac } | Select-Object -First 1
  if (-not $row) {
    Say "[3/6] [拒绝] 这块板没有登记：$Mac"
    Say "      想烧就把这一行加进 tools\board-registry.csv："
    Say "      $Mac,<角色slug>,<zh|en|es>,<产品档tag>,ag_<角色slug>_<语言>,no,<板子名>,新板,<备注>"
    exit 3
  }
  Say ("[3/6] 登记命中：{0} / {1} / 产品档 {2} / 云端 {3} / 受保护={4}" -f $row.board_name, $row.role, $row.profile, $row.agent_code, $row.protected)

  $allowProtected = $ForceUnprotected -or ($env:AITOY_ALLOW_PROTECTED -eq "1")
  if (($row.protected -eq "yes") -and (-not $allowProtected)) {
    Say "[4/6] [拒绝] 这是受保护台架板（protected=yes）。"
    Say "      确认要在它上面重烧，就加 -ForceUnprotected，或先 set AITOY_ALLOW_PROTECTED=1。"
    exit 4
  }

  if ($DryRun) {
    Say "[4/6] -DryRun：到此为止，不烧。要真烧就去掉 -DryRun。"
    Say "      将会执行：prep-group.ps1 -Role $($row.role) -Lang $($row.lang) -Port $Port -DeviceId $Mac"
    exit 0
  }

  # ---- [5/6] 跑四步（复用唯一实现）----------------------------------------
  if (-not (Test-Path -LiteralPath $Prep)) { Say "[FAIL] 找不到 $Prep"; exit 6 }
  Say "[5/6] 开始烧：固件 → 资源包 → 云端绑定 → 实测确认（这条链约 6~10 分钟）"
  $argv = @("-Role", $row.role, "-Lang", $row.lang, "-Port", $Port, "-DeviceId", $Mac)
  $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $Prep @argv 2>&1
  $code = $LASTEXITCODE
  foreach ($l in $out) { $s = [string]$l; Write-Host $s; [void]$logLines.Add($s) }

  # ---- [6/6] 只看哨兵：四步各有各的 ASCII 判据 ----------------------------
  $all = $logLines -join "`n"
  $need = @(
    @{ name = "固件配对通过";   pat = "\[OK\]\s*固件已(?:刷|实测符合)" },
    @{ name = "资源包已写入"; pat = "\[OK\]\s*(资源包已写入|PACK_FLASHED)" },
    # 2026-10-08 修：prep-group 换过措辞，判据跟着放宽 —— 只认 [OK] + 关键字，不钉死整句。
    #   （旧写法找 "云端绑定 = ag_xxx" 与 "四步都跑完了"，而实际打的是
    #     "云端包 = ag_xxx（已回读确认）" 与 "全部完成 —— 按上面的体验卡…" ⇒ 每次全绿也报 FAIL。）
    @{ name = "云端绑定已回读"; pat = "\[OK\]\s*(云端绑定|云端包)\s*=\s*" + [regex]::Escape($row.agent_code) },
    @{ name = "四步收尾";   pat = "\[OK\]\s*(四步都跑完了|全部完成)" }
  )
  $missing = @()
  foreach ($n in $need) { if ($all -notmatch $n.pat) { $missing += $n.name } }

  if (-not (Test-Path -LiteralPath $LogDir)) { New-Item -ItemType Directory -Force -Path $LogDir | Out-Null }
  $log = Join-Path $LogDir ("auto-flash-{0}.log" -f (Get-Date -Format "yyyyMMdd-HHmmss"))
  [IO.File]::WriteAllLines($log, $logLines, (New-Object Text.UTF8Encoding($false)))

  if ($code -ne 0 -or $missing.Count -gt 0) {
    Say ("[FAIL] 四步没有全过（prep-group 退出码 {0}；缺判据：{1}）" -f $code, ($missing -join "、"))
    Say ("      完整日志：{0}" -f $log)
    exit 5
  }
  Say ("[OK] AUTO_FLASHED {0} {1}/{2}  (agent {3})" -f $Mac, $row.role, $row.lang, $row.agent_code)
  Say ("      日志：{0}" -f $log)
  exit 0
} catch {
  Write-Output ("[FAIL] 脚本异常：" + $_.Exception.Message)
  exit 6
}
