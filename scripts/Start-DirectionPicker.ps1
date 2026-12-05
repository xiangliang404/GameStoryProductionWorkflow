# Start-DirectionPicker.ps1
# 情形 L：AI 读完工作流后，先选择本次使用方向，再开始工作。
# 读完后先选方向再开始。不得替人定主题。新手引导仍优先。
# 多选不放开解说引用禁令。面板不是 Unity/IMA 官方插件。
# 写出 UTF-8 BOM。不访问真实站点。不能自动上传。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
  [string]$Select = "",
  [string]$ImportFile = "",
  [string]$PasteFile = "",
  [ValidateSet("Single","Multi","")]
  [string]$SelectionMode = "",
  [switch]$OpenPanel,
  [switch]$List,
  [switch]$Change,
  [switch]$ApplyScheme,
  [switch]$WhatIf,
  [switch]$SelfTest
  [switch]$SkipLanguageCheck
)

$ErrorActionPreference = 'Stop'
$script:ScriptPath = $MyInvocation.MyCommand.Path

function Write-Info([string]$Message) { Write-Host $Message }

function Get-RepoRoot {
  $here = $PSScriptRoot
  if ([string]::IsNullOrWhiteSpace($here)) {
    $here = Split-Path -Parent $MyInvocation.MyCommand.Path
  }
  return [System.IO.Path]::GetFullPath((Join-Path $here '..'))
}

$repoRoot = Get-RepoRoot

# 在脚本作用域点源 EncodingUtils，避免函数内点源后丢失。
$encLib = Join-Path $PSScriptRoot 'EncodingUtils.ps1'
if ([string]::IsNullOrWhiteSpace($PSScriptRoot)) {
  $encLib = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'EncodingUtils.ps1'
}
if (-not (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue)) {
  if (-not (Test-Path -LiteralPath $encLib)) { throw "缺少 EncodingUtils.ps1，无法写出 UTF-8 BOM 的方向选择记录" }
  . $encLib
}

$usageHere = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($usageHere)) { $usageHere = Split-Path -Parent $MyInvocation.MyCommand.Path }
$usageLib = Join-Path $usageHere 'UsageLog.ps1'
if (Test-Path -LiteralPath $usageLib) { . $usageLib }
elseif (-not (Get-Command Exit-WithUsageLog -ErrorAction SilentlyContinue)) {
  function Exit-WithUsageLog { param([int]$Code = 0, [string]$Summary = '') exit $Code }
}
$habitLib = Join-Path $usageHere 'HabitProcess.ps1'
if (Test-Path -LiteralPath $habitLib) { . $habitLib }

function Get-DirectionCatalog {
  $p = Join-Path $repoRoot 'packs\direction-picker\catalog.json'
  if (-not (Test-Path -LiteralPath $p)) { throw "缺少方向目录 packs/direction-picker/catalog.json" }
  $raw = Read-Utf8File $p
  return ($raw | ConvertFrom-Json)
}

