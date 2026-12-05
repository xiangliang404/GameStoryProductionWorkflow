#Requires -Version 5.1
# Integrity.ps1
# 关键脚本与策略文件的 SHA256 清单核对。用于发现意外改动；不是反篡改 DRM，也不能防止有人改掉检查器本身。
# 写出 UTF-8 BOM。不调用模型。不能自动上传。本文件供其他脚本点源。
# 也可：powershell -File .\scripts\Integrity.ps1 -SelfTest

$script:GspwIntegritySchema = 'gspw-integrity-manifest/v1'

function Get-GspwRepoRootFromIntegrity {
  $here = $PSScriptRoot
  if ([string]::IsNullOrWhiteSpace($here)) {
    $here = Split-Path -Parent $MyInvocation.MyCommand.Path
  }
  return [System.IO.Path]::GetFullPath((Join-Path $here '..'))
}

function Get-GspwIntegrityManifestPath {
  param([string]$ProjectRoot = "")
  $root = $ProjectRoot
  if ([string]::IsNullOrWhiteSpace($root)) { $root = Get-GspwRepoRootFromIntegrity }
  return (Join-Path $root 'Docs\Current\integrity-manifest.json')
}

function Get-GspwIntegrityDefaultRelativePaths {
  return @(
    'Docs\Current\content-policy.json',
    'scripts\ContentPolicy.ps1',
    'scripts\Start-ContentPolicy.ps1',
    'scripts\Integrity.ps1',
    'scripts\Start-IntegrityCheck.ps1',
    'scripts\Update-IntegrityManifest.ps1',
    'scripts\Locale.ps1',
    'Locale.ps1',
    'scripts\Start-LanguageSelect.ps1',
    'Start-LanguageSelect.ps1',
    'scripts\Start-FirstRunGuide.ps1',
    'scripts\Start-BackupConsent.ps1',
    'scripts\Start-HabitProcess.ps1',
    'scripts\Start-DirectionPicker.ps1',
    'scripts\EncodingUtils.ps1'
  )
}

function Get-GspwFileSha256Hex {
  param([Parameter(Mandatory = $true)][string]$Path)
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try {
    $fs = [System.IO.File]::OpenRead($Path)
    try {
      $hash = $sha.ComputeHash($fs)
      return ([BitConverter]::ToString($hash) -replace '-', '').ToLowerInvariant()
    } finally { $fs.Dispose() }
  } finally { $sha.Dispose() }
}

function New-GspwIntegrityManifestObject {
  param(
    [string]$ProjectRoot = "",
    [string[]]$RelativePaths = $null
  )
  $root = $ProjectRoot
  if ([string]::IsNullOrWhiteSpace($root)) { $root = Get-GspwRepoRootFromIntegrity }
  if ($null -eq $RelativePaths -or $RelativePaths.Count -eq 0) {
    $RelativePaths = Get-GspwIntegrityDefaultRelativePaths
  }
  $files = @()
  foreach ($rel in $RelativePaths) {
    $full = Join-Path $root $rel
    if (-not (Test-Path -LiteralPath $full)) {
      throw ("清单生成失败，缺少文件：{0}" -f $rel)
    }
    $files += [pscustomobject]@{
      path   = ($rel -replace '\\', '/')
      sha256 = (Get-GspwFileSha256Hex -Path $full)
      bytes  = ([System.IO.FileInfo]$full).Length
    }
  }
  return [pscustomobject]@{
    schema      = $script:GspwIntegritySchema
    generatedAt = (Get-Date).ToUniversalTime().ToString('o')
    note        = 'SHA256 of critical scripts/policy. Regenerate with scripts/Update-IntegrityManifest.ps1 after legitimate edits. Not DRM; checker itself can be edited.'
    files       = $files
  }
}

function Save-GspwIntegrityManifest {
  param(
    [string]$ProjectRoot = "",
    [Parameter(Mandatory = $true)]$Manifest
  )
  $path = Get-GspwIntegrityManifestPath -ProjectRoot $ProjectRoot
  $dir = Split-Path -Parent $path
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  $json = ($Manifest | ConvertTo-Json -Depth 8)
  if (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue) {
    Write-Utf8BomFile -Path $path -Text $json
  } else {
    $enc = New-Object System.Text.UTF8Encoding $true
    [System.IO.File]::WriteAllText($path, $json, $enc)
  }
  return $path
}

