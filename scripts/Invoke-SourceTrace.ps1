#Requires -Version 5.1
<#
.SYNOPSIS
  源头直溯：使用者上传作品依据、考据与视频文案后，对照已有官方设定、剧情线索、意义刻画倾向、现实文化设定与事件，以及可能的网络梗，做符合性检查并给出建议。
.DESCRIPTION
  情形 M / 源头直溯。本脚本只登记本地已上传文件、按标题或段落切成可核验条目，并对照项目里已有的来源台账、证据台账、来源阅读索引与 R4 知识卡/定向研究单做交叉引用。
  不另写爬虫，不调用 Viki API，不调用模型，不访问真实站点。
  不得编造官方原文。缺官方或剧情来源时标「官方依据不足」或「溯源缺失/待补」，禁止猜写。
  FACT/CANON 符合必须有 evidence_ids；没有证据不得在结论里声称官方符合。
  意义倾向、现实文化与网络梗只给建议，分级为 INFER/OPINION，不得替人定主题，也不得覆盖初看栏。
  现实来源真实不等于对本作解释正确（defect EK-FORCED-ALLEGORY）。适用性只用 显式对应 / 弱对应 / 不对应。
  解说引用禁令不放开：用户稿与官方/剧情证据在表中只用短摘录+定位，不得把整篇文案或整章正文贴进对照表当成引用。
  走完溯源不等于项目已就绪，也不等于已看完、已校对、已发布、官方确认、章节已完整，更不等于可引用进成片。
  不覆盖 intake/raw 原文件。不能自动上传。写出 UTF-8 BOM。
  作业卡必须记录三种材料里哪些已上传、哪些缺失；允许只上传其中一部分。
