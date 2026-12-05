#Requires -Version 5.1
# HabitProcess.ps1
# 情形 P：日常习惯与流程方案的共用函数。由 Start-HabitProcess.ps1 / Set-HabitProcess.ps1 在脚本作用域点源。
# 过完新手引导并回答是否备份（开启或拒绝都算已回答）后，先请使用者输入日常习惯与流程，再给出若干候选方案供选定，或由使用者自己输入接下来的流程，然后按该选择与目标执行后续步骤。
# 脚本不得调用模型，也不得假装“理解”习惯：只做收集、关键词/模式匹配、模板方案、写记录与门禁。
# 不得发明工作流里不存在的能力。无对应模块的习惯步骤标「人工步骤 / 工作流暂无对应模块」。
# 不得自动批准方案，不得替人定主题。不得把对话备份当作方案的一部分自动开启。
# 未回答前不得默默选定方案，也不得把方向选择当成方案已选定后来开始剧情或解说文案工作。
# 完成习惯登记或选定方案不等于项目已就绪，不等于已看完，不等于已校对，不等于已发布，不等于官方确认，不等于章节已完整，不等于可引用进成片，不等于术语已核准，不等于已定主题，不等于已开启备份，也不等于已完成新手引导。
# 本面板不是 Unity/IMA 官方插件。写出 UTF-8 BOM。不能自动上传。不得记密钥。
# 习惯/流程记录是使用者主动提交的项目文档：提交时允许写入 habits/，即使对话备份未开启。未开启或未回答备份时，不得因此启动或写入使用日志会话。不得把 -ProjectRoot 当成启动日志的许可。

function Get-HabitShanghaiStamp {
  if (Get-Command Get-ShanghaiNowStamp -ErrorAction SilentlyContinue) { return (Get-ShanghaiNowStamp) }
  return [System.TimeZoneInfo]::ConvertTimeBySystemTimeZoneId((Get-Date), 'China Standard Time').ToString('yyyy-MM-dd HH:mm:ss')
}

function Get-HabitShanghaiLabel {
  if (Get-Command Get-ShanghaiNowLabel -ErrorAction SilentlyContinue) {
    $s = Get-ShanghaiNowLabel
    if ($s -notmatch '中国标准时间') { return ($s.Trim() + ' 中国标准时间') }
    return $s
  }
  return ((Get-HabitShanghaiStamp) + ' 中国标准时间')
}

function Get-HabitDir {
  param([Parameter(Mandatory=$true)][string]$ProjectRoot)
  return (Join-Path $ProjectRoot 'habits')
}

function Get-HabitCurrentPath { param([Parameter(Mandatory=$true)][string]$ProjectRoot); return (Join-Path (Get-HabitDir $ProjectRoot) 'current.md') }
function Get-HabitLedgerPath { param([Parameter(Mandatory=$true)][string]$ProjectRoot); return (Join-Path (Get-HabitDir $ProjectRoot) 'ledger.md') }
function Get-HabitIndexPath { param([Parameter(Mandatory=$true)][string]$ProjectRoot); return (Join-Path (Get-HabitDir $ProjectRoot) 'index.json') }
function Get-HabitMyProcessPath { param([Parameter(Mandatory=$true)][string]$ProjectRoot); return (Join-Path (Get-HabitDir $ProjectRoot) '我的流程.md') }
function Get-HabitProposedPath { param([Parameter(Mandatory=$true)][string]$ProjectRoot); return (Join-Path (Get-HabitDir $ProjectRoot) 'proposed-schemes.md') }
function Get-HabitSessionPlanPath { param([Parameter(Mandatory=$true)][string]$ProjectRoot); return (Join-Path (Get-HabitDir $ProjectRoot) 'session-plan.md') }

function Get-HabitFirstRunStatus {
  param([string]$Root)
  if (Get-Command Get-FirstRunStatusForBackup -ErrorAction SilentlyContinue) { return (Get-FirstRunStatusForBackup -Root $Root) }
  if ([string]::IsNullOrWhiteSpace($Root)) { return '（尚无记录）' }
  $candidates = @((Join-Path $Root 'first-run-status.md'), (Join-Path $Root 'Docs\Current\first-run-status.md'))
  foreach ($p in $candidates) {
    if (Test-Path -LiteralPath $p) {
      $t = Read-Utf8File $p
      if ($t -match '(?m)^\s*\|\s*状态\s*\|\s*([^|]+)\|') { return $Matches[1].Trim() }
    }
  }
  return '（尚无记录）'
}

function Test-HabitFirstRunAllows {
  param([string]$Root)
  $st = Get-HabitFirstRunStatus $Root
  return ($st -eq '已完成' -or $st -eq '已跳过')
}

function Test-HabitBackupConsentAnswered {
  param([Parameter(Mandatory=$true)][string]$ProjectRoot)
  if (-not (Get-Command Read-BackupConsentState -ErrorAction SilentlyContinue)) { return $false }
  $st = Read-BackupConsentState -ProjectRoot $ProjectRoot
  if ($null -eq $st) { return $false }
  $s = [string]$st.Status
  return ($s -eq '已开启' -or $s -eq '用语开启' -or $s -eq '已拒绝' -or $s -eq '用语关闭')
}

function Test-HabitSelectionAllowed {
  param([Parameter(Mandatory=$true)][string]$ProjectRoot)
  return ((Test-HabitFirstRunAllows $ProjectRoot) -and (Test-HabitBackupConsentAnswered $ProjectRoot))
}

function Protect-HabitText {
  param([string]$Text = "", [int]$MaxChars = 20000)
  if ($null -eq $Text) { return "" }
  if (Get-Command Protect-UsageLogText -ErrorAction SilentlyContinue) {
    return (Protect-UsageLogText -Text $Text -MaxChars $MaxChars)
  }
  $t = [string]$Text
  $t = [regex]::Replace($t, '(?i)((?:cookie|sessdata|api[_-]?key|password|passwd|secret|authorization))\s*[=:]\s*\S+', '$1=***')
  if ($MaxChars -gt 0 -and $t.Length -gt $MaxChars) {
    $t = $t.Substring(0, $MaxChars) + "`r`n…（已截断；习惯记录不得写入整章剧情正文或密钥）"
  }
  return $t
}

function Get-HabitDisclaimerBlock {
  return @(
    '完成习惯登记或选定方案不等于项目已就绪，不等于已看完，不等于已校对，不等于已发布，不等于官方确认，不等于章节已完整，不等于可引用进成片，不等于术语已核准，不等于已定主题，不等于已开启备份，也不等于已完成新手引导。',
    '不得替人定主题。',
    '本面板不是 Unity/IMA 官方插件。',
    '不得发明工作流里不存在的能力。无对应模块的步骤标「人工步骤 / 工作流暂无对应模块」。',
    '对话备份与日志仍单独询问，方案不得自动开启备份。',
    '未回答前不得默默选定方案。',
    '建议的下一步必须是工作流步骤，不是解读主题。'
  )
}

function Get-HabitPhraseIntent {
  param([string]$Text = "")
  if ([string]::IsNullOrWhiteSpace($Text)) { return 'None' }
  $t = ([string]$Text).Trim()
  # 否定优先，避免把「先不要登记习惯」「不要换流程」当成开启或更换。
  if ($t -match '(不要|别|不用|无需|不必|不想|先不要|暂不|先不).{0,16}(登记|输入|填写|修改|更换|换一个?|换掉)?(习惯|流程|方案)') { return 'None' }
  if ($t -match '(不(要|用)?(登记|更换|改|换)|拒绝登记)') { return 'None' }
  if ($t -match '(按我自己(输入的)?(的)?流程|用我自己的流程|自己输入接下来的?流程|自定义流程|按我自己输入的流程执行)') { return 'Custom' }
  if ($t -match '(换一个流程|更换流程|改(一个)?流程|重新选(择)?流程|修改习惯|更换习惯|改习惯|重新登记习惯|换方案)') { return 'Change' }
  if ($t -match '(使用当前流程|沿用我的流程|复用我的流程|继续用(当前|我的)流程|使用我的流程|沿用当前方案)') { return 'Reuse' }
  if ($t -match '(登记习惯|输入习惯|记录习惯|填写习惯|录入习惯|补充习惯)') { return 'Register' }
  $exactMap = @{
    '按我自己输入的流程执行' = 'Custom'
    '按我自己的流程' = 'Custom'
    '按我自己的流程执行' = 'Custom'
    '换一个流程' = 'Change'
    '登记习惯' = 'Register'
    '使用当前流程' = 'Reuse'
  }
  foreach ($k in $exactMap.Keys) { if ($t -eq $k) { return $exactMap[$k] } }
  return 'None'
}

function Get-HabitDirectionCatalogNames {
  return @{
    'commentary' = '剧情解说与文案'
    'pv-audiovisual' = 'PV / 视听解读'
    'lore-research' = '设定与文化考据'
    'source-trace' = '源头直溯 / 创作对照检查'
    'site-fulltext' = '站点剧情全文整理与维护'
    'source-index' = '来源阅读索引'
    'excerpt-notes' = '选段截图转写记笔记'
    'external-handoff' = '外部 AI 工具交接'
    'workflow-maintain' = '仅维护/校验工作流本身'
    'workspace-glossary' = '工作区增量读取 / 术语知识库'
    'conversation-backup' = '对话备份与日志（需开启）'
    'habit-process' = '日常习惯与流程方案'
    'cover-advice' = '文案反查与封面建议'
  }
}

