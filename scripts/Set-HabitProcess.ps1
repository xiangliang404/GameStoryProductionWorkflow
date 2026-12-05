#Requires -Version 5.1
# Set-HabitProcess.ps1
# 情形 P：在对话中按稳定用语登记习惯、更换流程、按自己的流程执行，或使用当前流程。
# 否定意图优先于看似开启的措辞。不得默默选定方案。不调用模型。不得替人定主题。
# 本面板不是 Unity/IMA 官方插件。写出 UTF-8 BOM。不能自动上传。
# 完成习惯登记或选定方案不等于已定主题，也不等于可引用进成片。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
  [string]$Phrase = "",
  [string]$HabitText = "",
  [string]$Goal = "",
  [string]$Select = "",
  [string]$CustomProcess = "",
  [switch]$Change,
  [switch]$WhatIf,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'

$encLib = Join-Path $PSScriptRoot 'EncodingUtils.ps1'
if (-not (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue)) {
  if (-not (Test-Path -LiteralPath $encLib)) { Write-Host 'FAIL: missing EncodingUtils.ps1'; exit 2 }
  . $encLib
}
$usageLib = Join-Path $PSScriptRoot 'UsageLog.ps1'
if (Test-Path -LiteralPath $usageLib) { . $usageLib }
$lib = Join-Path $PSScriptRoot 'HabitProcess.ps1'
if (-not (Test-Path -LiteralPath $lib)) { Write-Host 'FAIL: missing HabitProcess.ps1'; exit 2 }
. $lib

if ($SelfTest) {
  Write-Host '==== Set-HabitProcess SelfTest ===='
  Write-Host 'SELFTEST：虚构数据。登记习惯、换一个流程、按我自己的流程、使用当前流程。否定优先。本面板不是 Unity/IMA 官方插件。'
  if ($WhatIf) { Write-Host 'WHATIF+SELFTEST：不写真实项目文件，不访问外网。'; exit 0 }
  if ((Get-HabitPhraseIntent '先不要登记习惯') -ne 'None') { Write-Host 'SELFTEST FAIL：否定句被当成登记'; exit 1 }
  if ((Get-HabitPhraseIntent '登记习惯') -ne 'Register') { Write-Host 'SELFTEST FAIL：登记习惯未识别'; exit 1 }
  if ((Get-HabitPhraseIntent '换一个流程') -ne 'Change') { Write-Host 'SELFTEST FAIL：换一个流程未识别'; exit 1 }
  if ((Get-HabitPhraseIntent '按我自己输入的流程执行') -ne 'Custom') { Write-Host 'SELFTEST FAIL：自定义用语未识别'; exit 1 }
  if ((Get-HabitPhraseIntent '使用当前流程') -ne 'Reuse') { Write-Host 'SELFTEST FAIL：使用当前流程未识别'; exit 1 }
  if (-not (Invoke-HabitProcessSelfTest)) { Write-Host 'SELFTEST FAIL'; exit 1 }
  Write-Host 'SELFTEST PASS（no network request was made）'
  exit 0
}

if ([string]::IsNullOrWhiteSpace($ProjectRoot)) { Write-Host 'FAIL: 需要 -ProjectRoot'; exit 2 }
if (-not (Test-Path -LiteralPath $ProjectRoot)) { Write-Host ('FAIL: ProjectRoot 不存在：' + $ProjectRoot); exit 2 }

$action = $null
if ($Change -and -not $Select -and -not $CustomProcess -and -not $HabitText) { $action = 'Change' }
elseif ($CustomProcess) { $action = 'Custom' }
elseif ($Select) { $action = 'Select' }
elseif ($HabitText) { $action = 'SubmitHabit' }
elseif (-not [string]::IsNullOrWhiteSpace($Phrase)) {
  $intent = Get-HabitPhraseIntent $Phrase
  if ($intent -eq 'Register') { $action = $(if ($HabitText) { 'SubmitHabit' } else { 'Ask' }) }
  elseif ($intent -eq 'Change') { $action = 'Change' }
  elseif ($intent -eq 'Custom') { $action = 'Custom' }
  elseif ($intent -eq 'Reuse') { $action = 'Reuse' }
  else {
    Write-Host ('未能从这句话识别习惯或流程操作：' + $Phrase)
    Write-Host '可使用「登记习惯」「换一个流程」「按我自己的流程」「使用当前流程」。先不要登记习惯、不要换流程等否定句不会被当成开启。'
    exit 2
  }
} else {
  Write-Host '请指定 -Phrase「登记习惯」/「换一个流程」/「按我自己的流程」/「使用当前流程」，或提供 -HabitText / -Select / -CustomProcess。'
  exit 2
}

$result = Invoke-HabitProcessAction -ProjectRoot $ProjectRoot -Action $action -HabitText $HabitText -Goal $Goal -Select $Select -CustomProcess $CustomProcess -Phrase $Phrase -WhatIf:$WhatIf
if ($WhatIf) { exit 0 }
if (-not $result.Ok) { exit 2 }
Write-Host ('状态：' + $result.Status)
Write-Host '完成习惯登记或选定方案不等于已定主题，也不等于可引用进成片。不得替人定主题。本面板不是 Unity/IMA 官方插件。'
exit 0
