#Requires -Version 5.1
<#
.SYNOPSIS
  确认、更换或复用按记忆检索的候选。
.DESCRIPTION
  情形 Q。对话中可用「确认这条」「换一个查询」「使用上次选定」。否定意图优先。
  同一对话里选定后不要每句话再问。新对话须确认是否复用上次选定，或开始新查询。
  完成检索不等于已校对，也不等于可引用进成片。不得编造官方原文。本面板不是 Unity/IMA 官方插件。
  运行本脚本不得自动启动使用日志会话。建议的下一步必须是工作流步骤，不是解读主题。
.PARAMETER ProjectRoot
  片子项目根目录。
.PARAMETER Select
  候选名称、相对路径或次序。
.PARAMETER Phrase
  对话用语。
.PARAMETER ImportFile
  导入面板选择。
.PARAMETER Change
  开始新查询。
.PARAMETER ReuseLast
  明确复用上次选定。
.PARAMETER WhatIf
  只演练，不写文件。
.PARAMETER SelfTest
  转交 Search-PlotText.ps1 -SelfTest。
#>
param(
  [string]$ProjectRoot = '',
  [string]$Select = '',
  [string]$Phrase = '',
  [string]$ImportFile = '',
  [string]$Query = '',
  [switch]$Change,
  [switch]$ReuseLast,
  [switch]$WhatIf,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Continue'
$here = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Path }
$search = Join-Path $here 'Search-PlotText.ps1'
if (-not (Test-Path -LiteralPath $search)) { Write-Host 'FAIL: missing Search-PlotText.ps1'; exit 2 }

Write-Host '==== Set-SearchPick ===='
Write-Host ('Time:   ' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' Asia/Shanghai')
Write-Host '按记忆检索、打分、再请你确认（情形 Q）。确认这条、换一个查询或使用上次选定。否定意图优先。完成检索不等于已校对，也不等于可引用进成片。不得编造官方原文。本面板不是 Unity/IMA 官方插件。运行检索不得自动启动使用日志会话。建议的下一步必须是工作流步骤，不是解读主题。'

$argsList = @('-NoProfile','-ExecutionPolicy','Bypass','-File', $search)
if ($SelfTest) { $argsList += '-SelfTest' }
if ($ProjectRoot) { $argsList += @('-ProjectRoot', $ProjectRoot) }
if ($Select) { $argsList += @('-Select', $Select) }
if ($Phrase) { $argsList += @('-Phrase', $Phrase) }
if ($ImportFile) { $argsList += @('-ImportFile', $ImportFile) }
if ($Query) { $argsList += @('-Query', $Query) }
if ($Change) { $argsList += '-Change' }
if ($ReuseLast) { $argsList += '-ReuseLast' }
if ($WhatIf) { $argsList += '-WhatIf' }
if ($argsList.Count -eq 5 -and -not $SelfTest) {
  Write-Host '请提供 -Select / -Phrase / -ReuseLast / -Change。'
  exit 0
}
$p = Start-Process -FilePath 'powershell.exe' -ArgumentList $argsList -Wait -PassThru -NoNewWindow
exit $p.ExitCode
