#Requires -Version 5.1
<#
.SYNOPSIS
  按记忆检索已入库的剧情文本，打分后优先给出或停下请你确认。
.DESCRIPTION
  情形 Q。这是按需使用的考据检索，不是每次启动都要问的步骤。
  范围仅限已经入库的页面、章节全文、来源节选、截图转写、视频画面文字，以及术语库别名。
  查询分近句模糊匹配与情景/俗称扩展。脚本只做确定性收集、清理、别名扩展、编辑距离/字 n-gram 匹配与打分，不调用模型，不得假装理解剧情。
  不得编造官方原文。不得把模糊联想升级成官方设定。未核准草稿只标「草稿候选」。
  一条明显领先则优先给出文件与定位短摘录；多条分数接近则状态 NEED_CONFIRM，列给你选；都不够线则如实写「本地未命中」，可能没有独立页面或还没进库，而不是直接报错。
  可选站点搜索只在你提供维基根时拉标题候选，标「未确认站点候选」，不能当成原文，仍须确认后才能取页。禁止整站爬取。不使用 Cookie / SESSDATA。
  完成检索不等于已校对，也不等于可引用进成片，更不等于已定主题或术语已核准。
  运行本检索不会自动启动使用日志会话。给出 -ProjectRoot 不是启动日志的许可。
  本面板不是 Unity/IMA 官方插件。短摘录只用于定位，不得整段复制对白或歌词当作解说引用。
.PARAMETER ProjectRoot
  片子项目根目录。
.PARAMETER Query
  你记得的近句，或情景/俗称描述。
.PARAMETER Mode
  Auto（默认）/ Quote（近句）/ Situation（情景或俗称）。
.PARAMETER Select
  按候选名称、相对路径或次序选定。
.PARAMETER Phrase
  对话用语，如「确认这条」「换一个查询」「使用上次选定」。否定意图优先。
.PARAMETER WikiRoot
  可选。仅当与 -SiteSearch 一起使用时，用 MediaWiki list=search 或 opensearch 拉标题候选。
.PARAMETER SiteSearch
  可选站点标题搜索。不把结果写成原文。SelfTest / WhatIf 不访问真实站点。
.PARAMETER OpenPanel
  打开本地面板。浏览器在 file:// 下通常不能直接写进项目，请导入或在对话里回复。
.PARAMETER ImportFile
  导入面板或记录文件中的选定。
.PARAMETER Change
  开始新查询，不把上次选定悄悄沿用。
.PARAMETER ReuseLast
  明确复用上次选定。
.PARAMETER WhatIf
  只演练，不写文件，不访问网络。
.PARAMETER SelfTest
  只用虚构「虚境回响」材料，不访问真实站点，不调用模型。
#>
param(
  [string]$ProjectRoot = '',
  [string]$Query = '',
  [ValidateSet('Auto','Quote','Situation')]
  [string]$Mode = 'Auto',
  [string]$Select = '',
  [string]$Phrase = '',
  [string]$WikiRoot = '',
  [switch]$SiteSearch,
  [switch]$OpenPanel,
  [string]$ImportFile = '',
  [switch]$Change,
  [switch]$ReuseLast,
  [switch]$WhatIf,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Continue'
$utf8 = New-Object System.Text.UTF8Encoding $true
$here = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Path }
$encLib = Join-Path $here 'EncodingUtils.ps1'
if (Test-Path -LiteralPath $encLib) { . $encLib; if (Get-Command Set-Utf8ConsoleOutput -ErrorAction SilentlyContinue) { Set-Utf8ConsoleOutput } }
$cleanLib = Join-Path $here 'WikiClean.ps1'
if (Test-Path -LiteralPath $cleanLib) { . $cleanLib }
$ku = Join-Path $here 'KnowledgeUtils.ps1'
if (Test-Path -LiteralPath $ku) { . $ku }
$lib = Join-Path $here 'PlotTextSearch.ps1'
if (-not (Test-Path -LiteralPath $lib)) { Write-Host 'FAIL: missing PlotTextSearch.ps1'; exit 2 }
. $lib

