#Requires -Version 5.1
<#
.SYNOPSIS
  为公开 Wiki / 来源页建立「一条链接对应一段 Markdown 节选」的来源阅读索引。
.DESCRIPTION
  情形 J / 来源阅读索引。用途是对照阅读与来源追溯，不是解说引用。
  解说、口播、分析卡、审核稿、引用仍绝对禁止整段复制歌词/对白作“引用”（仅允许短摘录+定位，遵守版权）。
  这些节选不得再整段贴进口播稿、引用段或解说文案当成引用。
  一条链接对应一段节选；一个长页可拆成多条目，各自回链到同一页或具体锚点。
  切勿把整章塞进单一条目里当「一段节选」。
  走完提取不等于已校对，也不等于已读完，更不等于可引用进成片。
  未抓取到或不能确认的段落：保留链接并标节选缺失或待补，禁止猜写原文。
  情形 F 选段不得冒充本索引已齐；本索引也不得冒充情形 I 整章已下载完整。
  优先使用已有本地 raw / 整章下载文本再切段；否则复用 Get-WikiPageText.ps1。
  不另写一套纯渲染爬虫。不使用 Cookie / SESSDATA。不覆盖 intake/raw 原文件。
  不能自动上传。不调用模型。人工粘贴回退可用 -PasteFile。