function Get-ShanghaiNow {
  try {
    return [TimeZoneInfo]::ConvertTimeBySystemTimeZoneId((Get-Date), 'China Standard Time').ToString('yyyy-MM-dd HH:mm:ss')
  } catch {
    return (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
  }
}

function Get-FirstRunStatus([string]$Root) {
  if ([string]::IsNullOrWhiteSpace($Root)) { return '（尚无记录）' }
  $p = Join-Path $Root 'first-run-status.md'
  if (-not (Test-Path -LiteralPath $p)) { return '（尚无记录）' }
  $t = Read-Utf8File $p
  if ($t -match '(?m)^\s*\|\s*状态\s*\|\s*([^|]+)\|') { return $Matches[1].Trim() }
  return '（尚无记录）'
}

function Test-FirstRunAllowsConfirm([string]$Root) {
  $st = Get-FirstRunStatus $Root
  return ($st -eq '已完成' -or $st -eq '已跳过')
}

function Resolve-DirectionItems {
  param(
    [Parameter(Mandatory=$true)]$Catalog,
    [string]$SelectText = "",
    [string[]]$NameOrIdList = @()
  )
  $tokens = New-Object System.Collections.ArrayList
  foreach ($item in @($NameOrIdList)) {
    if (-not [string]::IsNullOrWhiteSpace($item)) { [void]$tokens.Add($item.Trim()) }
  }
  if (-not [string]::IsNullOrWhiteSpace($SelectText)) {
    foreach ($part in ($SelectText -split '[,;，；\r\n]+')) {
      $p = $part.Trim()
      if ($p) { [void]$tokens.Add($p) }
    }
  }
  $found = New-Object System.Collections.ArrayList
  $unknown = New-Object System.Collections.ArrayList
  foreach ($tok in $tokens) {
    $hit = $null
    foreach ($d in $Catalog.directions) {
      if ($d.id -eq $tok -or $d.name -eq $tok) { $hit = $d; break }
    }
    if ($null -eq $hit) { [void]$unknown.Add($tok) }
    else {
      $dup = $false
      foreach ($x in $found) { if ($x.id -eq $hit.id) { $dup = $true } }
      if (-not $dup) { [void]$found.Add($hit) }
    }
  }
  return @{ Items = @($found.ToArray()); Unknown = @($unknown.ToArray()) }
}

function Get-DirectionWarnings {
  param($Items)
  $ids = @($Items | ForEach-Object { $_.id })
  $set = @{}
  foreach ($id in $ids) { $set[$id] = $true }
  $story = $set.ContainsKey('commentary') -or $set.ContainsKey('pv-audiovisual') -or $set.ContainsKey('lore-research')
  $list = New-Object System.Collections.ArrayList
  if ($set.ContainsKey('site-fulltext') -and $story) {
    [void]$list.Add('多选不放开解说引用禁令。解说不得整段复制对白作引用；原文整理走材料区情形 I。不要把两条轨道暗中合并。')
  }
  if ($set.ContainsKey('site-fulltext') -and $set.ContainsKey('excerpt-notes')) {
    [void]$list.Add('选段截图转写与站点全文整理是两条不同轨道，不得把选段标成全文，也不暗中合并。')
  }
  if ($set.ContainsKey('source-index') -and $story) {
    [void]$list.Add('来源阅读索引中的节选不得再整段贴进口播稿当成引用。')
  }
  if ($set.ContainsKey('workflow-maintain') -and $Items.Count -gt 1) {
    [void]$list.Add('维护方向与生产方向同时选择时，维护不代替生产步骤，也不得开始替人定主题。')
  }
  if ($Items.Count -eq 1 -and $set.ContainsKey('workflow-maintain')) {
    [void]$list.Add('只选维护方向时，不得开始剧情解读。')
  }
  if ($Items.Count -eq 1 -and $set.ContainsKey('habit-process')) {
    [void]$list.Add('只选日常习惯与流程方案时，用于重新打开或更换流程，不得开始剧情解读，也不得替人定主题。')
  }
  $joined = ($list -join ' ')
  if ($joined -notmatch '多选不放开解说引用禁令') {
    [void]$list.Insert(0, '多选不放开解说引用禁令。')
  }
  return @($list.ToArray())
}

function New-DirectionRecordText {
  param(
    $Items,
    [string]$ModeLabel,
    [string]$Status,
    [string[]]$Warnings
  )
  $names = @($Items | ForEach-Object { $_.name })
  $ids = @($Items | ForEach-Object { $_.id })
  $nameLine = if ($names.Count -gt 0) { ($names -join '；') } else { '（尚未选择方向）' }
  $idLine = if ($ids.Count -gt 0) { ($ids -join ',') } else { '' }
  $warnLines = if ($Warnings -and $Warnings.Count -gt 0) { ($Warnings | ForEach-Object { '- ' + $_ }) -join "`r`n" } else { '- （无额外提示）' }
  $nextLines = if ($Items.Count -gt 0) { ($Items | ForEach-Object { '- ' + $_.name + '：' + $_.next }) -join "`r`n" } else { '- 待选。读完后先选方向再开始。' }
  $when = if ($Status -eq '已确认') { (Get-ShanghaiNow) + ' Asia/Shanghai' } else { '' }
  return @"
# 方向选择记录

- 情形：L
- 情形 L
- 状态 | $Status
- 状态：$Status
- 选择模式：$ModeLabel
- 已选方向：$nameLine
- 已选编号：$idLine
- 读完后先选方向再开始
- 不得替人定主题
- 新手引导仍优先
- 完成新手引导不等于项目已就绪，也不等于已选方向
- 多选不放开解说引用禁令
- 面板不是 Unity/IMA 官方插件
- 建议下一步是工作流步骤，不是解读主题
- 确认时间：$when

## 冲突或并行提示

$warnLines

## 建议的下一步

$nextLines
"@
}

function Get-ExistingSelection([string]$Root) {
  $p = Join-Path $Root '方向选择记录.md'
  if (-not (Test-Path -LiteralPath $p)) { return $null }
  $t = Read-Utf8File $p
  $status = $null
  if ($t -match '(?m)状态[:：]\s*(已确认|尚未选择方向|待选)') { $status = $Matches[1] }
  elseif ($t -match '(?m)\|\s*状态\s*\|\s*(已确认|尚未选择方向|待选)') { $status = $Matches[1] }
  return @{ Path = $p; Text = $t; Status = $status }
}

function Parse-ImportFile {
  param(
    [Parameter(Mandatory=$true)]$Catalog,
    [string]$Path
  )
  $t = Read-Utf8File $Path
  $select = ""
  if ($t -match '(?m)已选方向[:：]\s*(.+)$') { $select = $Matches[1].Trim() }
  elseif ($t -match '(?m)已选编号[:：]\s*(.+)$') { $select = $Matches[1].Trim() }
  $mode = ""
  if ($t -match '选择模式[:：]\s*多选' -or $t -match '模式[:：]\s*多选') { $mode = 'Multi' }
  elseif ($t -match '选择模式[:：]\s*单选') { $mode = 'Single' }
  $resolved = Resolve-DirectionItems -Catalog $Catalog -SelectText $select
  return @{ Resolved = $resolved; Mode = $mode; Text = $t }
}

function Update-SessionDirection {
  param(
    [string]$Root,
    [string]$Status,
    [string]$ModeLabel,
    [string]$NameLine
  )
  $p = Join-Path $Root 'session-active.md'
  $block = @"
<!-- DIRECTION -->
status: $Status
mode: $ModeLabel
selected: $NameLine
<!-- /DIRECTION -->
"@
  if (Test-Path -LiteralPath $p) {
    $cur = Read-Utf8File $p
    if ($cur -match '(?s)<!-- DIRECTION -->.*?<!-- /DIRECTION -->') {
      $cur = [regex]::Replace($cur, '(?s)<!-- DIRECTION -->.*?<!-- /DIRECTION -->', $block.TrimEnd())
    } else {
      $cur = $cur.TrimEnd() + "`r`n`r`n" + $block
    }
    Write-Utf8BomFile $p $cur
  } else {
    $stub = @"
<!-- STATUS -->
Epic:
Feature: 情形 L 方向选择
Task:
<!-- /STATUS -->

$block
"@
    Write-Utf8BomFile $p $stub
  }
}

function Get-HabitSchemeHint {
  param([string]$Root)
  $empty = @{ HasScheme = $false; Name = ''; DirectionIds = @(); Status = ''; Goal = '' }
  if ([string]::IsNullOrWhiteSpace($Root)) { return $empty }
  if (-not (Get-Command Read-HabitState -ErrorAction SilentlyContinue)) { return $empty }
  try { $st = Read-HabitState -ProjectRoot $Root } catch { return $empty }
  if (-not (Test-HabitStatusIsAnswered $st.Status)) { return $empty }
  $ids = @()
  if (Get-Command Find-HabitSchemeByNameOrId -ErrorAction SilentlyContinue) {
    $schemes = New-HabitProposedSchemes -HabitText $st.HabitText -Goal $st.Goal
    $scheme = Find-HabitSchemeByNameOrId -Schemes $schemes -SelectText $(if ($st.SelectedId) { $st.SelectedId } else { $st.SelectedName })
    if ($null -ne $scheme -and $scheme.DirectionIds) { $ids = @($scheme.DirectionIds) }
  }
  if ($ids.Count -eq 0 -and $st.SelectedId -eq 'custom-process' -and (Get-Command Get-HabitStepMappings -ErrorAction SilentlyContinue)) {
    $maps = Get-HabitStepMappings -HabitText $st.HabitText -CustomProcess $st.CustomProcess
    $ids = @($maps | Where-Object { $_.Dir } | ForEach-Object { $_.Dir } | Select-Object -Unique)
  }
  return @{ HasScheme = $true; Name = $st.SelectedName; DirectionIds = @($ids); Status = $st.Status; Goal = $st.Goal }
}

function Write-HabitSchemeHonor {
  param($Hint, $Catalog)
  if (-not $Hint -or -not $Hint.HasScheme) {
    Write-Info "尚未选定日常习惯与流程方案（情形 P）时，不得把方向选择当成方案已选定后来开始剧情或解说文案工作。"
    return
  }
  $names = @()
  foreach ($id in @($Hint.DirectionIds)) {
    foreach ($d in $Catalog.directions) { if ($d.id -eq $id) { $names += $d.name } }
  }
  $nameLine = if ($names.Count -gt 0) { ($names -join '；') } else { '（该方案未点名现成方向，或为自定义流程中的人工步骤）' }
  Write-Info ("已有「我的流程」：" + $Hint.Name + "。方案已点名的方向：" + $nameLine + "。")
  Write-Info "可用 -ApplyScheme 按该方案预选并确认（仍须先完成或跳过新手引导）。也可跳过未点名的方向，不必走完全部十二项。不要撤掉方向选择。冲突组合仍须提示，不得暗中合并。多选不放开解说引用禁令。不得替人定主题。"
}

function Write-DialogueList($Catalog, $Hint = $null) {
  Write-Info "==== 情形 L 使用方向清单 ===="
  Write-Info "读完后先选方向再开始。不得替人定主题。新手引导仍优先。"
  Write-Info "可单选或多选（用逗号或分号分隔方向名）。多选不放开解说引用禁令。"
  Write-Info "面板不是 Unity/IMA 官方插件。也可直接在对话里回复方向名。"
  $suggest = @{}
  if ($Hint -and $Hint.HasScheme) { foreach ($id in @($Hint.DirectionIds)) { $suggest[$id] = $true } }
  $i = 1
  foreach ($d in $Catalog.directions) {
    $mark = $(if ($suggest.ContainsKey($d.id)) { '  〔方案已点名〕' } else { '' })
    Write-Info ("{0}. {1}  — {2}{3}" -f $i, $d.name, $d.tracks, $mark)
    $i++
  }
  Write-HabitSchemeHonor -Hint $Hint -Catalog $Catalog
}

function Open-DirectionPanel {
  $panel = Join-Path $repoRoot 'packs\direction-picker\panel.html'
  if (-not (Test-Path -LiteralPath $panel)) { throw "缺少面板 packs/direction-picker/panel.html" }
  Write-Info ("将打开本地面板：" + $panel)
  Write-Info "面板不是 Unity/IMA 官方插件。"
  if ($WhatIf) { return $panel }
  try { Start-Process $panel | Out-Null; Write-Info "已请求打开方向选择面板。" } catch { Write-Info "请手动打开：$panel" }
  return $panel
}

# ---- SelfTest may assign a temp ProjectRoot first ----

# --- UI language gate (must confirm before other start steps) ---
$localeLib = Join-Path $PSScriptRoot 'Locale.ps1'
if ([string]::IsNullOrWhiteSpace($PSScriptRoot)) {
  $localeLib = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'Locale.ps1'
}
if (-not $SkipLanguageCheck -and -not $SelfTest) {
  if (-not (Test-Path -LiteralPath $localeLib)) { throw '缺少 Locale.ps1：启动前须先选择并确认界面语言' }
  . $localeLib
  try {
    $null = Assert-GspwLanguageConfirmed -ProjectRoot $ProjectRoot
  } catch {
    Write-Host '尚未确认界面语言。请先运行：'
    Write-Host '  powershell -File .\scripts\Start-LanguageSelect.ps1 -Interactive'
    Write-Host '或：powershell -File .\scripts\Start-LanguageSelect.ps1 -Select <1-5|code> -Confirm Y'
    Write-Host '未确认前不得进入本步骤。'
    throw
  }
}

# --- Content policy banner (refusal gate; integrity only on language select) ---
if (-not $SelfTest) {
  $cpLib2 = Join-Path $PSScriptRoot 'ContentPolicy.ps1'
  if ([string]::IsNullOrWhiteSpace($PSScriptRoot)) { $cpLib2 = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'ContentPolicy.ps1' }
  if (Test-Path -LiteralPath $cpLib2) {
    . $cpLib2
    try {
      $uiCp = Get-GspwContentPolicyUiStrings -ProjectRoot $ProjectRoot
      if ($uiCp -and $uiCp.banner) { Write-Host $uiCp.banner }
    } catch { }
  }
}


if ($SelfTest) {
  Write-Info "SelfTest：只用虚构数据，覆盖单选与多选、写入记录、UTF-8 BOM、中文回读不乱。不访问真实站点。"
  Write-Info "读完后先选方向再开始。不得替人定主题。新手引导仍优先。多选不放开解说引用禁令。面板不是 Unity/IMA 官方插件。"
  $work = Join-Path $env:TEMP ('gspw-direction-selftest-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $work -Force | Out-Null
  $ProjectRoot = $work
}

if (Get-Command Initialize-ScriptUsageLog -ErrorAction SilentlyContinue) {
  $usageWhatIf = [bool]$WhatIf
  $usageSelfTest = [bool]$SelfTest
  $usageSummary = 'WhatIf=' + $(if ($usageWhatIf) { 'yes' } else { 'no' }) + '; SelfTest=' + $(if ($usageSelfTest) { 'yes' } else { 'no' }) + '; OpenPanel=' + $(if ($OpenPanel) { 'yes' } else { 'no' })
  Initialize-ScriptUsageLog -ProjectRoot $ProjectRoot -ScriptName 'Start-DirectionPicker.ps1' -ArgumentSummary $usageSummary -IsWhatIf:$usageWhatIf -IsSelfTest:$usageSelfTest
}

$catalog = Get-DirectionCatalog
$habitHint = Get-HabitSchemeHint $ProjectRoot

if ($ApplyScheme) {
  if (-not $habitHint.HasScheme) {
    Write-Info "尚未选定日常习惯与流程方案，不能按方案预选方向。请先完成情形 P，或使用 -Select / -ImportFile。未回答前不得把方向选择当成方案已选定。"
    if (-not $SelfTest) { Exit-WithUsageLog 2 }
  } elseif (@($habitHint.DirectionIds).Count -eq 0) {
    Write-Info ("已有「我的流程」（" + $habitHint.Name + "），但未点名可预选的现成方向。请自行 -Select，或把未映射步骤保持为人工步骤 / 工作流暂无对应模块。不得替人定主题。")
    if (-not $SelfTest) { Exit-WithUsageLog 2 }
  } elseif ([string]::IsNullOrWhiteSpace($Select)) {
    $Select = ($habitHint.DirectionIds -join ',')
    Write-Info ("按已选流程「" + $habitHint.Name + "」预选方向，不必走完全部十二项。确认方向仍须先完成或跳过新手引导。多选不放开解说引用禁令。")
  }
}

if ($List -or ($OpenPanel -and -not $SelfTest -and -not $Select -and -not $ImportFile -and -not $PasteFile -and -not $ApplyScheme)) {
  Write-DialogueList $catalog $habitHint
  if ($OpenPanel) { Open-DirectionPanel | Out-Null }
  if (-not $SelfTest -and -not $Select -and -not $ImportFile -and -not $PasteFile) {
    if ($WhatIf) { Write-Info "WHATIF：仅列出方向并计划打开面板，不写入选择记录。"; Exit-WithUsageLog 0 }
    Exit-WithUsageLog 0
  }
}

if ($SelfTest) {
  # 1) 新手引导尚未完成时应拒绝确认
  $blockRoot = Join-Path $ProjectRoot 'block-case'
  New-Item -ItemType Directory -Path $blockRoot -Force | Out-Null
  Write-Utf8BomFile (Join-Path $blockRoot 'first-run-status.md') "| 状态 | 尚未完成 |`r`n| 走完引导不等于项目已就绪 | 是 |`r`n"
  if (Test-FirstRunAllowsConfirm $blockRoot) {
    Write-Info "SelfTest 失败：尚未完成新手引导时不应允许确认方向。"
    Exit-WithUsageLog 1
  } else {
    Write-Info "SELFTEST 新手引导仍优先：尚未完成时不得确认方向。"
  }

  # 2) 单选写入
  $singleRoot = Join-Path $ProjectRoot 'single'
  New-Item -ItemType Directory -Path $singleRoot -Force | Out-Null
  Write-Utf8BomFile (Join-Path $singleRoot 'first-run-status.md') "| 状态 | 已完成 |`r`n| 走完引导不等于项目已就绪 | 是 |`r`n"
  $one = Resolve-DirectionItems -Catalog $catalog -SelectText '剧情解说与文案'
  if ($one.Items.Count -ne 1) { Write-Info "SelfTest 失败：单选解析不正确"; Exit-WithUsageLog 1 }
  $rec1 = New-DirectionRecordText -Items $one.Items -ModeLabel '单选' -Status '已确认' -Warnings (Get-DirectionWarnings $one.Items)
  $p1 = Join-Path $singleRoot '方向选择记录.md'
  Write-Utf8BomFile $p1 $rec1
  Update-SessionDirection -Root $singleRoot -Status '已确认' -ModeLabel '单选' -NameLine '剧情解说与文案'
  $bytes1 = [System.IO.File]::ReadAllBytes($p1)
  if (-not ($bytes1.Length -ge 3 -and $bytes1[0] -eq 0xEF -and $bytes1[1] -eq 0xBB -and $bytes1[2] -eq 0xBF)) {
    Write-Info "SelfTest 失败：单选记录未写出 UTF-8 BOM"; Exit-WithUsageLog 1
  }
  $back1 = Read-Utf8File $p1
  foreach ($n in @('剧情解说与文案','读完后先选方向再开始','不得替人定主题','新手引导仍优先','多选不放开解说引用禁令','面板不是 Unity/IMA 官方插件','情形 L','工作流步骤')) {
    if ($back1.IndexOf($n) -lt 0) { Write-Info ("SelfTest 失败：单选回读缺少：" + $n); Exit-WithUsageLog 1 }
  }
  Write-Info "SELFTEST 单选写入 UTF-8 BOM 且中文回读不乱"

  # 3) 多选（含冲突提示）写入
  $multiRoot = Join-Path $ProjectRoot 'multi'
  New-Item -ItemType Directory -Path $multiRoot -Force | Out-Null
  Write-Utf8BomFile (Join-Path $multiRoot 'first-run-status.md') "| 状态 | 已跳过 |`r`n| 走完引导不等于项目已就绪 | 是 |`r`n"
  $many = Resolve-DirectionItems -Catalog $catalog -SelectText '剧情解说与文案,站点剧情全文整理与维护'
  if ($many.Items.Count -ne 2) { Write-Info "SelfTest 失败：多选解析不正确"; Exit-WithUsageLog 1 }
  $warns = Get-DirectionWarnings $many.Items
  if (($warns -join ' ') -notmatch '多选不放开解说引用禁令') { Write-Info "SelfTest 失败：多选未提示引用禁令"; Exit-WithUsageLog 1 }
  $rec2 = New-DirectionRecordText -Items $many.Items -ModeLabel '多选' -Status '已确认' -Warnings $warns
  $p2 = Join-Path $multiRoot '方向选择记录.md'
  Write-Utf8BomFile $p2 $rec2
  Update-SessionDirection -Root $multiRoot -Status '已确认' -ModeLabel '多选' -NameLine '剧情解说与文案；站点剧情全文整理与维护'
  $back2 = Read-Utf8File $p2
  foreach ($n in @('剧情解说与文案','站点剧情全文整理与维护','原文整理走材料区情形 I','情形 L')) {
    if ($back2.IndexOf($n) -lt 0) { Write-Info ("SelfTest 失败：多选回读缺少：" + $n); Exit-WithUsageLog 1 }
  }
  Write-Info "SELFTEST 多选写入并保留解说引用禁令，未暗中合并"

  # 4) 导入刚才写出的记录
  $parsed = Parse-ImportFile -Catalog $catalog -Path $p2
  if ($parsed.Resolved.Items.Count -ne 2) { Write-Info "SelfTest 失败：导入解析不正确"; Exit-WithUsageLog 1 }
  Write-Info "SELFTEST 导入选择文件成功"
  Write-Info ("SelfTest 工作目录：" + $ProjectRoot)
  Write-Info "SELFTEST PASS（虚构数据，不访问真实站点。面板不是 Unity/IMA 官方插件。）"
  Exit-WithUsageLog 0
}

# 正常路径
if ($OpenPanel) { Open-DirectionPanel | Out-Null }

$importPath = $ImportFile
if ([string]::IsNullOrWhiteSpace($importPath)) { $importPath = $PasteFile }

$resolved = $null
$modeLabel = $SelectionMode
if ($modeLabel -eq 'Single') { $modeLabel = '单选' }
elseif ($modeLabel -eq 'Multi') { $modeLabel = '多选' }

if (-not [string]::IsNullOrWhiteSpace($importPath)) {
  if (-not (Test-Path -LiteralPath $importPath)) { Write-Info ("找不到导入文件：" + $importPath); Exit-WithUsageLog 2 }
  $parsed = Parse-ImportFile -Catalog $catalog -Path $importPath
  $resolved = $parsed.Resolved
  if ([string]::IsNullOrWhiteSpace($modeLabel) -and $parsed.Mode) {
    $modeLabel = $(if ($parsed.Mode -eq 'Single') { '单选' } else { '多选' })
  }
} elseif (-not [string]::IsNullOrWhiteSpace($Select)) {
  $resolved = Resolve-DirectionItems -Catalog $catalog -SelectText $Select
} else {
  Write-DialogueList $catalog $habitHint
  Write-Info "尚未选择方向。请用 -Select、 -ImportFile，或在对话中回复方向名，或 -OpenPanel 后导入选择。若已有「我的流程」且方案已点名方向，也可用 -ApplyScheme。"
  Exit-WithUsageLog 0
}

if ($resolved.Unknown.Count -gt 0) {
  Write-Info ("无法识别的方向：" + ($resolved.Unknown -join '；'))
  Write-DialogueList $catalog $habitHint
  Exit-WithUsageLog 2
}
if ($resolved.Items.Count -eq 0) {
  Write-Info "没有解析到任何方向。读完后先选方向再开始。"
  Exit-WithUsageLog 2
}

if ([string]::IsNullOrWhiteSpace($modeLabel)) {
  $modeLabel = $(if ($resolved.Items.Count -gt 1) { '多选' } else { '单选' })
}
if ($modeLabel -eq '单选' -and $resolved.Items.Count -gt 1) {
  Write-Info "当前为单选模式，但提供了多个方向。请改用多选，或只保留一个方向。"
  Exit-WithUsageLog 2
}

$names = @($resolved.Items | ForEach-Object { $_.name })
$nameLine = $names -join '；'
$warns = Get-DirectionWarnings $resolved.Items
$record = New-DirectionRecordText -Items $resolved.Items -ModeLabel $modeLabel -Status '已确认' -Warnings $warns

if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
  Write-Info "已解析选择：$nameLine"
  Write-Info "未提供 -ProjectRoot，不写入项目记录。可将下面文本保存后用 -ImportFile 导入。"
  Write-Info $record
  Exit-WithUsageLog 0
}

$outPath = Join-Path $ProjectRoot '方向选择记录.md'
$existing = Get-ExistingSelection $ProjectRoot
$guideOk = Test-FirstRunAllowsConfirm $ProjectRoot

if ($WhatIf) {
  Write-Info "WHATIF: 将把方向选择写入 $outPath （$modeLabel：$nameLine）。写出 UTF-8 BOM。读完后先选方向再开始。不得替人定主题。多选不放开解说引用禁令。不会开始剧情解读，不会替人定主题。"
  if (-not $guideOk) {
    Write-Info ("WHATIF 提示：新手引导仍优先。当前引导状态：" + (Get-FirstRunStatus $ProjectRoot) + "。真执行时需先完成或跳过新手引导并留下记录。")
  }
  foreach ($w in $warns) { Write-Info ("WHATIF 提示：" + $w) }
  Write-Info "WHATIF PASS"
  Exit-WithUsageLog 0
}

if (-not $guideOk) {
  Write-Info ("新手引导仍优先。当前引导状态：" + (Get-FirstRunStatus $ProjectRoot) + "。请先完成或跳过新手引导并留下记录，再确认方向。完成新手引导不等于项目已就绪，也不等于已选方向。")
  Exit-WithUsageLog 2
}

if ($existing -and $existing.Status -eq '已确认' -and -not $Change) {
  Write-Info ("项目已有确认的使用方向（" + $outPath + "）。如需更换，请明确说明并加 -Change。不要在已有当前方向时反复强制重选。")
  Exit-WithUsageLog 0
}

Write-Utf8BomFile $outPath $record
Update-SessionDirection -Root $ProjectRoot -Status '已确认' -ModeLabel $modeLabel -NameLine $nameLine
Write-Info ("已写入方向选择记录：" + $outPath)
Write-Info ("已选（$modeLabel）：$nameLine")
foreach ($w in $warns) { Write-Info ("提示：" + $w) }
Write-Info "建议的下一步是工作流步骤，不是解读主题。不得替人定主题。"

if (Get-Command Add-UsageLogEntry -ErrorAction SilentlyContinue) {
  try {
    Add-UsageLogEntry -ProjectRoot $ProjectRoot -Type Choice -Actor user -Source local-script -Text ("已确认使用方向（$modeLabel）：$nameLine") -Choice $nameLine -AutoStartIfMissing | Out-Null
  } catch {
    Write-Info ("使用日志未能追加 Choice（可稍后手工登记）：" + $_.Exception.Message)
  }
}

Exit-WithUsageLog 0