function Write-Info([string]$m){ Write-Host $m }

function Get-MemorySearchPanelPath {
  $root = Split-Path -Parent $here
  return (Join-Path $root 'packs\memory-search\panel.html')
}

function Get-MemorySearchPhrasesPath {
  $root = Split-Path -Parent $here
  return (Join-Path $root 'packs\memory-search\phrases.md')
}

function Test-PhraseNegation {
  param([string]$Text)
  if ([string]::IsNullOrWhiteSpace($Text)) { return $false }
  return ($Text -match '不要|先不|暂不|拒绝|先别|不用检索|不要选定|不要复用|不要确认')
}

function Resolve-SearchPhraseIntent {
  param([string]$Text)
  if ([string]::IsNullOrWhiteSpace($Text)) { return 'none' }
  $t = $Text.Trim()
  if (Test-PhraseNegation $t) { return 'negate' }
  if ($t -match '换一个查询|更换检索|改查询|重新检索|换个说法|换查询') { return 'change' }
  if ($t -match '使用上次选定|复用上次|沿用上次|继续用上次') { return 'reuse' }
  if ($t -match '确认这条|选定这条|就这条|用这条|选定|确认候选') { return 'select' }
  if ($t -match '按记忆检索|检索原文|查找原文|搜原文|找那句') { return 'search' }
  return 'none'
}

function Test-SearchSelfTestPhrases {
  $src = [IO.File]::ReadAllText($PSCommandPath, $utf8)
  $need = @(
    '按记忆检索、打分、再请你确认',
    '情形 Q',
    '本地未命中',
    '草稿候选',
    '未确认站点候选',
    '完成检索不等于已校对',
    '完成检索不等于可引用进成片',
    '不得编造官方原文',
    '不得把模糊联想升级成官方设定',
    '本面板不是 Unity/IMA 官方插件',
    '运行检索不得自动启动使用日志会话',
    '建议的下一步必须是工作流步骤，不是解读主题'
  )
  foreach ($n in $need) {
    if ($src -notlike ('*' + $n + '*')) { return "缺少短语：$n" }
  }
  return ''
}

