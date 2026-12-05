#Requires -Version 5.1
<#
.SYNOPSIS
  从公开网站下载声明范围内一整章的剧情原文，并写维护记录。
.DESCRIPTION
  情形 I / 原文整理选项。用途是 Wiki/站点正文的整理、校对与维护，不是解说引用。
  解说、口播、分析卡、审核稿、引用仍绝对禁止整段复制歌词/对白作“引用”（仅允许短摘录+定位，遵守版权）。
  这些原文不得再整段贴进口播稿、引用段或解说文案当成引用。
  走完下载不等于已校对完整，也不等于已上架，更不等于已分析。
  一章不得偷偷当全作；全作必须分批。
  选段摘录仍不得标成整章已获取。不得把选段标成全文。
  复用 Get-WikiPageText.ps1 的公开页获取方法，不另写一套纯渲染爬虫，不使用 Cookie / SESSDATA。
  不能自动上传。不调用模型。不覆盖 intake/raw 原文件。维护次写到新的次序目录。
  批量中单页失败必须可见；不得因部分成功就声称整章 COMPLETE。
  章节范围必须声明。若给目录页：只提取明确属于本章的链接或同标题前缀子页，并把将下载清单写入记录；不确定就停下请人确认清单，禁止漫游整个站。
  下载结果可供情形 H 继续拼合或导出，但本选项本身先完成整章下载与维护记录。
.PARAMETER ProjectRoot
  片子项目根目录。正式运行须提供；SelfTest 可省略。
.PARAMETER ChapterId
  本章标识，例如 CH00。范围声明的一部分。
.PARAMETER Scope
  范围声明，默认「一章」。写「全作」时必须分批，本脚本一次仍只处理声明的这一批/这一章。
.PARAMETER SectionId
  可选节次。
.PARAMETER JobId
  可选作业编号。省略时按章节与次序自动生成。
.PARAMETER Url
  单页 URL。
.PARAMETER Title
  单页或本章标题前缀（与 WikiRoot 一起用）。目录过滤时也用作「明确属于本章」的标题前缀。
.PARAMETER WikiRoot
  维基根，例如 https://example.invalid/xuanying（不要把本仓库样例指向真实剧情页）。
.PARAMETER UrlList
  多个页面 URL，可用换行、分号或逗号分隔。
.PARAMETER TitleList
  多个页面标题，可用换行、分号或逗号分隔；须同时提供 WikiRoot。
.PARAMETER ListFile
  清单文件。每行一个 URL，或「title 页面标题」，或「url 地址」。# 开头为注释。
.PARAMETER TocUrl
  可选章节目录 URL。仅在未提供 UrlList/TitleList/ListFile/单页时用来提取本章清单。不确定则停止。
.PARAMETER Method
  raw | api | printable | render。交给 Get-WikiPageText.ps1，默认 raw。
.PARAMETER Maintain
  维护模式：若存在上次本地稿，则写对照记录（文件哈希、行数、首末行是否变化）。不要把大段对白差异贴进记录。
.PARAMETER OutDir
  输出目录。默认在 intake/derived/chapter-plot/<ChapterId>/<JobId>/。
.PARAMETER MaxRetries
  失败后再试的次数，默认 2，允许 0–2。不要设得更高。
.PARAMETER RetryDelaySec
  两次重试之间的等待秒数，默认 8。
.PARAMETER RequestIntervalSec
  页与页之间、以及交给单页脚本的保守间隔秒数，默认 3。
.PARAMETER TimeoutSec
  单次请求超时，默认 30。
.PARAMETER WhatIf
  只打印声明范围与将下载清单，不发起网络请求。
.PARAMETER SelfTest
  不访问任何真实站点：只用虚构 example.invalid / 虚境回响占位检查编码、清单过滤、维护对照与参数，退出码 0 表示自检通过。
#>
param(
  [string]$ProjectRoot = "",
  [string]$ChapterId = "",
  [string]$Scope = "一章",
  [string]$SectionId = "",
  [string]$JobId = "",
  [string]$Url = "",
  [string]$Title = "",
  [string]$WikiRoot = "",
  [string]$UrlList = "",
  [string]$TitleList = "",
  [string]$ListFile = "",
  [string]$TocUrl = "",
  [ValidateSet('raw','api','printable','render')]
  [string]$Method = 'raw',
  [switch]$Maintain,
  [string]$OutDir = "",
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
$scriptPath = $MyInvocation.MyCommand.Path
$here = Split-Path -Parent $scriptPath
$wikiScript = Join-Path $here 'Get-WikiPageText.ps1'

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
  Initialize-ScriptUsageLog -ProjectRoot $ProjectRoot -ScriptName 'Get-ChapterPlotText.ps1' -ArgumentSummary $usageSummary -IsWhatIf:$usageWhatIf -IsSelfTest:$usageSelfTest
}

