#Requires -Version 5.1
# Start-BackupConsent.ps1
# 情形 O：过完新手引导后，在每次对话开始前询问是否开启对话备份与日志。
# 默认未开启。开启则备份并启动日志系统；不开启则不备份、不启动日志系统。
# 新手引导仍优先。完成新手引导不等于已同意备份。同意备份不等于已选方向。
# 本面板不是 Unity/IMA 官方插件。使用日志不替代迭代日志。
# 不能自动从 IMA 抓取思考。未回贴不得虚构思考。不得记密钥。不得把整章剧情正文抓进使用日志。
# 写出 UTF-8 BOM。不能自动上传。不调用模型。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
  [string]$ConversationId = "",
  [string]$ImportFile = "",
  [string]$PasteFile = "",
  [switch]$OpenPanel,
  [switch]$Ask,
  [switch]$Enable,
  [switch]$Decline,
  [switch]$NewConversation,
  [switch]$WhatIf,
  [switch]$SelfTest
  [switch]$SkipLanguageCheck
)

$ErrorActionPreference = 'Stop'
$lib = Join-Path $PSScriptRoot 'UsageLog.ps1'
if (-not (Test-Path -LiteralPath $lib)) { Write-Host "FAIL: missing UsageLog.ps1"; exit 2 }
. $lib
Import-UsageLogDependencies

function Get-RepoRoot {
  $here = $PSScriptRoot
  if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Path }
  return [System.IO.Path]::GetFullPath((Join-Path $here '..'))
}

function Open-BackupConsentPanel {
  $panel = Join-Path (Get-RepoRoot) 'packs\backup-consent\panel.html'
  if (-not (Test-Path -LiteralPath $panel)) { throw "缺少面板 packs/backup-consent/panel.html" }
  Write-Host ("将打开同意面板：" + $panel)
  Write-Host "本面板不是 Unity/IMA 官方插件。浏览器在本地文件模式下通常不能直接写进项目目录，请复制或下载选择后导入，或在对话里回复开启/不开启。"
  if ($WhatIf) { return $panel }
  try { Start-Process $panel | Out-Null; Write-Host "已请求打开对话备份同意面板。" } catch { Write-Host "请手动打开：$panel" }
  return $panel
}

function Show-BackupConsentQuestion {
  Write-Host "==== 情形 O 对话备份与日志（需开启）===="
  Write-Host "已过完新手引导（或已留下跳过记录）后，每一次对话开始前都要询问："
  Write-Host "是否开启对话备份与日志系统？"
  Write-Host "  · 开启：备份本次对话输入、读取的文件路径和文件名、解答重点关键词，并启动日志系统。"
  Write-Host "  · 不开启：不备份，不启动日志系统。"
  Write-Host "默认未开启。未回答前不得默默开始记录。本次对话一旦作出选择，同一对话里不要每句话再问一遍。"
  Write-Host "也可在对话中输入「启动备份」「启动日志系统」「开启备份」「开启日志」等含义以开启；输入「关闭备份」「关闭日志系统」等含义以关闭。"
  Write-Host "本面板不是 Unity/IMA 官方插件。完成新手引导不等于已同意备份。同意备份不等于已选方向。"
  Write-Host "使用日志不替代迭代日志。不得记密钥。不得把整章剧情正文抓进使用日志。"
}