function New-SelfTestProject {
  $tmp = Join-Path $env:TEMP ('gspw-memory-search-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp -Force | Out-Null
  $enc = $utf8
  $rawDir = Join-Path $tmp 'intake\raw\pages'
  $textDir = Join-Path $tmp 'intake\derived\text'
  $chDir = Join-Path $tmp 'intake\derived\chapter-plot\CPD-DEMO\pages'
  $ixDir = Join-Path $tmp 'intake\derived\source-index\SIX-DEMO\entries'
  $exDir = Join-Path $tmp 'intake\derived\excerpts\SX-DEMO'
  $osDir = Join-Path $tmp 'intake\derived\onscreen-text\MED-DEMO'
  $geDir = Join-Path $tmp 'knowledge\glossary\entries'
  foreach ($d in @($rawDir,$textDir,$chDir,$ixDir,$exDir,$osDir,$geDir)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }

  $dirty = @"
== 门廊 ==
<!-- 隐藏注释 -->
{{剧情框|角色=守铃|门廊风铃在第三声停下，守铃才准许通行。}}
{| class="wikitable"
| 名称 || 青庭守铃
|}
正文里还有&nbsp;残响工坊的钟声。
<ref>虚构注释</ref>
[[File:fake.png|thumb|示意图]]
"@
  [IO.File]::WriteAllText((Join-Path $rawDir '虚境回响-序章-dirty.wiki.txt'), $dirty, $enc)
  $cr = Convert-WikiReadable -Text $dirty
  [void](Write-WikiCleanDerived -RawText $dirty -OutFile (Join-Path $textDir '虚境回响-序章.clean.txt'))

  $onlyBody = "守夜灯在回廊第三转角亮起，这一句只写在章节全文里，没有独立页面。`r`n（虚构占位，不是真实作品对白）`r`n"
  [IO.File]::WriteAllText((Join-Path $chDir 'P03-no-standalone-page.txt'), $onlyBody, $enc)

  $wx = "回声湾的潮声拍上青庭守铃的石阶。`r`n（虚构节选，不得整段贴进解说引用）`r`n"
  [IO.File]::WriteAllText((Join-Path $ixDir 'WX-DEMO.md'), $wx, $enc)
  [IO.File]::WriteAllText((Join-Path $exDir '转写校对卡.md'), "转写草稿：钟室里只剩一声残响。`r`n待校对`r`n", $enc)
  [IO.File]::WriteAllText((Join-Path $osDir '出字时段核验表.md'), "画面文字：残响工坊的门楣刻着旧钟。`r`n", $enc)

  $e4 = @"
# 术语词条 TN-004

| 字段 | 值 |
|------|----|
| 词条编号 | TN-004 |
| 规范名称 | 青庭守铃 |
| 别名或译名 | 守铃；廊钟 |
| 类别 | 组织 |
| 简短定义 | 虚构样例组织名，只用于演示检索扩展。 |
| 状态 | 已核准 |
"@
  $e5 = @"
# 术语词条 TN-005

| 字段 | 值 |
|------|----|
| 词条编号 | TN-005 |
| 规范名称 | 残响工坊 |
| 别名或译名 | 钟室；廊钟 |
| 类别 | 地点 |
| 简短定义 | 虚构样例地点名，只用于演示检索扩展。 |
| 状态 | 已核准 |
"@
  $e6 = @"
# 术语词条 TN-006

| 字段 | 值 |
|------|----|
| 词条编号 | TN-006 |
| 规范名称 | 夜潮私社 |
| 别名或译名 | 廊钟传闻 |
| 类别 | 组织 |
| 简短定义 | 虚构草稿词条，演示草稿候选必须标明。 |
| 状态 | AI 草稿 |
"@
  [IO.File]::WriteAllText((Join-Path $geDir 'TN-004.md'), $e4, $enc)
  [IO.File]::WriteAllText((Join-Path $geDir 'TN-005.md'), $e5, $enc)
  [IO.File]::WriteAllText((Join-Path $geDir 'TN-006.md'), $e6, $enc)
  $idx = @{
    version='V4.16'
    entries=@(
      @{ term_id='TN-004'; canonical='青庭守铃'; aliases='守铃；廊钟'; status='approved'; path='entries/TN-004.md' },
      @{ term_id='TN-005'; canonical='残响工坊'; aliases='钟室；廊钟'; status='approved'; path='entries/TN-005.md' },
      @{ term_id='TN-006'; canonical='夜潮私社'; aliases='廊钟传闻'; status='AI draft'; path='entries/TN-006.md' }
    )
  } | ConvertTo-Json -Depth 6
  [IO.File]::WriteAllText((Join-Path $tmp 'knowledge\glossary\index.json'), $idx, $enc)
  return $tmp
}

function Invoke-SearchSelfTest {
  $fail = @()
  $miss = Test-SearchSelfTestPhrases
  if ($miss) { $fail += $miss }
  if (-not (Get-Command Invoke-WikiCleanSelfTest -ErrorAction SilentlyContinue)) { $fail += '未加载 WikiClean' }
  elseif (-not (Invoke-WikiCleanSelfTest)) { $fail += 'WikiClean 自检失败' }

  $tmp = New-SelfTestProject
  $usageMarker = Join-Path $tmp 'logs\usage'
  try {
    $quote = '门廊风铃在第三声停了，守铃才允许通行。'
    $r1 = Invoke-PlotSearchCore -ProjectRoot $tmp -Query $quote -Mode 'Quote'
    $d1 = $r1.Decision
    if ($d1.Status -eq 'MISS') { $fail += '近句模糊检索应当命中清洁正文或原始页' }
    $hitText = ''
    foreach ($c in @($d1.Candidates)) { $hitText += ([string]$c.RelPath + ' ' + [string]$c.Locator + ' ' + [string]$c.Why + ';') }
    if ($hitText -notmatch '门廊风铃' -and $hitText -notmatch '守铃') { $fail += ('近句检索未定位到对白：' + $d1.Status + ' ' + $hitText) }

    $r2 = Invoke-PlotSearchCore -ProjectRoot $tmp -Query '廊钟' -Mode 'Situation'
    $names = @($r2.Decision.Candidates | ForEach-Object { [string]$_.Title + ' ' + [string]$_.Locator + ' ' + [string]$_.Why + ' ' + [string]$_.MatchedNeedle })
    $blob = ($names -join ' || ')
    $expBlob = (($r2.Expanded | ForEach-Object { $_.Text + '/' + $_.How }) -join ' ')
    if ($expBlob -notmatch '青庭守铃' -or $expBlob -notmatch '残响工坊') { $fail += ('情景扩展未列出两个已入库实体：' + $expBlob) }
    if ($expBlob -notmatch '草稿候选' -and $expBlob -notmatch '夜潮私社') { $fail += ('未标明草稿候选：' + $expBlob) }
    if ($r2.Decision.Candidates.Count -lt 2 -and $r2.Decision.Status -eq 'MISS') { $fail += '情景检索不应直接本地未命中' }

    $r3 = Invoke-PlotSearchCore -ProjectRoot $tmp -Query '守夜灯在回廊第三转角亮起' -Mode 'Quote'
    $paths3 = @($r3.Decision.Candidates | ForEach-Object { [string]$_.RelPath }) -join ' '
    if ($paths3 -notmatch 'no-standalone-page' -and $paths3 -notmatch 'P03') { $fail += ('没有独立页面的章节全文未被找回：' + $paths3 + ' status=' + $r3.Decision.Status) }

    $before = Get-ChildItem -LiteralPath $tmp -Recurse -File | ForEach-Object { $_.FullName + '|' + $_.LastWriteTimeUtc.Ticks }
    $null = Invoke-PlotSearchCore -ProjectRoot $tmp -Query '廊钟' -WhatIf
    $after = Get-ChildItem -LiteralPath $tmp -Recurse -File | ForEach-Object { $_.FullName + '|' + $_.LastWriteTimeUtc.Ticks }
    $newFiles = Compare-Object $before $after | Where-Object { $_.SideIndicator -eq '=>' }
    if ($newFiles) { $fail += ('WhatIf 核心检索不应写文件：' + ($newFiles.InputObject -join ',')) }

    $null = Write-PlotSearchResultFiles -ProjectRoot $tmp -Query $quote -Mode 'Quote' -Decision $d1
    $cur = Join-Path $tmp 'intake\derived\memory-search\current.md'
    if (-not (Test-Path -LiteralPath $cur)) { $fail += '正式检索应写出 current.md' }
    else {
      $ct = [IO.File]::ReadAllText($cur, $utf8)
      if ($ct -notmatch '完成检索不等于已校对') { $fail += '结果记录缺少完成检索不等于已校对' }
    }

    $siteUrl = New-PlotSearchSiteUrl -WikiRoot 'https://example.invalid/xuanying' -Query '廊钟' -Kind 'search'
    if ($siteUrl -notmatch 'example\.invalid' -or $siteUrl -notmatch 'list=search') { $fail += '站点搜索 URL 形状不正确' }
    $openUrl = New-PlotSearchSiteUrl -WikiRoot 'https://example.invalid/xuanying' -Query '廊钟' -Kind 'opensearch'
    if ($openUrl -notmatch 'opensearch') { $fail += 'opensearch URL 形状不正确' }

    if (Test-Path -LiteralPath (Join-Path $usageMarker 'CURRENT.txt')) { $fail += '检索自检不应启动使用日志会话' }
    $usageDirs = Get-ChildItem -LiteralPath (Join-Path $tmp 'logs') -ErrorAction SilentlyContinue
    if ($usageDirs) { $fail += '检索自检写出了 logs，可能启动了使用日志' }
  } finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
  }

  if ($fail.Count -gt 0) {
    Write-Info 'Search-PlotText SELFTEST FAIL:'
    foreach ($f in $fail) { Write-Info (' - ' + $f) }
    return $false
  }
  Write-Info 'Search-PlotText SELFTEST PASS（近句模糊命中、情景别名扩展、无独立页面也可在全文中找回、WhatIf 不写文件、未启动使用日志；不访问真实站点，不调用模型）'
  return $true
}