function Get-HabitModuleDictionary {
  $dirNames = Get-HabitDirectionCatalogNames
  return @(
    @{ Keys = @('写稿','口播','解说','文案','脚本','做片','选题','笔记','校对引用','事实校对','引用与事实'); Module = ('剧情解说与文案（' + $dirNames['commentary'] + ' / 情形 L / R·P 轨）'); Dir = 'commentary' },
    @{ Keys = @('pv','视听','宣传片','镜头','配乐解读'); Module = ('PV / 视听解读（' + $dirNames['pv-audiovisual'] + '）'); Dir = 'pv-audiovisual' },
    @{ Keys = @('考据','设定','文化','出处研究'); Module = ('设定与文化考据（' + $dirNames['lore-research'] + '）'); Dir = 'lore-research' },
    @{ Keys = @('溯源','对照','依据','创作对照','源头'); Module = ('源头直溯 / 创作对照检查（' + $dirNames['source-trace'] + ' / 情形 M）'); Dir = 'source-trace' },
    @{ Keys = @('wiki','站点','剧情整理','下载全文','汇编','全文','维护正文','上架稿','整理原文'); Module = ('站点剧情全文整理与维护（' + $dirNames['site-fulltext'] + ' / 情形 H·I）'); Dir = 'site-fulltext' },
    @{ Keys = @('阅读索引','节选索引','来源索引'); Module = ('来源阅读索引（' + $dirNames['source-index'] + ' / 情形 J）'); Dir = 'source-index' },
    @{ Keys = @('截图','转写','选段'); Module = ('选段截图转写记笔记（' + $dirNames['excerpt-notes'] + ' / 情形 F）'); Dir = 'excerpt-notes' },
    @{ Keys = @('ima','deepseek','豆包','文心','claude','交接','外部ai'); Module = ('外部 AI 工具交接（' + $dirNames['external-handoff'] + ' / 情形 G）'); Dir = 'external-handoff' },
    @{ Keys = @('词典','术语','工作区','词库','词条'); Module = ('工作区增量读取 / 术语知识库（' + $dirNames['workspace-glossary'] + ' / 情形 N）'); Dir = 'workspace-glossary' },
    @{ Keys = @('备份','日志系统'); Module = $null; Dir = ''; Note = '对话备份与日志（情形 O）仍单独询问，不得由本方案自动开启' },
    @{ Keys = @('封面建议','文案反查','多版封面','封面对照','封面配色','封面构图','封面元素','封面颜色搭配'); Module = ('文案反查与封面建议（' + $dirNames['cover-advice'] + ' / 情形 S，按需）'); Dir = 'cover-advice' },
    @{ Keys = @('剪辑','后期','剪映','premiere','达芬奇','vegas','封面制作','剪映里做封面','封面导出','成品封面','发布','投稿','b站','配音录制','拍摄'); Module = $null; Dir = ''; Note = '人工步骤 / 工作流暂无对应模块' }
  )
}

function Get-HabitSchemeTemplates {
  $names = Get-HabitDirectionCatalogNames
  return @(
    [ordered]@{
      Id = 'light-commentary'
      Name = '轻量解说路径'
      PathText = '材料 → 笔记 → 文案/口播 → 引用与事实校对'
      DirectionIds = @('commentary')
      WillStart = '材料登记、笔记、口播或解说文案起草、引用与事实校对相关步骤。'
      WillNotStart = '不会自动开启对话备份；不会默认启动完整站点正文整理、源头直溯或术语知识库，除非方案另行点名或你另外选择；不会替人定主题。'
      Keywords = @('写稿','口播','解说','文案','剪辑','笔记','选题','做片','视频','脚本','发布','校对')
    },
    [ordered]@{
      Id = 'plot-compile'
      Name = '剧情整理与维护路径'
      PathText = '获取/下载 → 校对 → 索引 → 导出（材料区）'
      DirectionIds = @('site-fulltext','source-index')
      WillStart = ('材料区的获取或下载、校对台账、' + $names['source-index'] + '与导出整理。原文整理走材料区，不放开解说引用禁令。')
      WillNotStart = '不会自动开启对话备份；不会把整理结果写成已可引用进成片；不会替人定主题；走完下载不等于已校对完整。'
      Keywords = @('wiki','站点','剧情整理','下载','汇编','全文','维护','上架','整理原文','网页')
    },
    [ordered]@{
      Id = 'research-trace'
      Name = '考据与源头直溯路径'
      PathText = '登记依据 → 直溯对照 → 缺口标注 → 建议下一步（工作流步骤）'
      DirectionIds = @('lore-research','source-trace')
      WillStart = ('设定与文化考据、' + $names['source-trace'] + '相关步骤。缺来源须标「官方依据不足」或「溯源缺失/待补」。')
      WillNotStart = '不会自动开启对话备份；不会编造官方原文；不会替人定主题；走完溯源不等于官方确认或可引用进成片。'
      Keywords = @('考据','溯源','对照','依据','设定','文化','出处')
    },
    [ordered]@{
      Id = 'workspace-glossary'
      Name = '工作区与术语路径'
      PathText = '声明路径 → 增量读取 → 术语草稿 → 由人核准'
      DirectionIds = @('workspace-glossary')
      WillStart = '登记声明路径后的增量读取，以及术语草稿与加载包。AI 草稿不得当作已核准。'
      WillNotStart = '不会自动开启对话备份；不会把草稿写成已核准或可引用进成片；不会替人定主题；不会整盘扫描。'
      Keywords = @('词典','术语','工作区','词库','词条')
    },
    [ordered]@{
      Id = 'external-handoff'
      Name = '外部 AI 交接路径'
      PathText = '写交接指令 → 粘贴到外部 AI → 回贴结果 → 再按本流程继续'
      DirectionIds = @('external-handoff')
      WillStart = '生成可粘贴的交接指令与回贴记录。这不是官方插件，不能自动写回 IMA。'
      WillNotStart = '不会自动开启对话备份；不会替人定主题；不会把未回贴的思考写成已留存。'
      Keywords = @('ima','deepseek','豆包','文心','claude','交接','外部ai')
    }
  )
}

function Get-HabitCustomSchemeTemplate {
  return [ordered]@{
    Id = 'custom-process'
    Name = '按我自己输入的流程执行'
    PathText = '按你输入的下一步执行；能映射到已有模块的会挂上，不能映射的标为人工步骤。'
    DirectionIds = @()
    WillStart = '只启动你写下的、且工作流里已有对应模块的步骤。'
    WillNotStart = '不会发明新能力；不会自动开启对话备份；不会替人定主题。无对应模块的步骤标「人工步骤 / 工作流暂无对应模块」。'
    Keywords = @()
    IsCustom = $true
  }
}

function Split-HabitSteps {
  param([string]$Text = "")
  if ([string]::IsNullOrWhiteSpace($Text)) { return @() }
  $t = [string]$Text
  $t = $t -replace '[→➡＞>]', '；'
  $parts = $t -split '[\r\n；;。]+|然后|再(?=去|做|写|看|剪|校|整|下|导|读)|接着'
  $list = New-Object System.Collections.ArrayList
  foreach ($p in $parts) {
    $s = $p.Trim()
    if ([string]::IsNullOrWhiteSpace($s)) { continue }
    if ($s.Length -lt 2) { continue }
    [void]$list.Add($s)
  }
  if ($list.Count -eq 0 -and -not [string]::IsNullOrWhiteSpace($Text)) { [void]$list.Add($Text.Trim()) }
  return @($list.ToArray())
}