function Write-Info([string]$m){ Write-Host $m }
function Write-Utf8File([string]$path,[string]$text){
  $dir = Split-Path -Parent $path
  if($dir -and -not (Test-Path -LiteralPath $dir)){ New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  [System.IO.File]::WriteAllText($path, $text, $utf8)
}
function Split-List([string]$raw){
  $items = @()
  if([string]::IsNullOrWhiteSpace($raw)){ return $items }
  foreach($part in ($raw -split '[\r\n;,]+')){
    $t = $part.Trim()
    if($t){ $items += $t }
  }
  return $items
}
function Get-Sha256([string]$path){
  if(-not (Test-Path -LiteralPath $path)){ return '' }
  $sha = [System.Security.Cryptography.SHA256]::Create()
  $fs = [System.IO.File]::OpenRead($path)
  try {
    $hash = $sha.ComputeHash($fs)
    return ([BitConverter]::ToString($hash) -replace '-','')
  } finally { $fs.Close(); $sha.Dispose() }
}
function Get-FirstLastFromFile([string]$path){
  $r = @{ First=''; Last=''; NonEmpty=0; Chars=0 }
  if(-not (Test-Path -LiteralPath $path)){ return $r }
  $text = [System.IO.File]::ReadAllText($path, $utf8)
  $r.Chars = $text.Length
  $lines = @()
  foreach($ln in ($text -split "`r?`n")){
    if(-not [string]::IsNullOrWhiteSpace($ln)){ $lines += $ln.Trim() }
  }
  $r.NonEmpty = $lines.Count
  if($lines.Count -gt 0){ $r.First = $lines[0]; $r.Last = $lines[$lines.Count-1] }
  return $r
}
function Get-ChapterPrefix([string]$title,[string]$chapterId){
  if(-not [string]::IsNullOrWhiteSpace($title)){ return $title.Trim() }
  return $chapterId.Trim()
}
function Test-TitleBelongsToChapter([string]$pageTitle,[string]$prefix){
  if([string]::IsNullOrWhiteSpace($pageTitle) -or [string]::IsNullOrWhiteSpace($prefix)){ return $false }
  $t = $pageTitle.Trim().Replace('_',' ')
  $p = $prefix.Trim().Replace('_',' ')
  if($t -eq $p){ return $true }
  if($t.StartsWith($p + '/')){ return $true }
  if($t.StartsWith($p + ':')){ return $true }
  return $false
}
function Convert-WikiTitle([string]$raw){
  if([string]::IsNullOrWhiteSpace($raw)){ return '' }
  $t = $raw.Trim()
  try { $t = [System.Uri]::UnescapeDataString($t) } catch { }
  return $t.Replace('_',' ').Trim()
}
function Select-ChapterLinksFromText([string]$text,[string]$prefix){
  $kept = @()
  $rejected = @()
  $seen = @{}
  $candidates = @()
  if($text){
    $ms = [regex]::Matches($text, '\[\[([^\]|]+?)(?:\|[^\]]+)?\]\]')
    foreach($m in $ms){ $candidates += (Convert-WikiTitle $m.Groups[1].Value) }
    $ms2 = [regex]::Matches($text, '(?i)(?:\?title=|/wiki/)([^"''\s|<\]&]+)')
    foreach($m in $ms2){ $candidates += (Convert-WikiTitle $m.Groups[1].Value) }
  }
  foreach($c in $candidates){
    if([string]::IsNullOrWhiteSpace($c)){ continue }
    if($c -match '^(Special|File|Category|Template|Help|User|Talk):'){ continue }
    if($seen.ContainsKey($c)){ continue }
    $seen[$c] = $true
    if(Test-TitleBelongsToChapter $c $prefix){
      $kept += ,@{ Title=$c; Source='toc-prefix' }
    } else {
      $rejected += $c
    }
  }
  $status = 'OK'
  $reason = '无'
  if($kept.Count -eq 0){
    $status = 'NEED_CONFIRM'
    if($rejected.Count -gt 0){
      $reason = '目录中没有明确属于本章的链接，请人确认清单；禁止漫游整个站'
    } else {
      $reason = '目录中未解析到可用链接，请人确认清单；禁止漫游整个站'
    }
  }
  $result = New-Object System.Collections.Hashtable
  $result['Status'] = $status
  $result['Reason'] = $reason
  $result['Kept'] = $kept
  $result['Rejected'] = $rejected
  return $result
}
function New-PageItem([string]$kind,[string]$value,[string]$wikiRoot){
  $item = @{ Kind=$kind; Url=''; Title=''; WikiRoot=$wikiRoot }
  if($kind -eq 'url'){
    $item.Url = $value
  } else {
    $item.Title = $value
    $item.WikiRoot = $wikiRoot
  }
  return $item
}
function Read-ListFile([string]$path,[string]$wikiRoot){
  $items = @()
  $lines = [System.IO.File]::ReadAllLines($path, $utf8)
  foreach($ln in $lines){
    $t = $ln.Trim()
    if(-not $t -or $t.StartsWith('#')){ continue }
    if($t -match '^(?i)title\s+(.+)$'){ $items += (New-PageItem 'title' $Matches[1].Trim() $wikiRoot); continue }
    if($t -match '^(?i)url\s+(.+)$'){ $items += (New-PageItem 'url' $Matches[1].Trim() $wikiRoot); continue }
    if($t -match '^https?://'){ $items += (New-PageItem 'url' $t $wikiRoot); continue }
    $items += (New-PageItem 'title' $t $wikiRoot)
  }
  return $items
}
function Get-SafeFileName([string]$name){
  if([string]::IsNullOrWhiteSpace($name)){ return 'page' }
  $n = $name
  foreach($ch in [IO.Path]::GetInvalidFileNameChars()){ $n = $n.Replace([string]$ch, '_') }
  $n = ($n -replace '\s','-')
  if($n.Length -gt 80){ $n = $n.Substring(0,80) }
  return $n
}
function Invoke-WikiPage([hashtable]$page,[string]$outFile,[switch]$NoNetwork){
  if(-not (Test-Path -LiteralPath $wikiScript)){
    return @{ Ok=$false; Code=2; Status='FAILED'; Error='找不到 Get-WikiPageText.ps1' }
  }
  if($NoNetwork){
    return @{ Ok=$true; Code=0; Status='PLANNED'; Error='WhatIf：未发起网络请求' }
  }
  $argList = @(
    '-NoProfile','-ExecutionPolicy','Bypass','-File', $wikiScript,
    '-Method', $Method,
    '-MaxRetries', ([string]$MaxRetries),
    '-RetryDelaySec', ([string]$RetryDelaySec),
    '-RequestIntervalSec', ([string]$RequestIntervalSec),
    '-TimeoutSec', ([string]$TimeoutSec),
    '-OutFile', $outFile
  )
  if($page.Url){ $argList += @('-Url', $page.Url) }
  if($page.Title){ $argList += @('-Title', $page.Title) }
  if($page.WikiRoot){ $argList += @('-WikiRoot', $page.WikiRoot) }
  $p = Start-Process -FilePath 'powershell.exe' -ArgumentList $argList -Wait -PassThru -NoNewWindow
  $code = $p.ExitCode
  $ok = ($code -eq 0 -and (Test-Path -LiteralPath $outFile))
  $st = if($ok){ 'COMPLETE' } elseif(Test-Path -LiteralPath $outFile){ 'PARTIAL' } else { 'FAILED' }
  return @{ Ok=$ok; Code=$code; Status=$st; Error=$(if($ok){'无'}else{"Get-WikiPageText exit=$code"}) }
}
function Find-PreviousRun([string]$chapterRoot,[string]$currentDir){
  if(-not (Test-Path -LiteralPath $chapterRoot)){ return '' }
  $dirs = @(Get-ChildItem -LiteralPath $chapterRoot -Directory | Sort-Object LastWriteTime, Name)
  $prev = ''
  foreach($d in $dirs){
    if($d.FullName -eq $currentDir){ continue }
    $pages = Join-Path $d.FullName 'pages'
    if(Test-Path -LiteralPath $pages){ $prev = $d.FullName }
  }
  return $prev
}
function Write-MaintainCompare([string]$path,[string]$prevDir,[string]$currPages,[object[]]$pages){
  $rows = @()
  $rows += '# 整章维护对照记录'
  $rows += ''
  $rows += '只比较文件哈希、行数、首行与末行是否变化。不要把大段对白差异贴进本记录。走完下载不等于已校对完整。不能自动上传。'
  $rows += ''
  $rows += '| 页 | 上次本地稿 | 本次稿 | 哈希是否变化 | 行数(上次/本次) | 首行是否变化 | 末行是否变化 | 说明 |'
  $rows += '|----|------------|--------|--------------|-----------------|--------------|--------------|------|'
  foreach($pg in $pages){
    $curr = $pg.OutFile
    $leaf = Split-Path -Leaf $curr
    $old = ''
    if($prevDir){ $old = Join-Path (Join-Path $prevDir 'pages') $leaf }
    $hasOld = $old -and (Test-Path -LiteralPath $old)
    $hasNew = $curr -and (Test-Path -LiteralPath $curr)
    $oldHash = if($hasOld){ Get-Sha256 $old } else { '' }
    $newHash = if($hasNew){ Get-Sha256 $curr } else { '' }
    $oldFL = if($hasOld){ Get-FirstLastFromFile $old } else { @{ First=''; Last=''; NonEmpty=0 } }
    $newFL = if($hasNew){ Get-FirstLastFromFile $curr } else { @{ First=''; Last=''; NonEmpty=0 } }
    $hashCh = if(-not $hasOld){ '无上次稿' } elseif(-not $hasNew){ '本次缺页' } elseif($oldHash -eq $newHash){ '否' } else { '是' }
    $firstCh = if(-not $hasOld -or -not $hasNew){ '不适用' } elseif($oldFL.First -eq $newFL.First){ '否' } else { '是' }
    $lastCh = if(-not $hasOld -or -not $hasNew){ '不适用' } elseif($oldFL.Last -eq $newFL.Last){ '否' } else { '是' }
    $note = '仅记录是否变化，不粘贴正文差异'
    $rows += ('| ' + $pg.Id + ' | ' + $(if($hasOld){$leaf}else{'无'}) + ' | ' + $(if($hasNew){$leaf}else{'缺页可见'}) + ' | ' + $hashCh + ' | ' + $oldFL.NonEmpty + '/' + $newFL.NonEmpty + ' | ' + $firstCh + ' | ' + $lastCh + ' | ' + $note + ' |')
  }
  Write-Utf8File $path (($rows -join "`r`n") + "`r`n")
}

function Test-SelfTestPhrases(){
  $src = [System.IO.File]::ReadAllText($scriptPath, $utf8)
  $need = @(
    '原文整理选项',
    '情形 I',
    '整段复制歌词/对白作“引用”',
    '不得再整段贴进口播稿、引用段或解说文案当成引用',
    '走完下载不等于已校对完整',
    '一章不得偷偷当全作',
    '不能自动上传',
    '不得把选段标成全文',
    '不使用 Cookie / SESSDATA',
    '禁止漫游整个站'
  )
  foreach($n in $need){
    if($src -notlike ('*' + $n + '*')){ return "缺少短语：$n" }
  }
  return ''
}

Write-Info "==== Get-ChapterPlotText ===="
Write-Info ("Time:   " + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' Asia/Shanghai')
Write-Info ("Method: " + $Method + "  MaxRetries: $MaxRetries  Interval: $RequestIntervalSec")
Write-Info "原文整理选项（情形 I）。走完下载不等于已校对完整。不能自动上传。"


# --- Content policy gate ---
if (-not $SelfTest) {
  $cpLibGate = Join-Path $PSScriptRoot 'ContentPolicy.ps1'
  if ([string]::IsNullOrWhiteSpace($PSScriptRoot)) { $cpLibGate = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'ContentPolicy.ps1' }
  if (Test-Path -LiteralPath $cpLibGate) {
    . $cpLibGate
    $probe = (@($Title, $Scope, $Url, $ChapterId, $TitleList, $UrlList) -join ' ').Trim()
    if (-not [string]::IsNullOrWhiteSpace($probe)) {
      if (-not (Assert-GspwContentAllowed -Text $probe -ProjectRoot $ProjectRoot)) { exit 4 }
    }
  }
}

if($SelfTest){
  Write-Info "SELFTEST：只用虚构 example.invalid / 虚境回响占位，不访问真实站点，不调用模型，不能自动上传。"
  $phraseMiss = Test-SelfTestPhrases
  if($phraseMiss){ Write-Info ("SELFTEST FAIL: " + $phraseMiss); Exit-WithUsageLog 1 }
  if(-not (Test-Path -LiteralPath $wikiScript)){ Write-Info 'SELFTEST FAIL: 找不到 Get-WikiPageText.ps1'; Exit-WithUsageLog 1 }
  $pWiki = Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File', $wikiScript, '-SelfTest') -Wait -PassThru -NoNewWindow
  if($pWiki.ExitCode -ne 0){ Write-Info ("SELFTEST FAIL: Get-WikiPageText -SelfTest exit=" + $pWiki.ExitCode); Exit-WithUsageLog 1 }

  $prefix = '虚境回响/序章'
  $fakeToc = @"
[[虚境回响/序章]]
[[虚境回响/序章/第一场|第一场]]
[[虚境回响/第二章]]
[[其他作品/附录]]
"@
  $sel = Select-ChapterLinksFromText $fakeToc $prefix
  if($sel.Status -ne 'OK' -or $sel.Kept.Count -ne 2){ Write-Info 'SELFTEST FAIL: 目录过滤未只保留本章前缀子页'; Exit-WithUsageLog 1 }
  $titles = @($sel.Kept | ForEach-Object { $_.Title })
  if($titles -notcontains '虚境回响/序章' -or $titles -notcontains '虚境回响/序章/第一场'){ Write-Info 'SELFTEST FAIL: 本章链接缺失'; Exit-WithUsageLog 1 }
  if($sel.Rejected -notcontains '虚境回响/第二章' -or $sel.Rejected -notcontains '其他作品/附录'){ Write-Info 'SELFTEST FAIL: 非本章链接应被排除'; Exit-WithUsageLog 1 }

  $amb = Select-ChapterLinksFromText "[[其他作品/附录]]`n[[虚境回响/第二章]]" $prefix
  if($amb.Status -ne 'NEED_CONFIRM'){ Write-Info 'SELFTEST FAIL: 不确定清单时应停下请人确认'; Exit-WithUsageLog 1 }

  $tmp = Join-Path $env:TEMP ('gspw-chapter-selftest-' + [guid]::NewGuid().ToString('N'))
  $prevPages = Join-Path $tmp 'prev\pages'
  $currPages = Join-Path $tmp 'curr\pages'
  New-Item -ItemType Directory -Path $prevPages -Force | Out-Null
  New-Item -ItemType Directory -Path $currPages -Force | Out-Null
  Write-Utf8File (Join-Path $prevPages 'P01-xuanying-ch00.txt') "风铃在门廊轻响。`r`n（虚构占位，不是真实作品对白）`r`n"
  Write-Utf8File (Join-Path $currPages 'P01-xuanying-ch00.txt') "风铃在门廊轻响。`r`n雨停了。`r`n（虚构占位，不是真实作品对白）`r`n"
  $demoPages = @(@{ Id='P01'; OutFile=(Join-Path $currPages 'P01-xuanying-ch00.txt') })
  $cmp = Join-Path $tmp 'curr\维护对照记录.md'
  Write-MaintainCompare $cmp (Join-Path $tmp 'prev') $currPages $demoPages
  $cmpText = [System.IO.File]::ReadAllText($cmp, $utf8)
  if($cmpText -notmatch '哈希是否变化' -or $cmpText -notmatch '是' -or $cmpText -notmatch '不粘贴正文差异'){ Write-Info 'SELFTEST FAIL: 维护对照记录不完整'; Exit-WithUsageLog 1 }
  if($cmpText -match '雨停了'){ Write-Info 'SELFTEST FAIL: 对照记录不应粘贴正文差异'; Exit-WithUsageLog 1 }
  Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue

  Write-Info 'PLAN sample: https://example.invalid/xuanying/index.php?title=%E8%99%9A%E5%A2%83%E5%9B%9E%E5%93%8D/%E5%BA%8F%E7%AB%A0&action=raw'
  Write-Info 'SELFTEST PASS（no network request was made）'
  Exit-WithUsageLog 0
}

if(-not $Scope){ $Scope = '一章' }
if(-not $ChapterId -and -not $Title){
  Write-Info 'FAIL: 必须声明章节范围（提供 -ChapterId 或作为前缀的 -Title）。一章不得偷偷当全作。'
  Exit-WithUsageLog 2
}
if(-not $ChapterId){ $ChapterId = 'CH-UNSET' }

$pages = @()
$listSource = ''
if($ListFile){
  if(-not (Test-Path -LiteralPath $ListFile)){ Write-Info "FAIL: 找不到清单文件 $ListFile"; Exit-WithUsageLog 2 }
  $pages += Read-ListFile $ListFile $WikiRoot
  $listSource = 'ListFile'
}
if($UrlList){
  foreach($u in (Split-List $UrlList)){ $pages += (New-PageItem 'url' $u $WikiRoot) }
  if(-not $listSource){ $listSource = 'UrlList' } else { $listSource += '+UrlList' }
}
if($TitleList){
  if(-not $WikiRoot){ Write-Info 'FAIL: -TitleList 需要同时提供 -WikiRoot'; Exit-WithUsageLog 2 }
  foreach($t in (Split-List $TitleList)){ $pages += (New-PageItem 'title' $t $WikiRoot) }
  if(-not $listSource){ $listSource = 'TitleList' } else { $listSource += '+TitleList' }
}
if(-not $pages -and ($Url -or ($WikiRoot -and $Title))){
  if($Url){ $pages += (New-PageItem 'url' $Url $WikiRoot) }
  elseif($WikiRoot -and $Title){ $pages += (New-PageItem 'title' $Title $WikiRoot) }
  $listSource = 'single-page'
}

$tocUncertain = $false
$tocReason = ''
$tocRejected = @()
$prefix = Get-ChapterPrefix $Title $ChapterId

if(-not $pages -and $TocUrl){
  $listSource = 'TocUrl'
  if($WhatIf){
    Write-Info "WHATIF: 会先获取目录页 $TocUrl ，只提取明确属于本章（前缀：$prefix）的链接或同标题前缀子页；不确定则停下请人确认清单，禁止漫游整个站。不发起网络请求。"
    Write-Info 'WHATIF PASS'
    Exit-WithUsageLog 0
  }
}

# If only TocUrl and not WhatIf: fetch TOC page only (one page), then filter.
if(-not $pages -and $TocUrl -and -not $WhatIf){
  if(-not $ProjectRoot){ Write-Info 'FAIL: 按目录下载需要 -ProjectRoot，以便把目录与清单写入作业目录'; Exit-WithUsageLog 2 }
  $tocStage = Join-Path $ProjectRoot ('intake\derived\chapter-plot\_toc-staging')
  if(-not (Test-Path -LiteralPath $tocStage)){ New-Item -ItemType Directory -Path $tocStage -Force | Out-Null }
  $tocOut = Join-Path $tocStage ((Get-SafeFileName $ChapterId) + '-toc.txt')
  if(Test-Path -LiteralPath $tocOut){ Remove-Item -LiteralPath $tocOut -Force }
  $tocPage = New-PageItem 'url' $TocUrl $WikiRoot
  $tocRes = Invoke-WikiPage $tocPage $tocOut
  if(-not (Test-Path -LiteralPath $tocOut)){ Write-Info ("FAIL: 未能获取目录页，status=" + $tocRes.Status + ' ' + $tocRes.Error); Exit-WithUsageLog 1 }
  $tocText = [System.IO.File]::ReadAllText($tocOut, $utf8)
  $sel = Select-ChapterLinksFromText $tocText $prefix
  $tocRejected = @($sel.Rejected)
  if($sel.Status -ne 'OK'){
    $tocUncertain = $true
    $tocReason = $sel.Reason
    Write-Info ("STOP: " + $tocReason)
    Write-Info '请人确认清单后再用 -UrlList / -TitleList / -ListFile 运行。禁止漫游整个站。'
    Exit-WithUsageLog 2
  }
  foreach($k in $sel.Kept){
    if($WikiRoot){ $pages += (New-PageItem 'title' $k.Title $WikiRoot) }
    else { $pages += (New-PageItem 'title' $k.Title '') }
  }
  $listSource = 'TocUrl-filtered'
}

if(-not $pages){
  Write-Info 'FAIL: 没有可下载的页面清单。请提供 -UrlList / -TitleList / -ListFile，或单页 -Url / -WikiRoot+-Title，或可明确过滤的 -TocUrl。不确定就停下请人确认清单，禁止漫游整个站。'
  Exit-WithUsageLog 2
}

if(-not $JobId){
  $JobId = 'CPD-' + $ChapterId
}

$jobRoot = $OutDir
if(-not $jobRoot){
  if(-not $ProjectRoot){ Write-Info 'FAIL: 未指定 -OutDir 时必须提供 -ProjectRoot'; Exit-WithUsageLog 2 }
  $chapterRootDefault = Join-Path $ProjectRoot ('intake\derived\chapter-plot\' + $ChapterId)
  $seq = 1
  if(Test-Path -LiteralPath $chapterRootDefault){
    $existing = @(Get-ChildItem -LiteralPath $chapterRootDefault -Directory -ErrorAction SilentlyContinue)
    $seq = $existing.Count + 1
  }
  $runName = $JobId
  if($Maintain -or $seq -gt 1){ $runName = ('{0}-run-{1:D3}' -f $JobId, $seq) }
  $jobRoot = Join-Path $chapterRootDefault $runName
}
# 维护次写到新的次序目录：若目标已有 pages 且本次是 Maintain，改写到新目录
if($Maintain -and $ProjectRoot -and $OutDir){
  $pagesExist = Test-Path -LiteralPath (Join-Path $jobRoot 'pages')
  if($pagesExist){
    $parent = Split-Path -Parent $jobRoot
    $seq = 1
    if(Test-Path -LiteralPath $parent){ $seq = @(Get-ChildItem -LiteralPath $parent -Directory).Count + 1 }
    $jobRoot = Join-Path $parent (('{0}-run-{1:D3}' -f $JobId, $seq))
    Write-Info "Maintain: 改写到新的次序目录 $jobRoot （不覆盖上次本地稿）"
  }
}

Write-Info ("Scope=$Scope ChapterId=$ChapterId JobId=$JobId ListSource=$listSource Pages=$($pages.Count)")
Write-Info ("OutDir=$jobRoot")
if($Scope -match '全作'){ Write-Info '注意：范围写全作时必须分批；本脚本一次只处理当前声明的这一批。一章不得偷偷当全作。' }

if($WhatIf){
  Write-Info 'WHATIF: 不发起网络请求。计划中的页面：'
  $i=0
  foreach($pg in $pages){
    $i++
    $desc = if($pg.Url){ $pg.Url } else { ($pg.WikiRoot + ' :: ' + $pg.Title) }
    Write-Info ("  P{0:D2}  {1}  method=$Method  via Get-WikiPageText.ps1" -f $i, $desc)
  }
  Write-Info 'WHATIF: 不覆盖 intake/raw 原文件。不能自动上传。走完下载不等于已校对完整。'
  if($Maintain){ Write-Info 'WHATIF: 维护模式将在存在上次本地稿时写哈希/行数/首末行对照，不粘贴大段对白差异。' }
  Write-Info 'WHATIF PASS'
  Exit-WithUsageLog 0
}

if(-not $ProjectRoot -and -not $OutDir){ Write-Info 'FAIL: 需要 -ProjectRoot 或 -OutDir'; Exit-WithUsageLog 2 }

$pagesDir = Join-Path $jobRoot 'pages'
if(-not (Test-Path -LiteralPath $pagesDir)){ New-Item -ItemType Directory -Path $pagesDir -Force | Out-Null }

$results = @()
$idx = 0
$complete=0; $partial=0; $failed=0; $missing=0
foreach($pg in $pages){
  $idx++
  $id = ('P{0:D2}' -f $idx)
  $leafBase = if($pg.Title){ Get-SafeFileName $pg.Title } elseif($pg.Url){ Get-SafeFileName $pg.Url } else { $id }
  $outFile = Join-Path $pagesDir ($id + '-' + $leafBase + '.txt')
  if($idx -gt 1 -and $RequestIntervalSec -gt 0){ Start-Sleep -Seconds $RequestIntervalSec }
  Write-Info ("DOWNLOAD $id ...")
  $res = Invoke-WikiPage $pg $outFile
  $fl = Get-FirstLastFromFile $outFile
  $hash = Get-Sha256 $outFile
  if(-not (Test-Path -LiteralPath $outFile)){ $missing++; if($res.Status -eq 'COMPLETE'){ $res.Status='FAILED' } }
  switch($res.Status){
    'COMPLETE' { $complete++ }
    'PARTIAL' { $partial++ }
    default { $failed++ }
  }
  $results += @{
    Id=$id; Url=$pg.Url; Title=$pg.Title; WikiRoot=$pg.WikiRoot
    OutFile=$outFile; Status=$res.Status; Error=$res.Error
    Chars=$fl.Chars; NonEmpty=$fl.NonEmpty; First=$fl.First; Last=$fl.Last; Hash=$hash
  }
  Write-Info ("  status=$($res.Status) chars=$($fl.Chars) exit=$($res.Code)")
}

$jobStatus = 'FAILED'
if($complete -eq $pages.Count -and $pages.Count -gt 0 -and $failed -eq 0 -and $partial -eq 0 -and $missing -eq 0){
  $jobStatus = 'COMPLETE'
} elseif($complete -gt 0 -or $partial -gt 0){
  $jobStatus = 'PARTIAL'
} else {
  $jobStatus = 'FAILED'
}
# 不得因部分成功就声称整章 COMPLETE
if($jobStatus -ne 'COMPLETE'){ Write-Info "CHAPTER STATUS=$jobStatus（缺页可见；不得因部分成功声称整章 COMPLETE）" }
else { Write-Info 'CHAPTER STATUS=COMPLETE（仅表示声明清单内各页已下载；走完下载不等于已校对完整）' }

$now = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' Asia/Shanghai'

# 作业卡
$card = @(
  '# 整章剧情下载/维护作业卡',
  '',
  '| 字段 | 值 |',
  '|------|----|',
  ('| job_id | ' + $JobId + ' |'),
  '| 对应情形 | 情形 I（原文整理选项，不是解说引用） |',
  ('| ChapterId | ' + $ChapterId + ' |'),
  ('| 作业范围 | ' + $Scope + ' |'),
  ('| SectionId | ' + $(if($SectionId){$SectionId}else{'无'}) + ' |'),
  ('| 清单来源 | ' + $listSource + ' |'),
  ('| Method | ' + $Method + ' |'),
  ('| 维护模式 | ' + $(if($Maintain){'是'}else{'否'}) + ' |'),
  ('| 页数 | ' + $pages.Count + ' |'),
  ('| 下载状态 | ' + $jobStatus + ' |'),
  '| 走完下载不等于已校对完整 | 是 |',
  '| 不得再整段贴进口播稿、引用段或解说文案当成引用 | 是 |',
  '| 一章不得偷偷当全作 | 是 |',
  '| 选段摘录仍不得标成整章已获取 | 是 |',
  '| 不得把选段标成全文 | 是 |',
  '| 不能自动上传 | 是 |',
  '| 不覆盖 intake/raw 原文件 | 是 |',
  ('| 生成时间（Asia/Shanghai） | ' + $now + ' |'),
  '| 下一步工作流步骤 | 核对缺页；需要时可把本目录交给情形 H 继续拼合或导出；校对与上架仍须人工。 |',
  '',
  '本作业保存并整理声明范围内的整章剧情原文，用途是 Wiki/站点正文的整理、校对与维护，不是解说引用。'
) -join "`r`n"
Write-Utf8File (Join-Path $jobRoot '作业卡.md') ($card + "`r`n")

# 台账
$ledger = New-Object System.Collections.Generic.List[string]
[void]$ledger.Add('# 整章页清单与完整性台账')
[void]$ledger.Add('')
[void]$ledger.Add('状态只用 COMPLETE / PARTIAL / FAILED / 缺页可见。批量中单页失败必须可见。不得因部分成功就声称整章 COMPLETE。走完下载不等于已校对完整。')
[void]$ledger.Add('')
[void]$ledger.Add('| 页 | 标题或 URL | 状态 | 字符数 | 非空行数 | 首行（摘录定位，不作解说引用） | 末行（摘录定位，不作解说引用） | 哈希 | 缺了什么 |')
[void]$ledger.Add('|----|------------|------|--------|----------|--------------------------------|--------------------------------|------|----------|')
foreach($r in $results){
  $loc = if($r.Title){ $r.Title } else { $r.Url }
  $miss = if($r.Status -eq 'COMPLETE'){ '无' } else { $r.Error }
  $first = $r.First
  if($first -and $first.Length -gt 80){ $first = $first.Substring(0,80) + '…' }
  $last = $r.Last
  if($last -and $last.Length -gt 80){ $last = $last.Substring(0,80) + '…' }
  [void]$ledger.Add(('| ' + $r.Id + ' | ' + $loc + ' | ' + $r.Status + ' | ' + $r.Chars + ' | ' + $r.NonEmpty + ' | ' + $first + ' | ' + $last + ' | ' + $r.Hash + ' | ' + $miss + ' |'))
}
[void]$ledger.Add('')
[void]$ledger.Add(('汇总：COMPLETE={0} PARTIAL={1} FAILED={2} 缺页={3} 整章状态={4}' -f $complete,$partial,$failed,$missing,$jobStatus))
if($tocRejected.Count -gt 0){
  [void]$ledger.Add('')
  [void]$ledger.Add('目录中未纳入（不属于本章或无法确定，未下载）：')
  foreach($x in $tocRejected){ [void]$ledger.Add(('- ' + $x)) }
}
Write-Utf8File (Join-Path $jobRoot '页清单与完整性台账.md') (($ledger -join "`r`n") + "`r`n")

if($Maintain){
  $chapterRoot = Split-Path -Parent $jobRoot
  $prev = Find-PreviousRun $chapterRoot $jobRoot
  Write-MaintainCompare (Join-Path $jobRoot '维护对照记录.md') $prev $pagesDir $results
  Write-Info ("WROTE 维护对照记录.md  prev=" + $(if($prev){$prev}else{'无上次本地稿'}))
}

Write-Info "已写入作业目录（未调用模型，不能自动上传，不覆盖 intake/raw）：$jobRoot"
Write-Info ("RESULT status=$jobStatus complete=$complete partial=$partial failed=$failed missing=$missing")
if($jobStatus -eq 'COMPLETE'){ Exit-WithUsageLog 0 } elseif($jobStatus -eq 'PARTIAL'){ Exit-WithUsageLog 1 } else { Exit-WithUsageLog 1 }