function Import-SearchPickFile {
  param([string]$Path)
  if (-not (Test-Path -LiteralPath $Path)) { return '' }
  $t = [IO.File]::ReadAllText($Path, $utf8)
  if ($t -match '(?m)^选定[：:]\s*(.+)$') { return $Matches[1].Trim() }
  if ($t -match '选定名称[：:]\s*(.+)$') { return $Matches[1].Trim() }
  if ($t -match '(?m)^Select[：:]\s*(.+)$') { return $Matches[1].Trim() }
  return ''
}

function Select-PlotSearchCandidate {
  param(
    [string]$ProjectRoot,
    [string]$SelectValue,
    [switch]$WhatIf
  )
  $dir = Get-PlotSearchMemoryDir $ProjectRoot
  $candPath = Join-Path $dir 'candidates.md'
  $curPath = Join-Path $dir 'current.md'
  if (-not (Test-Path -LiteralPath $candPath)) {
    Write-Info 'FAIL: 还没有候选列表。请先运行检索。'
    return 2
  }
  $candText = [IO.File]::ReadAllText($candPath, $utf8)
  $query = ''
  if (Test-Path -LiteralPath $curPath) {
    $curText = [IO.File]::ReadAllText($curPath, $utf8)
    if ($curText -match '(?m)^- 查询：\s*(.+)$') { $query = $Matches[1].Trim() }
  }
  $pickedName = ''
  $pickedPath = ''
  $pickedScore = ''
  $pickedWhy = ''
  $pickedLoc = ''
  $sel = $SelectValue.Trim()
  foreach ($ln in ($candText -split '[\r\n]+')) {
    if ($ln -notmatch '^\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*([^|]+)\|\s*([^|]+)\|\s*([^|]+)\|\s*(.+)\|\s*$') { continue }
    $idx = $Matches[1].Trim()
    $score = $Matches[2].Trim()
    $name = $Matches[3].Trim()
    $rel = $Matches[4].Trim()
    $why = $Matches[5].Trim()
    $loc = $Matches[6].Trim()
    if ($sel -eq $idx -or $sel -eq $name -or $sel -eq $rel -or ($sel -and $name -like ('*' + $sel + '*')) -or ($sel -and $rel -like ('*' + $sel + '*'))) {
      $pickedName = $name; $pickedPath = $rel; $pickedScore = $score; $pickedWhy = $why; $pickedLoc = $loc
      break
    }
  }
  if (-not $pickedName) {
    Write-Info ('FAIL: 无法在候选列表中匹配选定「' + $sel + '」。请改用名称、相对路径或次序。')
    return 1
  }
  $now = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' Asia/Shanghai'
  $text = @(
    '# 检索选定记录',
    '',
    '- 情形：Q',
    '- 状态：已由人选定',
    '- 查询：' + $query,
    '- 选定名称：' + $pickedName,
    '- 位置：' + $pickedPath,
    '- 分数：' + $pickedScore,
    '- 为何命中：' + $pickedWhy,
    '- 定位摘录：' + $pickedLoc,
    '- 新对话须确认是否复用上次选定或开始新查询：是',
    '- 更新时间：' + $now,
    '- 完成检索不等于已校对，也不等于可引用进成片，更不等于已定主题。',
    '- 不得编造官方原文。不得把模糊联想升级成官方设定。',
    '- 本面板不是 Unity/IMA 官方插件。',
    '- 建议下一步：打开命中文件，需要时建立或阅读来源阅读索引节选，再运行源头直溯。这些是工作流步骤，不是解读主题。'
  ) -join "`r`n"
  $out = Join-Path $dir 'last-pick.md'
  if ($WhatIf) {
    Write-Info ('WHATIF would write pick: ' + $out + ' name=' + $pickedName)
    return 0
  }
  Write-PlotSearchUtf8 -Path $out -Text ($text + "`r`n")
  Write-Info ('WROTE ' + $out)
  Write-Info ('SELECTED ' + $pickedName + ' @ ' + $pickedPath)
  Write-Info '选定之后建议：打开命中文件，再用来源阅读索引与源头直溯核对。完成检索不等于已校对，也不等于可引用进成片。'
  return 0
}

