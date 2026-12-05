#Requires -Version 5.1
<#
.SYNOPSIS
  术语知识库：以可人工修订的 Markdown 词条为源，重建可查询索引，并可导出后续解读用的加载包。
.DESCRIPTION
  情形 N / 术语知识库。词条源是人可直接改正的 Markdown；index.json 是可查询的数据库，不要求 SQLite 或固定 Python 路径。
  脚本可从已读取工作区的标题/名词清单、人物关系表抽出候选词条草稿，不得编造定义或官方设定。
  AI 草稿不得当作已核准。状态只有在人改正或确认之后才能变为已核准。
  后续解读必须加载已核准术语。未核准草稿须标明不得当作已定论。
  缺来源标「来源缺失/待补」，禁止猜写。不得替人定主题。不能把整个工作区一次性塞进提示。
  定义保持简短，用定位回指来源。解说引用禁令不放开。
  不调用模型。不能自动上传。不覆盖 intake/raw。写出 UTF-8 BOM。
#>
param(
  [string]$ProjectRoot = "",
  [string]$WorkspaceId = "",
  [string]$LoadPackId = "LP-001",
  [string]$OutDir = "",
  [switch]$RebuildIndex,
  [switch]$HarvestCandidates,
  [switch]$ExportLoadPack,
  [switch]$IncludeDrafts,
  [switch]$Continue,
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

$knowLib = Join-Path $here 'KnowledgeUtils.ps1'
if (Test-Path -LiteralPath $knowLib) { . $knowLib }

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
    return [System.IO.File]::ReadAllText($Path, (New-Object System.Text.UTF8Encoding $false))
  }
}

$usageLib = Join-Path $here 'UsageLog.ps1'
if (Test-Path -LiteralPath $usageLib) { . $usageLib }
elseif (-not (Get-Command Exit-WithUsageLog -ErrorAction SilentlyContinue)) {
  function Exit-WithUsageLog { param([int]$Code = 0, [string]$Summary = '') exit $Code }
}

function Write-Info([string]$Message) { Write-Host $Message }

function Get-GlossaryRoot([string]$ProjectRoot) {
  return (Join-Path $ProjectRoot 'knowledge\glossary')
}

function Normalize-GlossaryStatus([string]$Status) {
  $s = ([string]$Status).Trim()
  if ($s -match '已核准|approved') { return 'approved' }
  if ($s -match '待人改正|awaiting human correction') { return 'awaiting human correction' }
  if ($s -match '已退役|retired') { return 'retired' }
  if ($s -match 'AI 草稿|AI草稿|ai draft|待填') { return 'AI draft' }
  if ([string]::IsNullOrWhiteSpace($s)) { return 'AI draft' }
  return $s
}

function Test-StatusIsApproved([string]$Status) {
  return ((Normalize-GlossaryStatus $Status) -eq 'approved')
}

function Get-FieldFromEntry([string]$Text, [string]$Label) {
  $pattern = '(?m)^\|\s*' + [regex]::Escape($Label) + '\s*\|\s*(.*?)\s*\|'
  $m = [regex]::Match($Text, $pattern)
  if ($m.Success) { return $m.Groups[1].Value.Trim() }
  return ''
}

function Convert-EntryFile {
  param([string]$Path)
  $text = Read-Utf8File $Path
  if ($null -eq $text) { return $null }
  $termId = Get-FieldFromEntry $text '词条编号'
  if ([string]::IsNullOrWhiteSpace($termId)) { $termId = [IO.Path]::GetFileNameWithoutExtension($Path) }
  $canonical = Get-FieldFromEntry $text '规范名称'
  $aliases = Get-FieldFromEntry $text '别名或译名'
  $category = Get-FieldFromEntry $text '类别'
  $definition = Get-FieldFromEntry $text '简短定义'
  $evidence = Get-FieldFromEntry $text '证据或定位'
  $related = Get-FieldFromEntry $text '相关词条'
  $status = Normalize-GlossaryStatus (Get-FieldFromEntry $text '状态')
  $editor = Get-FieldFromEntry $text '最后编辑者'
  $uncertain = Get-FieldFromEntry $text '不确定说明'
  return [pscustomobject]@{
    term_id = $termId
    canonical = $canonical
    aliases = $aliases
    category = $category
    definition = $definition
    evidence = $evidence
    related = $related
    status = $status
    last_editor = $editor
    uncertainty = $uncertain
    path = ('entries/' + [IO.Path]::GetFileName($Path))
    source_path = $Path
  }
}