#>
param(
  [string]$ProjectRoot = "",
  [string]$TraceId = "TR-001",
  [string]$BasisFile = "",
  [string]$ResearchFile = "",
  [string]$ScriptFile = "",
  [string]$ImportDir = "",
  [string]$OutDir = "",
  [switch]$Change,
  [switch]$WhatIf,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Continue'
$scriptPath = $MyInvocation.MyCommand.Path
$here = Split-Path -Parent $scriptPath
if ([string]::IsNullOrWhiteSpace($here)) { $here = $PSScriptRoot }

$encLib = Join-Path $here 'EncodingUtils.ps1'
if (Test-Path -LiteralPath $encLib) { . $encLib }
if (Get-Command Set-Utf8ConsoleOutput -ErrorAction SilentlyContinue) { Set-Utf8ConsoleOutput }

$utf8 = New-Object System.Text.UTF8Encoding $true
if (-not (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue)) {
  function Write-Utf8BomFile {
    param([string]$Path, [string]$Text)
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [System.IO.File]::WriteAllText($Path, $Text, $utf8)
  }
}
if (-not (Get-Command Read-Utf8File -ErrorAction SilentlyContinue)) {
  function Read-Utf8File {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    return [System.IO.File]::ReadAllText($Path, (New-Object System.Text.UTF8Encoding $false, $true))
  }
}

$usageLib = Join-Path $here 'UsageLog.ps1'
if (Test-Path -LiteralPath $usageLib) { . $usageLib }
elseif (-not (Get-Command Exit-WithUsageLog -ErrorAction SilentlyContinue)) {
  function Exit-WithUsageLog { param([int]$Code = 0, [string]$Summary = '') exit $Code }
}
if (Get-Command Initialize-ScriptUsageLog -ErrorAction SilentlyContinue) {
  $usageWhatIf = [bool]$WhatIf
  $usageSelfTest = [bool]$SelfTest
  $usageSummary = 'WhatIf=' + $(if ($usageWhatIf) { 'yes' } else { 'no' }) + '; SelfTest=' + $(if ($usageSelfTest) { 'yes' } else { 'no' }) + '; TraceId=' + $TraceId + '; Change=' + $(if ($Change) { 'yes' } else { 'no' })
  Initialize-ScriptUsageLog -ProjectRoot $ProjectRoot -ScriptName 'Invoke-SourceTrace.ps1' -ArgumentSummary $usageSummary -IsWhatIf:$usageWhatIf -IsSelfTest:$usageSelfTest
}

function Write-Info([string]$m){ Write-Host $m }

function Get-Sha256OfFile([string]$Path) {
  try { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash } catch { return 'ERROR' }
}

function Get-ShortExcerpt([string]$text, [int]$maxLen = 80) {
  if ([string]::IsNullOrWhiteSpace($text)) { return '' }
  $t = ($text -replace '\s+', ' ').Trim()
  if ($t.Length -gt $maxLen) { return ($t.Substring(0, $maxLen) + '…') }
  return $t
}

function Get-SafeId([string]$name) {
  if ([string]::IsNullOrWhiteSpace($name)) { return 'TR-001' }
  $n = $name.Trim()
  foreach ($ch in [IO.Path]::GetInvalidFileNameChars()) { $n = $n.Replace([string]$ch, '_') }
  return $n
}

function Test-MayClaimOfficialConformity([string]$Status, $EvidenceIds) {
  # FACT/CANON 符合必须有 evidence_ids；没有证据不得声称官方符合。
  $ids = @()
  if ($EvidenceIds) { foreach ($x in @($EvidenceIds)) { if (-not [string]::IsNullOrWhiteSpace([string]$x)) { $ids += [string]$x } } }
  if ($Status -eq '符合' -and $ids.Count -eq 0) { return $false }
  return $true
}

function Get-OfficialStatusLabel([string]$Wanted, $EvidenceIds, [bool]$HasOfficialSource) {
  $ids = @()
  if ($EvidenceIds) { foreach ($x in @($EvidenceIds)) { if (-not [string]::IsNullOrWhiteSpace([string]$x)) { $ids += [string]$x } } }
  if (-not $HasOfficialSource -and $ids.Count -eq 0) { return '依据不足' }
  if ($Wanted -eq '符合') {
    if (-not (Test-MayClaimOfficialConformity '符合' $ids)) { return '依据不足' }
    return '符合'
  }
  if ($Wanted -eq '不符' -or $Wanted -eq '不适用' -or $Wanted -eq '依据不足') { return $Wanted }
  return '依据不足'
}

function Split-TraceSegments([string]$text, [string]$kind) {
  $items = @()
  if ([string]::IsNullOrWhiteSpace($text)) { return $items }
  $nl = [string][char]10
  $norm = $text.Replace([string][char]13, $nl)
  $rawLines = @()
  if ($norm) { $rawLines = $norm -split $nl }

  $blocks = @()
  $currentHeading = $kind
  $buf = @()
  $para = 0
  foreach ($ln in $rawLines) {
    $s = $ln.TrimEnd()
    $isHeading = $false
    $newHeading = ''
    if ($s -match '^(={2,})\s*(.+?)\s*\1$') { $isHeading = $true; $newHeading = $Matches[2].Trim() }
    elseif ($s -match '^#{1,6}\s+(.+)$') { $isHeading = $true; $newHeading = $Matches[1].Trim() }
    if ($isHeading) {
      $chunk = ($buf -join $nl).Trim()
      if (-not [string]::IsNullOrWhiteSpace($chunk)) {
        $para++
        $blocks += ,@{ Heading = $currentHeading; ParaIndex = $para; Text = $chunk }
      }
      $buf = @()
      $currentHeading = $newHeading
      $para = 0
      continue
    }
    if ([string]::IsNullOrWhiteSpace($ln)) {
      $chunk = ($buf -join $nl).Trim()
      if (-not [string]::IsNullOrWhiteSpace($chunk)) {
        $para++
        $blocks += ,@{ Heading = $currentHeading; ParaIndex = $para; Text = $chunk }
      }
      $buf = @()
      continue
    }
    $buf += $ln
  }
  $chunk = ($buf -join $nl).Trim()
  if (-not [string]::IsNullOrWhiteSpace($chunk)) {
    $para++
    $blocks += ,@{ Heading = $currentHeading; ParaIndex = $para; Text = $chunk }
  }
  return $blocks
}

function Find-NameInDir([string]$Dir, [string[]]$Needles) {
  if (-not (Test-Path -LiteralPath $Dir)) { return '' }
  $files = @(Get-ChildItem -LiteralPath $Dir -File -ErrorAction SilentlyContinue)
  foreach ($f in $files) {
    $n = $f.Name
    foreach ($k in $Needles) {
      if ($n -like ('*' + $k + '*')) { return $f.FullName }
    }
  }
  return ''
}

function Resolve-TraceInputs {
  $basis = $BasisFile
  $research = $ResearchFile
  $scriptF = $ScriptFile
  if ($ImportDir -and (Test-Path -LiteralPath $ImportDir)) {
    if ([string]::IsNullOrWhiteSpace($basis)) { $basis = Find-NameInDir $ImportDir @('作品依据','依据','basis') }
    if ([string]::IsNullOrWhiteSpace($research)) { $research = Find-NameInDir $ImportDir @('考据','research','考证') }
    if ([string]::IsNullOrWhiteSpace($scriptF)) { $scriptF = Find-NameInDir $ImportDir @('视频文案','文案','script','voiceover') }
  }
  return @{ Basis = $basis; Research = $research; Script = $scriptF }
}

function Get-IdMatches([string]$text, [string]$pattern) {
  $out = @()
  if ([string]::IsNullOrWhiteSpace($text)) { return $out }
  foreach ($m in [regex]::Matches($text, $pattern)) {
    $v = $m.Value
    if ($out -notcontains $v) { $out += $v }
  }
  return $out
}

function Load-ProjectLedgers([string]$Root) {
  $led = @{
    SourceIds = @()
    EvidenceIds = @()
    IndexIds = @()
    KnowledgeIds = @()
    ResearchIds = @()
    ExcerptMap = @{}
    HasOfficialSource = $false
  }
  if ([string]::IsNullOrWhiteSpace($Root) -or -not (Test-Path -LiteralPath $Root)) { return $led }

  $srcPath = Join-Path $Root 'data\sources.json'
  $evPath = Join-Path $Root 'data\evidence.json'
  try {
    if (Test-Path -LiteralPath $srcPath) {
      $sj = (Read-Utf8File $srcPath) | ConvertFrom-Json
      if ($sj.sources) {
        foreach ($s in @($sj.sources)) {
          $id = [string]$s.source_id
          if ($id) { $led.SourceIds += $id; $led.HasOfficialSource = $true }
        }
      }
    }
  } catch {}
  try {
    if (Test-Path -LiteralPath $evPath) {
      $ej = (Read-Utf8File $evPath) | ConvertFrom-Json
      if ($ej.evidence) {
        foreach ($e in @($ej.evidence)) {
          $id = [string]$e.evidence_id
          if ($id) { $led.EvidenceIds += $id }
        }
      }
    }
  } catch {}

  $idxRoot = Join-Path $Root 'intake\derived\source-index'
  if (Test-Path -LiteralPath $idxRoot) {
    Get-ChildItem -LiteralPath $idxRoot -Recurse -File -Filter '*.md' -ErrorAction SilentlyContinue | ForEach-Object {
      $c = Read-Utf8File $_.FullName
      if (-not $c) { return }
      foreach ($id in (Get-IdMatches $c 'WX-\d+')) { if ($led.IndexIds -notcontains $id) { $led.IndexIds += $id } }
      foreach ($id in (Get-IdMatches $c 'SIX-\d+')) { if ($led.IndexIds -notcontains $id) { $led.IndexIds += $id } }
      $first = ''
      foreach ($ln in ($c -split "`n")) {
        $t = $ln.Trim()
        if ($t -and $t -notmatch '^#' -and $t -notmatch '^\|' -and $t -notmatch '^\(虚构' -and $t -notmatch '^情形') { $first = $t; break }
      }
      foreach ($id in (Get-IdMatches $c 'WX-\d+')) {
        if ($first -and -not $led.ExcerptMap.ContainsKey($id)) { $led.ExcerptMap[$id] = $first }
      }
    }
  }
  $know = Join-Path $Root 'reading\knowledge'
  if (Test-Path -LiteralPath $know) {
    Get-ChildItem -LiteralPath $know -File -Filter '*.md' -ErrorAction SilentlyContinue | ForEach-Object {
      $c = Read-Utf8File $_.FullName
      foreach ($id in (Get-IdMatches $c 'EK-\d+')) { if ($led.KnowledgeIds -notcontains $id) { $led.KnowledgeIds += $id } }
    }
  }
  $rs = Join-Path $Root 'reading\research'
  if (Test-Path -LiteralPath $rs) {
    Get-ChildItem -LiteralPath $rs -File -Filter '*.md' -ErrorAction SilentlyContinue | ForEach-Object {
      $c = Read-Utf8File $_.FullName
      foreach ($id in (Get-IdMatches $c 'RS-\d+')) { if ($led.ResearchIds -notcontains $id) { $led.ResearchIds += $id } }
    }
  }
  return $led
}

function Find-HitsForText([string]$text, $Ledgers) {
  $hits = @{ source_ids = @(); evidence_ids = @(); index_ids = @(); knowledge_ids = @(); research_ids = @() }
  $all = $text
  foreach ($id in @($Ledgers.SourceIds)) { if ($all -match [regex]::Escape($id)) { $hits.source_ids += $id } }
  foreach ($id in @($Ledgers.EvidenceIds)) { if ($all -match [regex]::Escape($id)) { $hits.evidence_ids += $id } }
  foreach ($id in @($Ledgers.IndexIds)) { if ($all -match [regex]::Escape($id)) { $hits.index_ids += $id } }
  foreach ($id in @($Ledgers.KnowledgeIds)) { if ($all -match [regex]::Escape($id)) { $hits.knowledge_ids += $id } }
  foreach ($id in @($Ledgers.ResearchIds)) { if ($all -match [regex]::Escape($id)) { $hits.research_ids += $id } }
  if ($Ledgers.ExcerptMap) {
    foreach ($k in @($Ledgers.ExcerptMap.Keys)) {
      $ex = [string]$Ledgers.ExcerptMap[$k]
      if ($ex.Length -ge 6 -and $all.Contains($ex)) {
        if ($hits.index_ids -notcontains $k) { $hits.index_ids += $k }
      }
    }
  }
  foreach ($id in (Get-IdMatches $text 'SRC-\d+')) { if ($hits.source_ids -notcontains $id) { $hits.source_ids += $id } }
  foreach ($id in (Get-IdMatches $text 'EV-\d+')) { if ($hits.evidence_ids -notcontains $id) { $hits.evidence_ids += $id } }
  foreach ($id in (Get-IdMatches $text 'WX-\d+')) { if ($hits.index_ids -notcontains $id) { $hits.index_ids += $id } }
  foreach ($id in (Get-IdMatches $text 'SIX-\d+')) { if ($hits.index_ids -notcontains $id) { $hits.index_ids += $id } }
  foreach ($id in (Get-IdMatches $text 'EK-\d+')) { if ($hits.knowledge_ids -notcontains $id) { $hits.knowledge_ids += $id } }
  foreach ($id in (Get-IdMatches $text 'RS-\d+')) { if ($hits.research_ids -notcontains $id) { $hits.research_ids += $id } }
  return $hits
}

function Test-SelfTestPhrases {
  $src = $scriptPath
  if (-not (Test-Path -LiteralPath $src)) { return '找不到脚本自身' }
  $c = Read-Utf8File $src
  $need = @(
    '源头直溯',
    '情形 M',
    '官方依据不足',
    '溯源缺失/待补',
    '走完溯源不等于项目已就绪',
    '不得替人定主题',
    '不能自动上传',
    '不覆盖 intake/raw',
    '写出 UTF-8 BOM',
    'FACT/CANON 符合必须有 evidence_ids',
    '来源真实不等于对本作解释正确',
    '短摘录+定位',
    '不得编造官方原文',
    '显式对应',
    '弱对应',
    '不对应'
  )
  $miss = @()
  foreach ($p in $need) { if ($c.IndexOf($p) -lt 0) { $miss += $p } }
  if ($c -notmatch '\[switch\]\$WhatIf') { $miss += '-WhatIf' }
  if ($c -notmatch '\[switch\]\$SelfTest') { $miss += '-SelfTest' }
  if ($miss.Count -gt 0) { return ($miss -join '；') }
  return ''
}

function New-TraceRows($Segments, $Ledgers) {
  $rows = @()
  $i = 0
  foreach ($seg in $Segments) {
    $i++
    $sid = 'ST-' + $i.ToString('000')
    $text = [string]$seg.Text
    $hits = Find-HitsForText $text $Ledgers
    $hasEv = ($hits.evidence_ids.Count -gt 0)
    $hasSrc = ($hits.source_ids.Count -gt 0 -or $hits.index_ids.Count -gt 0)
    $officialWanted = '依据不足'
    if ($hasEv -and $hasSrc) { $officialWanted = '符合' }
    $official = Get-OfficialStatusLabel $officialWanted $hits.evidence_ids ([bool]$Ledgers.HasOfficialSource)
    if ($official -eq '依据不足' -and -not $Ledgers.HasOfficialSource) { $officialNote = '官方依据不足' } else { $officialNote = '' }
    if ($official -eq '依据不足' -and $hasEv -eq $false) {
      if ([string]::IsNullOrWhiteSpace($officialNote)) { $officialNote = '溯源缺失/待补' }
    }
    $plot = '线索不足'
    $plotNote = '溯源缺失/待补'
    if ($hasEv -or ($hits.index_ids.Count -gt 0)) { $plot = '有对应'; $plotNote = '' }

    $cultureStatus = '待检'
    $memeStatus = '待检'
    $searchTerms = ''
    if ($hits.knowledge_ids.Count -gt 0 -or $hits.research_ids.Count -gt 0) {
      $cultureStatus = '弱对应'
      $searchTerms = '（沿用已有知识卡/研究单中的检索词，不新编官方原文）'
    }

    $missingMark = ''
    if ($official -eq '依据不足' -or $plot -eq '线索不足') {
      if (-not $Ledgers.HasOfficialSource -and $hits.evidence_ids.Count -eq 0) { $missingMark = '官方依据不足' }
      else { $missingMark = '溯源缺失/待补' }
    }

    $row = New-Object System.Collections.Hashtable
    $row['Id'] = $sid
    $row['Kind'] = [string]$seg.Kind
    $row['Heading'] = [string]$seg.Heading
    $row['ParaIndex'] = [int]$seg.ParaIndex
    $row['Locator'] = ([string]$seg.Heading + ' / 段' + $seg.ParaIndex)
    $row['Excerpt'] = Get-ShortExcerpt $text 80
    $row['Official'] = $official
    $row['OfficialNote'] = $officialNote
    $row['Plot'] = $plot
    $row['PlotNote'] = $plotNote
    $row['MeaningGrade'] = 'INFER/OPINION'
    $row['Meaning'] = '建议仅供参考，不得替人定主题，也不得覆盖初看栏。由人采纳或拒绝。'
    $row['Culture'] = $cultureStatus
    $row['Meme'] = $memeStatus
    $row['Applicability'] = $(if ($cultureStatus -eq '弱对应') { '弱对应' } else { '待检' })
    $row['SearchTerms'] = $searchTerms
    $row['SuggestionKind'] = $(if ($official -eq '不符' -or $plot -eq '无对应') { '事实不符（官方设定/剧情线索）' } else { '解释分歧（可选建议，不得定主题）' })
    $row['Suggestion'] = $(if ($missingMark) { '先补来源或证据后再判断符合性。不得编造官方原文。' } else { '对照已有证据核验短摘录+定位；建议可选，不得替人定主题。' })
    $row['MissingMark'] = $missingMark
    $row['source_ids'] = $hits.source_ids
    $row['evidence_ids'] = $hits.evidence_ids
    $row['index_ids'] = $hits.index_ids
    $row['knowledge_ids'] = $hits.knowledge_ids
    $row['research_ids'] = $hits.research_ids
    $rows += ,$row
  }
  return $rows
}

function Convert-IdList($arr) {
  $ids = @()
  if ($arr) { foreach ($x in @($arr)) { if (-not [string]::IsNullOrWhiteSpace([string]$x)) { $ids += [string]$x } } }
  if ($ids.Count -eq 0) { return '（无）' }
  return ($ids -join '；')
}

function Get-PresentLabel([bool]$present) {
  if ($present) { return '已上传' }
  return '缺失'
}

function New-JobCardText($ctx) {
  $lines = @()
  $lines += '# 源头直溯作业卡'
  $lines += ''
  $lines += '情形 M。源头直溯。走完溯源不等于项目已就绪，也不等于已看完、已校对、已发布、官方确认、章节已完整，更不等于可引用进成片。不得替人定主题。不得编造官方原文。缺来源标「官方依据不足」或「溯源缺失/待补」。FACT/CANON 符合必须有 evidence_ids。解说引用禁令不放开，表中只用短摘录+定位。不能自动上传。不覆盖 intake/raw 原文件。写出 UTF-8 BOM。'
  $lines += ''
  $lines += '| 字段 | 值 |'
  $lines += '|------|----|'
  $lines += '| trace_id | ' + $ctx.TraceId + ' |'
  $lines += '| 对应情形 | 情形 M（源头直溯） |'
  $lines += '| 作品依据 | ' + $ctx.BasisStatus + ' |'
  $lines += '| 考据 | ' + $ctx.ResearchStatus + ' |'
  $lines += '| 视频文案 | ' + $ctx.ScriptStatus + ' |'
  $lines += '| 作品依据文件 | ' + $ctx.BasisName + ' |'
  $lines += '| 考据文件 | ' + $ctx.ResearchName + ' |'
  $lines += '| 视频文案文件 | ' + $ctx.ScriptName + ' |'
  $lines += '| 登记时间（Asia/Shanghai） | ' + $ctx.Time + ' |'
  $lines += '| 条目数 | ' + $ctx.Count + ' |'
  $lines += '| 走完溯源不等于项目已就绪 | 是 |'
  $lines += '| 不得替人定主题 | 是 |'
  $lines += '| 不能自动上传 | 是 |'
  $lines += '| 不覆盖 intake/raw | 是 |'
  $lines += '| 更换已有作业 | ' + $(if ($ctx.Change) { '是（-Change）' } else { '否' }) + ' |'
  $lines += ''
  $lines += '本作业只对照项目里已经取得的官方/剧情文本与台账，不另写爬虫，不调用模型，不调用 Viki API。'
  return ($lines -join "`r`n") + "`r`n"
}

function New-TableText($ctx, $rows) {
  $lines = @()
  $lines += '# 源头直溯总表'
  $lines += ''
  $lines += '情形 M。源头直溯总表。用户稿与官方/剧情证据都只用短摘录+定位，不得把整篇文案或整章正文贴进本表当成引用。走完溯源不等于项目已就绪。不得替人定主题。不得编造官方原文。缺项标「官方依据不足」或「溯源缺失/待补」。FACT/CANON 符合必须有 evidence_ids。不能自动上传。'
  $lines += ''
  $lines += '| 字段 | 值 |'
  $lines += '|------|----|'
  $lines += '| trace_id | ' + $ctx.TraceId + ' |'
  $lines += '| 对应情形 | 情形 M（源头直溯） |'
  $lines += '| 作品依据 | ' + $ctx.BasisStatus + ' |'
  $lines += '| 考据 | ' + $ctx.ResearchStatus + ' |'
  $lines += '| 视频文案 | ' + $ctx.ScriptStatus + ' |'
  $lines += '| 条数 | ' + $rows.Count + ' |'
  $lines += '| 状态 | 待人复核 |'
  $lines += '| 走完溯源不等于项目已就绪 | 是 |'
  $lines += ''
  $lines += '| 条目 ID | 材料种类 | 定位 | 短摘录 | 官方设定 | 剧情线索 | 意义倾向（建议） | 现实文化 | 网络梗 | 建议性质 | 关联 |'
  $lines += '|--------|----------|------|--------|----------|----------|------------------|----------|--------|----------|------|'
  foreach ($r in $rows) {
    $officialCell = $r.Official
    if ($r.OfficialNote) { $officialCell = $r.Official + '（' + $r.OfficialNote + '）' }
    if ($r.MissingMark -and $officialCell -notlike ('*' + $r.MissingMark + '*')) {
      if ($r.Official -eq '依据不足') { $officialCell = $r.Official + '（' + $r.MissingMark + '）' }
    }
    $plotCell = $r.Plot
    if ($r.PlotNote) { $plotCell = $r.Plot + '（' + $r.PlotNote + '）' }
    $assoc = @()
    if ($r.source_ids.Count -gt 0) { $assoc += 'source_id=' + (Convert-IdList $r.source_ids) }
    if ($r.evidence_ids.Count -gt 0) { $assoc += 'evidence_id=' + (Convert-IdList $r.evidence_ids) }
    if ($r.index_ids.Count -gt 0) { $assoc += 'index=' + (Convert-IdList $r.index_ids) }
    if ($r.knowledge_ids.Count -gt 0) { $assoc += 'EK=' + (Convert-IdList $r.knowledge_ids) }
    if ($r.research_ids.Count -gt 0) { $assoc += 'RS=' + (Convert-IdList $r.research_ids) }
    if ($assoc.Count -eq 0) { $assoc = @('溯源缺失/待补') }
    $ex = ([string]$r.Excerpt) -replace '\|', '｜'
    $lines += '| ' + $r.Id + ' | ' + $r.Kind + ' | ' + $r.Locator + ' | ' + $ex + ' | ' + $officialCell + ' | ' + $plotCell + ' | ' + $r.MeaningGrade + ' | ' + $r.Culture + ' | ' + $r.Meme + ' | ' + $r.SuggestionKind + ' | ' + ($assoc -join '；') + ' |'
  }
  $lines += ''
  $lines += '官方设定取值：符合 / 不符 / 依据不足 / 不适用。剧情线索取值：有对应 / 无对应 / 线索不足。现实文化与网络梗适用性：显式对应 / 弱对应 / 不对应。来源真实不等于对本作解释正确。'
  return ($lines -join "`r`n") + "`r`n"
}

function New-EntryText($row) {
  $lines = @()
  $lines += '# 源头直溯条目（' + $row.Id + '）'
  $lines += ''
  $lines += '| 字段 | 值 |'
  $lines += '|------|----|'
  $lines += '| 条目 ID | ' + $row.Id + ' |'
  $lines += '| 对应情形 | 情形 M（源头直溯） |'
  $lines += '| 材料种类 | ' + $row.Kind + ' |'
  $lines += '| 定位 | ' + $row.Locator + ' |'
  $lines += '| 短摘录 | ' + $row.Excerpt + ' |'
  $lines += '| 官方设定符合性 | ' + $row.Official + ' |'
  $lines += '| 官方说明 | ' + $(if ($row.OfficialNote) { $row.OfficialNote } elseif ($row.MissingMark) { $row.MissingMark } else { '（对照已有来源）' }) + ' |'
  $lines += '| source_id | ' + (Convert-IdList $row.source_ids) + ' |'
  $lines += '| evidence_id | ' + (Convert-IdList $row.evidence_ids) + ' |'
  $lines += '| 来源阅读索引 | ' + (Convert-IdList $row.index_ids) + ' |'
  $lines += '| 剧情线索 | ' + $row.Plot + ' |'
  $lines += '| 线索说明 | ' + $(if ($row.PlotNote) { $row.PlotNote } else { '（有对应时填写章节/时间码/图片 ID / evidence_id）' }) + ' |'
  $lines += '| 意义刻画倾向（建议） | ' + $row.Meaning + ' |'
  $lines += '| 分级 | ' + $row.MeaningGrade + ' |'
  $lines += '| 现实文化设定与事件 | ' + $row.Culture + '（适用性：' + $row.Applicability + '） |'
  $lines += '| 检索词 | ' + $(if ($row.SearchTerms) { $row.SearchTerms } else { '（证据未入库时可填写，供后续 R4 定向研究，不新开爬虫）' }) + ' |'
  $lines += '| 外部知识卡 | ' + (Convert-IdList $row.knowledge_ids) + ' |'
  $lines += '| 定向研究单 | ' + (Convert-IdList $row.research_ids) + ' |'
  $lines += '| 可能的网络梗 | ' + $row.Meme + '（建议，禁止无来源硬声称） |'
  $lines += '| 建议性质 | ' + $row.SuggestionKind + ' |'
  $lines += '| 建议 | ' + $row.Suggestion + ' |'
  $lines += '| 走完溯源不等于项目已就绪 | 是 |'
  $lines += '| 不得替人定主题 | 是 |'
  $lines += '| 不得编造官方原文 | 是 |'
  $lines += '| 短摘录+定位 | 是 |'
  $lines += '| 不能自动上传 | 是 |'
  $lines += ''
  $lines += '本条不是官方确认，也不可直接引用进成片。人可在结论与建议中采纳或拒绝。'
  return ($lines -join "`r`n") + "`r`n"
}

function New-ConclusionsText($ctx, $rows) {
  $lines = @()
  $lines += '# 源头直溯结论与建议'
  $lines += ''
  $lines += '情形 M。本页只汇总对照结果与可选建议。不得替人定主题。不得把建议写成已裁定主题，也不得覆盖初看栏。必须区分「事实不符」（官方设定 / 剧情线索）与「解释分歧」。FACT/CANON 符合必须有 evidence_ids；没有证据不得在结论里声称官方符合。来源真实不等于对本作解释正确。走完溯源不等于项目已就绪，也不等于官方确认，更不等于可引用进成片。不能自动上传。'
  $lines += ''
  $canClaim = $false
  foreach ($r in $rows) {
    if ($r.Official -eq '符合' -and (Test-MayClaimOfficialConformity '符合' $r.evidence_ids)) { $canClaim = $true }
  }
  if ($canClaim) {
    $lines += '- 官方符合性：仅对已挂 evidence_ids 的条目写「符合」；其余不得升格。'
  } else {
    $lines += '- 官方符合性：本作业当前没有可声称「符合」的条目（缺 evidence_ids 或官方依据不足 / 溯源缺失/待补）。没有证据不得在结论里声称官方符合。'
  }
  $lines += ''
  $lines += '## 事实不符（官方设定 / 剧情线索）'
  $lines += ''
  $factN = 0
  foreach ($r in $rows) {
    if ($r.SuggestionKind -like '事实不符*') {
      $factN++
      $lines += '- ' + $r.Id + '（' + $r.Locator + '）：' + $r.Official + ' / ' + $r.Plot + '。' + $r.Suggestion
    }
  }
  if ($factN -eq 0) { $lines += '- 本次未检出已定性的事实不符；缺证据的条目保持「依据不足」或「线索不足」，标溯源缺失/待补或官方依据不足。' }
  $lines += ''
  $lines += '## 解释分歧（可选建议，不得定主题）'
  $lines += ''
  $infN = 0
  foreach ($r in $rows) {
    if ($r.SuggestionKind -like '解释分歧*') {
      $infN++
      $lines += '- ' + $r.Id + '：' + $r.Meaning + ' 现实文化=' + $r.Culture + '；网络梗=' + $r.Meme + '。'
    }
  }
  if ($infN -eq 0) { $lines += '- 暂无解释分歧条目。' }
  $lines += ''
  $lines += '## 人采纳或拒绝'
  $lines += ''
  $lines += '- 采纳 / 部分采纳 / 拒绝：待人填写'
  $lines += '- 备注：'
  $lines += ''
  $lines += 'AI 不得使用本页建议来定主题。'
  return ($lines -join "`r`n") + "`r`n"
}

function New-GateText($ctx) {
  $lines = @()
  $lines += '# 门禁：源头直溯'
  $lines += ''
  $lines += '仅用于情形 M（源头直溯）。通过本门禁只说明对照表、条目与结论字段自洽。走完溯源不等于项目已就绪，也不等于已看完、已校对、已发布、官方确认、章节已完整，更不等于可引用进成片。不能自动上传。'
  $lines += ''
  $lines += '勾选前必须全部为是：'
  $lines += ''
  $lines += '- [ ] 作业卡已记录作品依据、考据、视频文案三者哪些已上传、哪些缺失'
  $lines += '- [ ] 每条都有稳定 ID（ST-###）、短摘录+定位，没有把整篇文案或整章正文贴进对照表当成引用'
  $lines += '- [ ] 官方设定符合性只使用 符合 / 不符 / 依据不足 / 不适用；凡写「符合」的条目都有 evidence_ids（FACT/CANON 符合必须有 evidence_ids）'
  $lines += '- [ ] 没有证据时没有在结论里声称官方符合；缺来源已标「官方依据不足」或「溯源缺失/待补」，没有编造官方原文'
  $lines += '- [ ] 剧情线索只使用 有对应 / 无对应 / 线索不足，有对应时尽量回链章节、时间码、图片 ID 或 evidence_id'
  $lines += '- [ ] 意义倾向只是建议，分级为 INFER/OPINION，不得替人定主题，也没有覆盖初看栏'
  $lines += '- [ ] 现实文化与网络梗使用 显式对应 / 弱对应 / 不对应；写明来源真实不等于对本作解释正确；无来源的梗没有写成定论'
  $lines += '- [ ] 建议已区分事实不符与解释分歧，并且都是可选建议'
  $lines += '- [ ] 没有覆盖 intake/raw 原文件，也没有自动上传'
  $lines += ''
  $lines += '任何一项为否：本作业只能保持待人复核，不得写成已通过或可引用进成片。'
  return ($lines -join "`r`n") + "`r`n"
}

function Invoke-TraceBuild {
  param(
    [string]$Root,
    [string]$Tid,
    [string]$Out,
    [string]$BasisPath,
    [string]$ResearchPath,
    [string]$ScriptPath,
    [bool]$DoChange,
    [bool]$DryRun
  )

  $tid = Get-SafeId $Tid
  if ([string]::IsNullOrWhiteSpace($Out)) {
    if ([string]::IsNullOrWhiteSpace($Root)) { throw '未指定 -OutDir 时必须提供 -ProjectRoot' }
    $Out = Join-Path $Root ('intake\derived\source-trace\' + $tid)
  }
  $uploadDir = Join-Path $Out 'uploads'
  $entryDir = Join-Path $Out 'entries'

  $now = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' Asia/Shanghai'
  $hasBasis = (-not [string]::IsNullOrWhiteSpace($BasisPath) -and (Test-Path -LiteralPath $BasisPath))
  $hasResearch = (-not [string]::IsNullOrWhiteSpace($ResearchPath) -and (Test-Path -LiteralPath $ResearchPath))
  $hasScript = (-not [string]::IsNullOrWhiteSpace($ScriptPath) -and (Test-Path -LiteralPath $ScriptPath))

  if ($DryRun) {
    Write-Info ('WHATIF: 将在 ' + $Out + ' 写出源头直溯作业（情形 M）。写出 UTF-8 BOM。不覆盖 intake/raw。不能自动上传。不得编造官方原文。走完溯源不等于项目已就绪。不得替人定主题。')
    Write-Info ('WHATIF: 作品依据=' + (Get-PresentLabel $hasBasis) + '；考据=' + (Get-PresentLabel $hasResearch) + '；视频文案=' + (Get-PresentLabel $hasScript) + '。允许只上传其中一部分。')
    if (-not $hasBasis -and -not $hasResearch -and -not $hasScript) {
      Write-Info 'WHATIF: 三种材料都缺失时仍会写作业卡，条目为 0，并在总表标明溯源缺失/待补。'
    }
    if ($DoChange) { Write-Info 'WHATIF: 已指定 -Change，将更新同一 TraceId 的 derived 产出，仍不覆盖 intake/raw。' }
    Write-Info 'WHATIF: 不调用模型，不另写爬虫，不调用 Viki API，不访问真实站点。本模式不写入项目文件。'
    return @{ Ok = $true; OutDir = $Out; Wrote = $false }
  }

  if ((Test-Path -LiteralPath $Out) -and -not $DoChange) {
    $existing = Join-Path $Out '作业卡.md'
    if (Test-Path -LiteralPath $existing) {
      Write-Info ('已存在作业 ' + $tid + '。若要更新请加 -Change。不覆盖 intake/raw。')
      return @{ Ok = $false; OutDir = $Out; Wrote = $false; Reason = 'exists' }
    }
  }

  $ledgers = Load-ProjectLedgers $Root
  $segments = @()
  function Add-KindSegments([string]$path, [string]$kind, [bool]$present) {
    if (-not $present) { return }
    $txt = Read-Utf8File $path
    $parts = Split-TraceSegments $txt $kind
    foreach ($p in $parts) {
      $p['Kind'] = $kind
      $script:segBag += ,$p
    }
  }
  $script:segBag = @()
  if ($hasBasis) { Add-KindSegments $BasisPath '作品依据' $true }
  if ($hasResearch) { Add-KindSegments $ResearchPath '考据' $true }
  if ($hasScript) { Add-KindSegments $ScriptPath '视频文案' $true }
  $segments = $script:segBag
  $rows = New-TraceRows $segments $ledgers

  $ctx = New-Object System.Collections.Hashtable
  $ctx['TraceId'] = $tid
  $ctx['BasisStatus'] = Get-PresentLabel $hasBasis
  $ctx['ResearchStatus'] = Get-PresentLabel $hasResearch
  $ctx['ScriptStatus'] = Get-PresentLabel $hasScript
  $ctx['BasisName'] = $(if ($hasBasis) { $BasisPath } else { '（缺失）' })
  $ctx['ResearchName'] = $(if ($hasResearch) { $ResearchPath } else { '（缺失）' })
  $ctx['ScriptName'] = $(if ($hasScript) { $ScriptPath } else { '（缺失）' })
  $ctx['Time'] = $now
  $ctx['Count'] = $rows.Count
  $ctx['Change'] = $DoChange

  New-Item -ItemType Directory -Path $uploadDir, $entryDir -Force | Out-Null

  if ($hasBasis) {
    $dest = Join-Path $uploadDir '作品依据.md'
    Copy-Item -LiteralPath $BasisPath -Destination $dest -Force
  }
  if ($hasResearch) {
    $dest = Join-Path $uploadDir '考据.md'
    Copy-Item -LiteralPath $ResearchPath -Destination $dest -Force
  }
  if ($hasScript) {
    $dest = Join-Path $uploadDir '视频文案.md'
    Copy-Item -LiteralPath $ScriptPath -Destination $dest -Force
  }

  Write-Utf8BomFile (Join-Path $Out '作业卡.md') (New-JobCardText $ctx)
  Write-Utf8BomFile (Join-Path $Out '溯源总表.md') (New-TableText $ctx $rows)
  Write-Utf8BomFile (Join-Path $Out '结论与建议.md') (New-ConclusionsText $ctx $rows)
  Write-Utf8BomFile (Join-Path $Out '门禁-源头直溯.md') (New-GateText $ctx)
  foreach ($r in $rows) {
    Write-Utf8BomFile (Join-Path $entryDir ($r.Id + '.md')) (New-EntryText $r)
  }
  $readme = @(
    '# 源头直溯作业目录',
    '',
    '情形 M。本目录位于 intake/derived/source-trace/，不覆盖 intake/raw 原文件。走完溯源不等于项目已就绪。不能自动上传。不得编造官方原文。'
  ) -join "`r`n"
  Write-Utf8BomFile (Join-Path $Out 'README.md') ($readme + "`r`n")

  Write-Info ('WROTE ' + $Out + ' entries=' + $rows.Count + ' 作品依据=' + (Get-PresentLabel $hasBasis) + ' 考据=' + (Get-PresentLabel $hasResearch) + ' 视频文案=' + (Get-PresentLabel $hasScript))
  return @{ Ok = $true; OutDir = $Out; Wrote = $true; Rows = $rows; Ctx = $ctx }
}

function Test-FileHasBom([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path)) { return $false }
  $b = [System.IO.File]::ReadAllBytes($Path)
  return ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF)
}

