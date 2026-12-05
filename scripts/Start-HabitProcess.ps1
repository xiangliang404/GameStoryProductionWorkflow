#Requires -Version 5.1
# Start-HabitProcess.ps1
# 情形 P：过完新手引导并回答是否备份之后，请先输入日常习惯与流程，再选定候选方案或自己输入接下来的流程，然后按该选择与目标执行后续步骤。
# 默认不会自动选定。未回答前不得默默选定方案，也不得开始剧情或解说文案工作。
# 完成习惯登记或选定方案不等于项目已就绪，不等于已看完，不等于已校对，不等于已发布，不等于官方确认，不等于章节已完整，不等于可引用进成片，不等于术语已核准，不等于已定主题，不等于已开启备份，也不等于已完成新手引导。
# 本面板不是 Unity/IMA 官方插件。写出 UTF-8 BOM。不能自动上传。不调用模型。不得替人定主题。
# 新手引导仍优先。不要把备份询问和习惯表单合成一次提问。对话备份与日志仍单独询问，方案不得自动开启备份。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
  [string]$ImportFile = "",
  [string]$HabitText = "",
  [string]$Goal = "",
  [string]$Select = "",
  [string]$CustomProcess = "",
  [string]$Tools = "",
  [string]$Folders = "",
  [string]$Phrase = "",
  [string]$SessionId = "",
  [string]$ConversationId = "",
  [switch]$OpenPanel,
  [switch]$Ask,
  [switch]$Change,
  [switch]$WhatIf,
  [switch]$SelfTest
  [switch]$SkipLanguageCheck
)

$ErrorActionPreference = 'Stop'

function Get-RepoRoot {
  $here = $PSScriptRoot
  if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Path }
  return [System.IO.Path]::GetFullPath((Join-Path $here '..'))
}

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

function Open-HabitProcessPanel {
  $panel = Join-Path (Get-RepoRoot) 'packs\habit-process\panel.html'
  if (-not (Test-Path -LiteralPath $panel)) { throw '缺少面板 packs/habit-process/panel.html' }
  Write-Host ('将打开习惯与流程方案面板：' + $panel)
  Write-Host '本面板不是 Unity/IMA 官方插件。浏览器在本地文件模式下通常不能直接写进项目目录，请复制或下载选择后导入，或在对话里回复方案名称 / 自己的流程。'
  if ($WhatIf) { return $panel }
  try { Start-Process $panel | Out-Null; Write-Host '已请求打开日常习惯与流程方案面板。' } catch { Write-Host ('请手动打开：' + $panel) }
  return $panel
}

function Try-InitHabitUsageLog {
  param([string]$Root, [string]$Summary)
  if ([string]::IsNullOrWhiteSpace($Root)) { return }
  if (-not (Get-Command Initialize-ScriptUsageLog -ErrorAction SilentlyContinue)) { return }
  if (Get-Command Test-BackupConsentAllowsWrite -ErrorAction SilentlyContinue) {
    if (-not (Test-BackupConsentAllowsWrite -ProjectRoot $Root)) { return }
  }
  Initialize-ScriptUsageLog -ProjectRoot $Root -ScriptName 'Start-HabitProcess.ps1' -ArgumentSummary $Summary -IsWhatIf:([bool]$WhatIf) -IsSelfTest:([bool]$SelfTest)
}


# --- UI language gate (must confirm before other start steps) ---
$localeLib = Join-Path $PSScriptRoot 'Locale.ps1'
if ([string]::IsNullOrWhiteSpace($PSScriptRoot)) {
  $localeLib = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'Locale.ps1'
}
if (-not $SkipLanguageCheck -and -not $SelfTest) {
  if (-not (Test-Path -LiteralPath $localeLib)) { throw '缺少 Locale.ps1：启动前须先选择并确认界面语言' }
  . $localeLib
  try {
    $null = Assert-GspwLanguageConfirmed -ProjectRoot $ProjectRoot
  } catch {
    Write-Host '尚未确认界面语言。请先运行：'
    Write-Host '  powershell -File .\scripts\Start-LanguageSelect.ps1 -Interactive'
    Write-Host '或：powershell -File .\scripts\Start-LanguageSelect.ps1 -Select <1-5|code> -Confirm Y'
    Write-Host '未确认前不得进入本步骤。'
    throw
  }
}

# --- Content policy banner (refusal gate; integrity only on language select) ---
if (-not $SelfTest) {
  $cpLib2 = Join-Path $PSScriptRoot 'ContentPolicy.ps1'
  if ([string]::IsNullOrWhiteSpace($PSScriptRoot)) { $cpLib2 = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'ContentPolicy.ps1' }
  if (Test-Path -LiteralPath $cpLib2) {
    . $cpLib2
    try {
      $uiCp = Get-GspwContentPolicyUiStrings -ProjectRoot $ProjectRoot
      if ($uiCp -and $uiCp.banner) { Write-Host $uiCp.banner }
    } catch { }
  }
}


if ($SelfTest) {
  Write-Host '==== Start-HabitProcess SelfTest ===='
  Write-Host 'SELFTEST：虚构数据。请先输入你的日常习惯与流程。未回答前不得默默选定方案。本面板不是 Unity/IMA 官方插件。不得替人定主题。写出 UTF-8 BOM。'
  if ($WhatIf) { Write-Host 'WHATIF+SELFTEST：不写真实项目文件，不访问外网。'; exit 0 }
  if (-not (Invoke-HabitProcessSelfTest)) { Write-Host 'SELFTEST FAIL'; exit 1 }
  Write-Host 'SELFTEST PASS（no network request was made）'
  exit 0
}