function Get-NextTermId([object[]]$Entries) {
  $max = 0
  foreach ($e in @($Entries)) {
    if ([string]$e.term_id -match 'TN-(\d+)') {
      $n = [int]$Matches[1]
      if ($n -gt $max) { $max = $n }
    }
  }
  return ('TN-{0:000}' -f ($max + 1))
}

function New-EntryMarkdown {
  param($Entry)
  $def = [string]$Entry.definition
  if ([string]::IsNullOrWhiteSpace($def)) { $def = '（待填写。AI 草稿不得当作已核准，不得编造官方原文。）' }
  $evidence = [string]$Entry.evidence
  if ([string]::IsNullOrWhiteSpace($evidence)) { $evidence = '来源缺失/待补' }
  $statusLabel = [string]$Entry.status
  if ($statusLabel -eq 'approved') { $statusLabel = '已核准' }
  elseif ($statusLabel -eq 'awaiting human correction') { $statusLabel = '待人改正' }
  elseif ($statusLabel -eq 'retired') { $statusLabel = '已退役' }
  else { $statusLabel = 'AI 草稿' }
  return @"
# 术语词条 $($Entry.term_id)

| 字段 | 值 |
|------|----|
| 词条编号 | $($Entry.term_id) |
| 规范名称 | $($Entry.canonical) |
| 别名或译名 | $($Entry.aliases) |
| 类别 | $($Entry.category) |
| 简短定义 | $def |
| 证据或定位 | $evidence |
| 相关词条 | $($Entry.related) |
| 状态 | $statusLabel |
| 最后编辑者 | $($Entry.last_editor) |
| 不确定说明 | $($Entry.uncertainty) |

AI 草稿不得当作已核准。只有人改正或确认后才能改为已核准。定义保持简短，用定位回指来源，不得把整段对白贴进词条。后续解读必须加载已核准术语。未核准草稿须标明不得当作已定论。不得替人定主题。不得编造官方原文。
"@
}

function Read-AllEntries([string]$GlossaryRoot) {
  $dir = Join-Path $GlossaryRoot 'entries'
  $list = @()
  if (-not (Test-Path -LiteralPath $dir)) { return $list }
  $files = @(Get-ChildItem -LiteralPath $dir -Filter 'TN-*.md' -File | Sort-Object Name)
  foreach ($f in $files) {
    $e = Convert-EntryFile $f.FullName
    if ($null -ne $e) { $list += $e }
  }
  return $list
}

function Get-StatusCounts($Entries) {
  $approved = 0; $draft = 0; $awaiting = 0; $retired = 0; $other = 0
  foreach ($e in @($Entries)) {
    $s = Normalize-GlossaryStatus $e.status
    switch ($s) {
      'approved' { $approved++ }
      'awaiting human correction' { $awaiting++ }
      'retired' { $retired++ }
      'AI draft' { $draft++ }
      default { $other++ }
    }
  }
  return [pscustomobject]@{ approved = $approved; ai_draft = $draft; awaiting_human_correction = $awaiting; retired = $retired; other = $other }
}