if ($SelfTest) {
  Write-Info '==== Invoke-SourceTrace SelfTest（情形 M / 源头直溯）===='
  Write-Info 'SELFTEST：只用虚构数据（虚境回响），覆盖中文回读、UTF-8 BOM、缺失来源标记，以及没有证据不得声称官方符合。不访问真实站点，不调用模型。'
  $miss = Test-SelfTestPhrases
  if ($miss) { Write-Info ('SELFTEST FAIL: 脚本缺短语：' + $miss); Exit-WithUsageLog 1 }

  if (-not (Test-MayClaimOfficialConformity '符合' @())) {
    Write-Info 'SELFTEST：无 evidence_ids 时拒绝「符合」'
  } else {
    Write-Info 'SELFTEST FAIL: 无证据时仍允许声称官方符合'
    Exit-WithUsageLog 1
  }
  if (-not (Test-MayClaimOfficialConformity '符合' @('EV-002'))) {
    Write-Info 'SELFTEST FAIL: 有 evidence_ids 时竟拒绝「符合」'
    Exit-WithUsageLog 1
  }
  $forced = Get-OfficialStatusLabel '符合' @() $false
  if ($forced -eq '符合') { Write-Info 'SELFTEST FAIL: 无证据仍输出符合'; Exit-WithUsageLog 1 }
  if ($forced -ne '依据不足') { Write-Info ('SELFTEST FAIL: 无证据时应为依据不足，实际=' + $forced); Exit-WithUsageLog 1 }

  $tmpRoot = Join-Path ([IO.Path]::GetTempPath()) ('gspw-trace-selftest-' + [guid]::NewGuid().ToString('N'))
  $tmpIn = Join-Path $tmpRoot 'in'
  $tmpProj = Join-Path $tmpRoot 'proj'
  New-Item -ItemType Directory -Path (Join-Path $tmpProj 'data'), $tmpIn -Force | Out-Null
  $evJson = '{ "evidence": [ { "evidence_id": "EV-002", "source_id": "SRC-002" } ] }'
  $srcJson = '{ "sources": [ { "source_id": "SRC-002", "title": "虚境回响/序章" } ] }'
  Write-Utf8BomFile (Join-Path $tmpProj 'data\evidence.json') $evJson
  Write-Utf8BomFile (Join-Path $tmpProj 'data\sources.json') $srcJson
  $idxDir = Join-Path $tmpProj 'intake\derived\source-index\SIX-001\entries'
  New-Item -ItemType Directory -Path $idxDir -Force | Out-Null
  Write-Utf8BomFile (Join-Path $idxDir 'WX-001.md') "# WX-001`r`n`r`n风铃在门廊轻响。`r`nsource_id SRC-002 evidence_id EV-002`r`n"

  $basisTxt = @"
# 门廊风铃

风铃在门廊轻响。这是作品依据里对门廊的短摘录，对应 SRC-002、EV-002、WX-001。

# 未入库设定

序章之后还有一座从未登记的铜镜回廊。此处没有 source_id，也没有 evidence_id。
"@
  $researchTxt = @"
# 考据草稿

「十点」若要对照外部图式，只可作为弱对应建议，来源真实不等于对本作解释正确。检索词：十点 门廊 风铃。不得替人定主题。
"@
  $scriptTxt = @"
# 口播草稿

开场可以说门廊风铃，但不要整段复制对白作引用，只用短摘录+定位。
"@
  $bFile = Join-Path $tmpIn '作品依据.md'
  $rFile = Join-Path $tmpIn '考据.md'
  $sFile = Join-Path $tmpIn '视频文案.md'
  Write-Utf8BomFile $bFile $basisTxt
  Write-Utf8BomFile $rFile $researchTxt
  Write-Utf8BomFile $sFile $scriptTxt

  $whatDir = Join-Path $tmpRoot 'whatif-out'
  $what = Invoke-TraceBuild -Root $tmpProj -Tid 'TR-SELF' -Out $whatDir -BasisPath $bFile -ResearchPath $rFile -ScriptPath $sFile -DoChange $false -DryRun $true
  if (Test-Path -LiteralPath $whatDir) {
    Write-Info 'SELFTEST FAIL: WhatIf 写入了项目文件'
    Exit-WithUsageLog 1
  }
  Write-Info 'SELFTEST WhatIf 不写入项目文件'

  $outDir = Join-Path $tmpProj 'intake\derived\source-trace\TR-SELF'
  $built = Invoke-TraceBuild -Root $tmpProj -Tid 'TR-SELF' -Out $outDir -BasisPath $bFile -ResearchPath $rFile -ScriptPath $sFile -DoChange $false -DryRun $false
  if (-not $built.Ok) { Write-Info 'SELFTEST FAIL: 未能写出溯源作业'; Exit-WithUsageLog 1 }

  foreach ($fn in @('作业卡.md','溯源总表.md','结论与建议.md','门禁-源头直溯.md','entries\ST-001.md')) {
    $fp = Join-Path $outDir $fn
    if (-not (Test-Path -LiteralPath $fp)) { Write-Info ('SELFTEST FAIL: 缺少 ' + $fn); Exit-WithUsageLog 1 }
    if (-not (Test-FileHasBom $fp)) { Write-Info ('SELFTEST FAIL: 未写出 UTF-8 BOM：' + $fn); Exit-WithUsageLog 1 }
  }
  $job = Read-Utf8File (Join-Path $outDir '作业卡.md')
  foreach ($n in @('作品依据','考据','视频文案','已上传','情形 M','源头直溯','走完溯源不等于项目已就绪','不得替人定主题')) {
    if ($job.IndexOf($n) -lt 0) { Write-Info ('SELFTEST FAIL: 作业卡回读缺少：' + $n); Exit-WithUsageLog 1 }
  }
  $table = Read-Utf8File (Join-Path $outDir '溯源总表.md')
  if ($table.IndexOf('风铃在门廊轻响') -lt 0) { Write-Info 'SELFTEST FAIL: 中文回读乱码或未保留短摘录'; Exit-WithUsageLog 1 }
  if ($table.IndexOf('官方依据不足') -lt 0 -and $table.IndexOf('溯源缺失/待补') -lt 0) {
    Write-Info 'SELFTEST FAIL: 未标记官方依据不足或溯源缺失/待补'
    Exit-WithUsageLog 1
  }
  $conc = Read-Utf8File (Join-Path $outDir '结论与建议.md')
  # The second claim has no evidence and must not let the whole conclusion claim blanket official conformity without evidence.
  if ($conc -match '全部符合' -or $conc -match '均已官方符合') {
    Write-Info 'SELFTEST FAIL: 结论在证据不全时仍整体声称官方符合'
    Exit-WithUsageLog 1
  }
  $st2 = $null
  $st2Path = Join-Path $outDir 'entries\ST-002.md'
  if (Test-Path -LiteralPath $st2Path) { $st2 = Read-Utf8File $st2Path }
  $needMissing = $false
  if ($table -match 'ST-002' -and ($table -match '依据不足' -or $table -match '官方依据不足' -or $table -match '溯源缺失/待补')) { $needMissing = $true }
  if ($st2 -and ($st2 -match '依据不足' -or $st2 -match '官方依据不足' -or $st2 -match '溯源缺失/待补')) { $needMissing = $true }
  if (-not $needMissing) { Write-Info 'SELFTEST FAIL: 无证据条目未标依据不足/溯源缺失'; Exit-WithUsageLog 1 }

  # conclusion must mention that entries without evidence cannot claim 符合, or only claim 符合 for those with evidence_ids
  if ($conc.IndexOf('没有证据不得在结论里声称官方符合') -lt 0 -and $conc.IndexOf('FACT/CANON 符合必须有 evidence_ids') -lt 0) {
    Write-Info 'SELFTEST FAIL: 结论未写无证据不得声称官方符合'
    Exit-WithUsageLog 1
  }

  if (Test-Path -LiteralPath (Join-Path $tmpProj 'intake\raw')) {
    $rawFiles = @(Get-ChildItem -LiteralPath (Join-Path $tmpProj 'intake\raw') -Recurse -File -ErrorAction SilentlyContinue)
    if ($rawFiles.Count -gt 0) { Write-Info 'SELFTEST FAIL: 不应写入 intake/raw'; Exit-WithUsageLog 1 }
  }

  $importDir = Join-Path $tmpRoot 'importdir'
  New-Item -ItemType Directory -Path $importDir -Force | Out-Null
  Copy-Item -LiteralPath $bFile -Destination (Join-Path $importDir '作品依据-门廊.md') -Force
  # missing research and script on purpose
  $out2 = Join-Path $tmpProj 'intake\derived\source-trace\TR-MISS'
  $oldBasis = $BasisFile; $oldResearch = $ResearchFile; $oldScript = $ScriptFile; $oldImport = $ImportDir
  # Resolve-TraceInputs uses script-level params; call Find-NameInDir directly
  $foundBasis = Find-NameInDir $importDir @('作品依据','依据','basis')
  if (-not $foundBasis) { Write-Info 'SELFTEST FAIL: ImportDir 未识别作品依据'; Exit-WithUsageLog 1 }
  $built2 = Invoke-TraceBuild -Root $tmpProj -Tid 'TR-MISS' -Out $out2 -BasisPath $foundBasis -ResearchPath '' -ScriptPath '' -DoChange $false -DryRun $false
  if (-not $built2.Ok) { Write-Info 'SELFTEST FAIL: 部分材料作业失败'; Exit-WithUsageLog 1 }
  $job2 = Read-Utf8File (Join-Path $out2 '作业卡.md')
  if ($job2 -notmatch '考据' -or $job2.IndexOf('缺失') -lt 0) { Write-Info 'SELFTEST FAIL: 作业卡未记录缺失材料'; Exit-WithUsageLog 1 }
  if ($job2.IndexOf('已上传') -lt 0) { Write-Info 'SELFTEST FAIL: 作业卡未记录已上传材料'; Exit-WithUsageLog 1 }
  Write-Info 'SELFTEST 部分材料（作品依据已上传，考据与视频文案缺失）记录正确'

  try { Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue } catch {}
  Write-Info 'SELFTEST PASS（中文回读、UTF-8 BOM、缺失来源标记、无证据不得声称官方符合）'
  Exit-WithUsageLog 0
}

$inputs = Resolve-TraceInputs
if ([string]::IsNullOrWhiteSpace($TraceId)) { $TraceId = 'TR-001' }

if ($WhatIf) {
  $null = Invoke-TraceBuild -Root $ProjectRoot -Tid $TraceId -Out $OutDir -BasisPath $inputs.Basis -ResearchPath $inputs.Research -ScriptPath $inputs.Script -DoChange ([bool]$Change) -DryRun $true
  Exit-WithUsageLog 0
}

if ([string]::IsNullOrWhiteSpace($ProjectRoot) -and [string]::IsNullOrWhiteSpace($OutDir)) {
  Write-Info 'FAIL: 未指定 -OutDir 时必须提供 -ProjectRoot'
  Exit-WithUsageLog 2
}

$result = Invoke-TraceBuild -Root $ProjectRoot -Tid $TraceId -Out $OutDir -BasisPath $inputs.Basis -ResearchPath $inputs.Research -ScriptPath $inputs.Script -DoChange ([bool]$Change) -DryRun $false
if ($result.Ok) { Exit-WithUsageLog 0 } else { Exit-WithUsageLog 1 }
