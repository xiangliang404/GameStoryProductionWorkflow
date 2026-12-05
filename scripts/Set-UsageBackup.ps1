#Requires -Version 5.1
# Set-UsageBackup.ps1
# 情形 O：在对话中按选择或用语开启 / 关闭备份与日志系统。
# 默认未开启。用语开启只从该时点开始记录，不得编造或回填此前未记录的回合。
# 新手引导仍优先。完成新手引导不等于已同意备份。同意备份不等于已选方向。
# 本面板不是 Unity/IMA 官方插件。使用日志不替代迭代日志。
# 不能自动从 IMA 抓取思考。未回贴不得虚构思考。不得记密钥。不得把整章剧情正文抓进使用日志。
# 写出 UTF-8 BOM。不能自动上传。不调用模型。脚本不得编造关键词。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
  [string]$ConversationId = "",
  [string]$Phrase = "",
  [switch]$Enable,
  [switch]$Decline,
  [switch]$Disable,
  [switch]$EnableByPhrase,
  [switch]$DisableByPhrase,
  [switch]$WhatIf,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
$lib = Join-Path $PSScriptRoot 'UsageLog.ps1'
if (-not (Test-Path -LiteralPath $lib)) { Write-Host "FAIL: missing UsageLog.ps1"; exit 2 }
. $lib
Import-UsageLogDependencies

if ($SelfTest) {
  Write-Host "==== Set-UsageBackup SelfTest ===="
  Write-Host "SELFTEST：虚构数据。默认未开启。用语开启不得回填。写出 UTF-8 BOM。本面板不是 Unity/IMA 官方插件。"
  if ($WhatIf) { Write-Host "WHATIF+SELFTEST：不写真实项目文件，不访问外网。"; exit 0 }
  if (-not (Invoke-BackupConsentSelfTest)) { Write-Host "SELFTEST FAIL"; exit 1 }
  Write-Host "SELFTEST PASS（no network request was made）"
  exit 0
}

if ([string]::IsNullOrWhiteSpace($ProjectRoot)) { Write-Host "FAIL: 需要 -ProjectRoot"; exit 2 }
if (-not (Test-Path -LiteralPath $ProjectRoot)) { Write-Host "FAIL: ProjectRoot 不存在：$ProjectRoot"; exit 2 }

$action = $null
if ($Enable) { $action = 'Enable' }
elseif ($Decline) { $action = 'Decline' }
elseif ($Disable -or $DisableByPhrase) { $action = 'DisableByPhrase' }
elseif ($EnableByPhrase) { $action = 'EnableByPhrase' }
elseif (-not [string]::IsNullOrWhiteSpace($Phrase)) {
  $intent = Get-BackupPhraseIntent $Phrase
  if ($intent -eq 'Enable') { $action = 'EnableByPhrase' }
  elseif ($intent -eq 'Disable') { $action = 'DisableByPhrase' }
  else {
    Write-Host ("未能从这句话识别开启或关闭含义：" + $Phrase)
    Write-Host "可使用「启动备份」「启动日志系统」「开启备份」「开启日志」等开启；「关闭备份」「关闭日志系统」等关闭。"
    exit 2
  }
} else {
  Write-Host "请指定 -Enable、-Decline、-Disable，或 -Phrase「启动备份」/「关闭日志系统」等含义。"
  exit 2
}

$result = Set-BackupConsent -ProjectRoot $ProjectRoot -Action $action -ConversationId $ConversationId -Phrase $Phrase -Source $Phrase -WhatIf:$WhatIf
if ($WhatIf) { Write-Host "WHATIF PASS"; exit 0 }
if (-not $result.Ok) { exit 2 }
Write-Host ("状态：" + $result.Status + "；对话：" + $result.ConversationId)
Write-Host "使用日志不替代迭代日志。不得编造或回填此前未记录的回合。不能自动上传。"
exit 0