function Parse-ConsentImportFile {
  param([string]$Path)
  $t = Read-Utf8File $Path
  $action = ""
  $cid = ""
  if ($t -match '(?m)当前对话标识[:：]\s*(.+)$') { $cid = $Matches[1].Trim() }
  if ($t -match '用语开启' -or $t -match 'EnableByPhrase') { $action = 'EnableByPhrase' }
  elseif ($t -match '用语关闭' -or $t -match 'DisableByPhrase') { $action = 'DisableByPhrase' }
  elseif ($t -match '已开启' -or $t -match '(?m)选择[:：]\s*开启' -or $t -match '同意开启') { $action = 'Enable' }
  elseif ($t -match '已拒绝' -or $t -match '(?m)选择[:：]\s*(不开启|拒绝)' -or $t -match '不同意') { $action = 'Decline' }
  elseif ($t -match '已询问待选择' -or $t -match '尚未询问') { $action = 'Ask' }
  return @{ Action = $action; ConversationId = $cid; Text = $t }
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
  Write-Host "==== Start-BackupConsent SelfTest ===="
  Write-Host "SELFTEST：虚构数据，覆盖默认未开启、拒绝不写日志、开启后记录、用语开启不回填、新对话再问、密钥与整章截断、关键词不编造、路径与文件名、新手引导门禁、WhatIf 不写项目。写出 UTF-8 BOM 且中文回读不乱。"
  Write-Host "本面板不是 Unity/IMA 官方插件。使用日志不替代迭代日志。不能自动从 IMA 抓取思考。"
  if ($WhatIf) {
    Write-Host "WHATIF+SELFTEST：不写真实项目文件，不访问外网。"
    exit 0
  }
  if (-not (Invoke-BackupConsentSelfTest)) { Write-Host "SELFTEST FAIL"; exit 1 }
  Write-Host "SELFTEST PASS（no network request was made）"
  exit 0
}

if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
  Show-BackupConsentQuestion
  if ($OpenPanel) { Open-BackupConsentPanel | Out-Null }
  Write-Host "FAIL: 需要 -ProjectRoot（片子项目目录）才能写入同意记录。"
  exit 2
}
if (-not (Test-Path -LiteralPath $ProjectRoot)) {
  Write-Host "FAIL: ProjectRoot 不存在：$ProjectRoot"
  exit 2
}

if ($OpenPanel) { Open-BackupConsentPanel | Out-Null }

$importPath = $ImportFile
if ([string]::IsNullOrWhiteSpace($importPath)) { $importPath = $PasteFile }
$action = $null
if ($NewConversation) { $action = 'NewConversation' }
elseif ($Enable) { $action = 'Enable' }
elseif ($Decline) { $action = 'Decline' }
elseif ($Ask) { $action = 'Ask' }
elseif (-not [string]::IsNullOrWhiteSpace($importPath)) {
  if (-not (Test-Path -LiteralPath $importPath)) { Write-Host ("找不到导入文件：" + $importPath); exit 2 }
  $parsed = Parse-ConsentImportFile $importPath
  $action = $parsed.Action
  if ([string]::IsNullOrWhiteSpace($ConversationId) -and $parsed.ConversationId) { $ConversationId = $parsed.ConversationId }
  if ([string]::IsNullOrWhiteSpace($action)) {
    Write-Host "导入文件未能识别开启、不开启或询问。请使用面板导出的选择，或加 -Enable / -Decline / -Ask。"
    exit 2
  }
} else {
  $action = 'Ask'
}

if ($WhatIf -and $action -eq 'Ask') {
  Show-BackupConsentQuestion
  Write-Host ("WHATIF: 将在 " + $ProjectRoot + " 询问是否开启对话备份与日志。默认未开启。新手引导仍优先。本面板不是 Unity/IMA 官方插件。不会写对话备份条目。")
  $plan = Set-BackupConsent -ProjectRoot $ProjectRoot -Action Ask -ConversationId $ConversationId -WhatIf
  if (-not $plan.Ok -and $plan.Reason -eq 'first-run') { exit 2 }
  Write-Host "WHATIF PASS"
  exit 0
}

Show-BackupConsentQuestion
$result = Set-BackupConsent -ProjectRoot $ProjectRoot -Action $action -ConversationId $ConversationId -WhatIf:$WhatIf
if ($WhatIf) { Write-Host "WHATIF PASS"; exit 0 }
if (-not $result.Ok) { exit 2 }
Write-Host ("当前对话：" + $result.ConversationId + "；状态：" + $result.Status)
Write-Host "完成新手引导不等于已同意备份。同意备份不等于已选方向。使用日志不替代迭代日志。不能自动上传。"
exit 0