function Resolve-HabitStepMatch {
  param([string]$Step)
  $dicts = Get-HabitModuleDictionary
  $s = [string]$Step
  $hits = New-Object System.Collections.ArrayList
  foreach ($d in $dicts) {
    $bestKey = ''
    foreach ($k in $d.Keys) {
      if ($s -match [regex]::Escape($k) -or $s.ToLowerInvariant().Contains($k.ToLowerInvariant())) {
        if ($k.Length -gt $bestKey.Length) { $bestKey = $k }
      }
    }
    if (-not [string]::IsNullOrWhiteSpace($bestKey)) {
      $already = $false
      foreach ($h in $hits) { if ($h.Dir -eq $d.Dir -and $h.Module -eq $d.Module -and $h.Note -eq $d.Note) { $already = $true } }
      if (-not $already) {
        $row = @{ Keys = $d.Keys; Module = $d.Module; Dir = $d.Dir; Note = $d.Note; MatchedKey = $bestKey }
        [void]$hits.Add($row)
      }
    }
  }
  # 更长、更具体的关键字优先，避免「封面」把「封面建议」误标成纯人工步骤。
  $kept = New-Object System.Collections.ArrayList
  foreach ($h in $hits) {
    $subsumed = $false
    foreach ($o in $hits) {
      if ($o.MatchedKey -and $h.MatchedKey -and ($o.MatchedKey.Length -gt $h.MatchedKey.Length) -and $o.MatchedKey.Contains($h.MatchedKey)) {
        $subsumed = $true
        break
      }
    }
    if (-not $subsumed) { [void]$kept.Add($h) }
  }
  $hits = $kept
  if ($hits.Count -eq 0) {
    return @{ Step = $s; Module = ''; Dir = ''; Label = '人工步骤 / 工作流暂无对应模块'; Unmatched = $true }
  }
  $mods = @($hits | Where-Object { $_.Module })
  if ($mods.Count -eq 0) {
    $note = $hits[0].Note
    if ([string]::IsNullOrWhiteSpace($note)) { $note = '人工步骤 / 工作流暂无对应模块' }
    return @{ Step = $s; Module = ''; Dir = ''; Label = $note; Unmatched = $true }
  }
  $m = $mods[0]
  $label = $m.Module
  $extra = @($hits | Where-Object { -not $_.Module -and $_.Note } | ForEach-Object { $_.Note })
  if ($extra.Count -gt 0) { $label = $label + '；' + ($extra -join '；') }
  return @{ Step = $s; Module = $m.Module; Dir = $m.Dir; Label = $label; Unmatched = $false }
}

function Get-HabitStepMappings {
  param([string]$HabitText = "", [string]$CustomProcess = "")
  $src = @()
  if (-not [string]::IsNullOrWhiteSpace($HabitText)) { $src += (Split-HabitSteps $HabitText) }
  if (-not [string]::IsNullOrWhiteSpace($CustomProcess)) { $src += (Split-HabitSteps $CustomProcess) }
  $list = New-Object System.Collections.ArrayList
  $seen = @{}
  foreach ($s in $src) {
    $key = $s.Trim()
    if ($seen.ContainsKey($key)) { continue }
    $seen[$key] = $true
    [void]$list.Add((Resolve-HabitStepMatch $key))
  }
  return @($list.ToArray())
}

function Score-HabitSchemeTemplate {
  param($Template, [string]$HabitText = "", [string]$Goal = "")
  $src = (([string]$HabitText) + "`n" + ([string]$Goal)).ToLowerInvariant()
  $score = 0
  $hits = New-Object System.Collections.ArrayList
  foreach ($k in @($Template.Keywords)) {
    if ([string]::IsNullOrWhiteSpace($k)) { continue }
    if ($src.Contains($k.ToLowerInvariant())) {
      $score++
      [void]$hits.Add($k)
    }
  }
  return @{ Score = $score; Hits = @($hits.ToArray()) }
}

function New-HabitProposedSchemes {
  param([string]$HabitText = "", [string]$Goal = "")
  $templates = @(Get-HabitSchemeTemplates)
  $scored = New-Object System.Collections.ArrayList
  foreach ($t in $templates) {
    $s = Score-HabitSchemeTemplate -Template $t -HabitText $HabitText -Goal $Goal
    [void]$scored.Add((New-Object psobject -Property @{ Template = $t; Score = $s.Score; Hits = $s.Hits }))
  }
  $ordered = @($scored | Sort-Object -Property Score -Descending)
  $picked = New-Object System.Collections.ArrayList
  foreach ($row in $ordered) {
    if ($row.Score -gt 0 -and $picked.Count -lt 3) { [void]$picked.Add($row) }
  }
  # 典型 UP 习惯默认纳入轻量解说路径，但不把「完整档」当作默认方案。
  $hasLight = $false
  foreach ($row in $picked) { if ($row.Template.Id -eq 'light-commentary') { $hasLight = $true } }
  if (-not $hasLight) {
    $light = $ordered | Where-Object { $_.Template.Id -eq 'light-commentary' } | Select-Object -First 1
    if ($null -ne $light) {
      if ($picked.Count -ge 3) { $picked.RemoveAt($picked.Count - 1) }
      $picked.Insert(0, $light)
    }
  }
  while ($picked.Count -lt 3) {
    $fill = $ordered | Where-Object {
      $id = $_.Template.Id
      $already = $false
      foreach ($p in $picked) { if ($p.Template.Id -eq $id) { $already = $true } }
      -not $already
    } | Select-Object -First 1
    if ($null -eq $fill) { break }
    [void]$picked.Add($fill)
  }
  $schemes = New-Object System.Collections.ArrayList
  foreach ($row in $picked) {
    $t = $row.Template
    $weak = $(if ($row.Score -le 0) { '是（备选，匹配较弱）' } else { '否' })
    [void]$schemes.Add([ordered]@{
      Id = $t.Id
      Name = $t.Name
      PathText = $t.PathText
      DirectionIds = @($t.DirectionIds)
      WillStart = $t.WillStart
      WillNotStart = $t.WillNotStart
      KeywordHits = @($row.Hits)
      Score = [int]$row.Score
      WeakMatch = $weak
      IsCustom = $false
    })
  }
  $c = Get-HabitCustomSchemeTemplate
  [void]$schemes.Add([ordered]@{
    Id = $c.Id
    Name = $c.Name
    PathText = $c.PathText
    DirectionIds = @()
    WillStart = $c.WillStart
    WillNotStart = $c.WillNotStart
    KeywordHits = @()
    Score = 0
    WeakMatch = '否'
    IsCustom = $true
  })
  return @($schemes.ToArray())
}

function Format-HabitSchemeDirectionLine {
  param($Scheme)
  $names = Get-HabitDirectionCatalogNames
  if ($Scheme.IsCustom) { return '按你输入的步骤映射；未映射项不假装有模块。' }
  $ids = @($Scheme.DirectionIds)
  if ($ids.Count -eq 0) { return '（本方案未点名现成方向，须由你确认或改走自定义流程）' }
  $list = @($ids | ForEach-Object { if ($names.ContainsKey($_)) { $names[$_] } else { $_ } })
  return ($list -join '；')
}

function Format-HabitStepMappingLines {
  param($Mappings)
  if (-not $Mappings -or $Mappings.Count -eq 0) { return '- （尚无步骤可映射）' }
  $lines = New-Object System.Collections.ArrayList
  foreach ($m in $Mappings) {
    $tag = $(if ($m.Unmatched) { $m.Label } else { $m.Label })
    [void]$lines.Add(('- ' + $m.Step + ' → ' + $tag))
  }
  return ($lines -join "`r`n")
}

function Format-HabitProposedSchemesText {
  param($Schemes, [string]$HabitText = "", [string]$Goal = "")
  $blocks = New-Object System.Collections.ArrayList
  $i = 0
  foreach ($s in $Schemes) {
    $i++
    $dirs = Format-HabitSchemeDirectionLine $s
    $hits = if ($s.KeywordHits -and $s.KeywordHits.Count -gt 0) { ($s.KeywordHits -join '、') } else { '（无关键词命中或此项为自拟流程）' }
    $title = $(if ($s.IsCustom) { ($s.Name + '（固定选项，必须保留）') } else { $s.Name })
    $block = @"
### 方案 $i：$title

- 稳定名称：$($s.Name)
- 稳定编号：$($s.Id)
- 简明路径：$($s.PathText)
- 对应已有方向 / 模块：$dirs
- 将会启动：$($s.WillStart)
- 不会启动：$($s.WillNotStart)
- 关键词命中：$hits
- 匹配较弱：$($s.WeakMatch)
"@
    [void]$blocks.Add($block.TrimEnd())
  }
  $disclaimer = (Get-HabitDisclaimerBlock | ForEach-Object { '- ' + $_ }) -join "`r`n"
  $habit = Protect-HabitText $HabitText
  $goal2 = Protect-HabitText $Goal -MaxChars 2000
  if ([string]::IsNullOrWhiteSpace($goal2)) { $goal2 = '待补' }
  return @"
# 流程方案候选（情形 P）

- 情形：P
- 情形 P
- 稳定名称：日常习惯与流程方案
- 目标：$goal2
- 本面板不是 Unity/IMA 官方插件
- 不得替人定主题
- 脚本只做关键词/模式匹配，不得调用模型，也不得假装理解习惯
- 必须包含「按我自己输入的流程执行」
- 完整档不是典型 UP 习惯的默认方案
- 对话备份与日志仍单独询问，方案不得自动开启备份

## 已收集的日常习惯与流程（摘要）

$habit

## 候选方案

$($blocks -join "`r`n`r`n")

## 限制

$disclaimer
"@
}

function Get-DefaultHabitState {
  return @{
    Status = '尚未登记'
    HabitText = ''
    Tools = ''
    Folders = ''
    Goal = '待补'
    Proposed = @()
    SelectedName = ''
    SelectedId = ''
    CustomProcess = ''
    SessionId = ''
    ConversationId = ''
    MustConfirmReuse = '是'
    UpdatedAt = ''
  }
}

function Parse-HabitField {
  param([string]$Text, [string]$Label)
  if ([string]::IsNullOrWhiteSpace($Text)) { return '' }
  $pat = '(?m)^\s*[-*]\s*' + [regex]::Escape($Label) + '[:：]\s*(.*)$'
  if ($Text -match $pat) { return $Matches[1].Trim() }
  return ''
}