Write-Info '==== Search-PlotText ===='
Write-Info ('Time:   ' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' Asia/Shanghai')
Write-Info '按记忆检索、打分、再请你确认（情形 Q）。按需使用，不是每次启动都要问的步骤。'
Write-Info '完成检索不等于已校对，也不等于可引用进成片。不得编造官方原文。本面板不是 Unity/IMA 官方插件。运行检索不得自动启动使用日志会话。建议的下一步必须是工作流步骤，不是解读主题。'


# --- Content policy gate (Arknights / Endfield refusal) ---
if (-not $SelfTest) {
  $cpLib = Join-Path $here 'ContentPolicy.ps1'
  if (Test-Path -LiteralPath $cpLib) {
    . $cpLib
    $probe = (@($Query, $Phrase, $Select) -join ' ').Trim()
    if (-not [string]::IsNullOrWhiteSpace($probe)) {
      if (-not (Assert-GspwContentAllowed -Text $probe -ProjectRoot $ProjectRoot)) { exit 4 }
    }
  }
}

if ($SelfTest) {
  if (Invoke-SearchSelfTest) { exit 0 } else { exit 1 }
}

if ($OpenPanel) {
  $panel = Get-MemorySearchPanelPath
  if (Test-Path -LiteralPath $panel) {
    Write-Info ('PANEL ' + $panel)
    Write-Info '浏览器在本地文件模式下通常不能直接写进项目目录，请复制或下载后用 -ImportFile 导入，或在对话里回复候选名称。'
    try { Start-Process $panel | Out-Null } catch { Write-Info '无法自动打开面板，请手动打开上述路径。' }
  } else {
    Write-Info 'WARN: 找不到 packs/memory-search/panel.html'
  }
}

