#Requires -Version 5.1
# Update-IntegrityManifest.ps1
# 维护者在合法修改关键脚本/策略后，重新生成 Docs/Current/integrity-manifest.json。
# 任何人拿到源码也可以运行本脚本；这不构成「只有密码才能改」。
# 写出 UTF-8 BOM。不调用模型。不能自动上传。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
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

$igLib = Join-Path $PSScriptRoot 'Integrity.ps1'
if (-not (Test-Path -LiteralPath $igLib)) { Write-Host 'FAIL: missing Integrity.ps1'; exit 2 }
. $igLib

if ($SelfTest) {
  Write-Host '==== Update-IntegrityManifest SelfTest ===='
  # Reuse Integrity self-test for hash roundtrip; do not overwrite real manifest in SelfTest
  if (-not (Invoke-IntegritySelfTest)) { exit 1 }
  Write-Host 'SELFTEST PASS（did not overwrite repo manifest）'
  exit 0
}

$man = New-GspwIntegrityManifestObject -ProjectRoot $ProjectRoot
if ($WhatIf) {
  Write-Host 'WHATIF：将写入完整性清单，文件数=' + $man.files.Count
  foreach ($f in $man.files) { Write-Host (' - {0} {1}' -f $f.path, $f.sha256) }
  exit 0
}
$path = Save-GspwIntegrityManifest -ProjectRoot $ProjectRoot -Manifest $man
Write-Host ('OK wrote {0} ({1} files)' -f $path, $man.files.Count)
exit 0
