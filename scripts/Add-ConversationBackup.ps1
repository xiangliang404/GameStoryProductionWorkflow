#Requires -Version 5.1
# Add-ConversationBackup.ps1
# 情形 O：在已开启的对话中登记一回合备份：使用者输入、读取文件路径与文件名、解答重点关键词。
# 默认未开启；未同意不得写入。脚本不得编造关键词，也不得把关键词自动写成已核准词条。
# 未提供读取文件时记「本次未登记读取文件 / 待补」。未提供关键词时记「未提取/待补」。
# 使用日志不替代迭代日志。不能自动从 IMA 抓取思考。未回贴不得虚构思考。
# 不得记密钥。不得把整章剧情正文抓进使用日志。写出 UTF-8 BOM。不能自动上传。不调用模型。
# 解答重点关键词备份不是解说引用，也不能拿来定主题。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
  [string]$SessionId = "",
  [ValidateSet('Question','Choice','Thought','Action','Result','PasteBack')]
  [string]$Type = 'Question',
  [ValidateSet('user','ai','script')]
  [string]$Actor = 'user',
  [ValidateSet('local-script','pasted-back','manual','handoff')]
  [string]$Source = 'manual',
  [string]$UserInput = "",
  [string]$Text = "",
  [string]$Question = "",
  [string]$Choice = "",
  [string]$Thought = "",
  [string]$Result = "",
  [string]$FilesRead = "",
  [string]$Keywords = "",
  [string]$JobId = "",
  [switch]$WhatIf,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
$lib = Join-Path $PSScriptRoot 'UsageLog.ps1'
if (-not (Test-Path -LiteralPath $lib)) { Write-Host "FAIL: missing UsageLog.ps1"; exit 2 }
. $lib
Import-UsageLogDependencies

if ($SelfTest) {
  Write-Host "==== Add-ConversationBackup SelfTest ===="
  Write-Host "SELFTEST：虚构数据。默认未开启时不写。开启后记录输入、路径与关键词。脚本不得编造关键词。写出 UTF-8 BOM。"
  if ($WhatIf) { Write-Host "WHATIF+SELFTEST：不写真实项目文件，不访问外网。"; exit 0 }
  if (-not (Invoke-BackupConsentSelfTest)) { Write-Host "SELFTEST FAIL"; exit 1 }
  Write-Host "SELFTEST PASS（no network request was made）"
  exit 0
}

if ([string]::IsNullOrWhiteSpace($ProjectRoot)) { Write-Host "FAIL: 需要 -ProjectRoot"; exit 2 }
if (-not (Test-Path -LiteralPath $ProjectRoot)) { Write-Host "FAIL: ProjectRoot 不存在：$ProjectRoot"; exit 2 }

if ([string]::IsNullOrWhiteSpace($UserInput) -and $Question) { $UserInput = $Question }
if ([string]::IsNullOrWhiteSpace($UserInput) -and $Text) { $UserInput = $Text }

if (-not (Test-BackupConsentAllowsWrite $ProjectRoot)) {
  if ($WhatIf) {
    Write-Host "WHATIF: 当前对话未开启备份与日志，不会写入使用日志或关键词备份。"
    Write-Host "WHATIF PASS"
    exit 0
  }
  Write-Host "当前对话尚未开启备份与日志系统。默认未开启。请先在对话开始时选择开启，或输入「启动备份」「启动日志系统」等含义后再登记。"
  exit 2
}

try {
  $ent = Add-UsageLogEntry -ProjectRoot $ProjectRoot -SessionId $SessionId -Type $Type -Actor $Actor -Source $Source -Text $Text -Question $Question -Choice $Choice -Thought $Thought -Result $Result -JobId $JobId -UserInput $UserInput -FilesRead $FilesRead -Keywords $Keywords -WhatIf:$WhatIf
} catch {
  Write-Host ("FAIL: " + $_.Exception.Message)
  exit 2
}
if ($WhatIf) { Write-Host "WHATIF PASS"; exit 0 }
Write-Host ("已写入对话备份 " + $ent.EntryId)
Write-Host "使用日志不替代迭代日志。解答重点关键词备份不是解说引用，也不能拿来定主题。脚本不得编造关键词。不能自动上传。"
exit 0
