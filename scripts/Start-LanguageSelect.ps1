#Requires -Version 5.1
# Start-LanguageSelect.ps1
# 启动必走第一步：先询问使用者需要什么语言，再请使用者确认；未确认不得进入新手引导、备份、习惯或方向选择。
# 上次确认的语言可作为默认项，但仍须确认（或明确确认「使用上次语言」）。
# 支持：简体中文 / English / Русский / 한국어 / 日本語。
# 写出 UTF-8 BOM。不调用模型。不能自动上传。本面板不是 Unity/IMA 官方插件。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
  [string]$Select = "",
  [string]$Confirm = "",
  [switch]$UseLast,
  [switch]$Interactive,
  [switch]$ForceAsk,
  [switch]$OpenPanel,
  [switch]$ShowStatus,
  [switch]$WhatIf,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'

function Get-RepoRoot {
  $here = $PSScriptRoot
  if ([string]::IsNullOrWhiteSpace($here)) {
    $here = Split-Path -Parent $MyInvocation.MyCommand.Path
  }
  return [System.IO.Path]::GetFullPath((Join-Path $here '..'))
}

$repoRoot = Get-RepoRoot

$encLib = Join-Path $PSScriptRoot 'EncodingUtils.ps1'
if (-not (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue)) {
  if (Test-Path -LiteralPath $encLib) { . $encLib }
}

$localeLib = Join-Path $PSScriptRoot 'Locale.ps1'
if (-not (Test-Path -LiteralPath $localeLib)) { Write-Host 'FAIL: missing Locale.ps1'; exit 2 }
# Dot-source without running Locale's own SelfTest param binder issues: call via & with no SelfTest
. $localeLib

$cpLib = Join-Path $PSScriptRoot 'ContentPolicy.ps1'
$igLib = Join-Path $PSScriptRoot 'Integrity.ps1'

function Open-LanguagePanel {
  $panel = Join-Path $repoRoot 'packs\language-select\panel.html'
  if (-not (Test-Path -LiteralPath $panel)) { throw '缺少面板 packs/language-select/panel.html' }
  Write-Host ('将打开语言选择面板：' + $panel)
  Write-Host '本面板不是 Unity/IMA 官方插件。浏览器在本地文件模式下通常不能直接写进项目目录，请复制或下载选择后导入，或在对话里回复语言并确认。'
  if ($WhatIf) { return $panel }
  try { Start-Process $panel | Out-Null; Write-Host '已请求打开语言选择面板。' } catch { Write-Host ('请手动打开：' + $panel) }
  return $panel
}

if ($SelfTest) {
  Write-Host '==== Start-LanguageSelect SelfTest ===='
  Write-Host 'SELFTEST：虚构数据。先选语言再确认；拒绝确认则返回重选；不得静默沿用未确认选择。'
  if ($WhatIf) { Write-Host 'WHATIF+SELFTEST：不写真实项目文件，不访问外网。'; exit 0 }
  $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('gspw-lang-selftest-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path (Join-Path $tmp 'Docs\Current') -Force | Out-Null
  try {
    $r1 = Invoke-GspwLanguageSelect -ProjectRoot $tmp -Select 'en' -Confirm 'n' -WhatIf:$false
    if ($null -ne $r1) { Write-Host 'SELFTEST FAIL：拒绝确认后仍返回了结果'; exit 1 }
    $r2 = Invoke-GspwLanguageSelect -ProjectRoot $tmp -Select 'ko' -Confirm 'y'
    if ($null -eq $r2 -or $r2.Code -ne 'ko' -or -not $r2.Confirmed) { Write-Host 'SELFTEST FAIL：确认韩语失败'; exit 1 }
    $code = Assert-GspwLanguageConfirmed -ProjectRoot $tmp
    if ($code -ne 'ko') { Write-Host 'SELFTEST FAIL：状态未写入'; exit 1 }
    $r3 = Invoke-GspwLanguageSelect -ProjectRoot $tmp -UseLast -Confirm '确认'
    if ($null -eq $r3 -or $r3.Code -ne 'ko') { Write-Host 'SELFTEST FAIL：使用上次语言失败'; exit 1 }
    # decline use-last
    $r4 = Invoke-GspwLanguageSelect -ProjectRoot $tmp -UseLast -Confirm 'n'
    if ($null -ne $r4) { Write-Host 'SELFTEST FAIL：拒绝使用上次语言仍继续'; exit 1 }
  } finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
  }
  # Also run Locale self-checks inline
  if ((Resolve-GspwLocaleCode '5') -ne 'ja') { Write-Host 'SELFTEST FAIL：日语序号'; exit 1 }
  Write-Host 'SELFTEST PASS（no network request was made）'
  exit 0
}


if (-not $SelfTest) {
  if (Test-Path -LiteralPath $igLib) {
    . $igLib
    try { $null = Invoke-GspwIntegrityCheck -ProjectRoot $ProjectRoot -WarnOnly } catch { Write-Host ('完整性检查异常：' + $_.Exception.Message) }
  }
  if (Test-Path -LiteralPath $cpLib) {
    . $cpLib
    try {
      $uiCp = Get-GspwContentPolicyUiStrings -ProjectRoot $ProjectRoot
      if ($uiCp -and $uiCp.banner) { Write-Host $uiCp.banner }
    } catch { }
  }
}

if ($OpenPanel) {
  Open-LanguagePanel | Out-Null
  if (-not $Select -and -not $Interactive -and -not $UseLast -and -not $ShowStatus) { exit 0 }
}

if ($ShowStatus) {
  $st = Read-GspwLanguageState -ProjectRoot $ProjectRoot
  if ($null -eq $st) {
    Write-Host '尚未确认界面语言。请先选择并确认。'
    Show-GspwLanguageMenu
    exit 2
  }
  Write-Host ('当前已保存语言：{0} ({1})；confirmed={2}; at={3}' -f $st.label, $st.code, $st.confirmed, $st.confirmedAt)
  Write-Host '下次启动仍须确认（或明确确认使用上次语言），不得静默切换。'
  exit 0
}

try {
  $result = Invoke-GspwLanguageSelect -ProjectRoot $ProjectRoot -Select $Select -Confirm $Confirm -UseLast:$UseLast -Interactive:$Interactive -ForceAsk:$ForceAsk -WhatIf:$WhatIf
} catch {
  Write-Host ('FAIL: ' + $_.Exception.Message)
  exit 2
}

if ($null -eq $result) {
  Write-Host '语言未确认，已停止。请重新选择并确认后再继续启动顺序。'
  exit 3
}

Write-Host ('OK language={0} path={1}' -f $result.Code, $result.StatePath)
Write-Host '内容策略默认开启：涉及「明日方舟 / 明日方舟：终末地」等明确别名时将直接拒绝。解锁见 scripts/Start-ContentPolicy.ps1。'
Write-Host '启动时会核对关键文件完整性清单（可提示；不是反编译保护）。'
Write-Host '下一步（仅在语言已确认后）：新手引导 → 备份询问（情形 O）→ 习惯与流程（情形 P）→ 方向选择（情形 L）。'
exit 0
