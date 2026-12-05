#Requires -Version 5.1
# Start-IntegrityCheck.ps1
# 核对 Docs/Current/integrity-manifest.json 与关键文件 SHA256。默认 WarnOnly（提示后继续）；-Strict 则不一致时退出非零。
# 不是反篡改 DRM。写出 UTF-8 BOM。不调用模型。不能自动上传。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
  [switch]$Strict,
  [switch]$Quiet,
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

$igLib = Join-Path $PSScriptRoot 'Integrity.ps1'
if (-not (Test-Path -LiteralPath $igLib)) { Write-Host 'FAIL: missing Integrity.ps1'; exit 2 }
. $igLib

if ($SelfTest) {
  if (-not (Invoke-IntegritySelfTest)) { exit 1 }
  exit 0
}

try {
  if ($Strict) {
    $r = Invoke-GspwIntegrityCheck -ProjectRoot $ProjectRoot -Quiet:$Quiet
  } else {
    $r = Invoke-GspwIntegrityCheck -ProjectRoot $ProjectRoot -WarnOnly -Quiet:$Quiet
  }
} catch {
  Write-Host ('FAIL: ' + $_.Exception.Message)
  exit 3
}

if ($r.Ok) { exit 0 }
if ($Strict) { exit 4 }
exit 0