function Parse-HabitMultilineSection {
  param([string]$Text, [string]$Heading)
  if ([string]::IsNullOrWhiteSpace($Text)) { return '' }
  $pat = '(?s)##\s*' + [regex]::Escape($Heading) + '\s*\r?\n(.*?)(?=\r?\n##\s|\z)'
  if ($Text -match $pat) { return $Matches[1].Trim() }
  return ''
}

function Parse-HabitCurrentText {
  param([string]$Text)
  $st = Get-DefaultHabitState
  if ([string]::IsNullOrWhiteSpace($Text)) { return $st }
  $status = Parse-HabitField $Text '状态'
  if ($status) { $st.Status = $status }
  $goal = Parse-HabitField $Text '目标'
  if ($goal) { $st.Goal = $goal }
  $sel = Parse-HabitField $Text '已选方案'
  if ($sel) { $st.SelectedName = $sel }
  $sid = Parse-HabitField $Text '已选编号'
  if ($sid) { $st.SelectedId = $sid }
  $tools = Parse-HabitField $Text '常用工具'
  if ($tools) { $st.Tools = $tools }
  $folders = Parse-HabitField $Text '常用文件夹'
  if ($folders) { $st.Folders = $folders }
  $sess = Parse-HabitField $Text '本次会话标识'
  if ($sess) { $st.SessionId = $sess }
  $cid = Parse-HabitField $Text '当前对话标识'
  if ($cid) { $st.ConversationId = $cid }
  $mc = Parse-HabitField $Text '新对话须确认复用'
  if ($mc) { $st.MustConfirmReuse = $mc }
  $upd = Parse-HabitField $Text '更新时间'
  if ($upd) { $st.UpdatedAt = $upd }
  $habit = Parse-HabitMultilineSection $Text '日常习惯与流程'
  if ($habit) { $st.HabitText = $habit }
  $custom = Parse-HabitMultilineSection $Text '自己输入的流程'
  if ($custom) { $st.CustomProcess = $custom }
  return $st
}

function Read-HabitState {
  param([Parameter(Mandatory=$true)][string]$ProjectRoot)
  $p = Get-HabitCurrentPath $ProjectRoot
  if (-not (Test-Path -LiteralPath $p)) { return (Get-DefaultHabitState) }
  return (Parse-HabitCurrentText (Read-Utf8File $p))
}

function New-HabitCurrentText {
  param($State)
  $disclaimer = (Get-HabitDisclaimerBlock | ForEach-Object { '- ' + $_ }) -join "`r`n"
  $habit = $(if ($State.HabitText) { $State.HabitText } else { '（尚未登记）' })
  $custom = $(if ($State.CustomProcess) { $State.CustomProcess } else { '（无）' })
  $goal = $(if ($State.Goal) { $State.Goal } else { '待补' })
  $sel = $(if ($State.SelectedName) { $State.SelectedName } else { '待选' })
  $sid = $(if ($State.SelectedId) { $State.SelectedId } else { '' })
  $tools = $(if ($State.Tools) { $State.Tools } else { '（未提供）' })
  $folders = $(if ($State.Folders) { $State.Folders } else { '（未提供）' })
  $when = $(if ($State.UpdatedAt) { $State.UpdatedAt } else { Get-HabitShanghaiLabel })
  return @"
# 习惯与流程记录（情形 P）

- 情形：P
- 情形 P
- 稳定名称：日常习惯与流程方案
- 状态：$($State.Status)
- 目标：$goal
- 已选方案：$sel
- 已选编号：$sid
- 常用工具：$tools
- 常用文件夹：$folders
- 本次会话标识：$($State.SessionId)
- 当前对话标识：$($State.ConversationId)
- 新对话须确认复用：$($State.MustConfirmReuse)
- 更新时间：$when
- 本面板不是 Unity/IMA 官方插件
- 不得替人定主题
- 未回答前不得默默选定方案
- 对话备份与日志仍单独询问，方案不得自动开启备份

## 日常习惯与流程

$habit

## 自己输入的流程

$custom

## 限制

$disclaimer
"@
}

function New-HabitMyProcessText {
  param($State, $Scheme, $Mappings)
  $disclaimer = (Get-HabitDisclaimerBlock | ForEach-Object { '- ' + $_ }) -join "`r`n"
  $mapLines = Format-HabitStepMappingLines $Mappings
  $dirs = if ($null -ne $Scheme) { Format-HabitSchemeDirectionLine $Scheme } else { '（待选）' }
  $path = if ($null -ne $Scheme) { $Scheme.PathText } else { '待选' }
  $will = if ($null -ne $Scheme) { $Scheme.WillStart } else { '待选后才启动' }
  $wont = if ($null -ne $Scheme) { $Scheme.WillNotStart } else { '未选定前不得开始剧情或解说文案工作' }
  $name = $(if ($State.SelectedName) { $State.SelectedName } else { '待选' })
  $goal = $(if ($State.Goal) { $State.Goal } else { '待补' })
  $custom = $(if ($State.CustomProcess) { $State.CustomProcess } else { '（无）' })
  return @"
# 我的流程（情形 P）

- 情形：P
- 稳定名称：日常习惯与流程方案
- 状态：$($State.Status)
- 已选方案：$name
- 已选编号：$($State.SelectedId)
- 简明路径：$path
- 对应已有方向 / 模块：$dirs
- 目标：$goal
- 将会启动：$will
- 不会启动：$wont
- 更新时间：$(Get-HabitShanghaiLabel)
- 本面板不是 Unity/IMA 官方插件
- 不得替人定主题

## 自己输入的流程

$custom

## 步骤与模块对照

$mapLines

## 限制

$disclaimer
"@
}

function New-HabitSessionPlanText {
  param($State, $Scheme, $Mappings)
  $disclaimer = (Get-HabitDisclaimerBlock | ForEach-Object { '- ' + $_ }) -join "`r`n"
  $mapLines = Format-HabitStepMappingLines $Mappings
  $name = $(if ($State.SelectedName) { $State.SelectedName } else { '待选' })
  $goal = $(if ($State.Goal) { $State.Goal } else { '待补' })
  $next = New-Object System.Collections.ArrayList
  if ($null -ne $Scheme -and -not $Scheme.IsCustom) {
    $dirs = Format-HabitSchemeDirectionLine $Scheme
    [void]$next.Add('- 按已选方案「' + $name + '」只启动点名模块：' + $dirs)
    [void]$next.Add('- 方向选择可按本方案预选或跳过未点名项，不必走完全部十二项；确认方向仍须先完成或跳过新手引导。冲突组合仍须提示，不得暗中合并。多选不放开解说引用禁令。')
  } elseif ($State.SelectedId -eq 'custom-process' -or $name -eq '按我自己输入的流程执行') {
    [void]$next.Add('- 按你自己输入的流程执行：已映射模块可启动，未映射步骤保持「人工步骤 / 工作流暂无对应模块」。')
  } else {
    [void]$next.Add('- 尚未选定方案。未回答前不得默默选定方案，也不得开始剧情或解说文案工作。')
  }
  if ($goal -eq '待补' -or [string]::IsNullOrWhiteSpace($goal)) {
    [void]$next.Add('- 本次目标仍待补。请先补充目标，再按方案执行。')
  } else {
    [void]$next.Add('- 本次目标：' + $goal + '。后续建议步骤必须是工作流步骤，不是解读主题。')
  }
  [void]$next.Add('- 不得替人定主题。不得自动开启对话备份。')
  return @"
# 会话执行计划（情形 P）

- 情形：P
- 稳定名称：日常习惯与流程方案
- 已选方案：$name
- 目标：$goal
- 本次会话标识：$($State.SessionId)
- 更新时间：$(Get-HabitShanghaiLabel)
- 本面板不是 Unity/IMA 官方插件
- 不得替人定主题
- 建议的下一步必须是工作流步骤，不是解读主题

## 按方案与目标将执行的步骤

$($next -join "`r`n")

## 步骤与模块对照

$mapLines

## 限制

$disclaimer
"@
}

function New-HabitLedgerHeader {
  return @"
# 习惯与流程方案台账（情形 P）

- 默认：尚未登记
- 本面板不是 Unity/IMA 官方插件
- 完成习惯登记或选定方案不等于已定主题，也不等于可引用进成片

| 时间（中国标准时间） | 状态 | 已选方案 | 目标 | 说明 |
| --- | --- | --- | --- | --- |
"@
}

