#Requires -Version 5.1
# Add-UsageLog.ps1
# 情形 K：向当前（或指定）使用日志会话追加一条提问 / 选择 / 思考 / 动作 / 结果 / 回贴。
# 使用日志不替代迭代日志。不能自动从 IMA 抓取思考。未回贴不得虚构思考。
# 不得记密钥。不得把整章剧情正文抓进使用日志。写出 UTF-8 BOM。不能自动上传。
param(
  [string]$ProjectRoot = "",
  [string]$SessionId = "",
  [ValidateSet('Question','Choice','Thought','Action','Result','PasteBack')]
  [string]$Type = 'Action',
  [ValidateSet('user','ai','script')]
  [string]$Actor = 'user',
  [ValidateSet('local-script','pasted-back','manual','handoff')]
  [string]$Source = 'manual',
  [string]$Text = "",
  [string]$Question = "",
  [string]$Choice = "",
  [string]$Thought = "",
  [string]$Result = "",
  [string]$JobId = "",
  [string]$PasteFile = "",
  [string]$UserInput = "",
  [string]$FilesRead = "",
  [string]$Keywords = "",
  [switch]$WhatIf,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
$lib = Join-Path $PSScriptRoot 'UsageLog.ps1'
if (-not (Test-Path -LiteralPath $lib)) { Write-Host "FAIL: missing UsageLog.ps1"; exit 2 }
. $lib
Import-UsageLogDependencies

if ($SelfTest) {
  Write-Host "==== Add-UsageLog SelfTest ===="
  Write-Host "SELFTEST：虚构提问、选择、思考、脚本动作；写出 UTF-8 BOM 且中文回读不乱。"
  Write-Host "不能自动从 IMA 抓取思考。未回贴不得虚构思考。"
  if ($WhatIf) {
    Write-Host "WHATIF+SELFTEST：不写真实项目文件，不访问外网。"
    exit 0
  }
  if (-not (Invoke-UsageLogSelfTest)) { Write-Host "SELFTEST FAIL"; exit 1 }
  Write-Host "SELFTEST PASS（no network request was made）"
  exit 0
}

if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
  Write-Host "FAIL: 需要 -ProjectRoot"
  exit 2
}
if (-not (Test-Path -LiteralPath $ProjectRoot)) {
  Write-Host "FAIL: ProjectRoot 不存在：$ProjectRoot"
  exit 2
}

if ($PasteFile -and (Test-Path -LiteralPath $PasteFile)) {
  $raw = Read-Utf8File $PasteFile
  $parsed = Convert-PasteBackToUsageFields $raw
  if ([string]::IsNullOrWhiteSpace($Question)) { $Question = $parsed.Question }
  if ([string]::IsNullOrWhiteSpace($Choice)) { $Choice = $parsed.Choice }
  if ([string]::IsNullOrWhiteSpace($Thought)) { $Thought = $parsed.Thought }
  if ([string]::IsNullOrWhiteSpace($Result)) { $Result = $parsed.Result }
  if ([string]::IsNullOrWhiteSpace($Text)) { $Text = Protect-UsageLogText $raw }
  if ($Type -eq 'Action') { $Type = 'PasteBack' }
  if ($Source -eq 'manual') { $Source = 'pasted-back' }
  $ht = $parsed.HasThought
} else {
  $ht = ""
}

$ent = Add-UsageLogEntry -ProjectRoot $ProjectRoot -SessionId $SessionId -Type $Type -Actor $Actor -Source $Source -Text $Text -Question $Question -Choice $Choice -Thought $Thought -Result $Result -JobId $JobId -HasThought $ht -UserInput $UserInput -FilesRead $FilesRead -Keywords $Keywords -AutoStartIfMissing -WhatIf:$WhatIf
if ($WhatIf) { Write-Host "WHATIF PASS"; exit 0 }
Write-Host ("已写入 " + $ent.EntryId)
Write-Host "使用日志不替代迭代日志。未回贴不得虚构思考。不能自动上传。"
exit 0
