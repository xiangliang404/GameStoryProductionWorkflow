#Requires -Version 5.1
# Start-ContentPolicy.ps1
# 内容策略入口：状态 / 检查文本 / 解锁（须口令+确认）/ 重新锁定（无需口令）。
# 默认拒绝「明日方舟」「明日方舟：终末地」及相关明确别名；这是可检查 SOP，不是反编译保护。
# 写出 UTF-8 BOM。不调用模型。不能自动上传。不把解锁口令写入日志或仓库。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
  [switch]$ShowStatus,
  [string]$CheckText = "",
  [switch]$Unlock,
  [string]$Password = "",
  [string]$Confirm = "",
  [switch]$Relock,
  [switch]$SkipIntegrityCheck,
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
if ([string]::IsNullOrWhiteSpace($ProjectRoot)) { $ProjectRoot = $repoRoot }

$encLib = Join-Path $PSScriptRoot 'EncodingUtils.ps1'
if (-not (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue)) {
  if (Test-Path -LiteralPath $encLib) { . $encLib }
}

$localeLib = Join-Path $PSScriptRoot 'Locale.ps1'
if (Test-Path -LiteralPath $localeLib) { . $localeLib }

$cpLib = Join-Path $PSScriptRoot 'ContentPolicy.ps1'
if (-not (Test-Path -LiteralPath $cpLib)) { Write-Host 'FAIL: missing ContentPolicy.ps1'; exit 2 }
. $cpLib

$igLib = Join-Path $PSScriptRoot 'Integrity.ps1'
if ((-not $SelfTest) -and (-not $SkipIntegrityCheck) -and (Test-Path -LiteralPath $igLib)) {
  . $igLib
  try {
    $null = Invoke-GspwIntegrityCheck -ProjectRoot $ProjectRoot -WarnOnly
  } catch {
    Write-Host ('完整性检查异常：{0}' -f $_.Exception.Message)
  }
}

if ($SelfTest) {
  Write-Host '==== Start-ContentPolicy SelfTest ===='
  if ($WhatIf) { Write-Host 'WHATIF+SELFTEST：不写真实项目文件，不访问外网。'; exit 0 }
  if (-not (Invoke-ContentPolicySelfTest)) { exit 1 }
  Write-Host 'SELFTEST PASS（no network request was made）'
  exit 0
}

if ($ShowStatus -or (-not $Unlock -and -not $Relock -and [string]::IsNullOrWhiteSpace($CheckText))) {
  Show-GspwContentPolicyStatus -ProjectRoot $ProjectRoot
  if (-not $Unlock -and -not $Relock -and [string]::IsNullOrWhiteSpace($CheckText)) { exit 0 }
}

if (-not [string]::IsNullOrWhiteSpace($CheckText)) {
  $ok = Assert-GspwContentAllowed -Text $CheckText -ProjectRoot $ProjectRoot
  if (-not $ok) { exit 4 }
  Write-Host 'CHECK OK：未命中受拒别名，或内容拒绝当前未生效。'
  if (-not $Unlock -and -not $Relock) { exit 0 }
}

if ($Relock) {
  $null = Lock-GspwContentPolicy -ProjectRoot $ProjectRoot -WhatIf:$WhatIf
  if (-not $Unlock) { exit 0 }
}

if ($Unlock) {
  if ([string]::IsNullOrWhiteSpace($Password)) {
    Write-Host '请使用 -Password <口令> -Confirm Y 解锁。口令不会写入仓库或使用日志。'
    exit 2
  }
  $ok = Unlock-GspwContentPolicy -Password $Password -Confirm $Confirm -ProjectRoot $ProjectRoot -WhatIf:$WhatIf
  # 尽快丢掉参数副本（尽力而为；PowerShell 仍可能在历史中保留）
  $Password = $null
  if (-not $ok) { exit 5 }
  exit 0
}

exit 0