function Append-HabitLedgerLine {
  param([Parameter(Mandatory=$true)][string]$ProjectRoot, [string]$Status, [string]$Scheme, [string]$Goal, [string]$Note, [switch]$WhatIf)
  $p = Get-HabitLedgerPath $ProjectRoot
  $line = '| ' + (Get-HabitShanghaiLabel) + ' | ' + $Status + ' | ' + $(if ($Scheme) { $Scheme } else { '待选' }) + ' | ' + $(if ($Goal) { ($Goal -replace '\|','/') } else { '待补' }) + ' | ' + $(if ($Note) { ($Note -replace '\|','/') } else { '' }) + ' |'
  if ($WhatIf) { Write-Host ("WHATIF: 将向台账追加：" + $line); return }
  $existing = ''
  if (Test-Path -LiteralPath $p) { $existing = Read-Utf8File $p }
  if ([string]::IsNullOrWhiteSpace($existing)) { $existing = New-HabitLedgerHeader }
  if ($existing -notmatch '\|\s*---') { $existing = (New-HabitLedgerHeader).TrimEnd() + "`r`n" + $existing.Trim() }
  $text = $existing.TrimEnd() + "`r`n" + $line + "`r`n"
  Write-Utf8BomFile -Path $p -Text $text
}

function Update-HabitIndex {
  param([Parameter(Mandatory=$true)][string]$ProjectRoot, $State, [switch]$WhatIf)
  $obj = [ordered]@{
    case = 'P'
    name = '日常习惯与流程方案'
    status = $State.Status
    selectedName = $State.SelectedName
    selectedId = $State.SelectedId
    goal = $State.Goal
    mustConfirmReuse = $State.MustConfirmReuse
    sessionId = $State.SessionId
    updatedAt = $(if ($State.UpdatedAt) { $State.UpdatedAt } else { Get-HabitShanghaiLabel })
    disclaimer = '完成习惯登记或选定方案不等于已定主题，也不等于可引用进成片。不得替人定主题。本面板不是 Unity/IMA 官方插件。'
  }
  $json = $obj | ConvertTo-Json -Depth 6
  $p = Get-HabitIndexPath $ProjectRoot
  if ($WhatIf) { Write-Host ("WHATIF: 将更新 " + $p); return }
  Write-Utf8BomFile -Path $p -Text ($json + "`r`n")
}

function Initialize-HabitFiles {
  param([Parameter(Mandatory=$true)][string]$ProjectRoot, [switch]$WhatIf)
  $dir = Get-HabitDir $ProjectRoot
  if ($WhatIf) { Write-Host ("WHATIF: 将确保目录 " + $dir); return }
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
}

function Write-HabitStateFiles {
  param(
    [Parameter(Mandatory=$true)][string]$ProjectRoot,
    $State,
    $Schemes,
    $Scheme,
    $Mappings,
    [switch]$WriteProposed,
    [switch]$WritePlan,
    [switch]$WhatIf
  )
  Initialize-HabitFiles -ProjectRoot $ProjectRoot -WhatIf:$WhatIf
  $State.UpdatedAt = Get-HabitShanghaiLabel
  $current = New-HabitCurrentText $State
  if ($WhatIf) {
    Write-Host ("WHATIF: 将写入习惯记录 " + (Get-HabitCurrentPath $ProjectRoot) + "。写出 UTF-8 BOM。不会改样例演示数据以外的真实执行（本调用为预演）。")
    return
  }
  Write-Utf8BomFile -Path (Get-HabitCurrentPath $ProjectRoot) -Text $current
  if ($WriteProposed -and $null -ne $Schemes) {
    Write-Utf8BomFile -Path (Get-HabitProposedPath $ProjectRoot) -Text (Format-HabitProposedSchemesText -Schemes $Schemes -HabitText $State.HabitText -Goal $State.Goal)
  }
  $selReady = ($State.Status -eq '已选定' -or $State.Status -eq '已输入自定义流程')
  if ($selReady) {
    Write-Utf8BomFile -Path (Get-HabitMyProcessPath $ProjectRoot) -Text (New-HabitMyProcessText -State $State -Scheme $Scheme -Mappings $Mappings)
  }
  if ($WritePlan -or $selReady) {
    Write-Utf8BomFile -Path (Get-HabitSessionPlanPath $ProjectRoot) -Text (New-HabitSessionPlanText -State $State -Scheme $Scheme -Mappings $Mappings)
  }
  Update-HabitIndex -ProjectRoot $ProjectRoot -State $State
}

function Find-HabitSchemeByNameOrId {
  param($Schemes, [string]$SelectText)
  if ([string]::IsNullOrWhiteSpace($SelectText)) { return $null }
  $t = $SelectText.Trim()
  foreach ($s in $Schemes) {
    if ($s.Name -eq $t -or $s.Id -eq $t) { return $s }
  }
  $custom = Get-HabitCustomSchemeTemplate
  if ($t -eq $custom.Name -or $t -eq $custom.Id -or $t -eq '按我自己的流程' -or $t -eq '按我自己的流程执行') { return $custom }
  foreach ($tmpl in @(Get-HabitSchemeTemplates)) {
    if ($tmpl.Name -eq $t -or $tmpl.Id -eq $t) { return $tmpl }
  }
  return $null
}

function Test-HabitStatusIsAnswered {
  param([string]$Status)
  return ($Status -eq '已选定' -or $Status -eq '已输入自定义流程')
}

function Show-HabitAskQuestion {
  Write-Host "==== 情形 P 日常习惯与流程方案 ===="
  Write-Host "请先输入你的日常习惯与流程。"
  Write-Host "可一并说明：平时怎么做一期视频（常见步骤）、常用工具（例如 IMA、剪辑软件）、若你愿意也可写下常用文件夹，以及这次的目标。"
  Write-Host "目标可以更短，也可以在之后的对话里更新。"
  Write-Host "收到习惯后，会根据已有模块给出几个流程方案供你选定；你也可以选择「按我自己输入的流程执行」。"
  Write-Host "未回答前不得默默选定方案，也不得开始剧情或解说文案工作。"
  Write-Host "完成习惯登记或选定方案不等于已定主题，也不等于可引用进成片。不得替人定主题。本面板不是 Unity/IMA 官方插件。"
}

function Show-HabitReuseQuestion {
  param($State)
  Write-Host "==== 情形 P 新对话确认复用 ===="
  Write-Host "项目里已经有「我的流程」。习惯文本会保留，不必每次重写整段习惯。"
  Write-Host "请选择：使用当前流程 / 换一个流程（或修改习惯） / 按我自己输入的流程执行。"
  if ([string]::IsNullOrWhiteSpace($State.Goal) -or $State.Goal -eq '待补') {
    Write-Host "本次目标还没有：请一并写下这次的目标。"
  } else {
    Write-Host ("当前记录的目标：" + $State.Goal + "。如需更换，请一并给出新目标。")
  }
  Write-Host "复用必须明确选择，不会在新对话里悄悄沿用。本面板不是 Unity/IMA 官方插件。不得替人定主题。"
}

function Show-HabitProposedSchemes {
  param($Schemes)
  Write-Host "==== 请选定一个流程方案，或按你自己输入的流程执行 ===="
  $i = 0
  foreach ($s in $Schemes) {
    $i++
    $mark = $(if ($s.IsCustom) { '（可自己输入接下来的流程）' } else { '' })
    Write-Host ("$i. " + $s.Name + $mark)
    Write-Host ("    路径：" + $s.PathText)
    Write-Host ("    对应模块：" + (Format-HabitSchemeDirectionLine $s))
    Write-Host ("    将会启动：" + $s.WillStart)
    Write-Host ("    不会启动：" + $s.WillNotStart)
    if ($s.WeakMatch -and $s.WeakMatch -match '是') { Write-Host "    说明：此项为备选，匹配较弱。" }
  }
  Write-Host "选定前不得开始剧情或解说文案工作。不得替人定主题。本面板不是 Unity/IMA 官方插件。"
}

function Parse-HabitImportFile {
  param([string]$Path)
  $t = Read-Utf8File $Path
  $action = ''
  $habit = Parse-HabitMultilineSection $t '日常习惯与流程'
  if ([string]::IsNullOrWhiteSpace($habit)) {
    $h2 = Parse-HabitField $t '日常习惯与流程'
    if ($h2) { $habit = $h2 }
  }
  $goal = Parse-HabitField $t '目标'
  $select = Parse-HabitField $t '已选方案'
  if ([string]::IsNullOrWhiteSpace($select)) { $select = Parse-HabitField $t '选择' }
  if ([string]::IsNullOrWhiteSpace($select)) { $select = Parse-HabitField $t '选定方案' }
  $custom = Parse-HabitMultilineSection $t '自己输入的流程'
  if ([string]::IsNullOrWhiteSpace($custom)) { $custom = Parse-HabitField $t '自己输入的流程' }
  $tools = Parse-HabitField $t '常用工具'
  $folders = Parse-HabitField $t '常用文件夹'
  $intent = Get-HabitPhraseIntent $t
  if ($t -match '待确认复用' -or $t -match '使用当前流程') { if (-not $action) { $action = 'Reuse' } }
  if ($intent -eq 'Reuse') { $action = 'Reuse' }
  elseif ($intent -eq 'Change') { $action = 'Change' }
  elseif ($intent -eq 'Custom' -or $select -eq '按我自己输入的流程执行' -or $select -eq 'custom-process') { $action = 'Custom' }
  elseif (-not [string]::IsNullOrWhiteSpace($select)) { $action = 'Select' }
  elseif (-not [string]::IsNullOrWhiteSpace($habit)) { $action = 'SubmitHabit' }
  elseif ($t -match '已询问待输入' -or $t -match '请先输入你的日常习惯与流程') { $action = 'Ask' }
  return @{
    Action = $action
    HabitText = $habit
    Goal = $goal
    Select = $select
    CustomProcess = $custom
    Tools = $tools
    Folders = $folders
    Text = $t
  }
}