function Invoke-GspwIntegrityCheck {
  param(
    [string]$ProjectRoot = "",
    [switch]$WarnOnly,
    [switch]$Quiet
  )
  $root = $ProjectRoot
  if ([string]::IsNullOrWhiteSpace($root)) { $root = Get-GspwRepoRootFromIntegrity }
  $manifestPath = Get-GspwIntegrityManifestPath -ProjectRoot $root
  if (-not (Test-Path -LiteralPath $manifestPath)) {
    $msg = "缺少完整性清单：Docs/Current/integrity-manifest.json。维护者可运行 scripts/Update-IntegrityManifest.ps1 生成。"
    if ($WarnOnly) {
      if (-not $Quiet) { Write-Host ('INTEGRITY WARN: ' + $msg) }
      return [pscustomobject]@{ Ok = $false; MissingManifest = $true; Mismatches = @() }
    }
    throw $msg
  }
  $raw = $null
  if (Get-Command Read-Utf8File -ErrorAction SilentlyContinue) { $raw = Read-Utf8File -Path $manifestPath }
  else { $raw = [System.IO.File]::ReadAllText($manifestPath, (New-Object System.Text.UTF8Encoding $false)) }
  $manifest = $raw | ConvertFrom-Json
  $mismatches = @()
  foreach ($f in $manifest.files) {
    $rel = ([string]$f.path) -replace '/', '\'
    $full = Join-Path $root $rel
    if (-not (Test-Path -LiteralPath $full)) {
      $mismatches += [pscustomobject]@{ path = $f.path; reason = 'missing' }
      continue
    }
    $got = Get-GspwFileSha256Hex -Path $full
    $expect = ([string]$f.sha256).ToLowerInvariant()
    if ($got -ne $expect) {
      $mismatches += [pscustomobject]@{ path = $f.path; reason = 'hash-mismatch'; expected = $expect; got = $got }
    }
  }
  if ($mismatches.Count -eq 0) {
    if (-not $Quiet) { Write-Host 'INTEGRITY OK：关键文件与清单一致。' }
    return [pscustomobject]@{ Ok = $true; MissingManifest = $false; Mismatches = @() }
  }
  if (-not $Quiet) {
    Write-Host 'INTEGRITY WARN：下列关键文件与 Docs/Current/integrity-manifest.json 不一致（或缺失）。'
    Write-Host '若你刚做了合法修改，请运行 scripts/Update-IntegrityManifest.ps1 更新清单。'
    Write-Host '这不是不可绕过的保护：改掉检查器或清单即可跳过。公开仓库也无法彻底反编译。'
    foreach ($m in $mismatches) {
      Write-Host (' - {0} ({1})' -f $m.path, $m.reason)
    }
  }
  if (-not $WarnOnly) {
    throw 'INTEGRITY_MISMATCH'
  }
  return [pscustomobject]@{ Ok = $false; MissingManifest = $false; Mismatches = $mismatches }
}

function Invoke-IntegritySelfTest {
  Write-Host '==== Integrity.ps1 SelfTest ===='
  $fail = @()
  $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('gspw-ig-selftest-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path (Join-Path $tmp 'Docs\Current') -Force | Out-Null
  New-Item -ItemType Directory -Path (Join-Path $tmp 'scripts') -Force | Out-Null
  try {
    $sample = Join-Path $tmp 'scripts\sample.txt'
    $enc = New-Object System.Text.UTF8Encoding $true
    [System.IO.File]::WriteAllText($sample, "hello-integrity`n", $enc)
    $man = [pscustomobject]@{
      schema = $script:GspwIntegritySchema
      generatedAt = (Get-Date).ToUniversalTime().ToString('o')
      note = 'selftest'
      files = @(
        [pscustomobject]@{
          path = 'scripts/sample.txt'
          sha256 = (Get-GspwFileSha256Hex -Path $sample)
          bytes = ([System.IO.FileInfo]$sample).Length
        }
      )
    }
    $null = Save-GspwIntegrityManifest -ProjectRoot $tmp -Manifest $man
    $r1 = Invoke-GspwIntegrityCheck -ProjectRoot $tmp -WarnOnly -Quiet
    if (-not $r1.Ok) { $fail += 'clean check should pass' }
    [System.IO.File]::WriteAllText($sample, "tampered`n", $enc)
    $r2 = Invoke-GspwIntegrityCheck -ProjectRoot $tmp -WarnOnly -Quiet
    if ($r2.Ok) { $fail += 'tamper should fail' }
  } finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
  }
  if ($fail.Count -gt 0) {
    Write-Host 'SELFTEST FAIL:'
    foreach ($f in $fail) { Write-Host (' - ' + $f) }
    return $false
  }
  Write-Host 'Integrity SELFTEST PASS（no network request was made）'
  return $true
}

if ($MyInvocation.InvocationName -ne '.' -and $args -contains '-SelfTest') {
  $encLib = Join-Path $PSScriptRoot 'EncodingUtils.ps1'
  if ((Test-Path -LiteralPath $encLib) -and -not (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue)) { . $encLib }
  if (Invoke-IntegritySelfTest) { exit 0 } else { exit 1 }
}