if ($OpenPanel) { Open-HabitProcessPanel | Out-Null }

$action = $null
$importPath = $ImportFile
if ($Ask) { $action = 'Ask' }
elseif ($Change -and [string]::IsNullOrWhiteSpace($HabitText) -and [string]::IsNullOrWhiteSpace($Select) -and [string]::IsNullOrWhiteSpace($CustomProcess) -and [string]::IsNullOrWhiteSpace($importPath)) { $action = 'Change' }
elseif (-not [string]::IsNullOrWhiteSpace($CustomProcess)) { $action = 'Custom' }
elseif (-not [string]::IsNullOrWhiteSpace($Select)) { $action = 'Select' }
elseif (-not [string]::IsNullOrWhiteSpace($HabitText)) { $action = 'SubmitHabit' }
elseif (-not [string]::IsNullOrWhiteSpace($Phrase)) {
  $intent = Get-HabitPhraseIntent $Phrase
  if ($intent -eq 'Register') { $action = 'Ask' }
  elseif ($intent -eq 'Change') { $action = 'Change' }
  elseif ($intent -eq 'Custom') { $action = 'Custom' }
  elseif ($intent -eq 'Reuse') { $action = 'Reuse' }
  else {
    Write-Host ('未能从这句话识别习惯或流程操作：' + $Phrase)
    Write-Host '可使用「登记习惯」「换一个流程」「按我自己的流程」「使用当前流程」等含义。否定句不会被当成登记或更换。'
    exit 2
  }
}
elseif (-not [string]::IsNullOrWhiteSpace($importPath)) { $action = 'Import' }
else { $action = 'Ask' }

if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
  Show-HabitAskQuestion
  Write-Host 'FAIL: 需要 -ProjectRoot（片子项目目录）才能写入习惯与流程记录。可将面板导出的文件用 -ImportFile 导入。'
  exit 2
}
if (-not (Test-Path -LiteralPath $ProjectRoot)) {
  Write-Host ('FAIL: ProjectRoot 不存在：' + $ProjectRoot)
  exit 2
}

$usageSummary = 'WhatIf=' + $(if ($WhatIf) { 'yes' } else { 'no' }) + '; Action=' + $action
Try-InitHabitUsageLog -Root $ProjectRoot -Summary $usageSummary

if ($action -eq 'Import') {
  if (-not (Test-Path -LiteralPath $importPath)) { Write-Host ('找不到导入文件：' + $importPath); if (Get-Command Exit-WithUsageLog -ErrorAction SilentlyContinue) { Exit-WithUsageLog 2 } else { exit 2 } }
  $parsed = Parse-HabitImportFile $importPath
  if ([string]::IsNullOrWhiteSpace($HabitText) -and $parsed.HabitText) { $HabitText = $parsed.HabitText }
  if ([string]::IsNullOrWhiteSpace($Goal) -and $parsed.Goal) { $Goal = $parsed.Goal }
  if ([string]::IsNullOrWhiteSpace($Select) -and $parsed.Select) { $Select = $parsed.Select }
  if ([string]::IsNullOrWhiteSpace($CustomProcess) -and $parsed.CustomProcess) { $CustomProcess = $parsed.CustomProcess }
  if ([string]::IsNullOrWhiteSpace($Tools) -and $parsed.Tools) { $Tools = $parsed.Tools }
  if ([string]::IsNullOrWhiteSpace($Folders) -and $parsed.Folders) { $Folders = $parsed.Folders }
  $action = $parsed.Action
  if ([string]::IsNullOrWhiteSpace($action)) {
    if ($CustomProcess) { $action = 'Custom' }
    elseif ($Select) { $action = 'Select' }
    elseif ($HabitText) { $action = 'SubmitHabit' }
    else { $action = 'Ask' }
  }
}

if ($Change -and $action -eq 'Ask') { $action = 'Change' }

$result = Invoke-HabitProcessAction -ProjectRoot $ProjectRoot -Action $action -HabitText $HabitText -Goal $Goal -Select $Select -CustomProcess $CustomProcess -Tools $Tools -Folders $Folders -SessionId $SessionId -ConversationId $ConversationId -Phrase $Phrase -WhatIf:$WhatIf
if ($WhatIf) {
  if (Get-Command Exit-WithUsageLog -ErrorAction SilentlyContinue) { Exit-WithUsageLog 0 'WHATIF habit-process' } else { exit 0 }
}
if (-not $result.Ok) {
  if (Get-Command Exit-WithUsageLog -ErrorAction SilentlyContinue) { Exit-WithUsageLog 2 ('habit-process:' + $result.Reason) } else { exit 2 }
}
Write-Host ('状态：' + $result.Status)
Write-Host '完成习惯登记或选定方案不等于已定主题，也不等于可引用进成片。不得替人定主题。本面板不是 Unity/IMA 官方插件。不能自动上传。'
if (Get-Command Exit-WithUsageLog -ErrorAction SilentlyContinue) { Exit-WithUsageLog 0 ('habit-process:' + $result.Status) } else { exit 0 }