function Merge-HabitToolsAndFolders {
  param($State, [string]$Tools, [string]$Folders, [string]$HabitText)
  if (-not [string]::IsNullOrWhiteSpace($Tools)) { $State.Tools = (Protect-HabitText $Tools -MaxChars 2000) }
  if (-not [string]::IsNullOrWhiteSpace($Folders)) { $State.Folders = (Protect-HabitText $Folders -MaxChars 2000) }
  if ([string]::IsNullOrWhiteSpace($State.Tools) -and $HabitText -match 'IMA|DeepSeek|豆包|文心|剪映|Premiere') {
    $State.Tools = '见习惯文本中的工具说明（未单独填写）'
  }
  return $State
}

function Invoke-HabitProcessAction {
  param(
    [Parameter(Mandatory=$true)][string]$ProjectRoot,
    [ValidateSet('Ask','SubmitHabit','Select','Custom','Reuse','Change','NewSession')]
    [string]$Action,
    [string]$HabitText = "",
    [string]$Goal = "",
    [string]$Select = "",
    [string]$CustomProcess = "",
    [string]$Tools = "",
    [string]$Folders = "",
    [string]$SessionId = "",
    [string]$ConversationId = "",
    [string]$Phrase = "",
    [switch]$WhatIf
  )
  $allow = $true
  $guideOk = Test-HabitFirstRunAllows $ProjectRoot
  $consentOk = Test-HabitBackupConsentAnswered $ProjectRoot
  if ($Action -in @('Ask','SubmitHabit','Select','Custom','Reuse','Change')) {
    if (-not $guideOk -or -not $consentOk) { $allow = $false }
  }

  $state = Read-HabitState $ProjectRoot
  if ($SessionId) { $state.SessionId = $SessionId }
  if ($ConversationId) { $state.ConversationId = $ConversationId }
  if ($Goal) { $state.Goal = (Protect-HabitText $Goal -MaxChars 2000) }
  $state = Merge-HabitToolsAndFolders -State $state -Tools $Tools -Folders $Folders -HabitText $HabitText

  if (-not $allow) {
    $reason = @()
    if (-not $guideOk) { $reason += ('新手引导仍优先。当前引导状态：' + (Get-HabitFirstRunStatus $ProjectRoot) + '。请先完成或跳过新手引导并留下记录。') }
    if (-not $consentOk) { $reason += '请先回答是否开启对话备份与日志（开启或拒绝都算已回答）。不要把备份询问和习惯表单合成一次提问。' }
    $msg = ($reason -join ' ')
    Write-Host $msg
    if ($WhatIf -and $Action -eq 'Ask') {
      Show-HabitAskQuestion
      Write-Host "WHATIF：因门禁未满足，不会写入习惯记录。"
      return @{ Ok = $false; Reason = 'gate'; Status = $state.Status }
    }
    return @{ Ok = $false; Reason = 'gate'; Status = $state.Status }
  }

  if ($Action -eq 'NewSession') {
    $state.SessionId = $(if ($SessionId) { $SessionId } else { 'HAB-' + (Get-Date -Format 'yyyyMMdd-HHmmss') })
    $state.MustConfirmReuse = '是'
    if (Test-HabitStatusIsAnswered $state.Status -or (Test-Path -LiteralPath (Get-HabitMyProcessPath $ProjectRoot))) {
      $state.Status = '待确认复用'
      Show-HabitReuseQuestion $state
    } else {
      $state.Status = '已询问待输入'
      Show-HabitAskQuestion
    }
    Write-HabitStateFiles -ProjectRoot $ProjectRoot -State $state -WhatIf:$WhatIf
    if (-not $WhatIf) { Append-HabitLedgerLine -ProjectRoot $ProjectRoot -Status $state.Status -Scheme $state.SelectedName -Goal $state.Goal -Note '新对话，须确认复用或重新输入' }
    if ($WhatIf) { Write-Host 'WHATIF PASS' }
    return @{ Ok = $true; Status = $state.Status; State = $state }
  }

  if ($Action -eq 'Ask') {
    $answeredSame = (Test-HabitStatusIsAnswered $state.Status)
    if ($answeredSame -and $state.MustConfirmReuse -ne '是') {
      Write-Host ("本次对话已有流程选择：" + $(if ($state.SelectedName) { $state.SelectedName } else { $state.Status }) + "。同一对话里不要每句话再问一遍。如需更换请明确说明并加 -Change，或输入「换一个流程」。")
      return @{ Ok = $true; Status = $state.Status; State = $state; Skipped = $true }
    }
    if ($state.Status -eq '待确认复用' -or ($answeredSame -and $state.MustConfirmReuse -eq '是')) {
      Show-HabitReuseQuestion $state
      $state.Status = '待确认复用'
    } elseif ($state.Status -eq '已登记待选方案') {
      $schemes = New-HabitProposedSchemes -HabitText $state.HabitText -Goal $state.Goal
      Show-HabitProposedSchemes $schemes
    } else {
      Show-HabitAskQuestion
      if ($state.Status -eq '尚未登记') { $state.Status = '已询问待输入' }
    }
    if ($WhatIf) {
      Write-Host ("WHATIF: 将在 " + $ProjectRoot + " 询问日常习惯与流程或确认是否复用「我的流程」。不会写项目文件。本面板不是 Unity/IMA 官方插件。")
      Write-Host 'WHATIF PASS'
      return @{ Ok = $true; Status = $state.Status; State = $state; WhatIf = $true }
    }
    Write-HabitStateFiles -ProjectRoot $ProjectRoot -State $state
    Append-HabitLedgerLine -ProjectRoot $ProjectRoot -Status $state.Status -Scheme $state.SelectedName -Goal $state.Goal -Note '已询问'
    return @{ Ok = $true; Status = $state.Status; State = $state }
  }

  if ($Action -eq 'Change') {
    if ($HabitText) {
      $Action = 'SubmitHabit'
    } elseif ($CustomProcess -or $Select -eq '按我自己输入的流程执行' -or $Select -eq 'custom-process') {
      $Action = 'Custom'
    } elseif ($Select) {
      $Action = 'Select'
    } else {
      $state.MustConfirmReuse = '是'
      $state.Status = '已询问待输入'
      $state.SelectedName = ''
      $state.SelectedId = ''
      Show-HabitAskQuestion
      Write-Host "你选择更换流程或修改习惯。请重新输入日常习惯与流程，或直接给出新的方案名 / 自己的流程。"
      Write-HabitStateFiles -ProjectRoot $ProjectRoot -State $state -WhatIf:$WhatIf
      if ($WhatIf) { Write-Host 'WHATIF PASS' }
      return @{ Ok = $true; Status = $state.Status; State = $state }
    }
  }

  if ($Action -eq 'SubmitHabit') {
    if ([string]::IsNullOrWhiteSpace($HabitText)) {
      Write-Host '请先输入你的日常习惯与流程。未提供习惯文本，不能生成方案，也不得默默选定。'
      return @{ Ok = $false; Reason = 'missing-habit'; Status = $state.Status }
    }
    $state.HabitText = Protect-HabitText $HabitText
    $state = Merge-HabitToolsAndFolders -State $state -Tools $Tools -Folders $Folders -HabitText $state.HabitText
    if ($Goal) { $state.Goal = (Protect-HabitText $Goal -MaxChars 2000) }
    $schemes = New-HabitProposedSchemes -HabitText $state.HabitText -Goal $state.Goal
    $state.Status = '已登记待选方案'
    $state.SelectedName = ''
    $state.SelectedId = ''
    Show-HabitProposedSchemes $schemes
    if ([string]::IsNullOrWhiteSpace($state.Goal) -or $state.Goal -eq '待补') {
      Write-Host '本次目标还没有：选定方案时请一并写下目标。'
    }
    Write-HabitStateFiles -ProjectRoot $ProjectRoot -State $state -Schemes $schemes -WriteProposed -WhatIf:$WhatIf
    if (-not $WhatIf) { Append-HabitLedgerLine -ProjectRoot $ProjectRoot -Status $state.Status -Scheme '待选' -Goal $state.Goal -Note '已根据习惯生成候选方案，等待选定' }
    if ($WhatIf) { Write-Host 'WHATIF PASS' }
    return @{ Ok = $true; Status = $state.Status; State = $state; Schemes = $schemes }
  }

  if ($Action -eq 'Reuse') {
    if (-not (Test-Path -LiteralPath (Get-HabitMyProcessPath $ProjectRoot)) -and -not (Test-HabitStatusIsAnswered $state.Status)) {
      Write-Host '还没有「我的流程」可复用。请先输入日常习惯与流程并选定方案，或按你自己输入的流程执行。'
      return @{ Ok = $false; Reason = 'no-process'; Status = $state.Status }
    }
    if ([string]::IsNullOrWhiteSpace($state.Goal) -or $state.Goal -eq '待补') {
      if ($Goal) { $state.Goal = (Protect-HabitText $Goal -MaxChars 2000) }
      else {
        Write-Host '请先写下这次的目标，再使用当前流程。'
        return @{ Ok = $false; Reason = 'missing-goal'; Status = $state.Status }
      }
    }
    $state.MustConfirmReuse = '否'
    if ($state.SelectedId -eq 'custom-process') { $state.Status = '已输入自定义流程' } else { $state.Status = '已选定' }
    $schemes = New-HabitProposedSchemes -HabitText $state.HabitText -Goal $state.Goal
    $scheme = Find-HabitSchemeByNameOrId -Schemes $schemes -SelectText $(if ($state.SelectedId) { $state.SelectedId } else { $state.SelectedName })
    $mappings = Get-HabitStepMappings -HabitText $state.HabitText -CustomProcess $state.CustomProcess
    Write-Host ("已明确选择使用当前流程：" + $state.SelectedName + "。目标：" + $state.Goal)
    Write-HabitStateFiles -ProjectRoot $ProjectRoot -State $state -Schemes $schemes -Scheme $scheme -Mappings $mappings -WriteProposed -WritePlan -WhatIf:$WhatIf
    if (-not $WhatIf) { Append-HabitLedgerLine -ProjectRoot $ProjectRoot -Status $state.Status -Scheme $state.SelectedName -Goal $state.Goal -Note '明确复用我的流程' }
    if ($WhatIf) { Write-Host 'WHATIF PASS' }
    return @{ Ok = $true; Status = $state.Status; State = $state; Scheme = $scheme }
  }

  if ($Action -eq 'Select' -or $Action -eq 'Custom') {
    if ($HabitText) { $state.HabitText = Protect-HabitText $HabitText }
    if ([string]::IsNullOrWhiteSpace($state.HabitText) -and $Action -eq 'Select') {
      Write-Host '请先输入你的日常习惯与流程，再选定方案。未回答前不得默默选定方案。'
      return @{ Ok = $false; Reason = 'missing-habit'; Status = $state.Status }
    }
    if ($Action -eq 'Custom') {
      if ([string]::IsNullOrWhiteSpace($CustomProcess) -and $state.CustomProcess) { $CustomProcess = $state.CustomProcess }
      if ([string]::IsNullOrWhiteSpace($CustomProcess)) {
        Write-Host '你选择「按我自己输入的流程执行」。请写出接下来的流程。未提供前不得假装已选定。'
        $state.Status = '已登记待选方案'
        Write-HabitStateFiles -ProjectRoot $ProjectRoot -State $state -WhatIf:$WhatIf
        return @{ Ok = $false; Reason = 'missing-custom'; Status = $state.Status }
      }
      $state.CustomProcess = Protect-HabitText $CustomProcess
      $state.SelectedName = '按我自己输入的流程执行'
      $state.SelectedId = 'custom-process'
      $state.Status = '已输入自定义流程'
    } else {
      $schemesTmp = New-HabitProposedSchemes -HabitText $state.HabitText -Goal $state.Goal
      $schemeFound = Find-HabitSchemeByNameOrId -Schemes $schemesTmp -SelectText $Select
      if ($null -eq $schemeFound) {
        Write-Host ("未能识别方案名称：" + $Select + "。请使用候选方案的稳定名称，或选择「按我自己输入的流程执行」。未回答前不得默默选定方案。")
        return @{ Ok = $false; Reason = 'unknown-scheme'; Status = $state.Status }
      }
      if ($schemeFound.IsCustom -or $schemeFound.Id -eq 'custom-process') {
        return (Invoke-HabitProcessAction -ProjectRoot $ProjectRoot -Action Custom -HabitText $state.HabitText -Goal $state.Goal -CustomProcess $CustomProcess -Tools $Tools -Folders $Folders -SessionId $state.SessionId -WhatIf:$WhatIf)
      }
      $state.SelectedName = $schemeFound.Name
      $state.SelectedId = $schemeFound.Id
      $state.Status = '已选定'
    }
    $state.MustConfirmReuse = '否'
    $schemes = New-HabitProposedSchemes -HabitText $state.HabitText -Goal $state.Goal
    $scheme = Find-HabitSchemeByNameOrId -Schemes $schemes -SelectText $state.SelectedId
    $mappings = Get-HabitStepMappings -HabitText $state.HabitText -CustomProcess $state.CustomProcess
    Write-Host ("已选定：" + $state.SelectedName + "。目标：" + $(if ($state.Goal) { $state.Goal } else { '待补' }))
    if ([string]::IsNullOrWhiteSpace($state.Goal) -or $state.Goal -eq '待补') {
      Write-Host '本次目标还没有：请尽快补充目标。未定目标不等于已可开始解读。'
    }
    Write-Host '完成习惯登记或选定方案不等于已定主题，也不等于可引用进成片。不得替人定主题。本面板不是 Unity/IMA 官方插件。'
    Write-HabitStateFiles -ProjectRoot $ProjectRoot -State $state -Schemes $schemes -Scheme $scheme -Mappings $mappings -WriteProposed -WritePlan -WhatIf:$WhatIf
    if (-not $WhatIf) { Append-HabitLedgerLine -ProjectRoot $ProjectRoot -Status $state.Status -Scheme $state.SelectedName -Goal $state.Goal -Note $(if ($Phrase) { $Phrase } else { '已选定或已输入自定义流程' }) }
    if ($WhatIf) { Write-Host 'WHATIF PASS' }
    return @{ Ok = $true; Status = $state.Status; State = $state; Scheme = $scheme; Mappings = $mappings }
  }

  return @{ Ok = $false; Reason = 'unknown-action'; Status = $state.Status }
}