function Write-GlossaryIndex {
  param([string]$GlossaryRoot, $Entries, [bool]$DryRun)
  $counts = Get-StatusCounts $Entries
  if ($DryRun) { return $counts }
  New-Item -ItemType Directory -Path (Join-Path $GlossaryRoot 'entries') -Force | Out-Null
  $rows = @('# 术语总表', '', '后续解读必须加载已核准术语。AI 草稿不得当作已核准。未核准草稿须标明不得当作已定论。不得编造官方原文。缺来源标「来源缺失/待补」。不得替人定主题。不能把整个工作区一次性塞进提示。', '', ('- 已核准：' + $counts.approved), ('- AI 草稿：' + $counts.ai_draft), ('- 待人改正：' + $counts.awaiting_human_correction), ('- 已退役：' + $counts.retired), '', '| 词条编号 | 规范名称 | 类别 | 状态 | 最后编辑者 | 证据或定位 |', '|----------|----------|------|------|------------|------------|')
  foreach ($e in @($Entries)) {
    $st = Normalize-GlossaryStatus $e.status
    $stLabel = $st
    if ($st -eq 'approved') { $stLabel = '已核准' }
    elseif ($st -eq 'AI draft') { $stLabel = 'AI 草稿' }
    elseif ($st -eq 'awaiting human correction') { $stLabel = '待人改正' }
    elseif ($st -eq 'retired') { $stLabel = '已退役' }
    $rows += ('| ' + $e.term_id + ' | ' + $e.canonical + ' | ' + $e.category + ' | ' + $stLabel + ' | ' + $e.last_editor + ' | ' + $e.evidence + ' |')
  }
  Write-Utf8BomFile -Path (Join-Path $GlossaryRoot '术语总表.md') -Text (($rows -join "`r`n") + "`r`n")

  $idxEntries = @()
  foreach ($e in @($Entries)) {
    $idxEntries += [pscustomobject]@{
      term_id = $e.term_id
      canonical = $e.canonical
      aliases = $e.aliases
      category = $e.category
      status = (Normalize-GlossaryStatus $e.status)
      last_editor = $e.last_editor
      evidence = $e.evidence
      path = $e.path
    }
  }
  $idx = [pscustomobject]@{
    version = 'V4.13'
    updated = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
    counts = $counts
    entries = $idxEntries
  } | ConvertTo-Json -Depth 6
  Write-Utf8BomFile -Path (Join-Path $GlossaryRoot 'index.json') -Text $idx
  return $counts
}

function Export-GlossaryLoadPack {
  param(
    [string]$GlossaryRoot,
    [string]$LoadPackId,
    $Entries,
    [bool]$IncludeDrafts,
    [bool]$DryRun
  )
  $approved = @($Entries | Where-Object { Test-StatusIsApproved $_.status })
  $drafts = @($Entries | Where-Object { -not (Test-StatusIsApproved $_.status) -and (Normalize-GlossaryStatus $_.status) -ne 'retired' })
  $lines = @()
  $lines += ('# 术语加载包 ' + $LoadPackId)
  $lines += ''
  $lines += '后续解读必须加载已核准术语。AI 草稿不得当作已核准。未核准草稿须标明不得当作已定论。不能把整个工作区一次性塞进提示。解说引用禁令不放开：只用短定义与定位。不得替人定主题。不得编造官方原文。'
  $lines += ''
  $lines += '## 已核准词条（可在后续解读中作为知识使用）'
  $lines += ''
  if ($approved.Count -eq 0) {
    $lines += '- （当前没有已核准词条。不得把 AI 草稿当成已核准。）'
  } else {
    foreach ($e in $approved) {
      $lines += ('### ' + $e.term_id + ' ' + $e.canonical)
      $lines += ('- 类别：' + $e.category)
      $lines += ('- 简短定义：' + $e.definition)
      $lines += ('- 证据或定位：' + $e.evidence)
      $lines += ''
    }
  }
  if ($IncludeDrafts) {
    $lines += '## 未核准草稿（不得当作已定论）'
    $lines += ''
    $lines += '以下条目状态不是已核准，只供对照，不得写成已定事实。'
    $lines += ''
    foreach ($e in $drafts) {
      $lines += ('### ' + $e.term_id + ' ' + $e.canonical + '（' + (Normalize-GlossaryStatus $e.status) + '，未核准）')
      $def = [string]$e.definition
      if ([string]::IsNullOrWhiteSpace($def)) { $def = '（无定义，来源缺失/待补，不得猜写。）' }
      $lines += ('- 简短定义：' + $def)
      $lines += ('- 证据或定位：' + $e.evidence)
      $lines += ''
    }
  } else {
    $lines += '## 未包含的草稿'
    $lines += ''
    $lines += ('本加载包默认不纳入 ' + $drafts.Count + ' 条未核准草稿。如需一并查看，使用 -IncludeDrafts，但仍须标明不得当作已定论。')
    $lines += ''
  }
  $text = ($lines -join "`r`n") + "`r`n"
  if (-not $DryRun) {
    $packDir = Join-Path $GlossaryRoot 'load-packs'
    New-Item -ItemType Directory -Path $packDir -Force | Out-Null
    Write-Utf8BomFile -Path (Join-Path $packDir ($LoadPackId + '.md')) -Text $text
  }
  return $text
}