if ($ImportFile -and -not $Select) {
  $Select = Import-SearchPickFile $ImportFile
  if (-not $Select) { Write-Info 'FAIL: 导入文件里没有可读的选定名称'; exit 2 }
}

$intent = Resolve-SearchPhraseIntent $Phrase
if ($intent -eq 'negate') {
  Write-Info '已识别否定意图，不执行检索或选定。否定意图优先。'
  exit 0
}
if ($intent -eq 'change' -or $Change) {
  Write-Info '开始新查询。不会把上次选定悄悄沿用。请提供 -Query。'
  if (-not $Query) { exit 0 }
}
if ($intent -eq 'reuse' -or $ReuseLast) {
  if (-not $ProjectRoot) { Write-Info 'FAIL: 复用上次选定需要 -ProjectRoot'; exit 2 }
  $last = Join-Path (Get-PlotSearchMemoryDir $ProjectRoot) 'last-pick.md'
  if (Test-Path -LiteralPath $last) {
    $lt = [IO.File]::ReadAllText($last, $utf8)
    Write-Info 'REUSE 已读取上次选定（须由你在本对话明确选择复用）：'
    Write-Info $lt
    exit 0
  } else {
    Write-Info '没有上次选定可复用。请先检索。'
    exit 1
  }
}
if ($intent -eq 'select' -and -not $Select) {
  if ($Phrase -match '确认这条|选定这条|就这条|用这条') {
    Write-Info '请用 -Select 给出候选名称、相对路径或次序。'
    exit 2
  }
}

