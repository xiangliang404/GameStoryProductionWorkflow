#Requires -Version 5.1
<#
.SYNOPSIS
  对公开 MediaWiki / BWiki 页面尝试 raw、API、printable 或 render，并写出完整性字段。
.DESCRIPTION
  只用于公开可读页面。不绕过登录墙，不使用 Cookie / SESSDATA。
  正文按原始字节解码（RawContentStream），不要再信任未校对的 Content 字符串。MediaWiki raw/api 缺省 UTF-8；若声明 GBK/gb2312 则用代码页 936。SelfTest 含本地虚构中文字节圈证，不访问真实站点。
  默认最多再试 2 次（两次之间等待），仍失败则停止并如实记录。
  不承诺能处理所有站点、动态皮肤或带登录墙的页面。
  不能代替完整性门禁，也不能把本脚本当成「已滚动渲染页到底」。
  Register-LocalMaterials.ps1 -AttemptFetch 仍只是简单公开页探测，与本脚本不是一回事。
.PARAMETER Url
  原始页面 URL（可选）。若同时给了 WikiRoot 与 Title，优先用后两者构造请求。
.PARAMETER Title
  页面标题，可含中文；脚本会做 URL 编码。
.PARAMETER WikiRoot
  维基根，例如 https://example.invalid/xuanying 或 https://wiki.biligame.com/<wiki名>（不要把本仓库样例指向真实剧情页）。
.PARAMETER OutFile
  保存取回文本的路径；若已存在则不覆盖。
.PARAMETER ProjectRoot
  片子项目根目录。若同时提供 UrlId，可写入 intake/fetch/<UrlId>-完整性核验.md 草稿。
.PARAMETER UrlId
  与 URL 清单对应的 id，如 U-STORY。
.PARAMETER Method
  raw | api | printable | render。默认 raw。
.PARAMETER MaxRetries
  失败后再试的次数，默认 2，允许 0–2。总尝试次数 = 1 + MaxRetries。不要设得更高。
.PARAMETER RetryDelaySec
  两次重试之间的等待秒数，默认 8。
.PARAMETER RequestIntervalSec
  发起请求前的保守间隔秒数，默认 3。这不是对所有站点的官方限额。
.PARAMETER TimeoutSec
  单次请求超时，默认 30。
.PARAMETER WhatIf
  只打印计划中的最终请求 URL 与重试策略，不发起网络请求。
.PARAMETER SelfTest
  不访问任何真实站点：用虚构 example.invalid 构造请求，检查编码与参数，退出码 0 表示自检通过。
#>
param(
  [string]$Url = "",
  [string]$Title = "",
  [string]$WikiRoot = "",
  [string]$OutFile = "",
  [string]$ProjectRoot = "",
  [string]$UrlId = "",
  [ValidateSet('raw','api','printable','render')]
  [string]$Method = 'raw',
  [ValidateRange(0,2)]
  [int]$MaxRetries = 2,
  [int]$RetryDelaySec = 8,
  [int]$RequestIntervalSec = 3,
  [int]$TimeoutSec = 30,
  [switch]$WhatIf,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Continue'
$utf8 = New-Object System.Text.UTF8Encoding $true
$encLib = Join-Path $PSScriptRoot 'EncodingUtils.ps1'
if (-not (Test-Path -LiteralPath $encLib)) { Write-Host "FAIL: missing EncodingUtils.ps1"; exit 2 }
. $encLib
Set-Utf8ConsoleOutput
$cleanLib = Join-Path $PSScriptRoot 'WikiClean.ps1'
if (Test-Path -LiteralPath $cleanLib) { . $cleanLib }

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
  Initialize-ScriptUsageLog -ProjectRoot $ProjectRoot -ScriptName 'Get-WikiPageText.ps1' -ArgumentSummary $usageSummary -IsWhatIf:$usageWhatIf -IsSelfTest:$usageSelfTest
}

function Encode-Title([string]$t){
  return [System.Uri]::EscapeDataString($t)
}

