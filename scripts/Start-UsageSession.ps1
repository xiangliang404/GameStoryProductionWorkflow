#Requires -Version 5.1
# Start-UsageSession.ps1
# 情形 K：在片子项目内开启一次使用日志会话。
# 使用日志不替代迭代日志。不能自动从 IMA 抓取思考。未回贴不得虚构思考。
# 不得记密钥。不得把整章剧情正文抓进使用日志。写出 UTF-8 BOM。不能自动上传。
param(
  [string]$ProjectRoot = "",
  [string]$SessionId = "",
  [switch]$WhatIf,
  [switch]$SelfTest
  [switch]$SkipLanguageCheck
)

$ErrorActionPreference = 'Stop'
$lib = Join-Path $PSScriptRoot 'UsageLog.ps1'
if (-not (Test-Path -LiteralPath $lib)) { Write-Host "FAIL: missing UsageLog.ps1"; exit 2 }
. $lib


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
  Write-Host "==== Start-UsageSession SelfTest ===="
  Write-Host "SELFTEST：虚构数据，覆盖会话开启。使用日志不替代迭代日志。不能自动从 IMA 抓取思考。"
  if ($WhatIf) {
    Write-Host "WHATIF+SELFTEST：不会在真实项目里写文件，也不访问外网。"
    exit 0
  }
  if (-not (Invoke-UsageLogSelfTest)) { Write-Host "SELFTEST FAIL"; exit 1 }
  Write-Host "SELFTEST PASS（no network request was made）"
  exit 0
}

if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
  Write-Host "FAIL: 需要 -ProjectRoot（片子项目目录）"
  exit 2
}
if (-not (Test-Path -LiteralPath $ProjectRoot)) {
  Write-Host "FAIL: ProjectRoot 不存在：$ProjectRoot"
  exit 2
}

if (Get-Command Test-BackupConsentAllowsWrite -ErrorAction SilentlyContinue) {
  if (-not (Test-BackupConsentAllowsWrite -ProjectRoot $ProjectRoot)) {
    if ($WhatIf) {
      Write-Host "WHATIF: 当前对话未开启备份与日志，不会启动日志系统，也不会写备份文件。默认未开启。"
      Write-Host "WHATIF PASS"
      exit 0
    }
    Write-Host "当前对话尚未开启备份与日志系统。默认未开启。请先运行 Start-BackupConsent.ps1 -Enable，或在对话中输入启动备份 / 启动日志系统等含义。"
    exit 2
  }
}

$sid = New-UsageSession -ProjectRoot $ProjectRoot -SessionId $SessionId -WhatIf:$WhatIf
if ($WhatIf) {
  Write-Host "WHATIF PASS"
  exit 0
}
Write-Host ("已开启使用日志会话：$sid")
Write-Host "使用日志不替代迭代日志。不能自动上传。"
exit 0
