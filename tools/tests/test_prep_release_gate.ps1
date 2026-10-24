# Exercise the actual production gate without importing any hardware workflow.
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$tokens=$null; $errors=$null
$ast=[System.Management.Automation.Language.Parser]::ParseFile((Join-Path $repo 'tools\loadtest\prep-group.ps1'),[ref]$tokens,[ref]$errors)
if($errors){throw 'prep parse failed'}
$node=$ast.Find({param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Test-PrepReleaseFirmware'},$true)
. ([scriptblock]::Create($node.Extent.Text))
$fixture=Join-Path $repo '_tmp\rollout-20261009\prep-gate-fixture'
New-Item -ItemType Directory -Force (Join-Path $fixture 'config')|Out-Null
$app=Join-Path $fixture 'app.bin'
[IO.File]::WriteAllBytes($app,[byte[]](1,2,3,4))
$header=Join-Path $fixture 'config\sdkconfig.h'
[IO.File]::WriteAllText($header,"#define CONFIG_ESP_SPOT_BGM_HOLD_MS 1000`n#define CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL 7`n")
$releasePlan=[pscustomobject]@{bin=$app};$profWanted=$false
$text="local arbitration revision=3:`ntouch sensitivity: threshold=0.045 milli=45 (sens level 9)`nlatest-request`nbgm touch sensitivity: threshold=0.080"
$script:PrepWrittenAppSha=''
if(Test-PrepReleaseFirmware $text){throw 'Generic skip accepted without write proof'}
$script:PrepWrittenAppSha=(Get-FileHash -LiteralPath $app -Algorithm SHA256).Hash
if(-not (Test-PrepReleaseFirmware $text)){throw 'Verified generic hold1000 rejected'}
[IO.File]::WriteAllText($header,"#define CONFIG_ESP_SPOT_BGM_HOLD_MS 2000`n#define CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL 7`n")
if(Test-PrepReleaseFirmware $text){throw 'Wrong generic duration accepted'}
[IO.File]::WriteAllText($header,"#define CONFIG_ESP_SPOT_BGM_HOLD_MS 1000`n#define CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL 7`n")
$script:PrepWrittenAppSha='not-the-app-sha'
if(Test-PrepReleaseFirmware $text){throw 'Stale app proof accepted'}
$profWanted=$true
if(Test-PrepReleaseFirmware $text){throw 'Product missing duration accepted'}
if(-not (Test-PrepReleaseFirmware ($text+"`nbgm=hold1s"))){throw 'Product duration evidence rejected'}
Write-Output 'PASS: 6 production-gate cases; no hardware touched'