function Get-WikiRootFromUrl([string]$pageUrl){
  try {
    $u = [System.Uri]$pageUrl
    $parts = $u.AbsolutePath.Trim('/').Split('/')
    if($u.Host -match 'biligame\.com' -and $parts.Count -ge 1){
      return ($u.Scheme + '://' + $u.Host + '/' + $parts[0])
    }
    $dir = $u.AbsolutePath
    if($dir -match '/index\.php'){ $dir = ($dir -replace '/index\.php.*','') }
    elseif($dir.Contains('/')){ $dir = $dir.Substring(0, $dir.LastIndexOf('/')) }
    return ($u.Scheme + '://' + $u.Host + $dir).TrimEnd('/')
  } catch { return "" }
}

function Get-TitleFromUrl([string]$pageUrl){
  try {
    $u = [System.Uri]$pageUrl
    $q = $u.Query.TrimStart('?')
    foreach($pair in $q.Split('&')){
      if($pair.StartsWith('title=')){ return [System.Uri]::UnescapeDataString($pair.Substring(6)) }
    }
    $leaf = $u.AbsolutePath.TrimEnd('/')
    $leaf = $leaf.Substring($leaf.LastIndexOf('/')+1)
    return [System.Uri]::UnescapeDataString($leaf.Replace('_',' '))
  } catch { return "" }
}

function Build-RequestUrl([string]$root,[string]$title,[string]$method){
  $enc = Encode-Title $title
  $root = $root.TrimEnd('/')
  switch($method){
    'raw' { return ($root + '/index.php?title=' + $enc + '&action=raw') }
    'api' { return ($root + '/api.php?action=parse&page=' + $enc + '&prop=wikitext|text&format=json') }
    'printable' { return ($root + '/index.php?title=' + $enc + '&printable=yes') }
    'render' { return ($root + '/index.php?title=' + $enc + '&action=render') }
    default { return ($root + '/index.php?title=' + $enc + '&action=raw') }
  }
}

function Get-FirstLast([string]$text){
  $lines = @()
  foreach($ln in ($text -split "`r?`n")){
    if(-not [string]::IsNullOrWhiteSpace($ln)){ $lines += $ln.Trim() }
  }
  $first = ''; $last = ''; $count = $lines.Count
  if($count -gt 0){ $first = $lines[0]; $last = $lines[$count-1] }
  $headings = @($lines | Where-Object { $_ -match '^(=+\s*.+\s*=+)$' -or $_ -match '^#{1,6}\s+' } | Select-Object -First 20)
  return @{ First=$first; Last=$last; NonEmpty=$count; Chars=$text.Length; Headings=($headings -join ' | ') }
}

