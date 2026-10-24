<#
新板单板自动验收（两段式，按板内固件自动识别阶段）

  阶段一 音频  —— 顶板烧 newboard_audio_power(REV6)：
                 判定 codec I2C / ES8311 ID / GPIO6 供电 / GPIO40 功放 / 扬声器-麦克风回路拾音增益
  阶段二 PSRAM —— 顶板烧 newboard_ram_check(探针 v3)：
                 判定 Octal PSRAM 能否初始化 + 全窗口 pattern 读写能否通过
                 （这两段都必须过；只过音频的板子装正式应用仍会崩）

只读判定，不写 Flash、不改配置；除复位外不向板子发送任何命令。
用法：
  .\screen-board.ps1 -Port COM15               # 固件是哪个阶段就判哪个阶段
  .\screen-board.ps1 -All                      # 自动扫描所有 VID_303A 串口
  .\screen-board.ps1 -Port COM15 -CsvPath C:\AITOY\_tmp\新板验收台账.csv

注意：本文件必须存为 UTF-8 带 BOM。Windows PowerShell 5.1 会按 GBK 读无 BOM 的 UTF-8，
      中文注释会把后面的引号吃掉，报一堆"意外的标记"假语法错。
#>
param(
    [string]$Port,
    [switch]$All,
    [int]$CaptureSeconds = 14,
    [string]$CsvPath = "C:\AITOY\_tmp\新板验收台账.csv"
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

function Get-EspPorts {
    $devs = Get-PnpDevice -Class Ports -PresentOnly -ErrorAction SilentlyContinue |
            Where-Object { $_.InstanceId -like 'USB\VID_303A&PID_1001*' }
    $list = @()
    foreach ($d in $devs) {
        if ($d.FriendlyName -match '\((COM\d+)\)') {
            $com = $Matches[1]
            $mac = 'unknown'
            try {
                $parentId = (Get-PnpDeviceProperty -InstanceId $d.InstanceId -KeyName 'DEVPKEY_Device_Parent' -ErrorAction Stop).Data
                if ($parentId -match 'VID_303A&PID_1001\\([0-9A-Fa-f:]{17})') { $mac = $Matches[1].ToUpper() }
            } catch { }
            $list += [pscustomobject]@{ Port = $com; Mac = $mac; InstanceId = $d.InstanceId }
        }
    }
    return $list
}

function Reset-Board {
    param([string]$ComPort)

    # 复位一律交给 esptool：它走的是 USB-Serial/JTAG 的芯片级复位命令，所有板子都认。
    # 串口上拨 DTR/RTS 只对手工接了 EN/GPIO0 自动复位电路的板子有效，
    # 实测同一批顶板有的认有的不认 —— 不认的时候抓到的全是"上一轮已经在跑"的日志，
    # 会把 PASS 判成 FAIL（2026-10-18 在 77:38 上踩过）。
    $py = 'C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe'
    if (-not (Test-Path $py)) { return }
    & $py -m esptool --chip esp32s3 -p $ComPort -b 115200 --before default_reset --after hard_reset read_mac 2>&1 | Out-Null
}

function Invoke-Capture {
    param([string]$ComPort, [int]$Seconds)

    $sp = New-Object System.IO.Ports.SerialPort $ComPort,115200,'None',8,'One'
    $sp.ReadTimeout = 200
    $sb = New-Object System.Text.StringBuilder

    Reset-Board -ComPort $ComPort      # esptool 退出前刚做完 hard_reset
    Start-Sleep -Milliseconds 150

    # 复位会触发 USB 重新枚举，句柄会短暂失效；用重连循环扛过去，
    # 不能一次 open 失败就放弃（那会得到 0 字节的假阴性）。
    $deadline = (Get-Date).AddSeconds($Seconds)
    $gotLive = $false
    while ((Get-Date) -lt $deadline) {
        if (-not $sp.IsOpen) {
            try { $sp.Open(); $sp.DiscardInBuffer() } catch { Start-Sleep -Milliseconds 150; continue }
        }
        try {
            $n = $sp.BytesToRead
            if ($n -gt 0) {
                $buf = New-Object byte[] $n
                $sp.Read($buf,0,$n) | Out-Null
                [void]$sb.Append([System.Text.Encoding]::UTF8.GetString($buf))
                if ($sb.ToString() -match 'LOOPBACK' -and -not $gotLive) { $gotLive = $true }
                if ($gotLive -and $sb.ToString() -match 'LIVE_READY') { break }
            } else { Start-Sleep -Milliseconds 60 }
        } catch { try { $sp.Close() } catch {} }
    }
    try { if ($sp.IsOpen) { $sp.Close() } } catch {}
    return $sb.ToString()
}

function Test-PsramLog {
    param([string]$Log)

    # 探针固件(newboard_ram_check v4)输出判定：
    #   BEGIN → PREINIT → INIT_BEGIN → INIT_RESULT → SIZE_REPORTED_MB
    #         → STEP_1..5_BEGIN/RESULT(4KB/64KB/1MB/4MB/8MB) → VERDICT
    # 阶梯式设计的意义：崩在哪一级就是哪一段坏，不必靠猜。
    $r = [ordered]@{
        Kind     = 'psram'
        Firmware = 'psram-probe'
        Verdict  = 'FAIL'
        Detail   = ''
        Reason   = ''
    }
    $reasons = @()

    $sizeMb = $null
    if ($Log -match 'PSRAM_SIZE_REPORTED_MB=(\d+)') { $sizeMb = [int]$Matches[1] }

    $stepBytes = @{ 1 = '4KB'; 2 = '64KB'; 3 = '1MB'; 4 = '4MB'; 5 = '8MB' }
    $lastBegin = 0
    $lastDone = 0
    foreach ($m in [regex]::Matches($Log, 'PSRAM_STEP_(\d)_BEGIN')) { $lastBegin = [int]$m.Groups[1].Value }
    foreach ($m in [regex]::Matches($Log, 'PSRAM_STEP_(\d)_RESULT')) { $lastDone = [int]$m.Groups[1].Value }
    $stepText = if ($lastDone -gt 0) { "最大通过 $($stepBytes[$lastDone])" }
                elseif ($lastBegin -gt 0) { "第 $lastBegin 级($($stepBytes[$lastBegin]))就崩" }
                else { '未进入读写阶段' }

    if ($Log -match 'PSRAM_VERDICT=([A-Z0-9_]+)') {
        $raw = $Matches[1]
        $r.Detail = ("size={0}MB verdict={1} {2}" -f $sizeMb, $raw, $stepText)
        if ($raw -eq 'USABLE') { $r.Verdict = 'PASS' } else { $reasons += ("PSRAM " + $raw) }
    }
    elseif ($Log -match 'PSRAM_HEAP_BEGIN' -and $Log -notmatch 'PSRAM_HEAP_RESULT') {
        $reasons += '把外部内存接进 heap 时挂死(第一次真实读写就失败)'
        $r.Detail = ("size={0}MB verdict=crash@heap" -f $sizeMb)
    }
    elseif ($lastBegin -gt 0 -and $lastDone -lt $lastBegin) {
        $reasons += ("第 {0} 级 {1} 读写时崩了" -f $lastBegin, $stepBytes[$lastBegin])
        $r.Detail = ("size={0}MB verdict=crash@step{1}({2})" -f $sizeMb, $lastBegin, $stepBytes[$lastBegin])
    }
    elseif ($Log -match 'PSRAM_INIT_BEGIN') {
        $reasons += '初始化中途崩了(无 INIT_RESULT)'
        $r.Detail = 'verdict=crash@init'
    }
    else {
        $reasons += '没跑到探针主体(固件不是探针/没启动)'
        $r.Detail = 'verdict=no-probe'
    }

    if ($Log -match 'Dbus write to cache rejected') { $reasons += 'cache 拒绝访问(地址未映射/硬件初始化被跳过)' }
    if ($Log -match 'PSRAM ID read error: 0x([0-9a-fA-F]+)') { $reasons += ("ID 读异常 0x" + $Matches[1] + "(厂商未知)") }
    if ($Log -match 'Guru Meditation|abort\(\)|assert failed') { $reasons += '串口有 panic/assert' }
    if ($Log -match 'TG1WDT_SYS_RST') { $reasons += '看门狗复位(访问挂死)' }
    $boots = ([regex]::Matches($Log, 'ESP-ROM:esp32s3')).Count
    if ($boots -gt 1) { $reasons += ("复位 {0} 次(启动循环)" -f $boots) }

    $r.Reason = ($reasons -join '；')
    return $r
}

function Test-BoardLog {
    param([string]$Log)

    # 头号失败模式：芯片根本没跑固件，而是停在 ROM 下载模式。
    # 上电/复位时 GPIO0(BOOT strap) 被拉低就会这样：串口只打一行
    # "boot:0x23 (DOWNLOAD(USB/UART0)) / waiting for download"，之后永远静默。
    # 常见于模组手焊时 IO0 与 GND 连锡、或 BOOT 按键卡死。
    if ($Log -match 'DOWNLOAD\(USB/UART0\)' -or $Log -match 'waiting for download') {
        return [ordered]@{
            Kind     = 'boot'
            Firmware = 'none(ROM 下载模式)'
            Verdict  = 'FAIL'
            Detail   = 'verdict=stuck-in-download-mode'
            Reason   = '芯片停在 ROM 下载模式(GPIO0/BOOT 脚被拉低或按键卡住)，固件从未运行'
        }
    }
    if ($Log.Trim().Length -lt 40) {
        return [ordered]@{
            Kind     = 'boot'
            Firmware = 'none(串口无输出)'
            Verdict  = 'FAIL'
            Detail   = 'verdict=silent'
            Reason   = '复位后串口 0 字节输出(MI 口/固件/芯片未启动都可能是这个表现，需先排除复位路径)'
        }
    }

    # 阶段自动识别：板子里烧的是哪个固件就判哪个阶段
    if ($Log -match 'PSRAM_PROBE_BEGIN') { return (Test-PsramLog -Log $Log) }

    $r = [ordered]@{
        Kind       = 'audio'
        Firmware   = 'unknown'
        CodecProbe = 'FAIL'
        CodecId    = 'FAIL'
        Gpio6      = 'FAIL'
        Pa40Pin    = 'FAIL'
        PickupDb   = $null
        Reason     = ''
    }
    $reasons = @()

    if ($Log -match 'AUDIO_POWER_CHECK') { $r.Firmware = 'diag-REV6' }
    elseif ($Log -match 'app_init: Project name:\s+(\S+)') { $r.Firmware = $Matches[1] }

    if ($Log -match 'CODEC I2C address=0x18 probe=ESP_OK') { $r.CodecProbe = 'PASS' } else { $reasons += 'codec I2C 无应答' }

    $idFd = if ($Log -match 'CODEC ID reg=fd value=83') { $true } else { $false }
    $idFe = if ($Log -match 'CODEC ID reg=fe value=11') { $true } else { $false }
    $idFf = if ($Log -match 'CODEC ID reg=ff value=01') { $true } else { $false }
    if ($idFd -and $idFe -and $idFf) { $r.CodecId = 'PASS' } else { $reasons += 'ES8311 ID 不符' }

    if ($Log -match 'POWER_SAMPLE after_I2S GPIO6_high=512/512') { $r.Gpio6 = 'PASS' } else { $reasons += 'GPIO6(codec 供电) 未稳高' }

    if ($Log -match 'PA40 commanded=1[^\r\n]*input=1') { $r.Pa40Pin = 'PASS' } else { $reasons += 'GPIO40(功放使能) 拉不高' }

    if ($Log -match 'LOOPBACK quiet_ac=([\d.]+) tone_ac=([\d.]+) pickup_db=(-?[\d.]+)') {
        $r.PickupDb = [double]$Matches[3]
        if ($r.PickupDb -lt 3) { $reasons += ("拾音增量不足 {0:N2}dB" -f $r.PickupDb) }
    } else {
        $reasons += '未跑到 LOOPBACK(未出音或被提前打断)'
    }

    $r.Reason = ($reasons -join '；')
    $allPass = ($r.CodecProbe -eq 'PASS' -and $r.CodecId -eq 'PASS' -and $r.Gpio6 -eq 'PASS' -and $r.Pa40Pin -eq 'PASS' -and $null -ne $r.PickupDb -and $r.PickupDb -ge 3)
    $r | Add-Member -NotePropertyName Detail -NotePropertyValue ("codec={0} id={1} GPIO6={2} PA40={3} 拾音={4}dB" -f $r.CodecProbe, $r.CodecId, $r.Gpio6, $r.Pa40Pin, $r.PickupDb)
    $r | Add-Member -NotePropertyName Verdict -NotePropertyValue $(if ($allPass) { 'PASS' } else { 'FAIL' })
    return $r
}

# ---- main ----
$targets = @()
if ($All) {
    $targets = Get-EspPorts
    if ($targets.Count -eq 0) { Write-Host '未发现任何 VID_303A 串口，请检查板子是否插好。' -ForegroundColor Yellow; exit 1 }
} elseif ($Port) {
    $match = (Get-EspPorts | Where-Object { $_.Port -eq $Port })
    $mac = if ($match) { $match.Mac } else { 'unknown' }
    $targets = @([pscustomobject]@{ Port = $Port; Mac = $mac })
} else {
    Write-Host '用法: .\screen-board.ps1 -Port COM15   或   -All' -ForegroundColor Yellow
    exit 1
}

$results = @()
foreach ($t in $targets) {
    Write-Host ("=== 验收 {0} ({1}) ===" -f $t.Port, $t.Mac) -ForegroundColor Cyan
    $log = Invoke-Capture -ComPort $t.Port -Seconds $CaptureSeconds
    $raw = "C:\AITOY\_tmp\screen-" + ($t.Port) + "-" + (Get-Date -Format 'HHmmss') + ".log"
    Set-Content -Path $raw -Value $log -Encoding UTF8
    $v = Test-BoardLog -Log $log
    $row = [pscustomobject]@{
        时间     = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        阶段     = $v.Kind
        MAC      = $t.Mac
        COM      = $t.Port
        固件     = $v.Firmware
        明细     = $v.Detail
        结论     = $v.Verdict
        原因     = $v.Reason
        原始日志 = $raw
    }
    $results += $row
    $color = if ($v.Verdict -eq 'PASS') { 'Green' } else { 'Red' }
    Write-Host ("  [{0}] {1}  {2}  {3}" -f $v.Kind, $v.Verdict, $v.Detail, $v.Reason) -ForegroundColor $color
}

$dir = Split-Path -Parent $CsvPath
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
$results | Export-Csv -Path $CsvPath -NoTypeInformation -Encoding UTF8 -Append
Write-Host ("`n台账已追加: {0}" -f $CsvPath) -ForegroundColor Cyan