if ($Select) {
  if (-not $ProjectRoot) { Write-Info 'FAIL: 选定需要 -ProjectRoot'; exit 2 }
  $code = Select-PlotSearchCandidate -ProjectRoot $ProjectRoot -SelectValue $Select -WhatIf:$WhatIf
  exit $code
}

if (-not $Query) {
  Write-Info '请提供 -Query（记得的近句，或情景/俗称）。这是按需考据检索，不会在启动流程里自动开始。'
  exit 0
}
if (-not $ProjectRoot) { Write-Info 'FAIL: 检索需要 -ProjectRoot'; exit 2 }
if (-not (Test-Path -LiteralPath $ProjectRoot)) { Write-Info ('FAIL: 找不到项目目录 ' + $ProjectRoot); exit 2 }

$siteCands = @()
if ($SiteSearch) {
  if (-not $WikiRoot) {
    Write-Info '站点搜索需要同时提供 -WikiRoot。未提供时只做本地检索。'
  } else {
    $u1 = New-PlotSearchSiteUrl -WikiRoot $WikiRoot -Query $Query -Kind 'search'
    $u2 = New-PlotSearchSiteUrl -WikiRoot $WikiRoot -Query $Query -Kind 'opensearch'
    Write-Info ('SITE-PLAN list=search ' + $u1)
    Write-Info ('SITE-PLAN opensearch ' + $u2)
    Write-Info '站点搜索只拉标题候选，标「未确认站点候选」，不能当成原文，仍须你确认后才能取页。禁止整站爬取。不使用 Cookie / SESSDATA。'
    if ($WhatIf) {
      Write-Info 'WHATIF: 不访问网络，不把站点结果写成原文。'
    } elseif ($WikiRoot -match 'example\.invalid') {
      Write-Info 'WikiRoot 是 example.invalid，不发起网络请求。'
    } else {
      try {
        $resp = Invoke-WebRequest -Uri $u1 -UseBasicParsing -TimeoutSec 20 -MaximumRedirection 2
        $siteCands += @(Convert-PlotSearchSiteCandidates -Json $resp.Content -Source 'list-search')
      } catch {
        Write-Info ('站点 list=search 未能取回标题候选：' + $_.Exception.Message)
      }
    }
  }
}

if ($WhatIf) {
  Write-Info ('WHATIF query=' + $Query + ' mode=' + $Mode + ' root=' + $ProjectRoot)
  Write-Info 'WHATIF: 不写 intake/derived/memory-search/，不启动使用日志，不访问网络。'
  $plan = Invoke-PlotSearchCore -ProjectRoot $ProjectRoot -Query $Query -Mode $Mode -WhatIf
  $lines = Format-PlotSearchConsole -Query $Query -Decision $plan.Decision -Expanded $plan.Expanded -SiteCands $siteCands
  foreach ($ln in $lines) { Write-Info $ln }
  exit 0
}

$result = Invoke-PlotSearchCore -ProjectRoot $ProjectRoot -Query $Query -Mode $Mode -RebuildIndex
[void](Write-PlotSearchResultFiles -ProjectRoot $ProjectRoot -Query $Query -Mode $Mode -Decision $result.Decision -Expanded $result.Expanded)
$lines = Format-PlotSearchConsole -Query $Query -Decision $result.Decision -Expanded $result.Expanded -SiteCands $siteCands
foreach ($ln in $lines) { Write-Info $ln }
Write-Info ('WROTE ' + (Get-PlotSearchMemoryDir $ProjectRoot))
if ($result.Decision.Status -eq 'MISS') { exit 0 }
exit 0