#>
param(
  [string]$ProjectRoot = "",
  [string]$SourceId = "",
  [string]$IndexId = "SIX-001",
  [string]$Url = "",
  [string]$Title = "",
  [string]$WikiRoot = "",
  [string]$UrlList = "",
  [string]$ListFile = "",
  [string]$HeadingFilter = "",
  [ValidateSet('raw','api','printable','render')]
  [string]$Method = 'raw',
  [string]$PasteFile = "",
  [string]$OutDir = "",
  [string]$EvidenceId = "",
  [string]$UrlId = "",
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
  Initialize-ScriptUsageLog -ProjectRoot $ProjectRoot -ScriptName 'Build-WikiExcerptIndex.ps1' -ArgumentSummary $usageSummary -IsWhatIf:$usageWhatIf -IsSelfTest:$usageSelfTest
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
function Get-SafeFileName([string]$name){
  if([string]::IsNullOrWhiteSpace($name)){ return 'page' }
  $n = $name
  foreach($ch in [IO.Path]::GetInvalidFileNameChars()){ $n = $n.Replace([string]$ch, '_') }
  $n = ($n -replace '\s','-')
  if($n.Length -gt 80){ $n = $n.Substring(0,80) }
  return $n
}
function Convert-WikiSoft([string]$text){
  if(-not $text){ return '' }
  if(Get-Command Convert-WikiReadable -ErrorAction SilentlyContinue){
    $r = Convert-WikiReadable -Text $text
    return [string]$r.Text
  }
  $t = $text
  $t = [regex]::Replace($t, '\[\[([^\]|]+)\|([^\]]+)\]\]', '$2')
  $t = [regex]::Replace($t, '\[\[([^\]]+)\]\]', '$1')
  $t = $t.Replace("'''", '').Replace("''", '')
  $t = [regex]::Replace($t, '<[^>]+>', '')
  return $t.Trim()
}
function Get-HeadingAnchor([string]$heading){
  if([string]::IsNullOrWhiteSpace($heading)){ return '' }
  $h = $heading.Trim() -replace '\s+', '_'
  try { return [System.Uri]::EscapeDataString($h) } catch { return $h }
}
function Get-FirstLast([string]$text){
  $r = @{ First=''; Last=''; NonEmpty=0 }
  $lines = @()
  foreach($ln in ($text -split "`n")){
    if(-not [string]::IsNullOrWhiteSpace($ln)){ $lines += $ln.Trim() }
  }
  $r.NonEmpty = $lines.Count
  if($lines.Count -gt 0){ $r.First = $lines[0]; $r.Last = $lines[$lines.Count-1] }
  return $r
}
function Split-WikiParagraphs([string]$text,[string]$pageTitle,[string]$filter){
  $nl = [string][char]10
  $norm = ''
  if($text){ $norm = $text.Replace([string][char]13, $nl) }
  $rawLines = @()
  if($norm){ $rawLines = $norm -split $nl }

  $blocks = @()
  $currentHeading = $(if($pageTitle){$pageTitle}else{'（未标明节标题）'})
  $buf = @()

  foreach($ln in $rawLines){
    $s = $ln.TrimEnd()
    $isHeading = $false
    $newHeading = ''
    if($s -match '^(={2,})\s*(.+?)\s*\1$'){ $isHeading = $true; $newHeading = $Matches[2].Trim() }
    elseif($s -match '^#{1,6}\s+(.+)$'){ $isHeading = $true; $newHeading = $Matches[1].Trim() }

    if($isHeading){
      $chunk = ($buf -join $nl).Trim()
      if(-not [string]::IsNullOrWhiteSpace($chunk)){
        $blocks += ,@{ Heading=$currentHeading; Text=(Convert-WikiSoft $chunk) }
      }
      $buf = @()
      $currentHeading = $newHeading
      continue
    }
    if([string]::IsNullOrWhiteSpace($ln)){
      $chunk = ($buf -join $nl).Trim()
      if(-not [string]::IsNullOrWhiteSpace($chunk)){
        $blocks += ,@{ Heading=$currentHeading; Text=(Convert-WikiSoft $chunk) }
      }
      $buf = @()
      continue
    }
    $buf += $ln
  }
  $chunk = ($buf -join $nl).Trim()
  if(-not [string]::IsNullOrWhiteSpace($chunk)){
    $blocks += ,@{ Heading=$currentHeading; Text=(Convert-WikiSoft $chunk) }
  }

  $items = @()
  $para = 0
  $lastHeading = ''
  foreach($b in $blocks){
    $hd = [string]$b.Heading
    $body = [string]$b.Text
    if([string]::IsNullOrWhiteSpace($body)){ continue }
    if($filter -and ($hd -notlike ('*' + $filter + '*'))){ continue }
    if($hd -ne $lastHeading){ $para = 0; $lastHeading = $hd }
    $para++
    $lineCount = @($body -split $nl | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }).Count
    $needsHuman = $false
    if($lineCount -gt 40 -or $body.Length -gt 2400){ $needsHuman = $true }
    if($body -match '待人工处理' -or $body -match '\{\{' -or $body -match '\{\|'){ $needsHuman = $true }
    $fl = Get-FirstLast $body
    $item = New-Object System.Collections.Hashtable
    $item['Heading'] = $hd
    $item['ParaIndex'] = $para
    $item['Text'] = $(if($needsHuman){ '' } else { $body })
    $item['First'] = $fl.First
    $item['Last'] = $fl.Last
    $item['NeedsHuman'] = $needsHuman
    $item['LineCount'] = $lineCount
    $items += ,$item
  }
  return $items
}
function New-PageSpec([string]$kind,[string]$value,[string]$wikiRoot){
  $item = New-Object System.Collections.Hashtable
  $item['Kind'] = $kind
  $item['Url'] = ''
  $item['Title'] = ''
  $item['WikiRoot'] = $wikiRoot
  if($kind -eq 'url'){ $item['Url'] = $value } else { $item['Title'] = $value }
  return $item
}
function Read-ListFile([string]$path,[string]$wikiRoot){
  $items = @()
  $fileLines = [System.IO.File]::ReadAllLines($path, $utf8)
  foreach($ln in $fileLines){
    $t = $ln.Trim()
    if(-not $t -or $t.StartsWith('#')){ continue }
    if($t -match '^(?i)title\s+(.+)$'){ $items += ,(New-PageSpec 'title' $Matches[1].Trim() $wikiRoot); continue }
    if($t -match '^(?i)url\s+(.+)$'){ $items += ,(New-PageSpec 'url' $Matches[1].Trim() $wikiRoot); continue }
    if($t -match '^https?://'){ $items += ,(New-PageSpec 'url' $t $wikiRoot); continue }
    $items += ,(New-PageSpec 'title' $t $wikiRoot)
  }
  return $items
}
function Find-LocalPageText([string]$root,[string]$pageTitle,[string]$pageUrl){
  if(-not $root -or -not (Test-Path -LiteralPath $root)){ return @{ Path=''; Text='' } }
  $needles = @()
  if($pageTitle){ $needles += (Get-SafeFileName $pageTitle); $needles += $pageTitle }
  $dirs = @(
    (Join-Path $root 'intake\raw\pages'),
    (Join-Path $root 'intake\raw\paste'),
    (Join-Path $root 'intake\raw\text'),
    (Join-Path $root 'intake\derived\text'),
    (Join-Path $root 'intake\derived\chapter-plot')
  )
  foreach($d in $dirs){
    if(-not (Test-Path -LiteralPath $d)){ continue }
    $files = @(Get-ChildItem -LiteralPath $d -Recurse -File -Include *.txt,*.md -ErrorAction SilentlyContinue)
    foreach($f in $files){
      $hit = $false
      foreach($n in $needles){
        if($n -and ($f.Name -like ('*' + $n + '*') -or $f.FullName -like ('*' + $n + '*'))){ $hit = $true }
      }
      if(-not $hit -and $pageTitle){
        try {
          $head = [System.IO.File]::ReadAllText($f.FullName, $utf8)
          if($head -and $head.IndexOf($pageTitle) -ge 0){ $hit = $true }
        } catch { }
      }
      if($hit){
        $txt = [System.IO.File]::ReadAllText($f.FullName, $utf8)
        return @{ Path=$f.FullName; Text=$txt }
      }
    }
  }
  return @{ Path=''; Text='' }
}
function Invoke-WikiPageToTemp([hashtable]$page,[string]$outFile){
  if(-not (Test-Path -LiteralPath $wikiScript)){
    return @{ Ok=$false; Error='找不到 Get-WikiPageText.ps1' }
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
  if($page.Url){ $argList += @('-Url', [string]$page.Url) }
  if($page.Title){ $argList += @('-Title', [string]$page.Title) }
  if($page.WikiRoot){ $argList += @('-WikiRoot', [string]$page.WikiRoot) }
  $p = Start-Process -FilePath 'powershell.exe' -ArgumentList $argList -Wait -PassThru -NoNewWindow
  if(Test-Path -LiteralPath $outFile){
    return @{ Ok=$true; Error='无' }
  }
  return @{ Ok=$false; Error=("Get-WikiPageText exit=" + $p.ExitCode) }
}
function Build-PageUrl([hashtable]$page,[string]$anchor){
  $base = ''
  if($page.Url){ $base = [string]$page.Url }
  elseif($page.WikiRoot -and $page.Title){
    $enc = [System.Uri]::EscapeDataString([string]$page.Title)
    $base = ([string]$page.WikiRoot).TrimEnd('/') + '/index.php?title=' + $enc
  }
  if($anchor -and $base){
    if($base.Contains('#')){ $base = $base.Substring(0, $base.IndexOf('#')) }
    return ($base + '#' + $anchor)
  }
  return $base
}
function Test-SelfTestPhrases(){
  $src = [System.IO.File]::ReadAllText($scriptPath, $utf8)
  $need = @(
    '来源阅读索引',
    '情形 J',
    '一条链接对应一段节选',
    '走完提取不等于已校对',
    '节选缺失',
    '不得再整段贴进口播稿、引用段或解说文案当成引用',
    '不能自动上传',
    '不使用 Cookie / SESSDATA',
    '切勿把整章塞进单一条目'
  )
  foreach($n in $need){
    if($src -notlike ('*' + $n + '*')){ return "缺少短语：$n" }
  }
  return ''
}

Write-Info '==== Build-WikiExcerptIndex ===='
Write-Info ('Time:   ' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' Asia/Shanghai')
Write-Info ('Method: ' + $Method + "  MaxRetries: $MaxRetries  Interval: $RequestIntervalSec")
Write-Info '来源阅读索引（情形 J）。一条链接对应一段节选。走完提取不等于已校对。不能自动上传。'

if($SelfTest){
  Write-Info 'SELFTEST：只用虚构 example.invalid / 虚境回响占位，不访问真实站点，不调用模型，不能自动上传。'
  $miss = Test-SelfTestPhrases
  if($miss){ Write-Info ('SELFTEST FAIL: ' + $miss); Exit-WithUsageLog 1 }
  if(-not (Test-Path -LiteralPath $wikiScript)){ Write-Info 'SELFTEST FAIL: 找不到 Get-WikiPageText.ps1'; Exit-WithUsageLog 1 }
  $pWiki = Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File', $wikiScript, '-SelfTest') -Wait -PassThru -NoNewWindow
  if($pWiki.ExitCode -ne 0){ Write-Info ('SELFTEST FAIL: Get-WikiPageText -SelfTest exit=' + $pWiki.ExitCode); Exit-WithUsageLog 1 }

  $fake = @"
== 门廊 ==
风铃在门廊轻响。

雨停了，回廊里只剩脚步。

== 第一场 ==
第一场从回廊开始。
"@
  $parts = @(Split-WikiParagraphs $fake '虚境回响/序章' '')
  if($parts.Count -lt 3){ Write-Info ('SELFTEST FAIL: 应拆成多条节选，实际=' + $parts.Count); Exit-WithUsageLog 1 }
  $joined = ($parts | ForEach-Object { $_.Text }) -join ' || '
  if($joined -notlike '*风铃在门廊轻响。*'){ Write-Info 'SELFTEST FAIL: 未保留第一段节选'; Exit-WithUsageLog 1 }
  if($joined -notlike '*第一场从回廊开始。*'){ Write-Info 'SELFTEST FAIL: 未保留后段节选'; Exit-WithUsageLog 1 }
  $oneBlob = ($parts.Count -eq 1)
  if($oneBlob){ Write-Info 'SELFTEST FAIL: 把整章塞进了单一条目'; Exit-WithUsageLog 1 }

  $emptyParts = @(Split-WikiParagraphs '' '虚境回响/缺页' '')
  if($emptyParts.Count -ne 0){ Write-Info 'SELFTEST FAIL: 空文本不应猜写节选'; Exit-WithUsageLog 1 }

  Write-Info 'PLAN sample: https://example.invalid/xuanying/index.php?title=虚境回响/序章#门廊'
  Write-Info 'SELFTEST PASS（no network request was made）'
  Exit-WithUsageLog 0
}

if(-not $IndexId){ $IndexId = 'SIX-001' }

$pages = @()
if($PasteFile){
  if(-not (Test-Path -LiteralPath $PasteFile)){ Write-Info "FAIL: 找不到粘贴回退文件 $PasteFile"; Exit-WithUsageLog 2 }
}
if($ListFile){
  if(-not (Test-Path -LiteralPath $ListFile)){ Write-Info "FAIL: 找不到清单文件 $ListFile"; Exit-WithUsageLog 2 }
  $pages += Read-ListFile $ListFile $WikiRoot
}
if($UrlList){
  foreach($u in (Split-List $UrlList)){ $pages += ,(New-PageSpec 'url' $u $WikiRoot) }
}
if($Url -or ($WikiRoot -and $Title)){
  if($Url){ $pages += ,(New-PageSpec 'url' $Url $WikiRoot) }
  elseif($WikiRoot -and $Title){ $pages += ,(New-PageSpec 'title' $Title $WikiRoot) }
}
if(-not $pages -and $PasteFile){
  $pages += ,(New-PageSpec 'title' $(if($Title){$Title}else{'粘贴稿'}) $WikiRoot)
}
if(-not $pages){
  Write-Info 'FAIL: 请提供 -Url / -WikiRoot+-Title / -UrlList / -ListFile，或 -PasteFile 人工粘贴回退。'
  Exit-WithUsageLog 2
}

if(-not $OutDir){
  if(-not $ProjectRoot){ Write-Info 'FAIL: 未指定 -OutDir 时必须提供 -ProjectRoot'; Exit-WithUsageLog 2 }
  $OutDir = Join-Path $ProjectRoot ('intake\derived\source-index\' + $IndexId)
}

Write-Info ("IndexId=$IndexId SourceId=$(if($SourceId){$SourceId}else{'无'}) Pages=$($pages.Count) OutDir=$OutDir")

if($WhatIf){
  Write-Info 'WHATIF: 不发起网络请求。计划：'
  $i=0
  foreach($pg in $pages){
    $i++
    $desc = if($pg.Url){ $pg.Url } else { ([string]$pg.WikiRoot + ' :: ' + [string]$pg.Title) }
    $local = $null
    if($ProjectRoot){ $local = Find-LocalPageText $ProjectRoot ([string]$pg.Title) ([string]$pg.Url) }
    $how = 'Get-WikiPageText.ps1'
    if($PasteFile){ $how = "PasteFile=$PasteFile" }
    elseif($local -and $local.Path){ $how = ('本地已有文本 ' + $local.Path) }
    Write-Info ("  P{0:D2}  {1}  via {2}  再按标题/空行切段（一条链接对应一段节选）" -f $i, $desc, $how)
  }
  Write-Info 'WHATIF: 不覆盖 intake/raw 原文件。不能自动上传。走完提取不等于已校对。切勿把整章塞进单一条目。'
  Write-Info 'WHATIF PASS'
  Exit-WithUsageLog 0
}

$entryDir = Join-Path $OutDir 'entries'
if(-not (Test-Path -LiteralPath $entryDir)){ New-Item -ItemType Directory -Path $entryDir -Force | Out-Null }
$cacheDir = Join-Path $OutDir '_page-cache'
if(-not (Test-Path -LiteralPath $cacheDir)){ New-Item -ItemType Directory -Path $cacheDir -Force | Out-Null }

$entries = @()
$seq = 0
$pageIndex = 0
foreach($pg in $pages){
  $pageIndex++
  if($pageIndex -gt 1 -and $RequestIntervalSec -gt 0){ Start-Sleep -Seconds $RequestIntervalSec }
  $pageTitle = [string]$pg.Title
  $pageUrl = [string]$pg.Url
  $acquired = '未获取'
  $srcMethod = ''
  $pageText = ''
  $err = ''

  if($PasteFile -and (Test-Path -LiteralPath $PasteFile)){
    $pageText = [System.IO.File]::ReadAllText($PasteFile, $utf8)
    $srcMethod = '人工粘贴回退'
    $acquired = '本地粘贴'
  }
  if(-not $pageText -and $ProjectRoot){
    $local = Find-LocalPageText $ProjectRoot $pageTitle $pageUrl
    if($local.Path){
      $pageText = [string]$local.Text
      $srcMethod = ('本地已有文本：' + $local.Path)
      $acquired = '本地复用'
    }
  }
  if(-not $pageText){
    $leaf = Get-SafeFileName ($(if($pageTitle){$pageTitle}elseif($pageUrl){$pageUrl}else{"P$pageIndex"}))
    $tmpOut = Join-Path $cacheDir ($leaf + '.txt')
    if(Test-Path -LiteralPath $tmpOut){ Remove-Item -LiteralPath $tmpOut -Force }
    $res = Invoke-WikiPageToTemp $pg $tmpOut
    if($res.Ok -and (Test-Path -LiteralPath $tmpOut)){
      $pageText = [System.IO.File]::ReadAllText($tmpOut, $utf8)
      $srcMethod = ('Get-WikiPageText.ps1 / ' + $Method)
      $acquired = '公开页获取'
    } else {
      $err = [string]$res.Error
      $srcMethod = ('获取失败 / ' + $Method)
      $acquired = '失败'
    }
  }

  $parts = @()
  if($pageText){ $parts = @(Split-WikiParagraphs $pageText $(if($pageTitle){$pageTitle}else{'（未标明标题）'}) $HeadingFilter) }

  if(-not $parts -or $parts.Count -eq 0){
    $seq++
    $eid = ('WX-{0:D3}' -f $seq)
    $link = Build-PageUrl $pg ''
    $st = '节选缺失'
    if($acquired -eq '失败'){ $st = '节选缺失' }
    $row = New-Object System.Collections.Hashtable
    $row['Id']=$eid; $row['Url']=$link; $row['Heading']=$(if($pageTitle){$pageTitle}else{'（未知）'})
    $row['ParaIndex']=0; $row['Text']=''; $row['Status']=$st
    $row['Method']=$srcMethod; $row['First']=''; $row['Last']=''
    $row['NeedsHuman']=$true; $row['Error']=$(if($err){$err}else{'未抓取到或不能确认的段落，禁止猜写原文'})
    $entries += ,$row
    Write-Info ("  $eid  节选缺失  $link")
    continue
  }

  foreach($part in $parts){
    $seq++
    $eid = ('WX-{0:D3}' -f $seq)
    $anchor = Get-HeadingAnchor ([string]$part.Heading)
    $link = Build-PageUrl $pg $anchor
    $st = 'COMPLETE'
    $note = '无'
    if($part.NeedsHuman){
      $st = '待补'
      $note = '该块过长，切勿把整章塞进单一条目里当一段节选，请人确认切段'
    } elseif([string]::IsNullOrWhiteSpace([string]$part.Text)){
      $st = '节选缺失'
      $note = '未抓取到或不能确认的段落，禁止猜写原文'
    }
    $row = New-Object System.Collections.Hashtable
    $row['Id']=$eid; $row['Url']=$link; $row['Heading']=[string]$part.Heading
    $row['ParaIndex']=[int]$part.ParaIndex; $row['Text']=[string]$part.Text; $row['Status']=$st
    $row['Method']=$srcMethod; $row['First']=[string]$part.First; $row['Last']=[string]$part.Last
    $row['NeedsHuman']=[bool]$part.NeedsHuman; $row['Error']=$note
    $entries += ,$row
    Write-Info ("  $eid  $st  " + $part.Heading + " #$($part.ParaIndex)")
  }
}

$now = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' Asia/Shanghai'
$complete=0; $missing=0; $pending=0
foreach($e in $entries){
  switch([string]$e.Status){
    'COMPLETE' { $complete++ }
    '待补' { $pending++ }
    default { $missing++ }
  }
}
$indexStatus = 'PARTIAL'
if($entries.Count -gt 0 -and $missing -eq 0 -and $pending -eq 0){ $indexStatus = 'READY_FOR_REVIEW' }
elseif($complete -eq 0){ $indexStatus = '节选缺失' }

# 总表
$table = New-Object System.Collections.Generic.List[string]
[void]$table.Add('# 来源阅读索引总表')
[void]$table.Add('')
[void]$table.Add('情形 J。一条链接对应一段节选。用途是对照阅读与来源追溯，不是解说引用。这些节选不得再整段贴进口播稿、引用段或解说文案当成引用。走完提取不等于已校对。不能自动上传。切勿把整章塞进单一条目里当「一段节选」。未抓取到的段落标节选缺失，禁止猜写原文。本索引不得冒充情形 I 整章已下载完整；情形 F 选段不得冒充本索引已齐。')
[void]$table.Add('')
[void]$table.Add('| 字段 | 值 |')
[void]$table.Add('|------|----|')
[void]$table.Add('| index_id | ' + $IndexId + ' |')
[void]$table.Add('| 对应情形 | 情形 J（来源阅读索引） |')
[void]$table.Add('| source_id | ' + $(if($SourceId){$SourceId}else{'无'}) + ' |')
[void]$table.Add('| evidence_id | ' + $(if($EvidenceId){$EvidenceId}else{'无'}) + ' |')
[void]$table.Add('| url_id | ' + $(if($UrlId){$UrlId}else{'无'}) + ' |')
[void]$table.Add('| 条数 | ' + $entries.Count + ' |')
[void]$table.Add('| 索引状态 | ' + $indexStatus + ' |')
[void]$table.Add('| 走完提取不等于已校对 | 是 |')
[void]$table.Add('| 不能自动上传 | 是 |')
[void]$table.Add('| 生成时间（Asia/Shanghai） | ' + $now + ' |')
[void]$table.Add('')
[void]$table.Add('| 条目 ID | Wiki/来源 URL | 定位 | 状态 | 关联 | 节选首行（定位，不作解说引用） |')
[void]$table.Add('|--------|---------------|------|------|------|------------------------------|')
foreach($e in $entries){
  $loc = ([string]$e.Heading + ' / 段' + $e.ParaIndex)
  $rel = @()
  if($SourceId){ $rel += ('source_id=' + $SourceId) }
  if($EvidenceId){ $rel += ('evidence_id=' + $EvidenceId) }
  if($UrlId){ $rel += ('url_id=' + $UrlId) }
  $relText = $(if($rel.Count){ ($rel -join '；') } else { '无' })
  $first = [string]$e.First
  if($first.Length -gt 60){ $first = $first.Substring(0,60) + '…' }
  if(-not $first){ $first = '（节选缺失）' }
  [void]$table.Add(('| ' + $e.Id + ' | ' + $e.Url + ' | ' + $loc + ' | ' + $e.Status + ' | ' + $relText + ' | ' + $first + ' |'))
}
[void]$table.Add('')
[void]$table.Add(('汇总：COMPLETE={0} 待补={1} 节选缺失={2} 索引状态={3}' -f $complete,$pending,$missing,$indexStatus))
Write-Utf8File (Join-Path $OutDir '索引总表.md') (($table -join "`r`n") + "`r`n")

foreach($e in $entries){
  $body = @(
    '# 来源阅读索引条目（' + $e.Id + '）',
    '',
    '| 字段 | 值 |',
    '|------|----|',
    ('| 条目 ID | ' + $e.Id + ' |'),
    '| 对应情形 | 情形 J（来源阅读索引） |',
    ('| Wiki/来源 URL | ' + $e.Url + ' |'),
    ('| 定位 | ' + $e.Heading + ' / 段' + $e.ParaIndex + ' |'),
    ('| 首行 | ' + $e.First + ' |'),
    ('| 末行 | ' + $e.Last + ' |'),
    ('| 获取方法 | ' + $e.Method + ' |'),
    ('| 状态 | ' + $e.Status + ' |'),
    ('| source_id | ' + $(if($SourceId){$SourceId}else{'无'}) + ' |'),
    ('| evidence_id | ' + $(if($EvidenceId){$EvidenceId}else{'无'}) + ' |'),
    ('| url_id | ' + $(if($UrlId){$UrlId}else{'无'}) + ' |'),
    '| 一条链接对应一段节选 | 是 |',
    '| 走完提取不等于已校对 | 是 |',
    '| 不得再整段贴进口播稿、引用段或解说文案当成引用 | 是 |',
    '| 不能自动上传 | 是 |',
    '',
    '## Markdown 段落节选',
    ''
  )
  if([string]$e.Status -eq 'COMPLETE' -and [string]$e.Text){
    $body += [string]$e.Text
  } else {
    $body += '（节选缺失 / 待补：' + $e.Error + '。保留上方链接，禁止猜写原文。）'
  }
  $body += ''
  Write-Utf8File (Join-Path $entryDir ($e.Id + '.md')) (($body -join "`r`n") + "`r`n")
}

Write-Info "已写入来源阅读索引（未调用模型，不能自动上传，不覆盖 intake/raw）：$OutDir"
Write-Info ("RESULT status=$indexStatus complete=$complete pending=$pending missing=$missing")
if($indexStatus -eq 'READY_FOR_REVIEW' -or $complete -gt 0){ Exit-WithUsageLog 0 } else { Exit-WithUsageLog 1 }
