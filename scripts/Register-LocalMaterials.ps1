#Requires -Version 5.1
<#
.SYNOPSIS
  登记片子项目 intake/raw 下本地材料：路径、大小、UTC+本地时间、SHA256；可选对 url-manifest 简单公开 URL 试探（失败诚实）。
.NOTES
  不绕过登录墙；不解析复杂动态站；不覆盖 raw。
  AttemptFetch 只对 url-manifest 中 attempt_fetch=yes 的简单公开 URL 做探测，不能完整获取 MediaWiki/BWiki 或带播放器的渲染页，也不能代替 intake-url-fulltext 与完整性核验。维基全文请用 Get-WikiPageText.ps1 或人工回退。
  试探下载按原始字节解码（RawContentStream），不要再信任未校对的 Content 字符串。写出 UTF-8 BOM。SelfTest 只做本地虚构中文字节圈证，不访问真实站点。
#>
param(
  [string]$ProjectRoot = "",
  [switch]$Scan,
  [switch]$AttemptFetch,
  [switch]$SelfTest
)

$ErrorActionPreference = "Continue"
$encLib = Join-Path $PSScriptRoot "EncodingUtils.ps1"
if (-not (Test-Path -LiteralPath $encLib)) { Write-Host "FAIL: missing EncodingUtils.ps1"; exit 2 }
. $encLib
Set-Utf8ConsoleOutput

$usageHere = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($usageHere)) { $usageHere = Split-Path -Parent $MyInvocation.MyCommand.Path }
$usageLib = Join-Path $usageHere 'UsageLog.ps1'
if (Test-Path -LiteralPath $usageLib) { . $usageLib }
elseif (-not (Get-Command Exit-WithUsageLog -ErrorAction SilentlyContinue)) {
  function Exit-WithUsageLog { param([int]$Code = 0, [string]$Summary = '') exit $Code }
}
if (Get-Command Initialize-ScriptUsageLog -ErrorAction SilentlyContinue) {
  $usageWhatIf = $false
  $usageSelfTest = $false
  if (Get-Variable -Name WhatIf -ErrorAction SilentlyContinue) { $usageWhatIf = [bool]$WhatIf }
  if (Get-Variable -Name SelfTest -ErrorAction SilentlyContinue) { $usageSelfTest = [bool]$SelfTest }
  $usageSummary = 'WhatIf=' + $(if ($usageWhatIf) { 'yes' } else { 'no' }) + '; SelfTest=' + $(if ($usageSelfTest) { 'yes' } else { 'no' })
  Initialize-ScriptUsageLog -ProjectRoot $ProjectRoot -ScriptName 'Register-LocalMaterials.ps1' -ArgumentSummary $usageSummary -IsWhatIf:$usageWhatIf -IsSelfTest:$usageSelfTest
}

if ($SelfTest) {
  Write-Host "==== Register-LocalMaterials SelfTest ===="
  Write-Host "SELFTEST：按原始字节解码；本地虚构中文字节圈证，不访问真实站点。"
  if (-not (Invoke-EncodingUtilsSelfTest)) { Write-Host "SELFTEST FAIL"; Exit-WithUsageLog 1 }
  Write-Host "SELFTEST PASS (no network request was made)"
  Exit-WithUsageLog 0
}
function Get-Sha256([string]$Path) {
  try {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
  } catch { return "ERROR" }
}

if (-not (Test-Path -LiteralPath $ProjectRoot)) {
  Write-Error "ProjectRoot not found: $ProjectRoot"
  Exit-WithUsageLog 2
}

$rawRoot = Join-Path $ProjectRoot "intake\raw"
$derived = Join-Path $ProjectRoot "intake\derived"
$manifest = Join-Path $ProjectRoot "intake\材料清单.md"
$urlMan = Join-Path $ProjectRoot "intake\url-manifest.md"
New-Item -ItemType Directory -Force -Path $rawRoot, $derived, (Join-Path $rawRoot "text"), (Join-Path $rawRoot "images"), (Join-Path $rawRoot "videos"), (Join-Path $rawRoot "pages"), (Join-Path $rawRoot "paste") | Out-Null