function Write-Integrity([string]$path,[hashtable]$d){
  $head = $d.Headings
  if([string]::IsNullOrWhiteSpace($head)){ $head = '无 / 未适用' }
  $lines = @(
    '# 完整性核验',
    '',
    '| 字段 | 值 |',
    '|------|----|',
    ("| url_id | " + $d.UrlId + " |"),
    ("| 核验时间（Asia/Shanghai） | " + $d.Time + " |"),
    ("| 所用方法 | " + $d.Method + " |"),
    ("| 最终 URL | " + $d.FinalUrl + " |"),
    ("| 访问时间（Asia/Shanghai） | " + $d.Time + " |"),
    ("| 重试次数与原因 | " + $d.Retries + "；" + $d.RetryReason + " |"),
    '| 遇到 H5/播放器 | N-A（raw/API/printable/render 通常不执行页内播放器） |',
    '| 已绕过播放器并继续 | N-A |',
    '| 等到加载稳定 | N-A（非浏览器滚动路径） |',
    '| 滚动到底（连续两次稳定） | N-A（非浏览器滚动路径） |',
    ("| 首条标题或首行 | " + $d.First + " |"),
    ("| 末条标题或末行 | " + $d.Last + " |"),
    ("| 标题/小节清单（对照 TOC 或 wikitext 标题） | " + $head + " |"),
    ("| 字符数或行数 | chars=" + $d.Chars + "；non-empty-lines=" + $d.NonEmpty + " |"),
    ("| 保存路径 | " + $d.OutFile + " |"),
    ("| 状态 | " + $d.Status + " |"),
    ("| 缺了什么（PARTIAL/FAILED 必填） | " + $d.Missing + " |"),
    ("| 下一步回退 | " + $d.Next + " |"),
    '| 是否需要人提供首行+末行做加强核验 | 否（raw/API 结构核对通过时不必先要人给首末行）；结构存疑再抽查 |'
  )
  $dir = Split-Path -Parent $path
  if($dir -and -not (Test-Path -LiteralPath $dir)){ New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  if(Test-Path -LiteralPath $path){
    Write-Host "INTEGRITY EXISTS, not overwrite: $path"
    return
  }
  [System.IO.File]::WriteAllLines($path, $lines, $utf8)
  Write-Host "WROTE $path"
}

$now = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' Asia/Shanghai'
Write-Host "==== Get-WikiPageText ===="
Write-Host ("Time:   " + $now)
Write-Host ("Method: " + $Method)
Write-Host ("MaxRetries: " + $MaxRetries + "  RetryDelaySec: " + $RetryDelaySec + "  Interval: " + $RequestIntervalSec)

if($SelfTest){
  $WikiRoot = 'https://example.invalid/xuanying'
  $Title = '虚境回响/序章'
  $planRaw = Build-RequestUrl $WikiRoot $Title 'raw'
  $planApi = Build-RequestUrl $WikiRoot $Title 'api'
  $planPrn = Build-RequestUrl $WikiRoot $Title 'printable'
  $planRnd = Build-RequestUrl $WikiRoot $Title 'render'
  $encOk = $planRaw -match '%E8%99%9A%E5%A2%83%E5%9B%9E%E5%93%8D' -or $planRaw -match [System.Uri]::EscapeDataString('虚境回响')
  Write-Host "SELFTEST WikiRoot=$WikiRoot Title=$Title"
  Write-Host "PLAN raw        $planRaw"
  Write-Host "PLAN api        $planApi"
  Write-Host "PLAN printable  $planPrn"
  Write-Host "PLAN render     $planRnd"
  Write-Host "PLAN retries    max extra=$MaxRetries delay=${RetryDelaySec}s (no network in SelfTest)"
  if(-not $encOk){ Write-Host "SELFTEST FAIL: title encoding unexpected"; Exit-WithUsageLog 1 }
  if($planApi -notmatch 'api\.php' -or $planRaw -notmatch 'action=raw'){ Write-Host "SELFTEST FAIL: url shape"; Exit-WithUsageLog 1 }
  Write-Host "SELFTEST encoding: 按原始字节解码（本地虚构中文字节，不访问真实站点）"
  if(-not (Invoke-EncodingUtilsSelfTest)){ Write-Host "SELFTEST FAIL: encoding"; Exit-WithUsageLog 1 }
  if(-not (Get-Command Invoke-WikiCleanSelfTest -ErrorAction SilentlyContinue)){ Write-Host "SELFTEST FAIL: missing WikiClean.ps1"; Exit-WithUsageLog 1 }
  if(-not (Invoke-WikiCleanSelfTest)){ Write-Host "SELFTEST FAIL: WikiClean"; Exit-WithUsageLog 1 }
  Write-Host "SELFTEST PASS (no network request was made)"
  Exit-WithUsageLog 0
}

if(-not $Title -and $Url){ $Title = Get-TitleFromUrl $Url }
if(-not $WikiRoot -and $Url){ $WikiRoot = Get-WikiRootFromUrl $Url }
if(-not $Title -or -not $WikiRoot){
  Write-Host "FAIL: need -Title and -WikiRoot, or a parseable -Url"
  Exit-WithUsageLog 2
}

$finalUrl = Build-RequestUrl $WikiRoot $Title $Method
Write-Host "FINAL $finalUrl"

if($WhatIf){
  Write-Host "WHATIF: no network request. Would try up to $($MaxRetries+1) times with interval ${RequestIntervalSec}s and retry delay ${RetryDelaySec}s."
  Exit-WithUsageLog 0
}

# Optional HttpUtility for title parse only; request does not need it
$attempt = 0
$maxAttempts = 1 + $MaxRetries
$lastError = ''
$content = $null
$statusCode = ''
while($attempt -lt $maxAttempts){
  $attempt++
  if($RequestIntervalSec -gt 0){ Start-Sleep -Seconds $RequestIntervalSec }
  Write-Host "ATTEMPT $attempt/$maxAttempts"
  try {
    $resp = Invoke-WebRequest -Uri $finalUrl -UseBasicParsing -TimeoutSec $TimeoutSec -MaximumRedirection 3
    $statusCode = [string]$resp.StatusCode
    # 按原始字节解码（RawContentStream）。不要再信任未校对的 Content 字符串。
    $kind = 'mediawiki'
    if($Method -notin @('raw','api')){ $kind = 'utf8' }
    $content = Convert-HttpResponseToText -Response $resp -DefaultKind $kind
    if([string]::IsNullOrWhiteSpace($content)){
      $lastError = "blank-body status=$statusCode"
      Write-Host "BLANK $lastError"
      if($attempt -lt $maxAttempts){ Start-Sleep -Seconds $RetryDelaySec; continue }
    } else {
      $lastError = ''
      break
    }
  } catch {
    $lastError = $_.Exception.Message
    Write-Host "FAILED attempt $attempt :: $lastError"
    if($attempt -lt $maxAttempts){ Start-Sleep -Seconds $RetryDelaySec }
  }
}

$retriesDone = [Math]::Max(0, $attempt-1)
$retryReason = if($retriesDone -gt 0){ $lastError } else { '无' }
$ok = -not [string]::IsNullOrWhiteSpace($content)
$fl = @{ First=''; Last=''; NonEmpty=0; Chars=0; Headings='' }
if($ok){ $fl = Get-FirstLast $content }

$status = 'FAILED'
$missing = $lastError
$next = '停止并如实报告；可改方法或请人补全文'
if($ok){
  $status = 'COMPLETE'
  $missing = '无'
  $next = '进入完整性人工抽查（如需要）后登记材料清单'
}

if($ok -and $OutFile){
  if(Test-Path -LiteralPath $OutFile){
    Write-Host "OUTFILE EXISTS, not overwrite: $OutFile"
  } else {
    $od = Split-Path -Parent $OutFile
    if($od -and -not (Test-Path -LiteralPath $od)){ New-Item -ItemType Directory -Path $od -Force | Out-Null }
    [System.IO.File]::WriteAllText($OutFile, $content, $utf8)
    Write-Host "WROTE $OutFile chars=$($fl.Chars)"
  }
  if(Get-Command Write-WikiCleanDerived -ErrorAction SilentlyContinue){
    $cleanOut = Get-WikiCleanDerivedPath -OutFile $OutFile -ProjectRoot $ProjectRoot
    if($cleanOut){ [void](Write-WikiCleanDerived -RawText $content -OutFile $cleanOut) }
  }
}

if($ProjectRoot -and $UrlId){
  $integ = Join-Path $ProjectRoot ("intake\fetch\" + $UrlId + "-完整性核验.md")
  Write-Integrity $integ @{
    UrlId=$UrlId; Time=$now; Method=$Method; FinalUrl=$finalUrl
    Retries=$retriesDone; RetryReason=$retryReason
    First=$fl.First; Last=$fl.Last; Headings=$fl.Headings
    Chars=$fl.Chars; NonEmpty=$fl.NonEmpty
    OutFile=$(if($OutFile){$OutFile}else{'（未指定 OutFile）'})
    Status=$status; Missing=$missing; Next=$next
  }
}

Write-Host ("RESULT status=$status attempts=$attempt retries=$retriesDone http=$statusCode chars=$($fl.Chars)")
if($ok){ Exit-WithUsageLog 0 } else { Exit-WithUsageLog 1 }