function Get-ExistingTermKeys($Entries) {
  $map = @{}
  foreach ($e in @($Entries)) {
    $c = ([string]$e.canonical).Trim()
    if ($c) { $map[$c] = $e }
    $als = ([string]$e.aliases)
    foreach ($a in @($als -split '[,;；、]')) {
      $t = $a.Trim()
      if ($t) { $map[$t] = $e }
    }
  }
  return $map
}

function Harvest-CandidateStubs {
  param(
    [string]$ProjectRoot,
    [string]$WorkspaceId,
    $Entries,
    [bool]$DryRun
  )
  $newOnes = @()
  $keys = Get-ExistingTermKeys $Entries
  $sources = @()
  $wsId = $WorkspaceId
  if ([string]::IsNullOrWhiteSpace($wsId)) { $wsId = 'WS-001' }
  $candPath = Join-Path $ProjectRoot ('intake\derived\workspace\' + $wsId + '\候选术语.md')
  if (Test-Path -LiteralPath $candPath) { $sources += $candPath }
  $charPath = Join-Path $ProjectRoot '06-人物关系.md'
  if (Test-Path -LiteralPath $charPath) { $sources += $charPath }

  foreach ($src in $sources) {
    $text = Read-Utf8File $src
    $rel = $src
    try { $rel = $src.Substring($ProjectRoot.Length).TrimStart('\','/') } catch { }
    $nl = [string][char]10
    $lineNo = 0
    foreach ($ln in ($text.Replace([string][char]13, $nl) -split $nl)) {
      $lineNo++
      $s = $ln.Trim()
      $term = ''
      if ($s -match '^[-*]\s*([^@：:：]{2,40})') { $term = $Matches[1].Trim() }
      elseif ($s -match '^#{1,3}\s+(.+)$') { $term = $Matches[1].Trim() }
      elseif ($s -match '^\|\s*([^|]+)\s*\|' -and $s -notmatch '字段|规范|---') { $term = $Matches[1].Trim() }
      $term = ($term -replace '[#*_`]', '').Trim()
      if ($term.Length -lt 2 -or $term.Length -gt 40) { continue }
      if ($term -match '名词清单|设定摘记|候选术语|人物|说明') { continue }
      if ($keys.ContainsKey($term)) { continue }
      $id = Get-NextTermId (@($Entries) + $newOnes)
      $stub = [pscustomobject]@{
        term_id = $id
        canonical = $term
        aliases = ''
        category = 'other'
        definition = '（待填写。AI 草稿不得当作已核准，不得编造官方原文。）'
        evidence = ($rel + ' #' + $lineNo)
        related = ''
        status = 'AI draft'
        last_editor = 'AI'
        uncertainty = '仅从标题或清单抽出名称，未写定义。来源缺失/待补的定义禁止猜写。'
        path = ('entries/' + $id + '.md')
      }
      $newOnes += $stub
      $keys[$term] = $stub
    }
  }
  if (-not $DryRun) {
    $entryDir = Join-Path (Get-GlossaryRoot $ProjectRoot) 'entries'
    New-Item -ItemType Directory -Path $entryDir -Force | Out-Null
    foreach ($n in $newOnes) {
      Write-Utf8BomFile -Path (Join-Path $entryDir ($n.term_id + '.md')) -Text (New-EntryMarkdown $n)
    }
  }
  return $newOnes
}

function Test-SelfTestPhrases {
  $c = Get-Content -LiteralPath $scriptPath -Encoding UTF8 -Raw
  $need = @(
    '术语知识库',
    '情形 N',
    'AI 草稿不得当作已核准',
    '后续解读必须加载已核准术语',
    '未核准草稿须标明不得当作已定论',
    '不得编造官方原文',
    '来源缺失/待补',
    '不得替人定主题',
    '写出 UTF-8 BOM',
    '不能把整个工作区一次性塞进提示',
    '不能自动上传',
    '不覆盖 intake/raw',
    '不调用模型'
  )
  $miss = @()
  foreach ($n in $need) { if ($c -notmatch [regex]::Escape($n)) { $miss += $n } }
  if ($c -notmatch '\[switch\]\$WhatIf') { $miss += '-WhatIf' }
  if ($c -notmatch '\[switch\]\$SelfTest') { $miss += '-SelfTest' }
  return $miss
}

if ($SelfTest) {
  Write-Info '==== Update-Glossary SelfTest（情形 N / 术语知识库）===='
  $miss = Test-SelfTestPhrases
  if ($miss.Count -gt 0) {
    Write-Info ('SelfTest 失败：脚本缺少固定用语：' + ($miss -join '；'))
    Exit-WithUsageLog 1
  }
  $tmp = Join-Path $env:TEMP ('gspw-glossary-' + [guid]::NewGuid().ToString('N'))
  $proj = Join-Path $tmp 'project'
  $gRoot = Join-Path $proj 'knowledge\glossary'
  New-Item -ItemType Directory -Path (Join-Path $gRoot 'entries') -Force | Out-Null
  try {
    if (Get-Command Initialize-ScriptUsageLog -ErrorAction SilentlyContinue) {
      Initialize-ScriptUsageLog -ProjectRoot $proj -ScriptName 'Update-Glossary.ps1' -ArgumentSummary 'SelfTest=yes' -IsWhatIf:$false -IsSelfTest:$true
    }
    $approved = [pscustomobject]@{
      term_id='TN-001'; canonical='虚境回响'; aliases=''; category='concept'; definition='虚构样例作品名。'; evidence='00-project-fingerprint.md'; related=''; status='approved'; last_editor='human'; uncertainty=''; path='entries/TN-001.md'
    }
    $draft = [pscustomobject]@{
      term_id='TN-002'; canonical='残响匣'; aliases=''; category='item'; definition=''; evidence=''; related=''; status='AI draft'; last_editor='AI'; uncertainty='定义未写'; path='entries/TN-002.md'
    }
    Write-Utf8BomFile -Path (Join-Path $gRoot 'entries\TN-001.md') -Text (New-EntryMarkdown $approved)
    Write-Utf8BomFile -Path (Join-Path $gRoot 'entries\TN-002.md') -Text (New-EntryMarkdown $draft)

    $beforeFiles = @(Get-ChildItem -LiteralPath $gRoot -Recurse -File | ForEach-Object { $_.FullName + ':' + $_.Length })
    $entriesDry = @(Read-AllEntries $gRoot)
    $null = Write-GlossaryIndex -GlossaryRoot $gRoot -Entries $entriesDry -DryRun:$true
    $null = Export-GlossaryLoadPack -GlossaryRoot $gRoot -LoadPackId 'LP-001' -Entries $entriesDry -IncludeDrafts:$false -DryRun:$true
    $afterFiles = @(Get-ChildItem -LiteralPath $gRoot -Recurse -File | ForEach-Object { $_.FullName + ':' + $_.Length })
    if (($beforeFiles -join '|') -ne ($afterFiles -join '|')) { Write-Info 'SelfTest 失败：WhatIf/DryRun 不应改写项目'; Exit-WithUsageLog 1 }

    $entries = @(Read-AllEntries $gRoot)
    $counts = Write-GlossaryIndex -GlossaryRoot $gRoot -Entries $entries -DryRun:$false
    if ($counts.approved -ne 1) { Write-Info ('SelfTest 失败：已核准计数应为 1，实际 ' + $counts.approved); Exit-WithUsageLog 1 }
    if ($counts.ai_draft -ne 1) { Write-Info ('SelfTest 失败：AI 草稿计数应为 1，实际 ' + $counts.ai_draft); Exit-WithUsageLog 1 }
    $idx = Read-Utf8File (Join-Path $gRoot 'index.json') | ConvertFrom-Json
    $draftInApproved = @($idx.entries | Where-Object { $_.canonical -eq '残响匣' -and $_.status -eq 'approved' })
    if ($draftInApproved.Count -gt 0) { Write-Info 'SelfTest 失败：AI 草稿被计为已核准'; Exit-WithUsageLog 1 }

    $pack = Export-GlossaryLoadPack -GlossaryRoot $gRoot -LoadPackId 'LP-001' -Entries $entries -IncludeDrafts:$false -DryRun:$false
    if ($pack -notmatch '虚境回响') { Write-Info 'SelfTest 失败：加载包未包含已核准词条'; Exit-WithUsageLog 1 }
    if ($pack -match '### TN-002' -and $pack -notmatch '未包含的草稿') { Write-Info 'SelfTest 失败：默认加载包不应展开未核准草稿正文'; Exit-WithUsageLog 1 }
    if ($pack -notmatch '不能把整个工作区一次性塞进提示') { Write-Info 'SelfTest 失败：加载包未写加载包规则'; Exit-WithUsageLog 1 }
    $pack2 = Export-GlossaryLoadPack -GlossaryRoot $gRoot -LoadPackId 'LP-002' -Entries $entries -IncludeDrafts:$true -DryRun:$false
    if ($pack2 -notmatch '未核准草稿（不得当作已定论）') { Write-Info 'SelfTest 失败：含草稿加载包未标明未核准'; Exit-WithUsageLog 1 }
    if ($pack2 -notmatch '残响匣') { Write-Info 'SelfTest 失败：含草稿加载包应列出残响匣并标明未核准'; Exit-WithUsageLog 1 }

    $emptyEv = Get-FieldFromEntry (Read-Utf8File (Join-Path $gRoot 'entries\TN-002.md')) '证据或定位'
    if ($emptyEv -ne '来源缺失/待补') { Write-Info ('SelfTest 失败：缺来源应标来源缺失/待补，实际：' + $emptyEv); Exit-WithUsageLog 1 }
    $def2 = Get-FieldFromEntry (Read-Utf8File (Join-Path $gRoot 'entries\TN-002.md')) '简短定义'
    if ($def2 -match '官方设定是' -or $def2 -match '本作品的主题') { Write-Info 'SelfTest 失败：不得编造官方原文或主题'; Exit-WithUsageLog 1 }

    $idxBytes = [System.IO.File]::ReadAllBytes((Join-Path $gRoot 'index.json'))
    if (-not ($idxBytes.Length -ge 3 -and $idxBytes[0] -eq 0xEF -and $idxBytes[1] -eq 0xBB -and $idxBytes[2] -eq 0xBF)) {
      Write-Info 'SelfTest 失败：index.json 没有 UTF-8 BOM'; Exit-WithUsageLog 1
    }
    $table = Read-Utf8File (Join-Path $gRoot '术语总表.md')
    if ($table -notmatch '虚境回响') { Write-Info 'SelfTest 失败：中文回读失败'; Exit-WithUsageLog 1 }

    Write-Info 'SELFTEST 中文往返、UTF-8 BOM、AI 草稿不得当作已核准、索引重建、加载包规则、缺来源不猜写均通过。不调用模型。'
    if (Get-Command Complete-ScriptUsageLog -ErrorAction SilentlyContinue) { Complete-ScriptUsageLog -ExitCode 0 -Summary 'SelfTest pass' }
    Exit-WithUsageLog 0
  } finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
  }
}

if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
  $ProjectRoot = Split-Path -Parent $here
}
$ProjectRoot = [IO.Path]::GetFullPath($ProjectRoot)

if (Get-Command Initialize-ScriptUsageLog -ErrorAction SilentlyContinue) {
  $usageWhatIf = [bool]$WhatIf
  $usageSelfTest = [bool]$SelfTest
  $usageSummary = 'WhatIf=' + $(if ($usageWhatIf) { 'yes' } else { 'no' }) + '; SelfTest=' + $(if ($usageSelfTest) { 'yes' } else { 'no' }) + '; RebuildIndex=' + $(if ($RebuildIndex) { 'yes' } else { 'no' }) + '; ExportLoadPack=' + $(if ($ExportLoadPack) { 'yes' } else { 'no' })
  Initialize-ScriptUsageLog -ProjectRoot $ProjectRoot -ScriptName 'Update-Glossary.ps1' -ArgumentSummary $usageSummary -IsWhatIf:$usageWhatIf -IsSelfTest:$usageSelfTest
}

$doRebuild = [bool]$RebuildIndex -or [bool]$Change -or [bool]$Continue -or [bool]$HarvestCandidates -or [bool]$ExportLoadPack
if (-not $doRebuild) { $doRebuild = $true }

$gRoot = Get-GlossaryRoot $ProjectRoot
New-Item -ItemType Directory -Path (Join-Path $gRoot 'entries') -Force -ErrorAction SilentlyContinue | Out-Null

try {
  $harvested = @()
  if ($HarvestCandidates) {
    $current = @(Read-AllEntries $gRoot)
    $harvested = @(Harvest-CandidateStubs -ProjectRoot $ProjectRoot -WorkspaceId $WorkspaceId -Entries $current -DryRun:([bool]$WhatIf))
    Write-Info ('候选词条草稿：' + $harvested.Count + '（AI 草稿不得当作已核准，不得编造官方原文）')
  }
  $entries = @(Read-AllEntries $gRoot)
  if ($WhatIf) {
    $counts = Get-StatusCounts $entries
    Write-Info ('WHATIF 将重建术语索引，已核准=' + $counts.approved + '，AI 草稿=' + $counts.ai_draft + '。不写入项目。后续解读必须加载已核准术语。AI 草稿不得当作已核准。')
    if ($ExportLoadPack) { $null = Export-GlossaryLoadPack -GlossaryRoot $gRoot -LoadPackId $LoadPackId -Entries $entries -IncludeDrafts:([bool]$IncludeDrafts) -DryRun:$true }
    if (Get-Command Complete-ScriptUsageLog -ErrorAction SilentlyContinue) { Complete-ScriptUsageLog -ExitCode 0 -Summary 'WhatIf' }
    Exit-WithUsageLog 0
  }
  $counts = Write-GlossaryIndex -GlossaryRoot $gRoot -Entries $entries -DryRun:$false
  Write-Info ('已重建术语索引：已核准=' + $counts.approved + '，AI 草稿=' + $counts.ai_draft + '。AI 草稿不得当作已核准。后续解读必须加载已核准术语。')
  if ($ExportLoadPack) {
    $null = Export-GlossaryLoadPack -GlossaryRoot $gRoot -LoadPackId $LoadPackId -Entries $entries -IncludeDrafts:([bool]$IncludeDrafts) -DryRun:$false
    Write-Info ('已导出加载包 knowledge/glossary/load-packs/' + $LoadPackId + '.md 。不能把整个工作区一次性塞进提示。')
  }
  if (Get-Command Complete-ScriptUsageLog -ErrorAction SilentlyContinue) { Complete-ScriptUsageLog -ExitCode 0 -Summary ('approved=' + $counts.approved) }
  Exit-WithUsageLog 0
} catch {
  Write-Info ('失败：' + $_)
  if (Get-Command Complete-ScriptUsageLog -ErrorAction SilentlyContinue) { Complete-ScriptUsageLog -ExitCode 1 -Summary 'failed' }
  Exit-WithUsageLog 1
}