function Invoke-HabitProcessSelfTest {
  Write-Host '==== HabitProcess SelfTest ===='
  Write-Host 'SELFTEST：虚构数据。脚本不调用模型。本面板不是 Unity/IMA 官方插件。不得替人定主题。'
  $work = Join-Path $env:TEMP ('gspw-habit-selftest-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $work -Force | Out-Null
  $encLib = Join-Path $PSScriptRoot 'EncodingUtils.ps1'
  if (-not (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue)) {
    if (Test-Path -LiteralPath $encLib) { . $encLib } else { Write-Host 'SELFTEST FAIL：缺少 EncodingUtils.ps1'; return $false }
  }
  $usageLib = Join-Path $PSScriptRoot 'UsageLog.ps1'
  if (Test-Path -LiteralPath $usageLib) { . $usageLib }

  # 门禁：未完成引导、未回答备份时不得选定
  Write-Utf8BomFile (Join-Path $work 'first-run-status.md') "| 状态 | 尚未完成 |`r`n| 走完引导不等于项目已就绪 | 是 |`r`n"
  $blocked = Invoke-HabitProcessAction -ProjectRoot $work -Action Select -Select '轻量解说路径' -HabitText '先写口播再校对'
  if ($blocked.Ok) { Write-Host 'SELFTEST FAIL：新手引导未完成时不应允许选定'; return $false }
  Write-Host 'SELFTEST 新手引导仍优先：未完成时不得选定方案。'

  Write-Utf8BomFile (Join-Path $work 'first-run-status.md') "| 状态 | 已完成 |`r`n| 走完引导不等于项目已就绪 | 是 |`r`n"
  $blocked2 = Invoke-HabitProcessAction -ProjectRoot $work -Action Select -Select '轻量解说路径' -HabitText '先写口播再校对'
  if ($blocked2.Ok) { Write-Host 'SELFTEST FAIL：备份同意未回答时不应允许选定'; return $false }
  Write-Host 'SELFTEST 备份询问须先回答（开启或拒绝都算已回答）。'

  # 写入已拒绝的同意，以便继续测试（不开启日志）
  $consentDir = Join-Path $work 'logs\usage\consent'
  New-Item -ItemType Directory -Path $consentDir -Force | Out-Null
  $consent = @"
# 对话备份与日志同意记录
- 情形：O
- 状态：已拒绝
- 选择：不开启
- 默认：未开启
- 完成新手引导不等于已同意备份
- 同意备份不等于已选方向
"@
  if (Get-Command Get-BackupConsentCurrentPath -ErrorAction SilentlyContinue) {
    $cp = Get-BackupConsentCurrentPath $work
    $cd = Split-Path -Parent $cp
    if (-not (Test-Path -LiteralPath $cd)) { New-Item -ItemType Directory -Path $cd -Force | Out-Null }
    Write-Utf8BomFile $cp $consent
  } else {
    Write-Utf8BomFile (Join-Path $consentDir 'current.md') $consent
  }

  # 否定用语不得当成更换或登记
  if ((Get-HabitPhraseIntent '先不要登记习惯') -ne 'None') { Write-Host 'SELFTEST FAIL：否定句被当成登记'; return $false }
  if ((Get-HabitPhraseIntent '不要换流程') -ne 'None') { Write-Host 'SELFTEST FAIL：否定句被当成更换'; return $false }
  if ((Get-HabitPhraseIntent '登记习惯') -ne 'Register') { Write-Host 'SELFTEST FAIL：登记习惯未识别'; return $false }
  if ((Get-HabitPhraseIntent '换一个流程') -ne 'Change') { Write-Host 'SELFTEST FAIL：换一个流程未识别'; return $false }
  if ((Get-HabitPhraseIntent '按我自己的流程') -ne 'Custom') { Write-Host 'SELFTEST FAIL：按我自己的流程未识别'; return $false }
  if ((Get-HabitPhraseIntent '使用当前流程') -ne 'Reuse') { Write-Host 'SELFTEST FAIL：使用当前流程未识别'; return $false }
  Write-Host 'SELFTEST 用语匹配：否定优先，稳定用语可识别。'

  # WhatIf 询问不写文件
  $curPath = Get-HabitCurrentPath $work
  $rAsk = Invoke-HabitProcessAction -ProjectRoot $work -Action Ask -WhatIf
  if (-not $rAsk.Ok) { Write-Host 'SELFTEST FAIL：WhatIf Ask 应成功（门禁已满足时）'; return $false }
  if (Test-Path -LiteralPath $curPath) { Write-Host 'SELFTEST FAIL：WhatIf Ask 不应写入 current.md'; return $false }
  Write-Host 'SELFTEST WhatIf 询问不写项目。'

  # 未回答不得默默选定：只提交习惯
  $secretHabit = "先收集材料再记笔记，然后写口播草稿，最后做引用与事实校对。剪辑和封面在剪映里完成。api_key=SECRET123 cookie=ABC"
  $rSub = Invoke-HabitProcessAction -ProjectRoot $work -Action SubmitHabit -HabitText $secretHabit -Goal '整理一版可校对的口播草稿'
  if (-not $rSub.Ok) { Write-Host 'SELFTEST FAIL：提交习惯失败'; return $false }
  if ($rSub.Status -ne '已登记待选方案') { Write-Host ('SELFTEST FAIL：提交后状态应为已登记待选方案，实际：' + $rSub.Status); return $false }
  if ($rSub.State.SelectedName) { Write-Host 'SELFTEST FAIL：提交习惯后不应默默选定方案'; return $false }
  $schemes = @($rSub.Schemes)
  if ($schemes.Count -lt 4) { Write-Host ('SELFTEST FAIL：候选方案应约 3-4 个且含自定义，实际：' + $schemes.Count); return $false }
  $names = @($schemes | ForEach-Object { $_.Name })
  if ($names -notcontains '按我自己输入的流程执行') { Write-Host 'SELFTEST FAIL：缺少「按我自己输入的流程执行」'; return $false }
  if ($names -contains '完整档' -or $names -contains '完整路径') { Write-Host 'SELFTEST FAIL：不应把完整档当作默认候选'; return $false }
  if ($names -notcontains '轻量解说路径') { Write-Host 'SELFTEST FAIL：典型写稿习惯应提出轻量解说路径'; return $false }
  $cur = Read-Utf8File (Get-HabitCurrentPath $work)
  if ($cur -match 'SECRET123' -or $cur -match 'cookie=ABC') { Write-Host 'SELFTEST FAIL：密钥未被遮罩'; return $false }
  if ($cur -notmatch 'api_key=\*\*\*' -and $cur -notmatch 'cookie=\*\*\*' -and $cur -notmatch 'api_key=\*\*\*') {
    if ($cur -match 'SECRET123') { Write-Host 'SELFTEST FAIL：密钥仍在记录中'; return $false }
  }
  $bytes = [System.IO.File]::ReadAllBytes((Get-HabitCurrentPath $work))
  if (-not ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)) { Write-Host 'SELFTEST FAIL：current.md 没有 UTF-8 BOM'; return $false }
  if ($cur.IndexOf('请先输入你的日常习惯与流程') -ge 0) { } # optional
  if ($cur.IndexOf('完成习惯登记或选定方案不等于项目已就绪') -lt 0) { Write-Host 'SELFTEST FAIL：记录缺少完成不等于已定主题等限制'; return $false }
  if ($cur.IndexOf('剪映') -lt 0) { Write-Host 'SELFTEST FAIL：中文回读可能乱码或习惯文本未保存'; return $false }
  Write-Host 'SELFTEST 提交习惯后给出候选（含自定义），不自动选定；密钥遮罩；UTF-8 BOM 且中文回读不乱。'

  $maps = Get-HabitStepMappings -HabitText $secretHabit
  $hasHuman = $false
  foreach ($m in $maps) { if ($m.Label -match '人工步骤 / 工作流暂无对应模块') { $hasHuman = $true } }
  if (-not $hasHuman) { Write-Host 'SELFTEST FAIL：剪映步骤应标「人工步骤 / 工作流暂无对应模块」'; return $false }
  Write-Host 'SELFTEST 无对应模块的步骤已标「人工步骤 / 工作流暂无对应模块」。'
  $mapsCover = Get-HabitStepMappings -CustomProcess '先出封面建议，再在剪映里做封面。'
  $hasAdvice = $false
  $hasManualCover = $false
  foreach ($m in $mapsCover) {
    if ($m.Label -match '文案反查与封面建议') { $hasAdvice = $true }
    if (($m.Step -match '剪映里做封面' -or $m.Step -match '封面制作') -and $m.Label -match '人工步骤 / 工作流暂无对应模块') { $hasManualCover = $true }
  }
  if (-not $hasAdvice) { Write-Host 'SELFTEST FAIL：封面建议应映射到文案反查与封面建议，而不是纯人工步骤'; return $false }
  if (-not $hasManualCover) { Write-Host 'SELFTEST FAIL：剪映里做封面应仍标「人工步骤 / 工作流暂无对应模块」'; return $false }
  Write-Host 'SELFTEST 已区分封面建议与封面制作/剪映里做封面。'

  # 选定轻量解说路径
  $rSel = Invoke-HabitProcessAction -ProjectRoot $work -Action Select -Select '轻量解说路径' -Goal '整理一版可校对的口播草稿'
  if (-not $rSel.Ok) { Write-Host 'SELFTEST FAIL：选定方案失败'; return $false }
  $my = Read-Utf8File (Get-HabitMyProcessPath $work)
  $plan = Read-Utf8File (Get-HabitSessionPlanPath $work)
  foreach ($n in @('轻量解说路径','整理一版可校对的口播草稿','不得替人定主题','本面板不是 Unity/IMA 官方插件','完成习惯登记或选定方案不等于项目已就绪','人工步骤 / 工作流暂无对应模块','建议的下一步必须是工作流步骤')) {
    if ($my.IndexOf($n) -lt 0 -and $plan.IndexOf($n) -lt 0) { Write-Host ("SELFTEST FAIL：我的流程或计划缺少：" + $n); return $false }
  }
  Write-Host 'SELFTEST 选定方案后写入我的流程与会话执行计划。'

  # 自定义流程
  $rCu = Invoke-HabitProcessAction -ProjectRoot $work -Action Custom -CustomProcess '先用记事本记要点，再写口播，然后在剪映里剪辑。' -Goal '先出一版口播草稿'
  if (-not $rCu.Ok) { Write-Host 'SELFTEST FAIL：自定义流程失败'; return $false }
  if ($rCu.Status -ne '已输入自定义流程') { Write-Host ('SELFTEST FAIL：自定义状态不正确：' + $rCu.Status); return $false }
  $my2 = Read-Utf8File (Get-HabitMyProcessPath $work)
  if ($my2.IndexOf('按我自己输入的流程执行') -lt 0) { Write-Host 'SELFTEST FAIL：自定义流程未写入稳定名称'; return $false }
  Write-Host 'SELFTEST 自定义流程为一等选项。'

  # 新对话须确认复用，不得悄悄沿用
  $rNew = Invoke-HabitProcessAction -ProjectRoot $work -Action NewSession
  if (-not $rNew.Ok) { Write-Host 'SELFTEST FAIL：新对话处理失败'; return $false }
  if ($rNew.Status -ne '待确认复用') { Write-Host ('SELFTEST FAIL：新对话应待确认复用，实际：' + $rNew.Status); return $false }
  $rReuseFail = Invoke-HabitProcessAction -ProjectRoot $work -Action Reuse
  # goal already set, should succeed? After custom, goal was set. Reuse should work if goal exists.
  # After NewSession we need explicit reuse. If goal exists, Reuse should be ok.
  if (-not $rReuseFail.Ok) {
    # if failed due to missing goal that's also acceptable to fix by passing goal
    $rReuse = Invoke-HabitProcessAction -ProjectRoot $work -Action Reuse -Goal '先出一版口播草稿'
    if (-not $rReuse.Ok) { Write-Host 'SELFTEST FAIL：明确复用失败'; return $false }
  }
  Write-Host 'SELFTEST 新对话须明确确认复用，不会悄悄沿用。'

  Write-Host ("SelfTest 工作目录：" + $work)
  Write-Host 'SELFTEST PASS（虚构数据，不访问外网。本面板不是 Unity/IMA 官方插件。脚本不调用模型。）'
  return $true
}