$now = Get-Date
$nowStr = $now.ToString("yyyy-MM-dd HH:mm:ss") + " Asia/Shanghai"

if ($Scan) {
  $files = @()
  if (Test-Path -LiteralPath $rawRoot) {
    $files = Get-ChildItem -LiteralPath $rawRoot -Recurse -File -ErrorAction SilentlyContinue
  }
  $lines = @()
  $lines += "# 材料清单（脚本生成草稿，请人工复核）"
  $lines += ""
  $lines += "生成时间: $nowStr"
  $lines += ""
  $lines += "| media_id | type | raw_path | source_url | obtained_at | sha256 | bytes | derived_path | status |"
  $lines += "|----------|------|----------|------------|-------------|--------|-------|--------------|--------|"
  $i = 1
  foreach ($f in $files) {
    $rel = $f.FullName.Substring((Resolve-Path -LiteralPath $ProjectRoot).Path.Length).TrimStart('\')
    $ext = $f.Extension.ToLowerInvariant()
    $type = "other"
    if ($ext -in @(".png",".jpg",".jpeg",".webp",".gif")) { $type = "image" }
    elseif ($ext -in @(".mp4",".mkv",".webm",".mov")) { $type = "video" }
    elseif ($ext -in @(".txt",".md")) { $type = "text" }
    elseif ($ext -in @(".html",".htm")) { $type = "page" }
    $hash = Get-Sha256 $f.FullName
    $mid = "MED-" + $i.ToString("000")
    $lines += "| $mid | $type | $rel | | $nowStr | $hash | $($f.Length) | | registered |"
    $i++
  }
  if ($files.Count -eq 0) {
    $lines += "| MED-000 | note | intake/raw/ | | $nowStr | | 0 | | empty-raw |"
  }
  $utf8BOM = New-Object System.Text.UTF8Encoding $true
  [System.IO.File]::WriteAllLines($manifest, $lines, $utf8BOM)
  Write-Host "WROTE $manifest items=$($files.Count)"
}

if ($AttemptFetch) {
  if (-not (Test-Path -LiteralPath $urlMan)) {
    Write-Host "SKIP AttemptFetch: url-manifest.md missing"
  } else {
    $content = Get-Content -LiteralPath $urlMan -Encoding UTF8 -Raw
    $rows = [regex]::Matches($content, '\|\s*(U-[^|]+)\|\s*(https?://[^|]+)\|[^\|]*\|\s*yes\s*\|')
    $pagesDir = Join-Path $rawRoot "pages"
    New-Item -ItemType Directory -Force -Path $pagesDir | Out-Null
    $log = Join-Path $ProjectRoot "intake\fetch-log.md"
    $logLines = @("# fetch-log", "", "time: $nowStr", "")
    foreach ($m in $rows) {
      $uid = $m.Groups[1].Value.Trim()
      $url = $m.Groups[2].Value.Trim()
      Write-Host "ATTEMPT $uid $url"
      try {
        $resp = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 20 -MaximumRedirection 3
        $out = Join-Path $pagesDir ($uid + ".html")
        # do not overwrite if exists
        if (Test-Path -LiteralPath $out) {
          $logLines += "- $uid EXISTS skip overwrite"
        } else {
          # 按原始字节解码（RawContentStream）。不要再信任未校对的 Content 字符串。写出 UTF-8 BOM。
          $body = Convert-HttpResponseToText -Response $resp -DefaultKind utf8
          Write-Utf8BomFile -Path $out -Text $body
          $logLines += "- $uid OK status=$($resp.StatusCode) bytes=$($resp.RawContentLength) -> $out"
        }
      } catch {
        $logLines += "- $uid FAILED :: $($_.Exception.Message)"
        Write-Host "FAILED $uid"
      }
    }
    if ($rows.Count -eq 0) { $logLines += "- no rows with attempt_fetch=yes and http URL" }
    [System.IO.File]::WriteAllLines($log, $logLines, (New-Object System.Text.UTF8Encoding $true))
    Write-Host "WROTE $log"
  }
}

Write-Host "DONE Register-LocalMaterials"
Exit-WithUsageLog 0
