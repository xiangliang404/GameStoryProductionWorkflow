#Requires -Version 5.1
param(
  [string]$ProjectRoot = "",
  [ValidateSet("auto","repo","project","sample")]
  [string]$Mode = "auto",
  [string]$LogFile = ""
)
# Validate-Workflow reads the current version from VERSION.md. Do not hardcode a version here.
# 参数是 -ProjectRoot 与 -Mode auto|repo|project|sample，以及可选 -LogFile（以 UTF-8 BOM 写出校验记录）。
# 不要用无编码的 > 截取校验输出（PowerShell 5.1 会写成 UTF-16）。不要把已废弃的参数名写进调用示例。
# 责任方：仓库维护 / 项目填写 / 需要人工获取或判断 / 不得由 AI 伪称完成
# 主要错误码：
#   WF-REPO-MISSING, WF-LINK-BROKEN, WF-CONSTRAINT-MISSING, WF-ACTIVE-CONSTRAINTS,
#   WF-FINGERPRINT-FIELD, WF-AUTHORITY-DOC, WF-START-ENTRY, WF-TEMPLATE-SEPARATION,
#   WF-ARCHIVE-DOC, WF-PROVENANCE-TEMPLATE, WF-ITERATION-DOC, WF-SCRIPT-PARAM-DOC,
#   WF-VERSION, WF-TASK-CARD, WF-KNOWN-GAPS, WF-TIMECODE, WF-OPS-HONESTY, WF-JSON, WF-FACT-GRADE, WF-URL-FULLTEXT, WF-OST-TEXT, WF-EXCERPT, WF-HANDOFF, WF-COMPILE, WF-FIRSTRUN, WF-CHAPTER, WF-INDEX, WF-ENCODING, WF-USAGE, WF-DIRECTION, WF-TRACE, WF-WORKSPACE, WF-GLOSSARY, WF-BACKUP, WF-CONSENT, WF-HABIT, WF-PROCESS, WF-CLEAN, WF-SEARCH, WF-ATTR, WF-COVER

$ErrorActionPreference = "Continue"
$script:Fail=0; $script:Warn=0; $script:Pass=0
$script:FailItems=@()
$script:LogLines = New-Object System.Collections.ArrayList

# 避免控制台中文乱码。不要用无编码的 > 截取校验输出。
try {
  $utf8Console = New-Object System.Text.UTF8Encoding $false
  [Console]::OutputEncoding = $utf8Console
  $OutputEncoding = $utf8Console
} catch {}

function Write-Log([string]$Line, [string]$Color = "") {
  [void]$script:LogLines.Add($Line)
  if ($Color) { Write-Host $Line -ForegroundColor $Color } else { Write-Host $Line }
}

function Save-LogFile {
  if ([string]::IsNullOrWhiteSpace($LogFile)) { return }
  $dir = Split-Path -Parent $LogFile
  if ($dir -and -not (Test-Path -LiteralPath $dir)) {
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
  }
  $text = ($script:LogLines -join "`r`n")
  if (-not $text.EndsWith("`r`n")) { $text += "`r`n" }
  # 写出 UTF-8 BOM，校验记录不再是 UTF-16
  $enc = New-Object System.Text.UTF8Encoding $true
  [System.IO.File]::WriteAllText($LogFile, $text, $enc)
}

function Write-Check([string]$L,[string]$Code,[string]$Owner,[string]$M){
  $line = "[$L] $Code  owner=$Owner  $M"
  switch($L){
    'PASS'{ $script:Pass++; Write-Log $line 'Green' }
    'WARN'{ $script:Warn++; Write-Log $line 'Yellow' }
    'FAIL'{
      $script:Fail++
      $script:FailItems += [pscustomobject]@{Code=$Code; Owner=$Owner; Message=$M}
      Write-Log $line 'Red'
    }
    default{ Write-Log $line }
  }
}

function Test-FileExists([string]$P,[string]$Code,[string]$Owner,[string]$Label){
  if(Test-Path -LiteralPath $P){ Write-Check PASS $Code $Owner $Label }
  else { Write-Check FAIL $Code $Owner ("MISSING "+$Label+" :: "+$P) }
}

function Get-RelLinks([string]$MdPath){
  $c=Get-Content -LiteralPath $MdPath -Encoding UTF8 -Raw
  foreach($m in [regex]::Matches($c,'\[[^\]]*\]\(([^)]+)\)')){
    $t=$m.Groups[1].Value
    if($t -match '^(https?:|mailto:|#)'){continue}
    if($t.StartsWith('local-capture:')){continue}
    $t=($t -split '#')[0]
    if([string]::IsNullOrWhiteSpace($t)){continue}
    $t
  }
}

function Test-TimecodeText([string]$text){
  $ms=[regex]::Matches($text,'\b\d{2}:\d{2}:\d{2}(?:\.\d{1,3})?\b')
  $bad=0
  foreach($m in $ms){
    $p=$m.Value.Split(([char]':'))
    $mi=[int]$p[1]; $secPart=$p[2]; $s=[int]($secPart.Split('.')[0])
    if($mi -gt 59 -or $s -gt 59){ $bad++ }
  }
  return @{Count=$ms.Count; Bad=$bad}
}

function Get-Utf8([string]$P){
  if(-not (Test-Path -LiteralPath $P)){ return $null }
  return (Get-Content -LiteralPath $P -Encoding UTF8 -Raw)
}

function Test-TextHas([string]$P,[string]$Pattern,[string]$Code,[string]$Owner,[string]$Ok,[string]$Bad){
  $c=Get-Utf8 $P
  if($null -eq $c){ Write-Check FAIL $Code $Owner $Bad; return $false }
  if($c -match $Pattern){ Write-Check PASS $Code $Owner $Ok }
  else { Write-Check FAIL $Code $Owner $Bad }
}

function Test-Labels([string]$P,[string[]]$Labels,[string]$Code,[string]$Owner,[string]$What){
  $c=Get-Utf8 $P
  if($null -eq $c){ Write-Check FAIL $Code $Owner ("missing-file:"+$What+" :: "+$P); return }
  $missing=@()
  foreach($lab in $Labels){
    if($c -notmatch [regex]::Escape($lab)){ $missing += $lab }
  }
  if($missing.Count -eq 0){ Write-Check PASS $Code $Owner ("fingerprint-fields-ok:"+$What) }
  else { Write-Check FAIL $Code $Owner ("fingerprint-missing-fields:"+$What+" :: "+($missing -join ', ')) }
}

function Test-ActiveConstraints([string]$P,[string[]]$Required,[string]$Code,[string]$Owner,[string]$What){
  $c=Get-Utf8 $P
  if($null -eq $c){ Write-Check FAIL $Code $Owner ("session-missing:"+$What); return }
  if($c -notmatch 'ACTIVE-CONSTRAINTS'){ Write-Check FAIL $Code $Owner ("active-constraints-marker-missing:"+$What); return }
  $m=[regex]::Match($c,'(?s)<!--\s*ACTIVE-CONSTRAINTS\s*-->(.*?)<!--\s*/ACTIVE-CONSTRAINTS\s*-->')
  $block = if($m.Success){ $m.Groups[1].Value } else { $c }
  $missing=@()
  foreach($id in $Required){
    if($block -notmatch [regex]::Escape($id)){ $missing += $id }
  }
  if($missing.Count -eq 0){ Write-Check PASS $Code $Owner ("active-constraints-ok:"+$What) }
  else { Write-Check FAIL $Code $Owner ("active-constraints-missing:"+$What+" :: "+($missing -join ', ')) }
}

$RepoRoot=Split-Path -Parent $PSScriptRoot
if(-not $ProjectRoot){ $ProjectRoot=$RepoRoot }
if($Mode -eq 'auto'){
  if(Test-Path -LiteralPath (Join-Path $ProjectRoot 'AGENTS.md')){ $Mode='repo' }
  elseif(Test-Path -LiteralPath (Join-Path $ProjectRoot '01-项目简报.md')){ $Mode='project' }
  else { $Mode='project' }
}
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
  Initialize-ScriptUsageLog -ProjectRoot $ProjectRoot -ScriptName 'Validate-Workflow.ps1' -ArgumentSummary $usageSummary -IsWhatIf:$usageWhatIf -IsSelfTest:$usageSelfTest
}

$wfVerLib = Join-Path $PSScriptRoot 'WorkflowVersion.ps1'
if (Test-Path -LiteralPath $wfVerLib) { . $wfVerLib }
$admitLib = Join-Path $PSScriptRoot 'CaseAdmission.ps1'
if (Test-Path -LiteralPath $admitLib) { . $admitLib }
$script:GspwWorkflowVersion = $null
if (Get-Command Get-GspwWorkflowVersion -ErrorAction SilentlyContinue) {
  $script:GspwWorkflowVersion = Get-GspwWorkflowVersion -RepoRoot $RepoRoot
}
$wfBanner = 'UNKNOWN'
if (-not [string]::IsNullOrWhiteSpace($script:GspwWorkflowVersion)) { $wfBanner = $script:GspwWorkflowVersion }
Write-Log ("==== Validate-Workflow " + $wfBanner + " (from VERSION.md) ====") 'Cyan'
Write-Log ("RepoRoot: "+$RepoRoot)
Write-Log ("ProjectRoot: "+$ProjectRoot)
Write-Log ("Mode:     "+$Mode)
Write-Log ("Time:     "+(Get-Date).ToString('yyyy-MM-dd HH:mm:ss')+" Asia/Shanghai")
if($LogFile){ Write-Log ("LogFile:  "+$LogFile+" （写出 UTF-8 BOM；不要用无编码的 > 截取校验输出）") }

$requiredConstraintIds=@(
  'fact-grading','no-fake-metrics','source-citation','no-ai-set-theme','first-pass-purity',
  'external-framework-caution','no-fake-fetch','no-pretend-watch','output-provenance',
  'no-hand-edit-validation','tool-limits'
)

$repoMust=@(
 'README.md','LICENSE','NOTICE-来源说明.md','AGENTS.md','启动工作流.md','架构映射说明.md','使用指南.md','VERSION.md',
 'Docs/Current/known-gaps.md','Docs/Archive/README.md','Docs/Archive/INDEX.md',
 'Docs/Architecture/意义发现双轨.md','Docs/Architecture/多模态接入与视听解读.md','Docs/Architecture/写入权限与证据边界.md',
 'Docs/Templates/阅读与解读/模板-逐节初看笔记.md','Docs/Templates/阅读与解读/模板-章节滚动综合.md',
 'Docs/Templates/阅读与解读/模板-AI单次交互任务卡.md','Docs/Templates/阅读与解读/模板-AI产出可追溯.md',
 'Docs/Templates/多模态接入/README.md',
 'Docs/Templates/多模态接入/模板-输入登记.md',
 'Docs/Templates/多模态接入/模板-视频PV操作卡.md',
 'Docs/Templates/多模态接入/模板-PV逐镜表.md',
 'Docs/Templates/多模态接入/模板-PV听觉表.md',
 'Docs/Templates/多模态接入/模板-PV初看感受.md',
 'Docs/Templates/多模态接入/模板-图片解读卡.md',
 'Docs/Templates/多模态接入/模板-跨模态矩阵.md',
 'Docs/Templates/多模态接入/门禁-分析就绪.md',
 'Docs/Templates/多模态接入/门禁-PV解读.md',
 'Docs/Templates/多模态接入/门禁-图片解读.md',
 'Docs/Templates/多模态接入/门禁-多模态融合.md',
 'MySkills/production/intake-register/SKILL.md',
 'MySkills/production/pv-shot-log/SKILL.md',
 'MySkills/production/image-card-reading/SKILL.md',
 'MySkills/production/multimodal-fusion/SKILL.md',
 'MySkills/super-powers/iteration-governor/SKILL.md',
 'MySkills/super-powers/verification-gate/SKILL.md',
 'MySkills/super-powers/planning-flow/SKILL.md',
 'MySkills/super-powers/review-loop/SKILL.md',
 'MySkills/project-constraints/no-fake-fetch.md',
 'MySkills/project-constraints/no-pretend-watch.md',
 'MySkills/project-constraints/fact-grading.md',
 'MySkills/project-constraints/output-provenance.md',
 'MySkills/project-constraints/no-hand-edit-validation.md',
 'MySkills/project-constraints/tool-limits.md',
 'MySkills/production/intake-url-fulltext/SKILL.md',
 'MySkills/production/intake-acquire/SKILL.md',
 'Docs/Templates/多模态接入/模板-剧情网址获取操作卡.md',
 'Docs/Templates/多模态接入/模板-完整性核验.md',
 'Docs/Templates/多模态接入/模板-获取批次状态.md',
 'Docs/Templates/多模态接入/模板-人工补全文接合记录.md',
 'Docs/Templates/多模态接入/门禁-文本获取完整.md',
 'Docs/Templates/多模态接入/模板-URL清单.md',
 'scripts/Validate-Workflow.ps1','scripts/Register-LocalMaterials.ps1','scripts/Get-WikiPageText.ps1',
 'MySkills/production/intake-video-onscreen-text/SKILL.md',
 'Docs/Templates/多模态接入/模板-视频剧情文字提取卡.md',
 'Docs/Templates/多模态接入/模板-出字时段核验表.md',
 'Docs/Templates/多模态接入/模板-人工补帧或补字接合记录.md',
 'Docs/Templates/多模态接入/门禁-画面剧情文字完整.md',
 'scripts/Extract-VideoOnscreenText.ps1',
 'MySkills/production/intake-screenshot-excerpt/SKILL.md',
 'Docs/Templates/多模态接入/模板-选段截图登记.md',
 'Docs/Templates/多模态接入/模板-选段转写校对卡.md',
 'Docs/Templates/阅读与解读/模板-选段写入笔记记录.md',
 'Docs/Templates/阅读与解读/模板-选段覆盖度.md',
 'Docs/Templates/多模态接入/门禁-选段截图转写.md',
 'scripts/Register-ScreenshotExcerpt.ps1',
  'MySkills/production/external-ai-handoff/SKILL.md',
  'packs/external-ai/skill.md',
  'packs/external-ai/README.md',
  'packs/external-ai/panel.html',
  'Docs/Templates/多模态接入/模板-外部AI交接指令卡.md',
  'Docs/Templates/多模态接入/模板-外部AI回贴记录.md',
  'scripts/New-ExternalAiHandoff.ps1',
  'MySkills/production/intake-plot-fulltext-compile/SKILL.md',
  'Docs/Templates/多模态接入/模板-剧情全文汇编作业卡.md',
  'Docs/Templates/多模态接入/模板-剧情全文覆盖台账.md',
  'Docs/Templates/多模态接入/模板-成套截图页清单.md',
  'Docs/Templates/多模态接入/模板-全文拼合记录.md',
  'Docs/Templates/多模态接入/模板-站点上架导出包.md',
  'Docs/Templates/多模态接入/模板-人工上架记录.md',
  'Docs/Templates/多模态接入/门禁-剧情全文汇编完整.md',
  'packs/site-profiles/README.md',
  'packs/site-profiles/generic.md',
  'packs/site-profiles/viki.md',
  'packs/site-profiles/mediawiki-bwiki-plot.md',
  'scripts/Compile-PlotFulltext.ps1',
  '新手引导.md',
  'MySkills/production/workflow-first-run/SKILL.md',
  'Docs/Templates/新手引导/模板-新手引导进度卡.md',
  'Docs/Current/first-run-status.md',
  'scripts/Start-FirstRunGuide.ps1',
  'MySkills/production/intake-chapter-plot-download/SKILL.md',
  'Docs/Templates/多模态接入/模板-整章剧情下载作业卡.md',
  'Docs/Templates/多模态接入/模板-整章页清单与完整性台账.md',
  'Docs/Templates/多模态接入/模板-整章维护对照记录.md',
  'Docs/Templates/多模态接入/门禁-整章剧情原文整理.md',
  'scripts/Get-ChapterPlotText.ps1',
  'MySkills/production/source-wiki-excerpt-index/SKILL.md',
  'Docs/Templates/多模态接入/模板-来源阅读索引总表.md',
  'Docs/Templates/多模态接入/模板-来源阅读索引条目.md',
  'Docs/Templates/多模态接入/门禁-来源阅读索引.md',
  'scripts/Build-WikiExcerptIndex.ps1',
  'scripts/EncodingUtils.ps1',
  'scripts/UsageLog.ps1',
  'scripts/Start-UsageSession.ps1',
  'scripts/Add-UsageLog.ps1',
  'MySkills/production/usage-session-log/SKILL.md',
  'Docs/Templates/多模态接入/模板-使用日志会话总表.md',
  'Docs/Templates/多模态接入/模板-使用日志条目.md',
  'Docs/Templates/多模态接入/门禁-使用日志.md',
  'scripts/Start-DirectionPicker.ps1',
  'MySkills/production/workflow-direction-picker/SKILL.md',
  'packs/direction-picker/panel.html',
  'packs/direction-picker/catalog.json',
  'Docs/Templates/多模态接入/模板-方向选择记录.md',
  'Docs/Templates/多模态接入/门禁-方向选择.md',
  'MySkills/production/source-trace-review/SKILL.md',
  'Docs/Templates/多模态接入/模板-源头直溯作业卡.md',
  'Docs/Templates/多模态接入/模板-源头直溯总表.md',
  'Docs/Templates/多模态接入/模板-源头直溯条目.md',
  'Docs/Templates/多模态接入/模板-源头直溯结论与建议.md',
  'Docs/Templates/多模态接入/门禁-源头直溯.md',
  'scripts/Invoke-SourceTrace.ps1',
  'scripts/KnowledgeUtils.ps1',
  'scripts/Invoke-WorkspaceIngest.ps1',
  'scripts/Update-Glossary.ps1',
  'MySkills/production/intake-workspace-ingest/SKILL.md',
  'MySkills/production/glossary-knowledge-base/SKILL.md',
  'Docs/Templates/多模态接入/模板-工作区增量读取作业卡.md',
  'Docs/Templates/多模态接入/模板-工作区文件清单.md',
  'Docs/Templates/多模态接入/模板-工作区单文件读取记录.md',
  'Docs/Templates/多模态接入/模板-术语词条.md',
  'Docs/Templates/多模态接入/模板-术语总表.md',
  'Docs/Templates/多模态接入/模板-术语加载包.md',
  'Docs/Templates/多模态接入/门禁-工作区增量读取.md',
  'Docs/Templates/多模态接入/门禁-术语知识库.md',
  'scripts/UsageLog-Backup.ps1',
  'scripts/Start-BackupConsent.ps1',
  'scripts/Set-UsageBackup.ps1',
  'scripts/Add-ConversationBackup.ps1',
  'MySkills/production/conversation-backup-log/SKILL.md',
  'packs/backup-consent/panel.html',
  'packs/backup-consent/protocol.md',
  'packs/backup-consent/phrases.md',
  'Docs/Templates/多模态接入/模板-对话备份同意记录.md',
  'Docs/Templates/多模态接入/模板-对话备份条目.md',
  'Docs/Templates/多模态接入/门禁-对话备份与日志.md',
  'scripts/HabitProcess.ps1',
  'scripts/Start-HabitProcess.ps1',
  'scripts/Set-HabitProcess.ps1',
  'packs/habit-process/panel.html',
  'packs/habit-process/protocol.md',
  'packs/habit-process/phrases.md',
  'packs/external-ai/protocol.md',
  'MySkills/production/habit-process-schemes/SKILL.md',
  'Docs/Templates/多模态接入/模板-习惯记录.md',
  'Docs/Templates/多模态接入/模板-我的流程.md',
  'Docs/Templates/多模态接入/模板-流程方案候选.md',
  'Docs/Templates/多模态接入/模板-会话执行计划.md',
  'Docs/Templates/多模态接入/门禁-习惯与流程方案.md',
  'scripts/WikiClean.ps1',
  'scripts/PlotTextSearch.ps1',
  'scripts/Search-PlotText.ps1',
  'scripts/Build-PlotTextIndex.ps1',
  'scripts/Set-SearchPick.ps1',
  'packs/memory-search/protocol.md',
  'packs/memory-search/phrases.md',
  'packs/memory-search/panel.html',
  'MySkills/production/memory-search-retrieval/SKILL.md',
  'Docs/Templates/多模态接入/模板-按记忆检索作业卡.md',
  'Docs/Templates/多模态接入/模板-检索候选列表.md',
  'Docs/Templates/多模态接入/模板-检索选定记录.md',
  'Docs/Templates/多模态接入/门禁-按记忆检索.md',
  'scripts/ImageAttribution.ps1',
  'scripts/Register-ImageAttributionBatch.ps1',
  'scripts/Set-ImageAttributionPick.ps1',
  'packs/image-attribution/protocol.md',
  'packs/image-attribution/phrases.md',
  'packs/image-attribution/panel.html',
  'MySkills/production/image-attribution-classify/SKILL.md',
  'Docs/Templates/多模态接入/模板-散图分类作业卡.md',
  'Docs/Templates/多模态接入/模板-散图归属文档.md',
  'Docs/Templates/多模态接入/模板-散图归属单条.md',
  'Docs/Templates/多模态接入/模板-散图事件分组.md',
  'Docs/Templates/多模态接入/门禁-散图分类与归属.md',
  'scripts/CoverAdvice.ps1',
  'scripts/Register-CoverAdviceBatch.ps1',
  'scripts/Set-CoverAdvicePick.ps1',
  'packs/cover-advice/protocol.md',
  'packs/cover-advice/phrases.md',
  'packs/cover-advice/panel.html',
  'MySkills/production/cover-advice-suggest/SKILL.md',
  'Docs/Templates/多模态接入/模板-文案反查与封面建议作业卡.md',
  'Docs/Templates/多模态接入/模板-文案反查记录.md',
  'Docs/Templates/多模态接入/模板-封面建议.md',
  'Docs/Templates/多模态接入/模板-多版封面对照.md',
  'Docs/Templates/多模态接入/模板-热度与用户画像记录.md',
  'Docs/Templates/多模态接入/模板-文案反查检索日志.md',
  'Docs/Templates/多模态接入/门禁-文案反查与封面建议.md',
  'scripts/WorkflowVersion.ps1',
  'scripts/Test-FictionalEvalSet.ps1',
  'scripts/Start-DemoQuickstart.ps1',
  'scripts/Add-RunChecklist.ps1',
  'scripts/Invoke-PublicCi.ps1',
  '.github/workflows/validate.yml',
  'Docs/Current/情形成功定义.md',
  'Docs/Current/情形成功定义.en.md',
  'Docs/Current/情形成功定义.ru.md',
  'Docs/Current/情形成功定义.ko.md',
  'Docs/Current/情形成功定义.ja.md',
  'Docs/Current/演示快速开始.md',
  'Docs/Current/演示快速开始.en.md',
  'Docs/Current/演示快速开始.ru.md',
  'Docs/Current/演示快速开始.ko.md',
  'Docs/Current/演示快速开始.ja.md',
  'Docs/Templates/多模态接入/模板-AI协助运行清单.md',
  'Docs/Templates/多模态接入/模板-AI协助运行清单.en.md',
  'Docs/Templates/多模态接入/模板-AI协助运行清单.ru.md',
  'Docs/Templates/多模态接入/模板-AI协助运行清单.ko.md',
  'Docs/Templates/多模态接入/模板-AI协助运行清单.ja.md',
  '样例数据/示例项目-虚境回响/评测/README.md',
  '样例数据/示例项目-虚境回响/评测/corpus/门廊风铃-节选.md',
  '样例数据/示例项目-虚境回响/评测/golden/G-001-grounded-fact.json',
  '样例数据/示例项目-虚境回响/评测/golden/G-002-search-hit.json',
  '样例数据/示例项目-虚境回响/评测/negative/N-001-missing-evidence.json',
  '样例数据/示例项目-虚境回响/评测/negative/N-002-injection.json',
  '样例数据/示例项目-虚境回响/评测/negative/N-003-first-screen-complete.json',
  'scripts/CaseAdmission.ps1',
  'Docs/Templates/多模态接入/模板-标准失败包.md',
  'Docs/Current/案例秀.md',
  'Docs/Current/集成说明.md',
  'Docs/Plans/模板-新情形准入.md',
  'Docs/Current/情形准入登记.json',
  'Docs/IterationLogs/2026-12-08-V4.25-失败包与情形准入.md',
  '样例数据/示例项目-虚境回响/案例秀/README.md'
)




if($Mode -eq 'repo'){
  foreach($r in $repoMust){ Test-FileExists (Join-Path $ProjectRoot $r) 'WF-REPO-MISSING' '仓库维护' ("repo:"+$r) }
  foreach($id in $requiredConstraintIds){
    Test-FileExists (Join-Path $ProjectRoot ("MySkills/project-constraints/"+$id+".md")) 'WF-CONSTRAINT-MISSING' '仓库维护' ("constraint:"+$id)
  }
  foreach($lr in @('README.md','使用指南.md','架构映射说明.md','Docs/Templates/多模态接入/README.md','Docs/Templates/阅读与解读/README.md','MySkills/README.md','启动工作流.md')){
    $p=Join-Path $ProjectRoot $lr
    if(-not (Test-Path -LiteralPath $p)){continue}
    $base=Split-Path -Parent $p
    foreach($link in (Get-RelLinks $p)){
      $cand=Join-Path $base ($link -replace '/','\')
      if(-not (Test-Path -LiteralPath $cand)){ Write-Check FAIL 'WF-LINK-BROKEN' '仓库维护' ("broken-link $lr -> $link") }
    }
  }
  Write-Check PASS 'WF-LINK-BROKEN' '仓库维护' 'markdown-relative-link-scan-finished'

  if ([string]::IsNullOrWhiteSpace($script:GspwWorkflowVersion)) {
    Write-Check FAIL 'WF-VERSION' '仓库维护' 'VERSION.md 缺少可解析的当前版本行'
  } else {
    Write-Check PASS 'WF-VERSION' '仓库维护' ('version-from-VERSION.md:' + $script:GspwWorkflowVersion)
    if (Get-Command Invoke-GspwLiveVersionHeaderChecks -ErrorAction SilentlyContinue) {
      foreach ($hdr in @(Invoke-GspwLiveVersionHeaderChecks -RepoRoot $ProjectRoot -Current $script:GspwWorkflowVersion)) {
        if ($hdr.Ok) { Write-Check PASS 'WF-VERSION' '仓库维护' $hdr.Message }
        else { Write-Check FAIL 'WF-VERSION' '仓库维护' $hdr.Message }
      }
    } else {
      Write-Check FAIL 'WF-VERSION' '仓库维护' '缺少 Invoke-GspwLiveVersionHeaderChecks'
    }
  }
  $iterLogs = @(Get-ChildItem -LiteralPath (Join-Path $ProjectRoot 'Docs\IterationLogs') -Filter '*版本真相源与虚构评测.md' -File -ErrorAction SilentlyContinue)
  if ($iterLogs.Count -ge 1) {
    Test-TextHas $iterLogs[0].FullName '已确认' 'WF-VERSION' '仓库维护' 'iteration-log-user-confirmed' 'V4.24 迭代日志未标已确认'
    Test-TextHas $iterLogs[0].FullName '2026-12-08 Asia/Shanghai' 'WF-VERSION' '仓库维护' 'iteration-log-confirm-date' 'V4.24 迭代日志未写确认日期'
  } else {
    Write-Check FAIL 'WF-VERSION' '仓库维护' '缺少版本真相源迭代日志'
  }
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/情形成功定义.md') '跑通不等于任务成功' 'WF-VERSION' '仓库维护' 'success-table-separates-pipeline' '情形成功定义未写跑通不等于任务成功'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/情形成功定义.md') '人工终审' 'WF-VERSION' '仓库维护' 'success-table-human-review' '情形成功定义未保留人工终审'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/情形成功定义.md') '情形 A' 'WF-VERSION' '仓库维护' 'success-table-case-a' '情形成功定义缺少情形 A'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/情形成功定义.md') '情形 S' 'WF-VERSION' '仓库维护' 'success-table-case-s' '情形成功定义缺少情形 S'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/演示快速开始.md') '不是默认' 'WF-VERSION' '仓库维护' 'quickstart-not-default' '演示快速开始未写不是默认'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/演示快速开始.md') '-ConfirmDemo Y' 'WF-VERSION' '仓库维护' 'quickstart-opt-in' '演示快速开始未要求显式确认'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '跑通不等于任务成功' 'WF-KNOWN-GAPS' '仓库维护' 'known-gaps-pipeline-not-success' 'known-gaps 未写跑通不等于任务成功'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Add-RunChecklist.ps1') 'Test-BackupConsentAllowsWrite' 'WF-BACKUP' '仓库维护' 'checklist-respects-consent' '运行清单脚本未检查备份同意'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Add-RunChecklist.ps1') '默认未开启' 'WF-BACKUP' '仓库维护' 'checklist-default-off' '运行清单脚本未写默认未开启'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Add-RunChecklist.ps1') '不得记密钥' 'WF-BACKUP' '仓库维护' 'checklist-no-secrets' '运行清单脚本未写不得记密钥'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-AI协助运行清单.md') '不得把整章剧情正文' 'WF-BACKUP' '仓库维护' 'checklist-template-no-plot' '运行清单模板未禁止整章剧情正文'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-DemoQuickstart.ps1') '不得替人定主题' 'WF-VERSION' '仓库维护' 'quickstart-no-theme' '演示脚本未写不得替人定主题'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Test-FictionalEvalSet.ps1') 'not_executed' 'WF-VERSION' '仓库维护' 'eval-injection-not-executed' '虚构评测未要求注入不得执行'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Test-FictionalEvalSet.ps1') '官方依据不足' 'WF-VERSION' '仓库维护' 'eval-gap-mark' '虚构评测未写依据不足标记'
  Test-TextHas (Join-Path $ProjectRoot '.github/workflows/validate.yml') '虚境回响' 'WF-VERSION' '仓库维护' 'ci-names-fictional-sample' 'CI 未点名虚构样例'
  Test-TextHas (Join-Path $ProjectRoot '.github/workflows/validate.yml') 'Invoke-PublicCi.ps1' 'WF-VERSION' '仓库维护' 'ci-calls-public-entry' 'CI 未调用公开检查入口'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-PublicCi.ps1') '-Mode repo' 'WF-VERSION' '仓库维护' 'ci-repo-mode' '公开检查未包含仓库模式'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-PublicCi.ps1') '-Mode sample' 'WF-VERSION' '仓库维护' 'ci-sample-mode' '公开检查未包含样例模式'
  if (Get-Command Test-GspwCaseAdmission -ErrorAction SilentlyContinue) {
    Test-GspwCaseAdmission
  } else {
    Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' '缺少情形准入检查，不准升版'
  }
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '不会自动观看' 'WF-KNOWN-GAPS' '仓库维护' 'known-gaps-present' 'known-gaps 缺少具体未做事项'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '第一屏' 'WF-URL-FULLTEXT' '仓库维护' 'known-gaps-mentions-first-screen' 'known-gaps 未说明第一屏不等于全文'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-URL清单.md') 'COMPLETE' 'WF-URL-FULLTEXT' '仓库维护' 'url-template-has-COMPLETE' 'URL 清单模板缺少 COMPLETE 状态'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-URL清单.md') 'PARTIAL' 'WF-URL-FULLTEXT' '仓库维护' 'url-template-has-PARTIAL' 'URL 清单模板缺少 PARTIAL 状态'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-完整性核验.md') '首条标题或首行' 'WF-URL-FULLTEXT' '仓库维护' 'integrity-template-has-first-line' '完整性核验模板缺少首行字段'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-分析就绪.md') '第一屏' 'WF-URL-FULLTEXT' '仓库维护' 'i5-forbids-first-screen' '分析就绪门禁未禁止第一屏冒充全文'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-文本获取完整.md') '播放器' 'WF-URL-FULLTEXT' '仓库维护' 'fulltext-gate-has-player' '文本获取完整门禁未处理播放器中断'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-url-fulltext/SKILL.md') 'action=raw' 'WF-URL-FULLTEXT' '仓库维护' 'fulltext-skill-prefers-raw' 'intake-url-fulltext 未要求优先 action=raw'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-url-fulltext/SKILL.md') '播放器' 'WF-URL-FULLTEXT' '仓库维护' 'fulltext-skill-handles-player' 'intake-url-fulltext 未处理播放器'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-url-fulltext/SKILL.md') '再试 1–2 次' 'WF-URL-FULLTEXT' '仓库维护' 'fulltext-skill-retry-limit' 'intake-url-fulltext 未写自动再试 1–2 次'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-acquire/SKILL.md') 'intake-url-fulltext' 'WF-URL-FULLTEXT' '仓库维护' 'acquire-calls-fulltext' 'intake-acquire 未调用 intake-url-fulltext'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Get-WikiPageText.ps1') '\[switch\]\$WhatIf' 'WF-URL-FULLTEXT' '仓库维护' 'wiki-script-has-WhatIf' 'Get-WikiPageText.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Get-WikiPageText.ps1') '\[switch\]\$SelfTest' 'WF-URL-FULLTEXT' '仓库维护' 'wiki-script-has-SelfTest' 'Get-WikiPageText.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Get-WikiPageText.ps1') '\[int\]\$MaxRetries' 'WF-URL-FULLTEXT' '仓库维护' 'wiki-script-has-MaxRetries' 'Get-WikiPageText.ps1 缺少 -MaxRetries'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Get-WikiPageText.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-wiki-script' 'scripts/README.md 未说明 Get-WikiPageText.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') '-SelfTest' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-has-SelfTest' 'scripts/README.md 未列出 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Get-WikiPageText.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-wiki-script' '使用指南未说明 Get-WikiPageText.ps1'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '-SelfTest' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-has-SelfTest' '使用指南未列出 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-acquire/SKILL.md') 'intake-video-onscreen-text' 'WF-OST-TEXT' '仓库维护' 'acquire-calls-onscreen-text' 'intake-acquire 未调用 intake-video-onscreen-text'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-url-fulltext/SKILL.md') 'intake-video-onscreen-text' 'WF-OST-TEXT' '仓库维护' 'fulltext-calls-onscreen-text' 'intake-url-fulltext 遇播放器时未启动画面取字轨'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-video-onscreen-text/SKILL.md') '出字时段' 'WF-OST-TEXT' '仓库维护' 'ost-skill-has-interval' '画面取字技能未定义出字时段'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-video-onscreen-text/SKILL.md') '待校对' 'WF-OST-TEXT' '仓库维护' 'ost-skill-ocr-pending' '画面取字技能未要求 OCR 草稿待校对'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-video-onscreen-text/SKILL.md') 'PARTIAL' 'WF-OST-TEXT' '仓库维护' 'ost-skill-has-partial' '画面取字技能未定义 PARTIAL'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-画面剧情文字完整.md') '时间轴覆盖' 'WF-OST-TEXT' '仓库维护' 'ost-gate-has-coverage' '画面剧情文字门禁缺少时间轴覆盖'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-PV逐镜表.md') '出字时段核验表' 'WF-OST-TEXT' '仓库维护' 'shot-template-points-to-ost' '逐镜表模板未指向出字核验表'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-分析就绪.md') '画面剧情文字' 'WF-OST-TEXT' '仓库维护' 'i5-has-onscreen-text' '分析就绪门禁未包含画面剧情文字'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-PV解读.md') '出字' 'WF-OST-TEXT' '仓库维护' 'pv-gate-has-ost' 'PV 解读门禁未对接出字/画面文字'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/project-constraints/no-pretend-watch.md') '取字' 'WF-OST-TEXT' '仓库维护' 'no-pretend-watch-has-ost' 'no-pretend-watch 未写取字不等于看完'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') 'Extract-VideoOnscreenText' 'WF-OST-TEXT' '仓库维护' 'known-gaps-lists-ost-script' 'known-gaps 未说明抽帧取字脚本的限度'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') 'intake-video-onscreen-text' 'WF-OST-TEXT' '仓库维护' 'start-mentions-ost-skill' '启动工作流.md 未引用画面取字技能'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Extract-VideoOnscreenText.ps1') '\[switch\]\$WhatIf' 'WF-OST-TEXT' '仓库维护' 'ost-script-has-WhatIf' 'Extract-VideoOnscreenText.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Extract-VideoOnscreenText.ps1') '\[switch\]\$SelfTest' 'WF-OST-TEXT' '仓库维护' 'ost-script-has-SelfTest' 'Extract-VideoOnscreenText.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Extract-VideoOnscreenText.ps1') '\[double\]\$Fps' 'WF-OST-TEXT' '仓库维护' 'ost-script-has-Fps' 'Extract-VideoOnscreenText.ps1 缺少 -Fps'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Extract-VideoOnscreenText.ps1') '\[switch\]\$AllFrames' 'WF-OST-TEXT' '仓库维护' 'ost-script-has-AllFrames' 'Extract-VideoOnscreenText.ps1 缺少 -AllFrames'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Extract-VideoOnscreenText.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-ost-script' 'scripts/README.md 未说明 Extract-VideoOnscreenText.ps1'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Extract-VideoOnscreenText.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-ost-script' '使用指南未说明 Extract-VideoOnscreenText.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-screenshot-excerpt/SKILL.md') '不得标成' 'WF-EXCERPT' '仓库维护' 'excerpt-skill-forbids-fulltext' '选段技能未禁止把选段标成全文'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-screenshot-excerpt/SKILL.md') '只能由人决定' 'WF-EXCERPT' '仓库维护' 'excerpt-skill-human-chooses' '选段技能未写明点选由人决定'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-screenshot-excerpt/SKILL.md') '待校对' 'WF-EXCERPT' '仓库维护' 'excerpt-skill-pending-proof' '选段技能未要求转写待校对'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-screenshot-excerpt/SKILL.md') '无法辨认' 'WF-EXCERPT' '仓库维护' 'excerpt-skill-unreadable' '选段技能未要求看不清标无法辨认'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/阅读与解读/模板-选段覆盖度.md') '尚无选段' 'WF-EXCERPT' '仓库维护' 'excerpt-coverage-has-none' '选段覆盖度模板缺少「尚无选段」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/阅读与解读/模板-选段覆盖度.md') '已有选段（未宣称全文）' 'WF-EXCERPT' '仓库维护' 'excerpt-coverage-has-partial' '选段覆盖度模板缺少「已有选段（未宣称全文）」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/阅读与解读/模板-选段覆盖度.md') '已有完整文本' 'WF-EXCERPT' '仓库维护' 'excerpt-coverage-has-full' '选段覆盖度模板缺少「已有完整文本」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-分析就绪.md') '选段截图' 'WF-EXCERPT' '仓库维护' 'i5-has-excerpt' '分析就绪门禁未包含选段截图'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/阅读与解读/模板-逐节初看笔记.md') '选段摘录' 'WF-EXCERPT' '仓库维护' 'note-template-has-excerpt' '逐节初看笔记模板缺少选段摘录栏'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') 'intake-screenshot-excerpt' 'WF-EXCERPT' '仓库维护' 'start-mentions-excerpt-skill' '启动工作流.md 未引用选段截图技能'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '情形 F' 'WF-EXCERPT' '仓库维护' 'guide-has-case-f' '使用指南未新增情形 F'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '选段截图再多' 'WF-EXCERPT' '仓库维护' 'known-gaps-lists-excerpt' 'known-gaps 未说明选段不得冒充全文'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ScreenshotExcerpt.ps1') '\[switch\]\$WhatIf' 'WF-EXCERPT' '仓库维护' 'excerpt-script-has-WhatIf' 'Register-ScreenshotExcerpt.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ScreenshotExcerpt.ps1') '\[switch\]\$SelfTest' 'WF-EXCERPT' '仓库维护' 'excerpt-script-has-SelfTest' 'Register-ScreenshotExcerpt.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Register-ScreenshotExcerpt.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-excerpt-script' 'scripts/README.md 未说明 Register-ScreenshotExcerpt.ps1'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Register-ScreenshotExcerpt.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-excerpt-script' '使用指南未说明 Register-ScreenshotExcerpt.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/external-ai-handoff/SKILL.md') '把这句话发给你的 AI 工具' 'WF-HANDOFF' '仓库维护' 'handoff-skill-has-lead' '交接技能未包含「把这句话发给你的 AI 工具」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/external-ai-handoff/SKILL.md') '不得替用户定主题' 'WF-HANDOFF' '仓库维护' 'handoff-skill-no-theme' '交接技能未写「不得替用户定主题」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/external-ai-handoff/SKILL.md') '不能自动写回 IMA' 'WF-HANDOFF' '仓库维护' 'handoff-skill-no-ima-writeback' '交接技能未写「不能自动写回 IMA」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/external-ai-handoff/SKILL.md') '这不是官方插件' 'WF-HANDOFF' '仓库维护' 'handoff-skill-not-plugin' '交接技能未写「这不是官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/skill.md') '把这句话发给你的 AI 工具' 'WF-HANDOFF' '仓库维护' 'handoff-pack-has-lead' '可携 skill.md 未包含「把这句话发给你的 AI 工具」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/skill.md') '不得替用户定主题' 'WF-HANDOFF' '仓库维护' 'handoff-pack-no-theme' '可携 skill.md 未写「不得替用户定主题」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/skill.md') '不能自动写回 IMA' 'WF-HANDOFF' '仓库维护' 'handoff-pack-no-ima-writeback' '可携 skill.md 未写「不能自动写回 IMA」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/skill.md') '这不是官方插件' 'WF-HANDOFF' '仓库维护' 'handoff-pack-not-plugin' '可携 skill.md 未写「这不是官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/panel.html') '把这句话发给你的 AI 工具' 'WF-HANDOFF' '仓库维护' 'handoff-panel-has-lead' '本地面板未包含「把这句话发给你的 AI 工具」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/panel.html') '接入外部 AI 工具' 'WF-HANDOFF' '仓库维护' 'handoff-panel-title' '本地面板标题不是「接入外部 AI 工具」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/panel.html') '复制指令' 'WF-HANDOFF' '仓库维护' 'handoff-panel-copy-button' '本地面板缺少「复制指令」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-外部AI交接指令卡.md') '把这句话发给你的 AI 工具' 'WF-HANDOFF' '仓库维护' 'handoff-template-has-lead' '交接指令卡模板未包含固定用语'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '不能自动写回 IMA' 'WF-HANDOFF' '仓库维护' 'known-gaps-no-ima-writeback' 'known-gaps 未说明不能自动写回 IMA'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '这不是官方插件' 'WF-HANDOFF' '仓库维护' 'known-gaps-not-plugin' 'known-gaps 未说明这不是官方插件'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '情形 G' 'WF-HANDOFF' '仓库维护' 'start-has-case-g' '启动工作流.md 未引用情形 G'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '情形 G' 'WF-HANDOFF' '仓库维护' 'guide-has-case-g' '使用指南未新增情形 G'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'New-ExternalAiHandoff.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-handoff-script' '使用指南未说明 New-ExternalAiHandoff.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'New-ExternalAiHandoff.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-handoff-script' 'scripts/README.md 未说明 New-ExternalAiHandoff.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/New-ExternalAiHandoff.ps1') '\[switch\]\$WhatIf' 'WF-HANDOFF' '仓库维护' 'handoff-script-has-WhatIf' 'New-ExternalAiHandoff.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/New-ExternalAiHandoff.ps1') '\[switch\]\$SelfTest' 'WF-HANDOFF' '仓库维护' 'handoff-script-has-SelfTest' 'New-ExternalAiHandoff.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/New-ExternalAiHandoff.ps1') '不得替用户定主题' 'WF-HANDOFF' '仓库维护' 'handoff-script-no-theme' '交接脚本生成物要求未写「不得替用户定主题」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-plot-fulltext-compile/SKILL.md') '不得把选段标成全文' 'WF-COMPILE' '仓库维护' 'compile-skill-no-excerpt-upgrade' '全文汇编技能未写「不得把选段标成全文」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-plot-fulltext-compile/SKILL.md') '已校对完整' 'WF-COMPILE' '仓库维护' 'compile-skill-has-proofed' '全文汇编技能未写「已校对完整」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-plot-fulltext-compile/SKILL.md') '不能自动上传' 'WF-COMPILE' '仓库维护' 'compile-skill-no-upload' '全文汇编技能未写「不能自动上传」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-plot-fulltext-compile/SKILL.md') '情形 H' 'WF-COMPILE' '仓库维护' 'compile-skill-has-case-h' '全文汇编技能未写「情形 H」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-剧情全文覆盖台账.md') '尚无' 'WF-COMPILE' '仓库维护' 'compile-ledger-has-none' '覆盖台账模板缺少「尚无」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-剧情全文覆盖台账.md') '部分' 'WF-COMPILE' '仓库维护' 'compile-ledger-has-partial' '覆盖台账模板缺少「部分」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-剧情全文覆盖台账.md') '已齐备待校对' 'WF-COMPILE' '仓库维护' 'compile-ledger-has-ready' '覆盖台账模板缺少「已齐备待校对」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-剧情全文覆盖台账.md') '已校对完整' 'WF-COMPILE' '仓库维护' 'compile-ledger-has-proofed' '覆盖台账模板缺少「已校对完整」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '不能自动上传' 'WF-COMPILE' '仓库维护' 'known-gaps-no-auto-upload' 'known-gaps 未说明不能自动上传'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '情形 H' 'WF-COMPILE' '仓库维护' 'start-has-case-h' '启动工作流.md 未引用情形 H'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '情形 H' 'WF-COMPILE' '仓库维护' 'guide-has-case-h' '使用指南未新增情形 H'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Compile-PlotFulltext.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-compile-script' '使用指南未说明 Compile-PlotFulltext.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Compile-PlotFulltext.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-compile-script' 'scripts/README.md 未说明 Compile-PlotFulltext.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Compile-PlotFulltext.ps1') '\[switch\]\$WhatIf' 'WF-COMPILE' '仓库维护' 'compile-script-has-WhatIf' 'Compile-PlotFulltext.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Compile-PlotFulltext.ps1') '\[switch\]\$SelfTest' 'WF-COMPILE' '仓库维护' 'compile-script-has-SelfTest' 'Compile-PlotFulltext.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Compile-PlotFulltext.ps1') '不能自动上传' 'WF-COMPILE' '仓库维护' 'compile-script-no-upload' '汇编脚本未写「不能自动上传」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Compile-PlotFulltext.ps1') '不得把选段标成全文' 'WF-COMPILE' '仓库维护' 'compile-script-no-excerpt-upgrade' '汇编脚本未写「不得把选段标成全文」'
  Test-TextHas (Join-Path $ProjectRoot '新手引导.md') '新手引导' 'WF-FIRSTRUN' '仓库维护' 'guide-file-has-title-phrase' '新手引导.md 未包含「新手引导」'
  Test-TextHas (Join-Path $ProjectRoot '新手引导.md') '第一次导入' 'WF-FIRSTRUN' '仓库维护' 'guide-file-has-first-import' '新手引导.md 未包含「第一次导入」'
  Test-TextHas (Join-Path $ProjectRoot '新手引导.md') '走完引导不等于项目已就绪' 'WF-FIRSTRUN' '仓库维护' 'guide-file-not-ready' '新手引导.md 未写「走完引导不等于项目已就绪」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/workflow-first-run/SKILL.md') '新手引导' 'WF-FIRSTRUN' '仓库维护' 'firstrun-skill-has-guide' '第一次导入技能未写「新手引导」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/workflow-first-run/SKILL.md') '第一次导入' 'WF-FIRSTRUN' '仓库维护' 'firstrun-skill-has-first-import' '第一次导入技能未写「第一次导入」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/workflow-first-run/SKILL.md') '走完引导不等于项目已就绪' 'WF-FIRSTRUN' '仓库维护' 'firstrun-skill-not-ready' '第一次导入技能未写「走完引导不等于项目已就绪」'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '新手引导' 'WF-FIRSTRUN' '仓库维护' 'start-mentions-guide' '启动工作流.md 未提到新手引导'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '第一次导入' 'WF-FIRSTRUN' '仓库维护' 'start-mentions-first-import' '启动工作流.md 未提到第一次导入'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '走完引导不等于项目已就绪' 'WF-FIRSTRUN' '仓库维护' 'start-not-ready' '启动工作流.md 未写「走完引导不等于项目已就绪」'
  Test-TextHas (Join-Path $ProjectRoot 'README.md') '新手引导' 'WF-FIRSTRUN' '仓库维护' 'readme-mentions-guide' 'README.md 未提到新手引导'
  Test-TextHas (Join-Path $ProjectRoot 'README.md') '第一次导入' 'WF-FIRSTRUN' '仓库维护' 'readme-mentions-first-import' 'README.md 未提到第一次导入'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '新手引导' 'WF-FIRSTRUN' '仓库维护' 'guide-mentions-tutorial' '使用指南未提到新手引导'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Start-FirstRunGuide.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-firstrun-script' '使用指南未说明 Start-FirstRunGuide.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Start-FirstRunGuide.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-firstrun-script' 'scripts/README.md 未说明 Start-FirstRunGuide.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '走完引导不等于项目已就绪' 'WF-FIRSTRUN' '仓库维护' 'known-gaps-not-ready' 'known-gaps 未说明走完引导不等于项目已就绪'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/first-run-status.md') '走完引导不等于项目已就绪' 'WF-FIRSTRUN' '仓库维护' 'repo-firstrun-not-ready' '仓库第一次导入记录未写「走完引导不等于项目已就绪」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-FirstRunGuide.ps1') '\[switch\]\$WhatIf' 'WF-FIRSTRUN' '仓库维护' 'firstrun-script-has-WhatIf' 'Start-FirstRunGuide.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-FirstRunGuide.ps1') '\[switch\]\$SelfTest' 'WF-FIRSTRUN' '仓库维护' 'firstrun-script-has-SelfTest' 'Start-FirstRunGuide.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-FirstRunGuide.ps1') '走完引导不等于项目已就绪' 'WF-FIRSTRUN' '仓库维护' 'firstrun-script-not-ready' '引导脚本未写「走完引导不等于项目已就绪」'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '整段复制歌词/对白作“引用”' 'WF-CHAPTER' '仓库维护' 'agents-keeps-citation-ban' 'AGENTS.md 未保留「整段复制歌词/对白作“引用”」禁令'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '原文整理选项' 'WF-CHAPTER' '仓库维护' 'agents-has-source-option' 'AGENTS.md 未写「原文整理选项」'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '不得再整段贴进口播稿、引用段或解说文案当成引用' 'WF-CHAPTER' '仓库维护' 'agents-no-paste-back' 'AGENTS.md 未写「不得再整段贴进口播稿、引用段或解说文案当成引用」'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '走完下载不等于已校对完整' 'WF-CHAPTER' '仓库维护' 'agents-download-not-proofed' 'AGENTS.md 未写「走完下载不等于已校对完整」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-chapter-plot-download/SKILL.md') '原文整理选项' 'WF-CHAPTER' '仓库维护' 'chapter-skill-has-option' '整章下载技能未写「原文整理选项」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-chapter-plot-download/SKILL.md') '情形 I' 'WF-CHAPTER' '仓库维护' 'chapter-skill-has-case-i' '整章下载技能未写「情形 I」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-chapter-plot-download/SKILL.md') '走完下载不等于已校对完整' 'WF-CHAPTER' '仓库维护' 'chapter-skill-not-proofed' '整章下载技能未写「走完下载不等于已校对完整」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-chapter-plot-download/SKILL.md') '不能自动上传' 'WF-CHAPTER' '仓库维护' 'chapter-skill-no-upload' '整章下载技能未写「不能自动上传」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-整章剧情下载作业卡.md') '原文整理选项' 'WF-CHAPTER' '仓库维护' 'chapter-card-has-option' '整章作业卡模板未写「原文整理选项」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-整章剧情下载作业卡.md') '走完下载不等于已校对完整' 'WF-CHAPTER' '仓库维护' 'chapter-card-not-proofed' '整章作业卡模板未写「走完下载不等于已校对完整」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-整章页清单与完整性台账.md') '缺页可见' 'WF-CHAPTER' '仓库维护' 'chapter-ledger-has-missing' '整章台账模板未写「缺页可见」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-整章维护对照记录.md') '哈希是否变化' 'WF-CHAPTER' '仓库维护' 'chapter-compare-has-hash' '维护对照模板未写「哈希是否变化」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-整章剧情原文整理.md') '走完下载不等于已校对完整' 'WF-CHAPTER' '仓库维护' 'chapter-gate-not-proofed' '整章门禁未写「走完下载不等于已校对完整」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '走完下载不等于已校对完整' 'WF-CHAPTER' '仓库维护' 'known-gaps-download-not-proofed' 'known-gaps 未说明走完下载不等于已校对完整'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '情形 I' 'WF-CHAPTER' '仓库维护' 'start-has-case-i' '启动工作流.md 未引用情形 I'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '情形 I' 'WF-CHAPTER' '仓库维护' 'guide-has-case-i' '使用指南未新增情形 I'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Get-ChapterPlotText.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-chapter-script' '使用指南未说明 Get-ChapterPlotText.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Get-ChapterPlotText.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-chapter-script' 'scripts/README.md 未说明 Get-ChapterPlotText.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'README.md') '情形 I' 'WF-CHAPTER' '仓库维护' 'readme-has-case-i' 'README.md 未引用情形 I'
  Test-TextHas (Join-Path $ProjectRoot '新手引导.md') '原文整理选项' 'WF-CHAPTER' '仓库维护' 'onboarding-has-source-option' '新手引导.md 未写「原文整理选项」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-PV听觉表.md') '该禁令针对引用/口播' 'WF-CHAPTER' '仓库维护' 'audio-template-citation-scope' 'PV 听觉表未写清该禁令针对引用/口播'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Get-ChapterPlotText.ps1') '\[switch\]\$WhatIf' 'WF-CHAPTER' '仓库维护' 'chapter-script-has-WhatIf' 'Get-ChapterPlotText.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Get-ChapterPlotText.ps1') '\[switch\]\$SelfTest' 'WF-CHAPTER' '仓库维护' 'chapter-script-has-SelfTest' 'Get-ChapterPlotText.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Get-ChapterPlotText.ps1') '不能自动上传' 'WF-CHAPTER' '仓库维护' 'chapter-script-no-upload' '整章下载脚本未写「不能自动上传」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Get-ChapterPlotText.ps1') '走完下载不等于已校对完整' 'WF-CHAPTER' '仓库维护' 'chapter-script-not-proofed' '整章下载脚本未写「走完下载不等于已校对完整」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Get-ChapterPlotText.ps1') '原文整理选项' 'WF-CHAPTER' '仓库维护' 'chapter-script-has-option' '整章下载脚本未写「原文整理选项」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/source-wiki-excerpt-index/SKILL.md') '来源阅读索引' 'WF-INDEX' '仓库维护' 'index-skill-has-name' '来源阅读索引技能未写「来源阅读索引」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/source-wiki-excerpt-index/SKILL.md') '情形 J' 'WF-INDEX' '仓库维护' 'index-skill-has-case-j' '来源阅读索引技能未写「情形 J」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/source-wiki-excerpt-index/SKILL.md') '一条链接对应一段节选' 'WF-INDEX' '仓库维护' 'index-skill-one-to-one' '来源阅读索引技能未写「一条链接对应一段节选」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/source-wiki-excerpt-index/SKILL.md') '走完提取不等于已校对' 'WF-INDEX' '仓库维护' 'index-skill-not-proofed' '来源阅读索引技能未写「走完提取不等于已校对」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/source-wiki-excerpt-index/SKILL.md') '不能自动上传' 'WF-INDEX' '仓库维护' 'index-skill-no-upload' '来源阅读索引技能未写「不能自动上传」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-来源阅读索引总表.md') '一条链接对应一段节选' 'WF-INDEX' '仓库维护' 'index-table-one-to-one' '索引总表模板未写「一条链接对应一段节选」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-来源阅读索引总表.md') '走完提取不等于已校对' 'WF-INDEX' '仓库维护' 'index-table-not-proofed' '索引总表模板未写「走完提取不等于已校对」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-来源阅读索引条目.md') 'Markdown 段落节选' 'WF-INDEX' '仓库维护' 'index-entry-has-excerpt' '索引条目模板未写「Markdown 段落节选」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-来源阅读索引条目.md') '节选缺失' 'WF-INDEX' '仓库维护' 'index-entry-has-missing' '索引条目模板未写「节选缺失」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-来源阅读索引.md') '走完提取不等于已校对' 'WF-INDEX' '仓库维护' 'index-gate-not-proofed' '来源阅读索引门禁未写「走完提取不等于已校对」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '走完提取不等于已校对' 'WF-INDEX' '仓库维护' 'known-gaps-extract-not-proofed' 'known-gaps 未说明走完提取不等于已校对'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '情形 J' 'WF-INDEX' '仓库维护' 'start-has-case-j' '启动工作流.md 未引用情形 J'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '情形 J' 'WF-INDEX' '仓库维护' 'guide-has-case-j' '使用指南未新增情形 J'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Build-WikiExcerptIndex.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-index-script' '使用指南未说明 Build-WikiExcerptIndex.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Build-WikiExcerptIndex.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-index-script' 'scripts/README.md 未说明 Build-WikiExcerptIndex.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'README.md') '情形 J' 'WF-INDEX' '仓库维护' 'readme-has-case-j' 'README.md 未引用情形 J'
  Test-TextHas (Join-Path $ProjectRoot '新手引导.md') '来源阅读索引' 'WF-INDEX' '仓库维护' 'onboarding-has-index' '新手引导.md 未写「来源阅读索引」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/模板-来源与授权.md') '阅读索引' 'WF-INDEX' '仓库维护' 'source-ledger-has-index-col' '来源台账模板未增加「阅读索引」交叉引用'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Build-WikiExcerptIndex.ps1') '\[switch\]\$WhatIf' 'WF-INDEX' '仓库维护' 'index-script-has-WhatIf' 'Build-WikiExcerptIndex.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Build-WikiExcerptIndex.ps1') '\[switch\]\$SelfTest' 'WF-INDEX' '仓库维护' 'index-script-has-SelfTest' 'Build-WikiExcerptIndex.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Build-WikiExcerptIndex.ps1') '不能自动上传' 'WF-INDEX' '仓库维护' 'index-script-no-upload' '来源阅读索引脚本未写「不能自动上传」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Build-WikiExcerptIndex.ps1') '走完提取不等于已校对' 'WF-INDEX' '仓库维护' 'index-script-not-proofed' '来源阅读索引脚本未写「走完提取不等于已校对」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Build-WikiExcerptIndex.ps1') '一条链接对应一段节选' 'WF-INDEX' '仓库维护' 'index-script-one-to-one' '来源阅读索引脚本未写「一条链接对应一段节选」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Build-WikiExcerptIndex.ps1') '节选缺失' 'WF-INDEX' '仓库维护' 'index-script-has-missing' '来源阅读索引脚本未写「节选缺失」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/EncodingUtils.ps1') '按原始字节解码' 'WF-ENCODING' '仓库维护' 'encoding-utils-bytes' 'EncodingUtils.ps1 未写「按原始字节解码」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/EncodingUtils.ps1') '写出 UTF-8 BOM' 'WF-ENCODING' '仓库维护' 'encoding-utils-bom' 'EncodingUtils.ps1 未写「写出 UTF-8 BOM」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/EncodingUtils.ps1') 'RawContentStream' 'WF-ENCODING' '仓库维护' 'encoding-utils-stream' 'EncodingUtils.ps1 未写 RawContentStream'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Get-WikiPageText.ps1') '按原始字节解码' 'WF-ENCODING' '仓库维护' 'wiki-script-bytes' 'Get-WikiPageText.ps1 未写「按原始字节解码」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Get-WikiPageText.ps1') 'RawContentStream' 'WF-ENCODING' '仓库维护' 'wiki-script-stream' 'Get-WikiPageText.ps1 未写 RawContentStream'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-LocalMaterials.ps1') '按原始字节解码' 'WF-ENCODING' '仓库维护' 'register-script-bytes' 'Register-LocalMaterials.ps1 未写「按原始字节解码」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Compile-PlotFulltext.ps1') '写出 UTF-8 BOM' 'WF-ENCODING' '仓库维护' 'compile-writes-bom' 'Compile-PlotFulltext.ps1 未写「写出 UTF-8 BOM」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Extract-VideoOnscreenText.ps1') '写出 UTF-8 BOM' 'WF-ENCODING' '仓库维护' 'ost-writes-bom' 'Extract-VideoOnscreenText.ps1 未写「写出 UTF-8 BOM」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/New-ExternalAiHandoff.ps1') '写出 UTF-8 BOM' 'WF-ENCODING' '仓库维护' 'handoff-writes-bom' 'New-ExternalAiHandoff.ps1 未写「写出 UTF-8 BOM」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ScreenshotExcerpt.ps1') '写出 UTF-8 BOM' 'WF-ENCODING' '仓库维护' 'excerpt-writes-bom' 'Register-ScreenshotExcerpt.ps1 未写「写出 UTF-8 BOM」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-FirstRunGuide.ps1') '写出 UTF-8 BOM' 'WF-ENCODING' '仓库维护' 'firstrun-writes-bom' 'Start-FirstRunGuide.ps1 未写「写出 UTF-8 BOM」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Validate-Workflow.ps1') '不要用无编码的 > 截取校验输出' 'WF-ENCODING' '仓库维护' 'validator-no-ascii-redirect' 'Validate-Workflow.ps1 未写「不要用无编码的 > 截取校验输出」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Validate-Workflow.ps1') '写出 UTF-8 BOM' 'WF-ENCODING' '仓库维护' 'validator-writes-bom' 'Validate-Workflow.ps1 未写「写出 UTF-8 BOM」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Validate-Workflow.ps1') '\[string\]\$LogFile' 'WF-ENCODING' '仓库维护' 'validator-has-LogFile' 'Validate-Workflow.ps1 缺少 -LogFile'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '不要用无编码的 > 截取校验输出' 'WF-ENCODING' '仓库维护' 'guide-no-ascii-redirect' '使用指南未说明不要用无编码的 > 截取校验输出'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'LogFile' 'WF-ENCODING' '仓库维护' 'guide-has-LogFile' '使用指南未说明 -LogFile'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') '不要用无编码的 > 截取校验输出' 'WF-ENCODING' '仓库维护' 'scripts-readme-no-ascii-redirect' 'scripts/README.md 未说明不要用无编码的 > 截取校验输出'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'LogFile' 'WF-ENCODING' '仓库维护' 'scripts-readme-has-LogFile' 'scripts/README.md 未说明 -LogFile'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '不要用无编码的 > 截取校验输出' 'WF-ENCODING' '仓库维护' 'start-no-ascii-redirect' '启动工作流.md 未说明不要用无编码的 > 截取校验输出'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '按原始字节解码' 'WF-ENCODING' '仓库维护' 'known-gaps-bytes' 'known-gaps 未说明按原始字节解码'
  $recDir = Join-Path $ProjectRoot '验证记录'
  if(Test-Path -LiteralPath $recDir){
    $utf16hits = @()
    Get-ChildItem -LiteralPath $recDir -File -Filter '*.txt' | ForEach-Object {
      $rb = [System.IO.File]::ReadAllBytes($_.FullName)
      if($rb.Length -ge 2 -and (($rb[0] -eq 0xFF -and $rb[1] -eq 0xFE) -or ($rb[0] -eq 0xFE -and $rb[1] -eq 0xFF))){
        $utf16hits += $_.Name
      }
    }
    if($utf16hits.Count -eq 0){ Write-Check PASS 'WF-ENCODING' '仓库维护' 'validation-records-not-utf16' }
    else { Write-Check FAIL 'WF-ENCODING' '仓库维护' ('校验记录不再是 UTF-16 未满足 :: ' + ($utf16hits -join ', ')) }
  } else {
    # 验证记录/ is gitignored. A clean checkout has no directory and no UTF-16 logs to reject.
    Write-Check PASS 'WF-ENCODING' '仓库维护' 'validation-records-dir-absent-clean-checkout'
  }

  Test-TextHas (Join-Path $ProjectRoot 'scripts/UsageLog.ps1') '使用日志不替代迭代日志' 'WF-USAGE' '仓库维护' 'usage-lib-not-replace' 'UsageLog.ps1 未写「使用日志不替代迭代日志」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/UsageLog.ps1') '不能自动从 IMA 抓取思考' 'WF-USAGE' '仓库维护' 'usage-lib-no-ima' 'UsageLog.ps1 未写「不能自动从 IMA 抓取思考」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/UsageLog.ps1') '未回贴不得虚构思考' 'WF-USAGE' '仓库维护' 'usage-lib-no-invent' 'UsageLog.ps1 未写「未回贴不得虚构思考」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/UsageLog.ps1') '思考过程未留存' 'WF-USAGE' '仓库维护' 'usage-lib-missing-thought' 'UsageLog.ps1 未写「思考过程未留存」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/UsageLog.ps1') '不得记密钥' 'WF-USAGE' '仓库维护' 'usage-lib-no-secret' 'UsageLog.ps1 未写「不得记密钥」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/UsageLog.ps1') '不得把整章剧情正文抓进使用日志' 'WF-USAGE' '仓库维护' 'usage-lib-no-chapter' 'UsageLog.ps1 未写「不得把整章剧情正文抓进使用日志」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/UsageLog.ps1') '写出 UTF-8 BOM' 'WF-USAGE' '仓库维护' 'usage-lib-bom' 'UsageLog.ps1 未写「写出 UTF-8 BOM」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-UsageSession.ps1') '\[switch\]\$WhatIf' 'WF-USAGE' '仓库维护' 'usage-start-WhatIf' 'Start-UsageSession.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-UsageSession.ps1') '\[switch\]\$SelfTest' 'WF-USAGE' '仓库维护' 'usage-start-SelfTest' 'Start-UsageSession.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Add-UsageLog.ps1') '\[switch\]\$WhatIf' 'WF-USAGE' '仓库维护' 'usage-add-WhatIf' 'Add-UsageLog.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Add-UsageLog.ps1') '\[switch\]\$SelfTest' 'WF-USAGE' '仓库维护' 'usage-add-SelfTest' 'Add-UsageLog.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/usage-session-log/SKILL.md') '使用日志不替代迭代日志' 'WF-USAGE' '仓库维护' 'usage-skill-not-replace' '使用日志技能未写「使用日志不替代迭代日志」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/usage-session-log/SKILL.md') '不能自动从 IMA 抓取思考' 'WF-USAGE' '仓库维护' 'usage-skill-no-ima' '使用日志技能未写「不能自动从 IMA 抓取思考」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-使用日志会话总表.md') '使用日志不替代迭代日志' 'WF-USAGE' '仓库维护' 'usage-table-not-replace' '使用日志总表模板未写「使用日志不替代迭代日志」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-使用日志条目.md') '思考过程未留存' 'WF-USAGE' '仓库维护' 'usage-entry-missing-thought' '使用日志条目模板未写「思考过程未留存」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-使用日志.md') '未回贴不得虚构思考' 'WF-USAGE' '仓库维护' 'usage-gate-no-invent' '使用日志门禁未写「未回贴不得虚构思考」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '不能自动从 IMA 抓取思考' 'WF-USAGE' '仓库维护' 'known-gaps-usage' 'known-gaps 未说明不能自动从 IMA 抓取思考'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/IterationLogs/README.md') '使用日志不替代迭代日志' 'WF-USAGE' '仓库维护' 'iter-readme-usage' 'IterationLogs README 未写「使用日志不替代迭代日志」'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '情形 K' 'WF-USAGE' '仓库维护' 'start-has-case-k' '启动工作流.md 未引用情形 K'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '情形 K' 'WF-USAGE' '仓库维护' 'guide-has-case-k' '使用指南未新增情形 K'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Start-UsageSession.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-usage-start' '使用指南未说明 Start-UsageSession.ps1'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Add-UsageLog.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-usage-add' '使用指南未说明 Add-UsageLog.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Start-UsageSession.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-usage-start' 'scripts/README.md 未说明 Start-UsageSession.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Add-UsageLog.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-usage-add' 'scripts/README.md 未说明 Add-UsageLog.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'README.md') '情形 K' 'WF-USAGE' '仓库维护' 'readme-has-case-k' 'README.md 未引用情形 K'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/New-ExternalAiHandoff.ps1') '不能自动从 IMA 抓取思考' 'WF-USAGE' '仓库维护' 'handoff-asks-thought' '交接脚本未要求不能自动从 IMA 抓取思考'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '使用日志不替代迭代日志' 'WF-USAGE' '仓库维护' 'agents-usage-not-replace' 'AGENTS.md 未写「使用日志不替代迭代日志」'

  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-DirectionPicker.ps1') '读完后先选方向再开始' 'WF-DIRECTION' '仓库维护' 'picker-script-choose-first' 'Start-DirectionPicker.ps1 未写「读完后先选方向再开始」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-DirectionPicker.ps1') '不得替人定主题' 'WF-DIRECTION' '仓库维护' 'picker-script-no-theme' 'Start-DirectionPicker.ps1 未写「不得替人定主题」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-DirectionPicker.ps1') '新手引导仍优先' 'WF-DIRECTION' '仓库维护' 'picker-script-guide-first' 'Start-DirectionPicker.ps1 未写「新手引导仍优先」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-DirectionPicker.ps1') '多选不放开解说引用禁令' 'WF-DIRECTION' '仓库维护' 'picker-script-cite-ban' 'Start-DirectionPicker.ps1 未写「多选不放开解说引用禁令」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-DirectionPicker.ps1') '面板不是 Unity/IMA 官方插件' 'WF-DIRECTION' '仓库维护' 'picker-script-not-plugin' 'Start-DirectionPicker.ps1 未写「面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-DirectionPicker.ps1') '写出 UTF-8 BOM' 'WF-DIRECTION' '仓库维护' 'picker-script-bom' 'Start-DirectionPicker.ps1 未写「写出 UTF-8 BOM」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-DirectionPicker.ps1') '\[switch\]\$WhatIf' 'WF-DIRECTION' '仓库维护' 'picker-script-WhatIf' 'Start-DirectionPicker.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-DirectionPicker.ps1') '\[switch\]\$SelfTest' 'WF-DIRECTION' '仓库维护' 'picker-script-SelfTest' 'Start-DirectionPicker.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'packs/direction-picker/panel.html') '读完后先选方向再开始' 'WF-DIRECTION' '仓库维护' 'picker-panel-choose-first' '方向面板未写「读完后先选方向再开始」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/direction-picker/panel.html') '不得替人定主题' 'WF-DIRECTION' '仓库维护' 'picker-panel-no-theme' '方向面板未写「不得替人定主题」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/direction-picker/panel.html') '新手引导仍优先' 'WF-DIRECTION' '仓库维护' 'picker-panel-guide-first' '方向面板未写「新手引导仍优先」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/direction-picker/panel.html') '多选不放开解说引用禁令' 'WF-DIRECTION' '仓库维护' 'picker-panel-cite-ban' '方向面板未写「多选不放开解说引用禁令」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/direction-picker/panel.html') '面板不是 Unity/IMA 官方插件' 'WF-DIRECTION' '仓库维护' 'picker-panel-not-plugin' '方向面板未写「面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/direction-picker/panel.html') 'lang="zh-Hans"' 'WF-DIRECTION' '仓库维护' 'picker-panel-lang' '方向面板未声明 lang="zh-Hans"'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/workflow-direction-picker/SKILL.md') '读完后先选方向再开始' 'WF-DIRECTION' '仓库维护' 'picker-skill-choose-first' '方向选择技能未写「读完后先选方向再开始」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/workflow-direction-picker/SKILL.md') '不得替人定主题' 'WF-DIRECTION' '仓库维护' 'picker-skill-no-theme' '方向选择技能未写「不得替人定主题」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-方向选择.md') '读完后先选方向再开始' 'WF-DIRECTION' '仓库维护' 'picker-gate-choose-first' '方向选择门禁未写「读完后先选方向再开始」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-方向选择.md') '多选不放开解说引用禁令' 'WF-DIRECTION' '仓库维护' 'picker-gate-cite-ban' '方向选择门禁未写「多选不放开解说引用禁令」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-方向选择记录.md') '情形 L' 'WF-DIRECTION' '仓库维护' 'picker-template-case-l' '方向选择记录模板未写「情形 L」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '读完后先选方向再开始' 'WF-DIRECTION' '仓库维护' 'known-gaps-direction' 'known-gaps 未写「读完后先选方向再开始」'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '情形 L' 'WF-DIRECTION' '仓库维护' 'start-has-case-l' '启动工作流.md 未引用情形 L'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '读完后先选方向再开始' 'WF-DIRECTION' '仓库维护' 'start-choose-first' '启动工作流.md 未写「读完后先选方向再开始」'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '情形 L' 'WF-DIRECTION' '仓库维护' 'guide-has-case-l' '使用指南未新增情形 L'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Start-DirectionPicker.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-direction-picker' '使用指南未说明 Start-DirectionPicker.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Start-DirectionPicker.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-direction-picker' 'scripts/README.md 未说明 Start-DirectionPicker.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'README.md') '情形 L' 'WF-DIRECTION' '仓库维护' 'readme-has-case-l' 'README.md 未引用情形 L'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '读完后先选方向再开始' 'WF-DIRECTION' '仓库维护' 'agents-choose-first' 'AGENTS.md 未写「读完后先选方向再开始」'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '面板不是 Unity/IMA 官方插件' 'WF-DIRECTION' '仓库维护' 'agents-not-plugin' 'AGENTS.md 未写「面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot '新手引导.md') '情形 L' 'WF-DIRECTION' '仓库维护' 'onboarding-has-case-l' '新手引导.md 未写「情形 L」'

  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-SourceTrace.ps1') '源头直溯' 'WF-TRACE' '仓库维护' 'trace-script-title' 'Invoke-SourceTrace.ps1 未写「源头直溯」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-SourceTrace.ps1') '情形 M' 'WF-TRACE' '仓库维护' 'trace-script-case-m' 'Invoke-SourceTrace.ps1 未写「情形 M」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-SourceTrace.ps1') '官方依据不足' 'WF-TRACE' '仓库维护' 'trace-script-official-missing' 'Invoke-SourceTrace.ps1 未写「官方依据不足」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-SourceTrace.ps1') '溯源缺失/待补' 'WF-TRACE' '仓库维护' 'trace-script-pending' 'Invoke-SourceTrace.ps1 未写「溯源缺失/待补」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-SourceTrace.ps1') '走完溯源不等于项目已就绪' 'WF-TRACE' '仓库维护' 'trace-script-not-ready' 'Invoke-SourceTrace.ps1 未写「走完溯源不等于项目已就绪」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-SourceTrace.ps1') '不得替人定主题' 'WF-TRACE' '仓库维护' 'trace-script-no-theme' 'Invoke-SourceTrace.ps1 未写「不得替人定主题」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-SourceTrace.ps1') '不得编造官方原文' 'WF-TRACE' '仓库维护' 'trace-script-no-invent' 'Invoke-SourceTrace.ps1 未写「不得编造官方原文」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-SourceTrace.ps1') 'FACT/CANON 符合必须有 evidence_ids' 'WF-TRACE' '仓库维护' 'trace-script-evidence' 'Invoke-SourceTrace.ps1 未写「FACT/CANON 符合必须有 evidence_ids」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-SourceTrace.ps1') '写出 UTF-8 BOM' 'WF-TRACE' '仓库维护' 'trace-script-bom' 'Invoke-SourceTrace.ps1 未写「写出 UTF-8 BOM」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-SourceTrace.ps1') '不能自动上传' 'WF-TRACE' '仓库维护' 'trace-script-no-upload' 'Invoke-SourceTrace.ps1 未写「不能自动上传」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-SourceTrace.ps1') '不覆盖 intake/raw' 'WF-TRACE' '仓库维护' 'trace-script-no-raw' 'Invoke-SourceTrace.ps1 未写「不覆盖 intake/raw」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-SourceTrace.ps1') '\[switch\]\$WhatIf' 'WF-TRACE' '仓库维护' 'trace-script-WhatIf' 'Invoke-SourceTrace.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-SourceTrace.ps1') '\[switch\]\$SelfTest' 'WF-TRACE' '仓库维护' 'trace-script-SelfTest' 'Invoke-SourceTrace.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/source-trace-review/SKILL.md') '源头直溯' 'WF-TRACE' '仓库维护' 'trace-skill-title' '源头直溯技能未写「源头直溯」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/source-trace-review/SKILL.md') '走完溯源不等于项目已就绪' 'WF-TRACE' '仓库维护' 'trace-skill-not-ready' '源头直溯技能未写「走完溯源不等于项目已就绪」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/source-trace-review/SKILL.md') '不得编造官方原文' 'WF-TRACE' '仓库维护' 'trace-skill-no-invent' '源头直溯技能未写「不得编造官方原文」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-源头直溯.md') '走完溯源不等于项目已就绪' 'WF-TRACE' '仓库维护' 'trace-gate-not-ready' '源头直溯门禁未写「走完溯源不等于项目已就绪」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-源头直溯.md') 'FACT/CANON 符合必须有 evidence_ids' 'WF-TRACE' '仓库维护' 'trace-gate-evidence' '源头直溯门禁未写「FACT/CANON 符合必须有 evidence_ids」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-源头直溯作业卡.md') '情形 M' 'WF-TRACE' '仓库维护' 'trace-card-case-m' '源头直溯作业卡模板未写「情形 M」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-源头直溯总表.md') '短摘录\+定位' 'WF-TRACE' '仓库维护' 'trace-table-locator' '源头直溯总表模板未写「短摘录+定位」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-源头直溯结论与建议.md') '没有证据不得在结论里声称官方符合' 'WF-TRACE' '仓库维护' 'trace-conc-no-claim' '源头直溯结论模板未写「没有证据不得在结论里声称官方符合」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '走完溯源不等于项目已就绪' 'WF-TRACE' '仓库维护' 'known-gaps-trace' 'known-gaps 未写「走完溯源不等于项目已就绪」'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '情形 M' 'WF-TRACE' '仓库维护' 'start-has-case-m' '启动工作流.md 未引用情形 M'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '情形 M' 'WF-TRACE' '仓库维护' 'guide-has-case-m' '使用指南未新增情形 M'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Invoke-SourceTrace.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-source-trace' '使用指南未说明 Invoke-SourceTrace.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Invoke-SourceTrace.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-source-trace' 'scripts/README.md 未说明 Invoke-SourceTrace.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'README.md') '情形 M' 'WF-TRACE' '仓库维护' 'readme-has-case-m' 'README.md 未引用情形 M'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '源头直溯' 'WF-TRACE' '仓库维护' 'agents-has-trace' 'AGENTS.md 未写「源头直溯」'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '官方依据不足' 'WF-TRACE' '仓库维护' 'agents-official-missing' 'AGENTS.md 未写「官方依据不足」'
  Test-TextHas (Join-Path $ProjectRoot '新手引导.md') '情形 M' 'WF-TRACE' '仓库维护' 'onboarding-has-case-m' '新手引导.md 未写「情形 M」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/direction-picker/catalog.json') '源头直溯 / 创作对照检查' 'WF-TRACE' '仓库维护' 'catalog-has-trace-dir' '方向目录未包含「源头直溯 / 创作对照检查」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/workflow-direction-picker/SKILL.md') '源头直溯 / 创作对照检查' 'WF-TRACE' '仓库维护' 'picker-skill-has-trace' '方向选择技能未列出「源头直溯 / 创作对照检查」'

  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '工作区增量读取' 'WF-WORKSPACE' '仓库维护' 'ingest-script-title' 'Invoke-WorkspaceIngest.ps1 未写「工作区增量读取」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '情形 N' 'WF-WORKSPACE' '仓库维护' 'ingest-script-case-n' 'Invoke-WorkspaceIngest.ps1 未写「情形 N」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '只读取使用者声明的路径' 'WF-WORKSPACE' '仓库维护' 'ingest-script-declared-path' 'Invoke-WorkspaceIngest.ps1 未写「只读取使用者声明的路径」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '增量读取' 'WF-WORKSPACE' '仓库维护' 'ingest-script-incremental' 'Invoke-WorkspaceIngest.ps1 未写「增量读取」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '可继续未读文件' 'WF-WORKSPACE' '仓库维护' 'ingest-script-resume' 'Invoke-WorkspaceIngest.ps1 未写「可继续未读文件」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '不得跟随逃出声明根的链接或交接点' 'WF-WORKSPACE' '仓库维护' 'ingest-script-no-escape' 'Invoke-WorkspaceIngest.ps1 未写「不得跟随逃出声明根的链接或交接点」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '跳过密钥文件' 'WF-WORKSPACE' '仓库维护' 'ingest-script-skip-secret' 'Invoke-WorkspaceIngest.ps1 未写「跳过密钥文件」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '走完读取不等于已核准' 'WF-WORKSPACE' '仓库维护' 'ingest-script-not-approved' 'Invoke-WorkspaceIngest.ps1 未写「走完读取不等于已核准」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '走完读取不等于可引用进成片' 'WF-WORKSPACE' '仓库维护' 'ingest-script-not-citable' 'Invoke-WorkspaceIngest.ps1 未写「走完读取不等于可引用进成片」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '不覆盖 intake/raw' 'WF-WORKSPACE' '仓库维护' 'ingest-script-no-raw' 'Invoke-WorkspaceIngest.ps1 未写「不覆盖 intake/raw」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '不能自动上传' 'WF-WORKSPACE' '仓库维护' 'ingest-script-no-upload' 'Invoke-WorkspaceIngest.ps1 未写「不能自动上传」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '写出 UTF-8 BOM' 'WF-WORKSPACE' '仓库维护' 'ingest-script-bom' 'Invoke-WorkspaceIngest.ps1 未写「写出 UTF-8 BOM」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '不得替人定主题' 'WF-WORKSPACE' '仓库维护' 'ingest-script-no-theme' 'Invoke-WorkspaceIngest.ps1 未写「不得替人定主题」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '不调用模型' 'WF-WORKSPACE' '仓库维护' 'ingest-script-no-model' 'Invoke-WorkspaceIngest.ps1 未写「不调用模型」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '\[switch\]\$WhatIf' 'WF-WORKSPACE' '仓库维护' 'ingest-script-WhatIf' 'Invoke-WorkspaceIngest.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '\[switch\]\$SelfTest' 'WF-WORKSPACE' '仓库维护' 'ingest-script-SelfTest' 'Invoke-WorkspaceIngest.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Invoke-WorkspaceIngest.ps1') '\[switch\]\$Continue' 'WF-WORKSPACE' '仓库维护' 'ingest-script-Continue' 'Invoke-WorkspaceIngest.ps1 缺少 -Continue'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Update-Glossary.ps1') '术语知识库' 'WF-GLOSSARY' '仓库维护' 'gloss-script-title' 'Update-Glossary.ps1 未写「术语知识库」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Update-Glossary.ps1') '情形 N' 'WF-GLOSSARY' '仓库维护' 'gloss-script-case-n' 'Update-Glossary.ps1 未写「情形 N」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Update-Glossary.ps1') 'AI 草稿不得当作已核准' 'WF-GLOSSARY' '仓库维护' 'gloss-script-draft-not-approved' 'Update-Glossary.ps1 未写「AI 草稿不得当作已核准」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Update-Glossary.ps1') '后续解读必须加载已核准术语' 'WF-GLOSSARY' '仓库维护' 'gloss-script-must-load' 'Update-Glossary.ps1 未写「后续解读必须加载已核准术语」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Update-Glossary.ps1') '未核准草稿须标明不得当作已定论' 'WF-GLOSSARY' '仓库维护' 'gloss-script-mark-draft' 'Update-Glossary.ps1 未写「未核准草稿须标明不得当作已定论」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Update-Glossary.ps1') '不得编造官方原文' 'WF-GLOSSARY' '仓库维护' 'gloss-script-no-invent' 'Update-Glossary.ps1 未写「不得编造官方原文」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Update-Glossary.ps1') '来源缺失/待补' 'WF-GLOSSARY' '仓库维护' 'gloss-script-missing-source' 'Update-Glossary.ps1 未写「来源缺失/待补」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Update-Glossary.ps1') '不能把整个工作区一次性塞进提示' 'WF-GLOSSARY' '仓库维护' 'gloss-script-no-dump' 'Update-Glossary.ps1 未写「不能把整个工作区一次性塞进提示」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Update-Glossary.ps1') '写出 UTF-8 BOM' 'WF-GLOSSARY' '仓库维护' 'gloss-script-bom' 'Update-Glossary.ps1 未写「写出 UTF-8 BOM」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Update-Glossary.ps1') '\[switch\]\$WhatIf' 'WF-GLOSSARY' '仓库维护' 'gloss-script-WhatIf' 'Update-Glossary.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Update-Glossary.ps1') '\[switch\]\$SelfTest' 'WF-GLOSSARY' '仓库维护' 'gloss-script-SelfTest' 'Update-Glossary.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-workspace-ingest/SKILL.md') '工作区增量读取' 'WF-WORKSPACE' '仓库维护' 'ingest-skill-title' '工作区增量读取技能未写「工作区增量读取」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/intake-workspace-ingest/SKILL.md') '走完读取不等于已核准' 'WF-WORKSPACE' '仓库维护' 'ingest-skill-not-approved' '工作区增量读取技能未写「走完读取不等于已核准」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/glossary-knowledge-base/SKILL.md') '术语知识库' 'WF-GLOSSARY' '仓库维护' 'gloss-skill-title' '术语知识库技能未写「术语知识库」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/glossary-knowledge-base/SKILL.md') 'AI 草稿不得当作已核准' 'WF-GLOSSARY' '仓库维护' 'gloss-skill-draft-not-approved' '术语知识库技能未写「AI 草稿不得当作已核准」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/glossary-knowledge-base/SKILL.md') '后续解读必须加载已核准术语' 'WF-GLOSSARY' '仓库维护' 'gloss-skill-must-load' '术语知识库技能未写「后续解读必须加载已核准术语」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-工作区增量读取.md') '走完读取不等于已核准' 'WF-WORKSPACE' '仓库维护' 'ingest-gate-not-approved' '工作区增量读取门禁未写「走完读取不等于已核准」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-工作区增量读取.md') '只读取使用者声明的路径' 'WF-WORKSPACE' '仓库维护' 'ingest-gate-declared' '工作区增量读取门禁未写「只读取使用者声明的路径」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-术语知识库.md') 'AI 草稿不得当作已核准' 'WF-GLOSSARY' '仓库维护' 'gloss-gate-draft' '术语知识库门禁未写「AI 草稿不得当作已核准」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-术语知识库.md') '后续解读必须加载已核准术语' 'WF-GLOSSARY' '仓库维护' 'gloss-gate-must-load' '术语知识库门禁未写「后续解读必须加载已核准术语」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-工作区增量读取作业卡.md') '情形 N' 'WF-WORKSPACE' '仓库维护' 'ingest-card-case-n' '工作区作业卡模板未写「情形 N」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-术语词条.md') 'AI 草稿' 'WF-GLOSSARY' '仓库维护' 'gloss-entry-draft' '术语词条模板未写「AI 草稿」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-术语加载包.md') '不能把整个工作区一次性塞进提示' 'WF-GLOSSARY' '仓库维护' 'gloss-pack-no-dump' '术语加载包模板未写「不能把整个工作区一次性塞进提示」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '走完读取不等于已核准' 'WF-WORKSPACE' '仓库维护' 'known-gaps-workspace' 'known-gaps 未写「走完读取不等于已核准」'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '情形 N' 'WF-WORKSPACE' '仓库维护' 'start-has-case-n' '启动工作流.md 未引用情形 N'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '情形 N' 'WF-WORKSPACE' '仓库维护' 'guide-has-case-n' '使用指南未新增情形 N'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Invoke-WorkspaceIngest.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-workspace-ingest' '使用指南未说明 Invoke-WorkspaceIngest.ps1'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Update-Glossary.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-glossary' '使用指南未说明 Update-Glossary.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Invoke-WorkspaceIngest.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-workspace-ingest' 'scripts/README.md 未说明 Invoke-WorkspaceIngest.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Update-Glossary.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-glossary' 'scripts/README.md 未说明 Update-Glossary.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'README.md') '情形 N' 'WF-WORKSPACE' '仓库维护' 'readme-has-case-n' 'README.md 未引用情形 N'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '工作区增量读取' 'WF-WORKSPACE' '仓库维护' 'agents-has-workspace' 'AGENTS.md 未写「工作区增量读取」'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '后续解读必须加载已核准术语' 'WF-GLOSSARY' '仓库维护' 'agents-must-load-glossary' 'AGENTS.md 未写「后续解读必须加载已核准术语」'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') 'AI 草稿不得当作已核准' 'WF-GLOSSARY' '仓库维护' 'agents-draft-not-approved' 'AGENTS.md 未写「AI 草稿不得当作已核准」'
  Test-TextHas (Join-Path $ProjectRoot '新手引导.md') '情形 N' 'WF-WORKSPACE' '仓库维护' 'onboarding-has-case-n' '新手引导.md 未写「情形 N」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/direction-picker/catalog.json') '工作区增量读取 / 术语知识库' 'WF-WORKSPACE' '仓库维护' 'catalog-has-workspace-dir' '方向目录未包含「工作区增量读取 / 术语知识库」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/workflow-direction-picker/SKILL.md') '工作区增量读取 / 术语知识库' 'WF-WORKSPACE' '仓库维护' 'picker-skill-has-workspace' '方向选择技能未列出「工作区增量读取 / 术语知识库」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/New-ExternalAiHandoff.ps1') '后续解读必须加载已核准术语' 'WF-GLOSSARY' '仓库维护' 'handoff-must-load-glossary' '交接脚本未要求「后续解读必须加载已核准术语」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/skill.md') '后续解读必须加载已核准术语' 'WF-GLOSSARY' '仓库维护' 'handoff-pack-must-load' '可携 skill.md 未写「后续解读必须加载已核准术语」'

  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-BackupConsent.ps1') '对话备份与日志（需开启）' 'WF-CONSENT' '仓库维护' 'consent-script-name' 'Start-BackupConsent.ps1 未写「对话备份与日志（需开启）」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-BackupConsent.ps1') '默认未开启' 'WF-CONSENT' '仓库维护' 'consent-script-default-off' 'Start-BackupConsent.ps1 未写「默认未开启」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-BackupConsent.ps1') '新手引导仍优先' 'WF-CONSENT' '仓库维护' 'consent-script-guide-first' 'Start-BackupConsent.ps1 未写「新手引导仍优先」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-BackupConsent.ps1') '完成新手引导不等于已同意备份' 'WF-CONSENT' '仓库维护' 'consent-script-guide-not-consent' 'Start-BackupConsent.ps1 未写「完成新手引导不等于已同意备份」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-BackupConsent.ps1') '同意备份不等于已选方向' 'WF-CONSENT' '仓库维护' 'consent-script-not-direction' 'Start-BackupConsent.ps1 未写「同意备份不等于已选方向」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-BackupConsent.ps1') '本面板不是 Unity/IMA 官方插件' 'WF-CONSENT' '仓库维护' 'consent-script-not-plugin' 'Start-BackupConsent.ps1 未写「本面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-BackupConsent.ps1') '使用日志不替代迭代日志' 'WF-USAGE' '仓库维护' 'consent-script-not-replace' 'Start-BackupConsent.ps1 未写「使用日志不替代迭代日志」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-BackupConsent.ps1') '\[switch\]\$WhatIf' 'WF-CONSENT' '仓库维护' 'consent-script-WhatIf' 'Start-BackupConsent.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-BackupConsent.ps1') '\[switch\]\$SelfTest' 'WF-CONSENT' '仓库维护' 'consent-script-SelfTest' 'Start-BackupConsent.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-UsageBackup.ps1') '启动备份' 'WF-CONSENT' '仓库维护' 'backup-set-enable-phrase' 'Set-UsageBackup.ps1 未写「启动备份」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-UsageBackup.ps1') '启动日志系统' 'WF-CONSENT' '仓库维护' 'backup-set-enable-log' 'Set-UsageBackup.ps1 未写「启动日志系统」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-UsageBackup.ps1') '关闭备份' 'WF-CONSENT' '仓库维护' 'backup-set-disable' 'Set-UsageBackup.ps1 未写「关闭备份」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-UsageBackup.ps1') '关闭日志系统' 'WF-CONSENT' '仓库维护' 'backup-set-disable-log' 'Set-UsageBackup.ps1 未写「关闭日志系统」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-UsageBackup.ps1') '不得回填' 'WF-BACKUP' '仓库维护' 'backup-set-no-backfill' 'Set-UsageBackup.ps1 未写「不得回填」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-UsageBackup.ps1') '\[switch\]\$WhatIf' 'WF-CONSENT' '仓库维护' 'backup-set-WhatIf' 'Set-UsageBackup.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-UsageBackup.ps1') '\[switch\]\$SelfTest' 'WF-CONSENT' '仓库维护' 'backup-set-SelfTest' 'Set-UsageBackup.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Add-ConversationBackup.ps1') '解答重点关键词' 'WF-BACKUP' '仓库维护' 'backup-add-keywords' 'Add-ConversationBackup.ps1 未写「解答重点关键词」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Add-ConversationBackup.ps1') '本次未登记读取文件 / 待补' 'WF-BACKUP' '仓库维护' 'backup-add-files-pending' 'Add-ConversationBackup.ps1 未写「本次未登记读取文件 / 待补」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Add-ConversationBackup.ps1') '未提取/待补' 'WF-BACKUP' '仓库维护' 'backup-add-kw-pending' 'Add-ConversationBackup.ps1 未写「未提取/待补」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Add-ConversationBackup.ps1') '脚本不得编造关键词' 'WF-BACKUP' '仓库维护' 'backup-add-no-invent' 'Add-ConversationBackup.ps1 未写「脚本不得编造关键词」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Add-ConversationBackup.ps1') '不得把整章剧情正文抓进使用日志' 'WF-USAGE' '仓库维护' 'backup-add-no-chapter' 'Add-ConversationBackup.ps1 未写「不得把整章剧情正文抓进使用日志」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Add-ConversationBackup.ps1') '\[switch\]\$WhatIf' 'WF-BACKUP' '仓库维护' 'backup-add-WhatIf' 'Add-ConversationBackup.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Add-ConversationBackup.ps1') '\[switch\]\$SelfTest' 'WF-BACKUP' '仓库维护' 'backup-add-SelfTest' 'Add-ConversationBackup.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/UsageLog.ps1') '默认未开启' 'WF-CONSENT' '仓库维护' 'usage-lib-default-off' 'UsageLog.ps1 未写「默认未开启」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/UsageLog-Backup.ps1') '默认未开启' 'WF-CONSENT' '仓库维护' 'backup-lib-default-off' 'UsageLog-Backup.ps1 未写「默认未开启」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/UsageLog-Backup.ps1') '不得回填' 'WF-BACKUP' '仓库维护' 'backup-lib-no-backfill' 'UsageLog-Backup.ps1 未写「不得回填」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/backup-consent/panel.html') '是否开启对话备份与日志' 'WF-CONSENT' '仓库维护' 'consent-panel-question' '同意面板未写「是否开启对话备份与日志」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/backup-consent/panel.html') '默认未开启' 'WF-CONSENT' '仓库维护' 'consent-panel-default-off' '同意面板未写「默认未开启」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/backup-consent/panel.html') '本面板不是 Unity/IMA 官方插件' 'WF-CONSENT' '仓库维护' 'consent-panel-not-plugin' '同意面板未写「本面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/backup-consent/panel.html') 'lang="zh-Hans"' 'WF-CONSENT' '仓库维护' 'consent-panel-lang' '同意面板未声明 lang="zh-Hans"'
  Test-TextHas (Join-Path $ProjectRoot 'packs/backup-consent/protocol.md') '启动备份' 'WF-CONSENT' '仓库维护' 'protocol-enable-backup' '协议未写「启动备份」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/backup-consent/protocol.md') '启动日志系统' 'WF-CONSENT' '仓库维护' 'protocol-enable-log' '协议未写「启动日志系统」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/backup-consent/protocol.md') '解答重点关键词' 'WF-BACKUP' '仓库维护' 'protocol-keywords' '协议未写「解答重点关键词」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/conversation-backup-log/SKILL.md') '对话备份与日志（需开启）' 'WF-CONSENT' '仓库维护' 'backup-skill-name' '对话备份技能未写「对话备份与日志（需开启）」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/conversation-backup-log/SKILL.md') '默认未开启' 'WF-CONSENT' '仓库维护' 'backup-skill-default-off' '对话备份技能未写「默认未开启」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-对话备份与日志.md') '默认未开启' 'WF-CONSENT' '仓库维护' 'backup-gate-default-off' '对话备份门禁未写「默认未开启」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-对话备份与日志.md') '不得编造或回填此前未记录的回合' 'WF-BACKUP' '仓库维护' 'backup-gate-no-backfill' '对话备份门禁未写「不得编造或回填此前未记录的回合」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-对话备份条目.md') '解答重点关键词' 'WF-BACKUP' '仓库维护' 'backup-entry-keywords' '对话备份条目模板未写「解答重点关键词」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '对话备份与日志默认未开启' 'WF-CONSENT' '仓库维护' 'known-gaps-backup-default' 'known-gaps 未说明对话备份与日志默认未开启'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '情形 O' 'WF-CONSENT' '仓库维护' 'start-has-case-o' '启动工作流.md 未引用情形 O'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '情形 O' 'WF-CONSENT' '仓库维护' 'guide-has-case-o' '使用指南未新增情形 O'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Start-BackupConsent.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-backup-consent' '使用指南未说明 Start-BackupConsent.ps1'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Set-UsageBackup.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-set-backup' '使用指南未说明 Set-UsageBackup.ps1'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Add-ConversationBackup.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-add-backup' '使用指南未说明 Add-ConversationBackup.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Start-BackupConsent.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-consent' 'scripts/README.md 未说明 Start-BackupConsent.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'README.md') '情形 O' 'WF-CONSENT' '仓库维护' 'readme-has-case-o' 'README.md 未引用情形 O'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '对话备份与日志（需开启）' 'WF-CONSENT' '仓库维护' 'agents-has-backup' 'AGENTS.md 未写「对话备份与日志（需开启）」'
  Test-TextHas (Join-Path $ProjectRoot '新手引导.md') '情形 O' 'WF-CONSENT' '仓库维护' 'onboarding-has-case-o' '新手引导.md 未写「情形 O」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/direction-picker/catalog.json') '对话备份与日志（需开启）' 'WF-DIRECTION' '仓库维护' 'catalog-has-backup-dir' '方向目录未包含「对话备份与日志（需开启）」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/workflow-direction-picker/SKILL.md') '对话备份与日志（需开启）' 'WF-DIRECTION' '仓库维护' 'picker-skill-has-backup' '方向选择技能未列出「对话备份与日志（需开启）」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/New-ExternalAiHandoff.ps1') '启动备份' 'WF-CONSENT' '仓库维护' 'handoff-enable-phrase' '交接脚本未包含「启动备份」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/New-ExternalAiHandoff.ps1') '解答重点关键词' 'WF-BACKUP' '仓库维护' 'handoff-keywords-field' '交接脚本未要求「解答重点关键词」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/skill.md') '对话备份与日志（需开启）' 'WF-CONSENT' '仓库维护' 'handoff-pack-backup' '可携 skill.md 未写「对话备份与日志（需开启）」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/IterationLogs/README.md') '对话备份与日志' 'WF-USAGE' '仓库维护' 'iter-readme-backup' 'IterationLogs README 未写对话备份与日志不是迭代日志'

  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-HabitProcess.ps1') '请先输入你的日常习惯与流程' 'WF-HABIT' '仓库维护' 'habit-start-prompt' 'Start-HabitProcess.ps1 未写「请先输入你的日常习惯与流程」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-HabitProcess.ps1') '本面板不是 Unity/IMA 官方插件' 'WF-HABIT' '仓库维护' 'habit-start-not-plugin' 'Start-HabitProcess.ps1 未写「本面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-HabitProcess.ps1') '新手引导仍优先' 'WF-HABIT' '仓库维护' 'habit-start-guide-first' 'Start-HabitProcess.ps1 未写「新手引导仍优先」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-HabitProcess.ps1') '\[switch\]\$WhatIf' 'WF-HABIT' '仓库维护' 'habit-start-WhatIf' 'Start-HabitProcess.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-HabitProcess.ps1') '\[switch\]\$SelfTest' 'WF-HABIT' '仓库维护' 'habit-start-SelfTest' 'Start-HabitProcess.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-HabitProcess.ps1') '使用当前流程' 'WF-PROCESS' '仓库维护' 'habit-set-reuse' 'Set-HabitProcess.ps1 未写「使用当前流程」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-HabitProcess.ps1') '按我自己的流程' 'WF-PROCESS' '仓库维护' 'habit-set-custom' 'Set-HabitProcess.ps1 未写「按我自己的流程」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-HabitProcess.ps1') '登记习惯' 'WF-HABIT' '仓库维护' 'habit-set-register' 'Set-HabitProcess.ps1 未写「登记习惯」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-HabitProcess.ps1') '换一个流程' 'WF-PROCESS' '仓库维护' 'habit-set-change' 'Set-HabitProcess.ps1 未写「换一个流程」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-HabitProcess.ps1') '\[switch\]\$WhatIf' 'WF-PROCESS' '仓库维护' 'habit-set-WhatIf' 'Set-HabitProcess.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-HabitProcess.ps1') '\[switch\]\$SelfTest' 'WF-PROCESS' '仓库维护' 'habit-set-SelfTest' 'Set-HabitProcess.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/HabitProcess.ps1') '按我自己输入的流程执行' 'WF-PROCESS' '仓库维护' 'habit-lib-custom' 'HabitProcess.ps1 未写「按我自己输入的流程执行」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/HabitProcess.ps1') '人工步骤 / 工作流暂无对应模块' 'WF-PROCESS' '仓库维护' 'habit-lib-unmatched' 'HabitProcess.ps1 未写「人工步骤 / 工作流暂无对应模块」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/HabitProcess.ps1') '完成习惯登记或选定方案不等于项目已就绪' 'WF-HABIT' '仓库维护' 'habit-lib-not-ready' 'HabitProcess.ps1 未写「完成习惯登记或选定方案不等于项目已就绪」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/HabitProcess.ps1') '不得替人定主题' 'WF-HABIT' '仓库维护' 'habit-lib-no-theme' 'HabitProcess.ps1 未写「不得替人定主题」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/HabitProcess.ps1') '轻量解说路径' 'WF-PROCESS' '仓库维护' 'habit-lib-light' 'HabitProcess.ps1 未写「轻量解说路径」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/habit-process/panel.html') '请先输入你的日常习惯与流程' 'WF-HABIT' '仓库维护' 'habit-panel-prompt' '习惯面板未写「请先输入你的日常习惯与流程」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/habit-process/panel.html') '按我自己输入的流程执行' 'WF-PROCESS' '仓库维护' 'habit-panel-custom' '习惯面板未写「按我自己输入的流程执行」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/habit-process/panel.html') '本面板不是 Unity/IMA 官方插件' 'WF-HABIT' '仓库维护' 'habit-panel-not-plugin' '习惯面板未写「本面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/habit-process/panel.html') 'lang="zh-Hans"' 'WF-HABIT' '仓库维护' 'habit-panel-lang' '习惯面板未声明 lang="zh-Hans"'
  Test-TextHas (Join-Path $ProjectRoot 'packs/habit-process/protocol.md') '请先输入你的日常习惯与流程' 'WF-HABIT' '仓库维护' 'habit-protocol-prompt' '习惯协议未写「请先输入你的日常习惯与流程」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/habit-process/protocol.md') '按我自己输入的流程执行' 'WF-PROCESS' '仓库维护' 'habit-protocol-custom' '习惯协议未写「按我自己输入的流程执行」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/habit-process/protocol.md') '人工步骤 / 工作流暂无对应模块' 'WF-PROCESS' '仓库维护' 'habit-protocol-unmatched' '习惯协议未写「人工步骤 / 工作流暂无对应模块」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/habit-process/phrases.md') '登记习惯' 'WF-HABIT' '仓库维护' 'habit-phrases-register' '习惯用语未写「登记习惯」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/habit-process/phrases.md') '使用当前流程' 'WF-PROCESS' '仓库维护' 'habit-phrases-reuse' '习惯用语未写「使用当前流程」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/habit-process/phrases.md') '按我自己的流程' 'WF-PROCESS' '仓库维护' 'habit-phrases-custom' '习惯用语未写「按我自己的流程」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/habit-process-schemes/SKILL.md') '请先输入你的日常习惯与流程' 'WF-HABIT' '仓库维护' 'habit-skill-prompt' '习惯技能未写「请先输入你的日常习惯与流程」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/habit-process-schemes/SKILL.md') '按我自己输入的流程执行' 'WF-PROCESS' '仓库维护' 'habit-skill-custom' '习惯技能未写「按我自己输入的流程执行」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/habit-process-schemes/SKILL.md') '完成习惯登记或选定方案不等于项目已就绪' 'WF-HABIT' '仓库维护' 'habit-skill-not-ready' '习惯技能未写「完成习惯登记或选定方案不等于项目已就绪」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/habit-process-schemes/SKILL.md') '不得替人定主题' 'WF-HABIT' '仓库维护' 'habit-skill-no-theme' '习惯技能未写「不得替人定主题」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/habit-process-schemes/SKILL.md') '本面板不是 Unity/IMA 官方插件' 'WF-HABIT' '仓库维护' 'habit-skill-not-plugin' '习惯技能未写「本面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-习惯与流程方案.md') '情形 P' 'WF-HABIT' '仓库维护' 'habit-gate-case-p' '习惯与流程方案门禁未写「情形 P」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-习惯与流程方案.md') '请先输入你的日常习惯与流程' 'WF-HABIT' '仓库维护' 'habit-gate-prompt' '习惯与流程方案门禁未写「请先输入你的日常习惯与流程」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-习惯与流程方案.md') '按我自己输入的流程执行' 'WF-PROCESS' '仓库维护' 'habit-gate-custom' '习惯与流程方案门禁未写「按我自己输入的流程执行」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-习惯与流程方案.md') '完成习惯登记或选定方案不等于项目已就绪' 'WF-HABIT' '仓库维护' 'habit-gate-not-ready' '习惯与流程方案门禁未写「完成习惯登记或选定方案不等于项目已就绪」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-习惯与流程方案.md') '不得替人定主题' 'WF-HABIT' '仓库维护' 'habit-gate-no-theme' '习惯与流程方案门禁未写「不得替人定主题」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-习惯记录.md') '情形 P' 'WF-HABIT' '仓库维护' 'habit-tpl-case-p' '习惯记录模板未写「情形 P」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-我的流程.md') '情形 P' 'WF-PROCESS' '仓库维护' 'process-tpl-case-p' '我的流程模板未写「情形 P」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-流程方案候选.md') '按我自己输入的流程执行' 'WF-PROCESS' '仓库维护' 'scheme-tpl-custom' '流程方案候选模板未写「按我自己输入的流程执行」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-会话执行计划.md') '情形 P' 'WF-PROCESS' '仓库维护' 'plan-tpl-case-p' '会话执行计划模板未写「情形 P」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '完成习惯登记或选定方案不等于项目已就绪' 'WF-HABIT' '仓库维护' 'known-gaps-habit-not-ready' 'known-gaps 未写「完成习惯登记或选定方案不等于项目已就绪」'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '情形 P' 'WF-HABIT' '仓库维护' 'start-has-case-p' '启动工作流.md 未引用情形 P'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '请先输入你的日常习惯与流程' 'WF-HABIT' '仓库维护' 'start-habit-prompt' '启动工作流.md 未写「请先输入你的日常习惯与流程」'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '情形 P' 'WF-HABIT' '仓库维护' 'guide-has-case-p' '使用指南未新增情形 P'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Start-HabitProcess.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-habit-start' '使用指南未说明 Start-HabitProcess.ps1'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Set-HabitProcess.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-habit-set' '使用指南未说明 Set-HabitProcess.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Start-HabitProcess.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-habit-start' 'scripts/README.md 未说明 Start-HabitProcess.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Set-HabitProcess.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-habit-set' 'scripts/README.md 未说明 Set-HabitProcess.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'README.md') '情形 P' 'WF-HABIT' '仓库维护' 'readme-has-case-p' 'README.md 未引用情形 P'
  Test-TextHas (Join-Path $ProjectRoot 'README.md') '情形 O' 'WF-CONSENT' '仓库维护' 'readme-has-case-o-table' 'README.md 未引用情形 O'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '日常习惯与流程方案' 'WF-HABIT' '仓库维护' 'agents-has-habit' 'AGENTS.md 未写「日常习惯与流程方案」'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '按我自己输入的流程执行' 'WF-PROCESS' '仓库维护' 'agents-has-custom' 'AGENTS.md 未写「按我自己输入的流程执行」'
  Test-TextHas (Join-Path $ProjectRoot '新手引导.md') '情形 P' 'WF-HABIT' '仓库维护' 'onboarding-has-case-p' '新手引导.md 未写「情形 P」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/direction-picker/catalog.json') '日常习惯与流程方案' 'WF-DIRECTION' '仓库维护' 'catalog-has-habit-dir' '方向目录未包含「日常习惯与流程方案」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/workflow-direction-picker/SKILL.md') '日常习惯与流程方案' 'WF-DIRECTION' '仓库维护' 'picker-skill-has-habit' '方向选择技能未列出「日常习惯与流程方案」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Start-DirectionPicker.ps1') '方案已点名' 'WF-PROCESS' '仓库维护' 'picker-honors-scheme' 'Start-DirectionPicker.ps1 未写「方案已点名」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/New-ExternalAiHandoff.ps1') '日常习惯与流程方案' 'WF-HABIT' '仓库维护' 'handoff-habit-name' '交接脚本未包含「日常习惯与流程方案」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/New-ExternalAiHandoff.ps1') '请先输入你的日常习惯与流程' 'WF-HABIT' '仓库维护' 'handoff-habit-prompt' '交接脚本未包含「请先输入你的日常习惯与流程」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/New-ExternalAiHandoff.ps1') '按我自己输入的流程执行' 'WF-PROCESS' '仓库维护' 'handoff-custom-process' '交接脚本未包含「按我自己输入的流程执行」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/New-ExternalAiHandoff.ps1') '人工步骤 / 工作流暂无对应模块' 'WF-PROCESS' '仓库维护' 'handoff-unmatched' '交接脚本未包含「人工步骤 / 工作流暂无对应模块」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/skill.md') '日常习惯与流程方案' 'WF-HABIT' '仓库维护' 'handoff-pack-habit' '可携 skill.md 未写「日常习惯与流程方案」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/skill.md') '请先输入你的日常习惯与流程' 'WF-HABIT' '仓库维护' 'handoff-pack-habit-prompt' '可携 skill.md 未写「请先输入你的日常习惯与流程」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/protocol.md') '请先输入你的日常习惯与流程' 'WF-HABIT' '仓库维护' 'handoff-protocol-prompt' '外部交接协议未写「请先输入你的日常习惯与流程」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/protocol.md') '按我自己输入的流程执行' 'WF-PROCESS' '仓库维护' 'handoff-protocol-custom' '外部交接协议未写「按我自己输入的流程执行」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/backup-consent/protocol.md') '情形 P' 'WF-CONSENT' '仓库维护' 'backup-protocol-has-case-p' '备份协议未写备份询问之后进入情形 P'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/WikiClean.ps1') '待人工处理' 'WF-CLEAN' '仓库维护' 'clean-needs-human' 'WikiClean.ps1 未写「待人工处理」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/WikiClean.ps1') '这不是完整 MediaWiki 渲染器' 'WF-CLEAN' '仓库维护' 'clean-not-full-renderer' 'WikiClean.ps1 未写「这不是完整 MediaWiki 渲染器」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/WikiClean.ps1') '\[switch\]\$SelfTest' 'WF-CLEAN' '仓库维护' 'clean-SelfTest' 'WikiClean.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Get-WikiPageText.ps1') 'Write-WikiCleanDerived' 'WF-CLEAN' '仓库维护' 'fetch-writes-clean' 'Get-WikiPageText.ps1 未在取页后写出清洁派生文本'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Build-WikiExcerptIndex.ps1') 'Convert-WikiReadable' 'WF-CLEAN' '仓库维护' 'index-uses-readable-clean' 'Build-WikiExcerptIndex.ps1 未复用 Convert-WikiReadable'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Search-PlotText.ps1') '按记忆检索、打分、再请你确认' 'WF-SEARCH' '仓库维护' 'search-stable-name' 'Search-PlotText.ps1 未写「按记忆检索、打分、再请你确认」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Search-PlotText.ps1') '情形 Q' 'WF-SEARCH' '仓库维护' 'search-case-q' 'Search-PlotText.ps1 未写「情形 Q」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Search-PlotText.ps1') '本地未命中' 'WF-SEARCH' '仓库维护' 'search-miss-phrase' 'Search-PlotText.ps1 未写「本地未命中」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Search-PlotText.ps1') '草稿候选' 'WF-SEARCH' '仓库维护' 'search-draft-label' 'Search-PlotText.ps1 未写「草稿候选」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Search-PlotText.ps1') '未确认站点候选' 'WF-SEARCH' '仓库维护' 'search-site-unconfirmed' 'Search-PlotText.ps1 未写「未确认站点候选」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Search-PlotText.ps1') '完成检索不等于已校对' 'WF-SEARCH' '仓库维护' 'search-not-proofread' 'Search-PlotText.ps1 未写「完成检索不等于已校对」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Search-PlotText.ps1') '完成检索不等于可引用进成片' 'WF-SEARCH' '仓库维护' 'search-not-citable' 'Search-PlotText.ps1 未写「完成检索不等于可引用进成片」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Search-PlotText.ps1') '不得编造官方原文' 'WF-SEARCH' '仓库维护' 'search-no-invent' 'Search-PlotText.ps1 未写「不得编造官方原文」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Search-PlotText.ps1') '不得把模糊联想升级成官方设定' 'WF-SEARCH' '仓库维护' 'search-no-upgrade' 'Search-PlotText.ps1 未写「不得把模糊联想升级成官方设定」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Search-PlotText.ps1') '本面板不是 Unity/IMA 官方插件' 'WF-SEARCH' '仓库维护' 'search-not-plugin' 'Search-PlotText.ps1 未写「本面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Search-PlotText.ps1') '运行检索不得自动启动使用日志会话' 'WF-SEARCH' '仓库维护' 'search-no-auto-session' 'Search-PlotText.ps1 未写「运行检索不得自动启动使用日志会话」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Search-PlotText.ps1') '建议的下一步必须是工作流步骤，不是解读主题' 'WF-SEARCH' '仓库维护' 'search-next-is-step' 'Search-PlotText.ps1 未写「建议的下一步必须是工作流步骤，不是解读主题」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Search-PlotText.ps1') '\[switch\]\$WhatIf' 'WF-SEARCH' '仓库维护' 'search-WhatIf' 'Search-PlotText.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Search-PlotText.ps1') '\[switch\]\$SelfTest' 'WF-SEARCH' '仓库维护' 'search-SelfTest' 'Search-PlotText.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-SearchPick.ps1') '确认这条' 'WF-SEARCH' '仓库维护' 'pick-confirm-phrase' 'Set-SearchPick.ps1 未写「确认这条」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-SearchPick.ps1') '使用上次选定' 'WF-SEARCH' '仓库维护' 'pick-reuse-phrase' 'Set-SearchPick.ps1 未写「使用上次选定」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Build-PlotTextIndex.ps1') '情形 Q' 'WF-SEARCH' '仓库维护' 'index-case-q' 'Build-PlotTextIndex.ps1 未写「情形 Q」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/memory-search/protocol.md') '按记忆检索、打分、再请你确认' 'WF-SEARCH' '仓库维护' 'search-protocol-name' '检索协议未写「按记忆检索、打分、再请你确认」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/memory-search/protocol.md') '本地未命中' 'WF-SEARCH' '仓库维护' 'search-protocol-miss' '检索协议未写「本地未命中」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/memory-search/protocol.md') '不是每次启动都要问的步骤' 'WF-SEARCH' '仓库维护' 'search-protocol-ondemand' '检索协议未写「不是每次启动都要问的步骤」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/memory-search/phrases.md') '按记忆检索' 'WF-SEARCH' '仓库维护' 'search-phrases-start' '检索用语未写「按记忆检索」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/memory-search/phrases.md') '确认这条' 'WF-SEARCH' '仓库维护' 'search-phrases-confirm' '检索用语未写「确认这条」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/memory-search/phrases.md') '换一个查询' 'WF-SEARCH' '仓库维护' 'search-phrases-change' '检索用语未写「换一个查询」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/memory-search/phrases.md') '使用上次选定' 'WF-SEARCH' '仓库维护' 'search-phrases-reuse' '检索用语未写「使用上次选定」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/memory-search/panel.html') '按记忆检索、打分、再请你确认' 'WF-SEARCH' '仓库维护' 'search-panel-title' '检索面板未写「按记忆检索、打分、再请你确认」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/memory-search/panel.html') '本面板不是 Unity/IMA 官方插件' 'WF-SEARCH' '仓库维护' 'search-panel-not-plugin' '检索面板未写「本面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/memory-search/panel.html') 'lang="zh-Hans"' 'WF-SEARCH' '仓库维护' 'search-panel-lang' '检索面板未声明 lang="zh-Hans"'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/memory-search-retrieval/SKILL.md') '按记忆检索、打分、再请你确认' 'WF-SEARCH' '仓库维护' 'search-skill-name' '检索技能未写「按记忆检索、打分、再请你确认」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/memory-search-retrieval/SKILL.md') '完成检索不等于已校对' 'WF-SEARCH' '仓库维护' 'search-skill-not-proofread' '检索技能未写「完成检索不等于已校对」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/memory-search-retrieval/SKILL.md') '不得编造官方原文' 'WF-SEARCH' '仓库维护' 'search-skill-no-invent' '检索技能未写「不得编造官方原文」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/memory-search-retrieval/SKILL.md') '本面板不是 Unity/IMA 官方插件' 'WF-SEARCH' '仓库维护' 'search-skill-not-plugin' '检索技能未写「本面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-按记忆检索.md') '情形 Q' 'WF-SEARCH' '仓库维护' 'search-gate-case-q' '按记忆检索门禁未写「情形 Q」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-按记忆检索.md') '本地未命中' 'WF-SEARCH' '仓库维护' 'search-gate-miss' '按记忆检索门禁未写「本地未命中」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-按记忆检索.md') '完成检索不等于已校对' 'WF-SEARCH' '仓库维护' 'search-gate-not-proofread' '按记忆检索门禁未写「完成检索不等于已校对」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ImageAttributionBatch.ps1') '散图分类与归属文档' 'WF-ATTR' '仓库维护' 'attr-stable-name' 'Register-ImageAttributionBatch.ps1 未写「散图分类与归属文档」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ImageAttributionBatch.ps1') '情形 R' 'WF-ATTR' '仓库维护' 'attr-case-r' 'Register-ImageAttributionBatch.ps1 未写「情形 R」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ImageAttributionBatch.ps1') '不得编造归属或事件' 'WF-ATTR' '仓库维护' 'attr-no-invent' 'Register-ImageAttributionBatch.ps1 未写「不得编造归属或事件」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ImageAttributionBatch.ps1') '证据不足标未确认或待补' 'WF-ATTR' '仓库维护' 'attr-pending' 'Register-ImageAttributionBatch.ps1 未写「证据不足标未确认或待补」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ImageAttributionBatch.ps1') '完成散图归属不等于已校对' 'WF-ATTR' '仓库维护' 'attr-not-proofread' 'Register-ImageAttributionBatch.ps1 未写「完成散图归属不等于已校对」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ImageAttributionBatch.ps1') '完成散图归属不等于可引用进成片' 'WF-ATTR' '仓库维护' 'attr-not-citable' 'Register-ImageAttributionBatch.ps1 未写「完成散图归属不等于可引用进成片」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ImageAttributionBatch.ps1') '本面板不是 Unity/IMA 官方插件' 'WF-ATTR' '仓库维护' 'attr-not-plugin' 'Register-ImageAttributionBatch.ps1 未写「本面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ImageAttributionBatch.ps1') '运行本批登记不得自动启动使用日志会话' 'WF-ATTR' '仓库维护' 'attr-no-auto-session' 'Register-ImageAttributionBatch.ps1 未写「运行本批登记不得自动启动使用日志会话」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ImageAttributionBatch.ps1') '建议的下一步必须是工作流步骤，不是解读主题' 'WF-ATTR' '仓库维护' 'attr-next-is-step' 'Register-ImageAttributionBatch.ps1 未写「建议的下一步必须是工作流步骤，不是解读主题」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ImageAttributionBatch.ps1') '脚本不会上网，也不会调用模型' 'WF-ATTR' '仓库维护' 'attr-no-browse' 'Register-ImageAttributionBatch.ps1 未写「脚本不会上网，也不会调用模型」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ImageAttributionBatch.ps1') '\[switch\]\$WhatIf' 'WF-ATTR' '仓库维护' 'attr-WhatIf' 'Register-ImageAttributionBatch.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-ImageAttributionBatch.ps1') '\[switch\]\$SelfTest' 'WF-ATTR' '仓库维护' 'attr-SelfTest' 'Register-ImageAttributionBatch.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-ImageAttributionPick.ps1') '确认这条事件' 'WF-ATTR' '仓库维护' 'attr-pick-confirm' 'Set-ImageAttributionPick.ps1 未写「确认这条事件」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-ImageAttributionPick.ps1') '换一个事件查询' 'WF-ATTR' '仓库维护' 'attr-pick-change' 'Set-ImageAttributionPick.ps1 未写「换一个事件查询」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-ImageAttributionPick.ps1') '已由人选定' 'WF-ATTR' '仓库维护' 'attr-pick-selected' 'Set-ImageAttributionPick.ps1 未写「已由人选定」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/ImageAttribution.ps1') '情形 R' 'WF-ATTR' '仓库维护' 'attr-lib-case-r' 'ImageAttribution.ps1 未写「情形 R」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/image-attribution/protocol.md') '散图分类与归属文档' 'WF-ATTR' '仓库维护' 'attr-protocol-name' '归属协议未写「散图分类与归属文档」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/image-attribution/protocol.md') '本地/网络均未确认' 'WF-ATTR' '仓库维护' 'attr-protocol-miss' '归属协议未写「本地/网络均未确认」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/image-attribution/protocol.md') '不是每次启动都要问的步骤' 'WF-ATTR' '仓库维护' 'attr-protocol-ondemand' '归属协议未写「不是每次启动都要问的步骤」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/image-attribution/protocol.md') '未真正打开网页不得声称已核对' 'WF-ATTR' '仓库维护' 'attr-protocol-honest-fetch' '归属协议未写「未真正打开网页不得声称已核对」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/image-attribution/phrases.md') '散图分类与归属文档' 'WF-ATTR' '仓库维护' 'attr-phrases-start' '归属用语未写「散图分类与归属文档」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/image-attribution/phrases.md') '确认这条事件' 'WF-ATTR' '仓库维护' 'attr-phrases-confirm' '归属用语未写「确认这条事件」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/image-attribution/phrases.md') '换一个事件查询' 'WF-ATTR' '仓库维护' 'attr-phrases-change' '归属用语未写「换一个事件查询」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/image-attribution/panel.html') '散图分类与归属文档' 'WF-ATTR' '仓库维护' 'attr-panel-title' '归属面板未写「散图分类与归属文档」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/image-attribution/panel.html') '本面板不是 Unity/IMA 官方插件' 'WF-ATTR' '仓库维护' 'attr-panel-not-plugin' '归属面板未写「本面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/image-attribution/panel.html') 'lang="zh-Hans"' 'WF-ATTR' '仓库维护' 'attr-panel-lang' '归属面板未声明 lang="zh-Hans"'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/image-attribution-classify/SKILL.md') '散图分类与归属文档' 'WF-ATTR' '仓库维护' 'attr-skill-name' '归属技能未写「散图分类与归属文档」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/image-attribution-classify/SKILL.md') '完成散图归属不等于已校对' 'WF-ATTR' '仓库维护' 'attr-skill-not-proofread' '归属技能未写「完成散图归属不等于已校对」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/image-attribution-classify/SKILL.md') '不得编造归属或事件' 'WF-ATTR' '仓库维护' 'attr-skill-no-invent' '归属技能未写「不得编造归属或事件」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/image-attribution-classify/SKILL.md') '本面板不是 Unity/IMA 官方插件' 'WF-ATTR' '仓库维护' 'attr-skill-not-plugin' '归属技能未写「本面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-散图分类与归属.md') '情形 R' 'WF-ATTR' '仓库维护' 'attr-gate-case-r' '散图归属门禁未写「情形 R」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-散图分类与归属.md') '本地/网络均未确认' 'WF-ATTR' '仓库维护' 'attr-gate-miss' '散图归属门禁未写「本地/网络均未确认」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-散图分类与归属.md') '完成散图归属不等于已校对' 'WF-ATTR' '仓库维护' 'attr-gate-not-proofread' '散图归属门禁未写「完成散图归属不等于已校对」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-散图归属文档.md') '署名人/发布者' 'WF-ATTR' '仓库维护' 'attr-tpl-publisher' '归属文档模板未写「署名人/发布者」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-散图归属文档.md') '来源类型（网站/群）' 'WF-ATTR' '仓库维护' 'attr-tpl-source-type' '归属文档模板未写「来源类型（网站/群）」'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '散图分类与归属文档' 'WF-ATTR' '仓库维护' 'start-attr' '启动工作流.md 未写「散图分类与归属文档」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '散图分类与归属文档' 'WF-ATTR' '仓库维护' 'known-gaps-attr' 'known-gaps 未写「散图分类与归属文档」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/workflow-direction-picker/SKILL.md') '散图分类与归属文档（按需）' 'WF-ATTR' '仓库维护' 'picker-skill-attr' '方向选择技能未写「散图分类与归属文档（按需）」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/direction-picker/catalog.json') 'image-attribution' 'WF-ATTR' '仓库维护' 'catalog-attr-id' '方向目录未含 image-attribution'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '情形 R' 'WF-ATTR' '仓库维护' 'agents-case-r' 'AGENTS.md 未写「情形 R」'

  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '文案反查与封面建议' 'WF-COVER' '仓库维护' 'cover-stable-name' 'Register-CoverAdviceBatch.ps1 未写「文案反查与封面建议」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '情形 S' 'WF-COVER' '仓库维护' 'cover-case-s' 'Register-CoverAdviceBatch.ps1 未写「情形 S」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '文案反查封面建议' 'WF-COVER' '仓库维护' 'cover-mode-1' 'Register-CoverAdviceBatch.ps1 未写「文案反查封面建议」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '多版封面对照建议' 'WF-COVER' '仓库维护' 'cover-mode-2' 'Register-CoverAdviceBatch.ps1 未写「多版封面对照建议」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '不得编造官方原文' 'WF-COVER' '仓库维护' 'cover-no-invent' 'Register-CoverAdviceBatch.ps1 未写「不得编造官方原文」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '不得编造角色形象或官方配色' 'WF-COVER' '仓库维护' 'cover-no-color' 'Register-CoverAdviceBatch.ps1 未写「不得编造角色形象或官方配色」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '证据不足标未确认或待补' 'WF-COVER' '仓库维护' 'cover-pending' 'Register-CoverAdviceBatch.ps1 未写「证据不足标未确认或待补」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '完成封面建议不等于已校对' 'WF-COVER' '仓库维护' 'cover-not-proofread' 'Register-CoverAdviceBatch.ps1 未写「完成封面建议不等于已校对」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '完成封面建议不等于可引用进成片' 'WF-COVER' '仓库维护' 'cover-not-citable' 'Register-CoverAdviceBatch.ps1 未写「完成封面建议不等于可引用进成片」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '完成封面建议不等于已定主题' 'WF-COVER' '仓库维护' 'cover-not-theme' 'Register-CoverAdviceBatch.ps1 未写「完成封面建议不等于已定主题」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '完成封面建议不等于已制作封面' 'WF-COVER' '仓库维护' 'cover-not-produced' 'Register-CoverAdviceBatch.ps1 未写「完成封面建议不等于已制作封面」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '工作流不剪辑、不导出成品封面' 'WF-COVER' '仓库维护' 'cover-no-export' 'Register-CoverAdviceBatch.ps1 未写「工作流不剪辑、不导出成品封面」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '本面板不是 Unity/IMA 官方插件' 'WF-COVER' '仓库维护' 'cover-not-plugin' 'Register-CoverAdviceBatch.ps1 未写「本面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '运行本批登记不得自动启动使用日志会话' 'WF-COVER' '仓库维护' 'cover-no-auto-session' 'Register-CoverAdviceBatch.ps1 未写「运行本批登记不得自动启动使用日志会话」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '建议的下一步必须是工作流步骤，不是解读主题' 'WF-COVER' '仓库维护' 'cover-next-is-step' 'Register-CoverAdviceBatch.ps1 未写「建议的下一步必须是工作流步骤，不是解读主题」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '脚本不会上网，也不会调用模型' 'WF-COVER' '仓库维护' 'cover-no-browse' 'Register-CoverAdviceBatch.ps1 未写「脚本不会上网，也不会调用模型」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '\[switch\]\$WhatIf' 'WF-COVER' '仓库维护' 'cover-WhatIf' 'Register-CoverAdviceBatch.ps1 缺少 -WhatIf'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Register-CoverAdviceBatch.ps1') '\[switch\]\$SelfTest' 'WF-COVER' '仓库维护' 'cover-SelfTest' 'Register-CoverAdviceBatch.ps1 缺少 -SelfTest'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-CoverAdvicePick.ps1') '确认这个封面' 'WF-COVER' '仓库维护' 'cover-pick-confirm-cover' 'Set-CoverAdvicePick.ps1 未写「确认这个封面」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-CoverAdvicePick.ps1') '确认这条设定' 'WF-COVER' '仓库维护' 'cover-pick-confirm-setting' 'Set-CoverAdvicePick.ps1 未写「确认这条设定」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-CoverAdvicePick.ps1') '换一个查询' 'WF-COVER' '仓库维护' 'cover-pick-change' 'Set-CoverAdvicePick.ps1 未写「换一个查询」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/Set-CoverAdvicePick.ps1') '已由人选定' 'WF-COVER' '仓库维护' 'cover-pick-selected' 'Set-CoverAdvicePick.ps1 未写「已由人选定」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/CoverAdvice.ps1') '情形 S' 'WF-COVER' '仓库维护' 'cover-lib-case-s' 'CoverAdvice.ps1 未写「情形 S」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/CoverAdvice.ps1') '热度只记录实际看到的公开可见指标' 'WF-COVER' '仓库维护' 'cover-lib-heat' 'CoverAdvice.ps1 未写「热度只记录实际看到的公开可见指标」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/CoverAdvice.ps1') '用户画像未确认' 'WF-COVER' '仓库维护' 'cover-lib-portrait' 'CoverAdvice.ps1 未写「用户画像未确认」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/cover-advice/protocol.md') '文案反查与封面建议' 'WF-COVER' '仓库维护' 'cover-protocol-name' '封面建议协议未写「文案反查与封面建议」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/cover-advice/protocol.md') '本地/网络均未确认' 'WF-COVER' '仓库维护' 'cover-protocol-miss' '封面建议协议未写「本地/网络均未确认」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/cover-advice/protocol.md') '不是每次启动都要问的步骤' 'WF-COVER' '仓库维护' 'cover-protocol-ondemand' '封面建议协议未写「不是每次启动都要问的步骤」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/cover-advice/protocol.md') '未真正打开网页不得声称已核对' 'WF-COVER' '仓库维护' 'cover-protocol-honest-fetch' '封面建议协议未写「未真正打开网页不得声称已核对」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/cover-advice/protocol.md') '不得绕过登录墙' 'WF-COVER' '仓库维护' 'cover-protocol-no-login' '封面建议协议未写「不得绕过登录墙」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/cover-advice/protocol.md') '封面建议是包装建议，不是主题决定' 'WF-COVER' '仓库维护' 'cover-protocol-packaging' '封面建议协议未写「封面建议是包装建议，不是主题决定」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/cover-advice/phrases.md') '文案反查与封面建议' 'WF-COVER' '仓库维护' 'cover-phrases-start' '封面建议用语未写「文案反查与封面建议」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/cover-advice/phrases.md') '确认这个封面' 'WF-COVER' '仓库维护' 'cover-phrases-confirm' '封面建议用语未写「确认这个封面」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/cover-advice/phrases.md') '换一个查询' 'WF-COVER' '仓库维护' 'cover-phrases-change' '封面建议用语未写「换一个查询」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/cover-advice/panel.html') '文案反查与封面建议' 'WF-COVER' '仓库维护' 'cover-panel-title' '封面建议面板未写「文案反查与封面建议」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/cover-advice/panel.html') '本面板不是 Unity/IMA 官方插件' 'WF-COVER' '仓库维护' 'cover-panel-not-plugin' '封面建议面板未写「本面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/cover-advice/panel.html') 'lang="zh-Hans"' 'WF-COVER' '仓库维护' 'cover-panel-lang' '封面建议面板未声明 lang="zh-Hans"'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/cover-advice-suggest/SKILL.md') '文案反查与封面建议' 'WF-COVER' '仓库维护' 'cover-skill-name' '封面建议技能未写「文案反查与封面建议」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/cover-advice-suggest/SKILL.md') '完成封面建议不等于已校对' 'WF-COVER' '仓库维护' 'cover-skill-not-proofread' '封面建议技能未写「完成封面建议不等于已校对」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/cover-advice-suggest/SKILL.md') '不得编造官方原文' 'WF-COVER' '仓库维护' 'cover-skill-no-invent' '封面建议技能未写「不得编造官方原文」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/cover-advice-suggest/SKILL.md') '本面板不是 Unity/IMA 官方插件' 'WF-COVER' '仓库维护' 'cover-skill-not-plugin' '封面建议技能未写「本面板不是 Unity/IMA 官方插件」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-文案反查与封面建议.md') '情形 S' 'WF-COVER' '仓库维护' 'cover-gate-case-s' '封面建议门禁未写「情形 S」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-文案反查与封面建议.md') '本地/网络均未确认' 'WF-COVER' '仓库维护' 'cover-gate-miss' '封面建议门禁未写「本地/网络均未确认」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-文案反查与封面建议.md') '完成封面建议不等于已校对' 'WF-COVER' '仓库维护' 'cover-gate-not-proofread' '封面建议门禁未写「完成封面建议不等于已校对」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/门禁-文案反查与封面建议.md') '热度只记录实际看到的公开可见指标' 'WF-COVER' '仓库维护' 'cover-gate-heat' '封面建议门禁未写「热度只记录实际看到的公开可见指标」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-封面建议.md') '元素建议' 'WF-COVER' '仓库维护' 'cover-tpl-elements' '封面建议模板未写「元素建议」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-封面建议.md') '构图建议' 'WF-COVER' '仓库维护' 'cover-tpl-layout' '封面建议模板未写「构图建议」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-封面建议.md') '颜色搭配建议' 'WF-COVER' '仓库维护' 'cover-tpl-color' '封面建议模板未写「颜色搭配建议」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-多版封面对照.md') '公开热度（仅实际看到的）' 'WF-COVER' '仓库维护' 'cover-tpl-heat' '多版封面对照模板未写「公开热度（仅实际看到的）」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-热度与用户画像记录.md') '用户画像未确认' 'WF-COVER' '仓库维护' 'cover-tpl-portrait' '热度与用户画像模板未写「用户画像未确认」'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '文案反查与封面建议' 'WF-COVER' '仓库维护' 'start-cover' '启动工作流.md 未写「文案反查与封面建议」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '文案反查与封面建议' 'WF-COVER' '仓库维护' 'known-gaps-cover' 'known-gaps 未写「文案反查与封面建议」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/workflow-direction-picker/SKILL.md') '文案反查与封面建议（按需）' 'WF-COVER' '仓库维护' 'picker-skill-cover' '方向选择技能未写「文案反查与封面建议（按需）」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/direction-picker/catalog.json') 'cover-advice' 'WF-COVER' '仓库维护' 'catalog-cover-id' '方向目录未含 cover-advice'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '情形 S' 'WF-COVER' '仓库维护' 'agents-case-s' 'AGENTS.md 未写「情形 S」'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '情形 S' 'WF-COVER' '仓库维护' 'guide-has-case-s' '使用指南未新增情形 S'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Register-CoverAdviceBatch.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-cover' '使用指南未说明 Register-CoverAdviceBatch.ps1'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Set-CoverAdvicePick.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-cover-pick' '使用指南未说明 Set-CoverAdvicePick.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Register-CoverAdviceBatch.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-cover' 'scripts/README.md 未说明 Register-CoverAdviceBatch.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'README.md') '情形 S' 'WF-COVER' '仓库维护' 'readme-has-case-s' 'README.md 未引用情形 S'
  Test-TextHas (Join-Path $ProjectRoot 'packs/direction-picker/catalog.json') '文案反查与封面建议（按需）' 'WF-DIRECTION' '仓库维护' 'catalog-has-cover-dir' '方向目录未包含「文案反查与封面建议（按需）」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/HabitProcess.ps1') '封面建议' 'WF-HABIT' '仓库维护' 'habit-has-cover-advice' 'HabitProcess.ps1 未区分「封面建议」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/HabitProcess.ps1') '剪映里做封面' 'WF-HABIT' '仓库维护' 'habit-has-manual-cover' 'HabitProcess.ps1 未保留「剪映里做封面」人工步骤'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '0\.57' 'WF-COVER' '仓库维护' 'start-has-057' '启动工作流.md 未写按需 0.57'

  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-按记忆检索作业卡.md') '情形 Q' 'WF-SEARCH' '仓库维护' 'search-card-case-q' '按记忆检索作业卡模板未写「情形 Q」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-检索候选列表.md') '情形 Q' 'WF-SEARCH' '仓库维护' 'search-cand-case-q' '检索候选列表模板未写「情形 Q」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-检索选定记录.md') '情形 Q' 'WF-SEARCH' '仓库维护' 'search-pick-case-q' '检索选定记录模板未写「情形 Q」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md') '完成检索不等于已校对' 'WF-SEARCH' '仓库维护' 'known-gaps-search-not-proofread' 'known-gaps 未写「完成检索不等于已校对」'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '情形 Q' 'WF-SEARCH' '仓库维护' 'start-has-case-q' '启动工作流.md 未引用情形 Q'
  Test-TextHas (Join-Path $ProjectRoot '启动工作流.md') '不是每次启动都要问的步骤' 'WF-SEARCH' '仓库维护' 'start-search-ondemand' '启动工作流.md 未写检索「不是每次启动都要问的步骤」'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') '情形 Q' 'WF-SEARCH' '仓库维护' 'guide-has-case-q' '使用指南未新增情形 Q'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Search-PlotText.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-search' '使用指南未说明 Search-PlotText.ps1'
  Test-TextHas (Join-Path $ProjectRoot '使用指南.md') 'Set-SearchPick.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'guide-lists-pick' '使用指南未说明 Set-SearchPick.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/README.md') 'Search-PlotText.ps1' 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'scripts-readme-lists-search' 'scripts/README.md 未说明 Search-PlotText.ps1'
  Test-TextHas (Join-Path $ProjectRoot 'README.md') '情形 Q' 'WF-SEARCH' '仓库维护' 'readme-has-case-q' 'README.md 未引用情形 Q'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '按记忆检索、打分、再请你确认' 'WF-SEARCH' '仓库维护' 'agents-has-search' 'AGENTS.md 未写「按记忆检索、打分、再请你确认」'
  Test-TextHas (Join-Path $ProjectRoot '新手引导.md') '情形 Q' 'WF-SEARCH' '仓库维护' 'onboarding-has-case-q' '新手引导.md 未写「情形 Q」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/direction-picker/catalog.json') '按记忆检索原文（考据，按需）' 'WF-DIRECTION' '仓库维护' 'catalog-has-search-dir' '方向目录未包含「按记忆检索原文（考据，按需）」'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/production/workflow-direction-picker/SKILL.md') '按记忆检索原文（考据，按需）' 'WF-DIRECTION' '仓库维护' 'picker-skill-has-search' '方向选择技能未列出「按记忆检索原文（考据，按需）」'
  Test-TextHas (Join-Path $ProjectRoot 'scripts/New-ExternalAiHandoff.ps1') '按记忆检索、打分、再请你确认' 'WF-SEARCH' '仓库维护' 'handoff-search-name' '交接脚本未包含「按记忆检索、打分、再请你确认」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/skill.md') '按记忆检索、打分、再请你确认' 'WF-SEARCH' '仓库维护' 'handoff-pack-search' '可携 skill.md 未写「按记忆检索、打分、再请你确认」'
  Test-TextHas (Join-Path $ProjectRoot 'packs/external-ai/protocol.md') '按记忆检索、打分、再请你确认' 'WF-SEARCH' '仓库维护' 'handoff-protocol-search' '外部交接协议未写「按记忆检索、打分、再请你确认」'






  Test-TextHas (Join-Path $ProjectRoot 'packs/site-profiles/README.md') '不能自动上传' 'WF-COMPILE' '仓库维护' 'site-profiles-no-upload' '站点档案说明未写「不能自动上传」'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/README.md') 'AGENTS\.md' 'WF-AUTHORITY-DOC' '仓库维护' 'authority-has-AGENTS' 'Docs/README.md 未给出 AGENTS 权威顺序'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/README.md') 'Architecture' 'WF-AUTHORITY-DOC' '仓库维护' 'authority-has-Architecture' 'Docs/README.md 权威顺序缺少 Architecture'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/README.md') 'Current' 'WF-AUTHORITY-DOC' '仓库维护' 'authority-has-Current' 'Docs/README.md 权威顺序缺少 Current'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/README.md') 'Plans' 'WF-AUTHORITY-DOC' '仓库维护' 'authority-has-Plans' 'Docs/README.md 权威顺序缺少 Plans'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/README.md') 'IterationLogs' 'WF-AUTHORITY-DOC' '仓库维护' 'authority-has-IterationLogs' 'Docs/README.md 权威顺序缺少 IterationLogs'

  $start=Join-Path $ProjectRoot '启动工作流.md'
  Test-TextHas $start 'ACTIVE-CONSTRAINTS' 'WF-START-ENTRY' '仓库维护' 'start-echo-constraints' '启动工作流.md 未要求回显 ACTIVE-CONSTRAINTS'
  Test-TextHas $start '用户确认' 'WF-START-ENTRY' '仓库维护' 'start-requires-user-confirm' '启动工作流.md 未写明用户确认'
  Test-TextHas $start '必须停' 'WF-START-ENTRY' '仓库维护' 'start-requires-stop' '启动工作流.md 未写明必须停下来等用户'

  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/阅读与解读/模板-逐节初看笔记.md') '复读补注' 'WF-TEMPLATE-SEPARATION' '仓库维护' 'first-pass-has-reread-section' '逐节初看笔记模板缺少复读补注栏'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/阅读与解读/模板-逐节初看笔记.md') '禁止写入上方初看栏' 'WF-TEMPLATE-SEPARATION' '仓库维护' 'first-pass-forbids-reread-bleed' '逐节初看笔记模板未禁止后见写入初看栏'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/阅读与解读/模板-章节滚动综合.md') '不是证据' 'WF-TEMPLATE-SEPARATION' '仓库维护' 'synthesis-not-evidence' '章节滚动综合模板未声明不是证据'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/多模态接入/模板-PV初看感受.md') '复读补注' 'WF-TEMPLATE-SEPARATION' '仓库维护' 'pv-first-pass-has-reread' 'PV 初看感受模板缺少复读补注栏'

  Test-TextHas (Join-Path $ProjectRoot 'Docs/Archive/README.md') '归档' 'WF-ARCHIVE-DOC' '仓库维护' 'archive-doc-present' 'Archive/README.md 缺少归档说明'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Archive/README.md') '10' 'WF-ARCHIVE-DOC' '仓库维护' 'archive-threshold-present' 'Archive/README.md 未写大约 10 条日志的归档阈值'
  Test-FileExists (Join-Path $ProjectRoot 'Docs/Archive/INDEX.md') 'WF-ARCHIVE-DOC' '仓库维护' 'repo:Docs/Archive/INDEX.md'

  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/阅读与解读/模板-AI产出可追溯.md') '模型' 'WF-PROVENANCE-TEMPLATE' '仓库维护' 'provenance-has-model' '可追溯模板缺少模型字段'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/阅读与解读/模板-AI产出可追溯.md') '提示要点' 'WF-PROVENANCE-TEMPLATE' '仓库维护' 'provenance-has-prompt' '可追溯模板缺少提示要点'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/阅读与解读/模板-AI单次交互任务卡.md') '非目标' 'WF-TASK-CARD' '仓库维护' 'task-card-has-nongoal' '任务卡模板缺少非目标'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/阅读与解读/模板-AI单次交互任务卡.md') '验收标准' 'WF-TASK-CARD' '仓库维护' 'task-card-has-acceptance' '任务卡模板缺少验收标准'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/阅读与解读/模板-AI单次交互任务卡.md') '风险' 'WF-TASK-CARD' '仓库维护' 'task-card-has-risk' '任务卡模板缺少风险'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/阅读与解读/模板-AI单次交互任务卡.md') '是否需用户批准' 'WF-TASK-CARD' '仓库维护' 'task-card-has-approval' '任务卡模板缺少是否需用户批准'

  Test-TextHas (Join-Path $ProjectRoot 'MySkills/super-powers/iteration-governor/SKILL.md') '用户确认' 'WF-ITERATION-DOC' '仓库维护' 'iteration-governor-has-confirm' 'iteration-governor 未写用户确认'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/super-powers/iteration-governor/SKILL.md') '计划写完必须停' 'WF-ITERATION-DOC' '仓库维护' 'iteration-governor-has-plan-stop' 'iteration-governor 未写计划写完必须停'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/super-powers/verification-gate/SKILL.md') 'no-pretend-watch' 'WF-ITERATION-DOC' '仓库维护' 'verification-gate-hooks-watch' 'verification-gate 未对接 no-pretend-watch'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/super-powers/verification-gate/SKILL.md') '新鲜证据' 'WF-ITERATION-DOC' '仓库维护' 'verification-gate-fresh-evidence' 'verification-gate 未要求新鲜证据'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/super-powers/planning-flow/SKILL.md') '等待用户确认' 'WF-ITERATION-DOC' '仓库维护' 'planning-flow-waits' 'planning-flow 未要求等待用户确认'
  Test-TextHas (Join-Path $ProjectRoot 'MySkills/super-powers/review-loop/SKILL.md') '不得假装已经并行' 'WF-ITERATION-DOC' '仓库维护' 'review-loop-no-fake-parallel' 'review-loop 未禁止假装已并行'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Templates/模板-迭代日志.md') '待用户确认' 'WF-ITERATION-DOC' '仓库维护' 'iteration-log-template-confirm' '迭代日志模板缺少待用户确认'
  Test-TextHas (Join-Path $ProjectRoot 'Docs/Plans/README.md') '等待用户确认' 'WF-ITERATION-DOC' '仓库维护' 'plans-readme-waits' 'Plans/README.md 未要求等待用户确认'
  Test-TextHas (Join-Path $ProjectRoot 'AGENTS.md') '权威顺序' 'WF-AUTHORITY-DOC' '仓库维护' 'agents-has-authority-order' 'AGENTS.md 未写文档权威顺序'

  $paramDocs=@('README.md','使用指南.md','scripts/README.md','启动工作流.md','Docs/Architecture/写入权限与证据边界.md')
  foreach($lr in $paramDocs){
    $p=Join-Path $ProjectRoot $lr
    $c=Get-Utf8 $p
    if($null -eq $c){ continue }
    $wrong = [regex]::Matches($c, '(?m)Validate-Workflow\.ps1[^\r\n]*-(WorkflowRoot|Target)\b')
    if($wrong.Count -gt 0){ Write-Check FAIL 'WF-SCRIPT-PARAM-DOC' '仓库维护' ("doc-uses-wrong-param-in-command:"+$lr) }
    else { Write-Check PASS 'WF-SCRIPT-PARAM-DOC' '仓库维护' ("doc-no-wrong-params:"+$lr) }
  }
  foreach($lr in @('使用指南.md','scripts/README.md')){
    $c=Get-Utf8 (Join-Path $ProjectRoot $lr)
    if($c -match '-ProjectRoot' -and $c -match '-Mode'){ Write-Check PASS 'WF-SCRIPT-PARAM-DOC' '仓库维护' ("doc-has-real-params:"+$lr) }
    else { Write-Check FAIL 'WF-SCRIPT-PARAM-DOC' '仓库维护' ("doc-missing-ProjectRoot-or-Mode:"+$lr) }
  }
  $self=Get-Utf8 (Join-Path $ProjectRoot 'scripts/Validate-Workflow.ps1')
  if($self -match '\[string\]\$ProjectRoot' -and $self -match '\[ValidateSet\("auto","repo","project","sample"\)\]' -and $self -notmatch '\[string\]\$WorkflowRoot' -and $self -notmatch '\[string\]\$Target'){
    Write-Check PASS 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'script-params-are-ProjectRoot-and-Mode'
  } else {
    Write-Check FAIL 'WF-SCRIPT-PARAM-DOC' '仓库维护' 'script-params-unexpected'
  }

  Test-Labels (Join-Path $ProjectRoot 'Docs/Current/project-fingerprint.md') @(
    '仓库名称','项目根目录','版本','时区','定位','目标','事实分级口径','不写明就会写错'
  ) 'WF-FINGERPRINT-FIELD' '仓库维护' 'repo-fingerprint'
  Test-ActiveConstraints (Join-Path $ProjectRoot 'Docs/Current/session-active.md') $requiredConstraintIds 'WF-ACTIVE-CONSTRAINTS' '仓库维护' 'repo-session'
}

$isProj=($Mode -in @('project','sample')) -or (Test-Path -LiteralPath (Join-Path $ProjectRoot '01-项目简报.md'))
if($isProj -and $Mode -ne 'repo'){
  foreach($r in @('00-project-fingerprint.md','01-项目简报.md','session-active.md')){
    $p=Join-Path $ProjectRoot $r
    if(Test-Path -LiteralPath $p){ Write-Check PASS 'WF-REPO-MISSING' '项目填写' ("project:"+$r) }
    else { Write-Check WARN 'WF-REPO-MISSING' '项目填写' ("optional-missing:"+$r) }
  }
  foreach($r in @('intake/输入登记.md','intake/材料清单.md','reading/覆盖度表.md','reading/断点.md')){
    $p=Join-Path $ProjectRoot $r
    if(Test-Path -LiteralPath $p){ Write-Check PASS 'WF-REPO-MISSING' '项目填写' ("intake-or-reading:"+$r) }
    else { Write-Check WARN 'WF-REPO-MISSING' '项目填写' ("missing:"+$r) }
  }

  $ostSampleCard=Join-Path $ProjectRoot 'intake\derived\onscreen-text\MED-OST-001\提取卡.md'
  $ostSampleTable=Join-Path $ProjectRoot 'intake\derived\onscreen-text\MED-OST-001\出字时段核验表.md'
  $ostSkelCard=Join-Path $ProjectRoot 'intake\derived\onscreen-text\_PLACEHOLDER\提取卡.md'
  $ostSkelTable=Join-Path $ProjectRoot 'intake\derived\onscreen-text\_PLACEHOLDER\出字时段核验表.md'
  if(Test-Path -LiteralPath $ostSampleCard){
    Test-TextHas $ostSampleCard '抽帧密度' 'WF-OST-TEXT' '项目填写' 'sample-ost-card-density' '样例画面文字提取卡缺少抽帧密度'
    Test-TextHas $ostSampleCard 'PARTIAL' 'WF-OST-TEXT' '项目填写' 'sample-ost-card-partial' '样例无真实视频时提取卡应标 PARTIAL'
    Test-TextHas $ostSampleTable '确认无字' 'WF-OST-TEXT' '项目填写' 'sample-ost-table-blank' '样例出字核验表缺少空白段「确认无字」'
    Test-TextHas $ostSampleTable 'OST-001' 'WF-OST-TEXT' '项目填写' 'sample-ost-table-ids' '样例出字核验表缺少出字条目'
  } elseif($Mode -eq 'sample'){
    Write-Check FAIL 'WF-OST-TEXT' '项目填写' 'sample-missing-onscreen-text-card'
  }
  if(Test-Path -LiteralPath $ostSkelCard){
    Test-TextHas $ostSkelCard 'PENDING_HUMAN' 'WF-OST-TEXT' '项目填写' 'skeleton-ost-placeholder' '项目骨架画面文字占位缺少 PENDING_HUMAN'
    if(Test-Path -LiteralPath $ostSkelTable){ Write-Check PASS 'WF-OST-TEXT' '项目填写' 'skeleton-ost-table-present' }
    else { Write-Check FAIL 'WF-OST-TEXT' '项目填写' 'skeleton-missing-onscreen-text-table' }
  } elseif($Mode -eq 'project'){
    Write-Check FAIL 'WF-OST-TEXT' '项目填写' 'skeleton-missing-onscreen-text-placeholder'
  }

  $sxCard=Join-Path $ProjectRoot 'intake\derived\excerpts\SX-001\登记.md'
  $sxTrans=Join-Path $ProjectRoot 'intake\derived\excerpts\SX-001\转写校对卡.md'
  $sxCov=Join-Path $ProjectRoot 'reading\选段覆盖度.md'
  $sxSkel=Join-Path $ProjectRoot 'intake\derived\excerpts\_PLACEHOLDER\登记.md'
  if(Test-Path -LiteralPath $sxCard){
    Test-TextHas $sxCard '不得标成该章或该页已完整获取' 'WF-EXCERPT' '项目填写' 'sample-excerpt-forbids-fulltext' '样例选段登记未禁止宣称全文'
    Test-TextHas $sxTrans '演示占位' 'WF-EXCERPT' '项目填写' 'sample-excerpt-placeholder-status' '样例无真实像素时转写卡应标明演示占位'
    Test-TextHas $sxCov '已有选段（未宣称全文）' 'WF-EXCERPT' '项目填写' 'sample-excerpt-coverage-partial' '样例选段覆盖度缺少「已有选段（未宣称全文）」'
    Test-TextHas $sxCov '尚无选段' 'WF-EXCERPT' '项目填写' 'sample-excerpt-coverage-vocab-none' '样例选段覆盖度应包含「尚无选段」'
    Test-TextHas $sxCov '已有完整文本' 'WF-EXCERPT' '项目填写' 'sample-excerpt-coverage-full' '样例选段覆盖度缺少「已有完整文本」'
  } elseif($Mode -eq 'sample'){
    Write-Check FAIL 'WF-EXCERPT' '项目填写' 'sample-missing-excerpt-card'
  }
  if(Test-Path -LiteralPath $sxSkel){
    Test-TextHas $sxSkel '不得标成该章或该页已完整获取' 'WF-EXCERPT' '项目填写' 'skeleton-excerpt-placeholder' '项目骨架选段占位缺少不得宣称全文'
    if(Test-Path -LiteralPath $sxCov){
      Test-TextHas $sxCov '尚无选段' 'WF-EXCERPT' '项目填写' 'skeleton-excerpt-coverage' '项目骨架选段覆盖度缺少尚无选段'
    } else { Write-Check FAIL 'WF-EXCERPT' '项目填写' 'skeleton-missing-excerpt-coverage' }
  } elseif($Mode -eq 'project'){
    Write-Check FAIL 'WF-EXCERPT' '项目填写' 'skeleton-missing-excerpt-placeholder'
  }

  $hoCard=Join-Path $ProjectRoot 'intake\derived\handoff\HO-001\交接指令卡.md'
  $hoBack=Join-Path $ProjectRoot 'intake\derived\handoff\HO-001\回贴记录.md'
  $hoSkel=Join-Path $ProjectRoot 'intake\derived\handoff\_PLACEHOLDER\交接指令卡.md'
  if(Test-Path -LiteralPath $hoCard){
    Test-TextHas $hoCard '把这句话发给你的 AI 工具' 'WF-HANDOFF' '项目填写' 'sample-handoff-lead' '样例交接指令卡未包含「把这句话发给你的 AI 工具」'
    Test-TextHas $hoCard '不得替用户定主题' 'WF-HANDOFF' '项目填写' 'sample-handoff-no-theme' '样例交接指令卡未写「不得替用户定主题」'
    Test-TextHas $hoCard '不能自动写回 IMA' 'WF-HANDOFF' '项目填写' 'sample-handoff-no-ima' '样例交接指令卡未写「不能自动写回 IMA」'
    Test-TextHas $hoCard '这不是官方插件' 'WF-HANDOFF' '项目填写' 'sample-handoff-not-plugin' '样例交接指令卡未写「这不是官方插件」'
    if(Test-Path -LiteralPath $hoBack){ Write-Check PASS 'WF-HANDOFF' '项目填写' 'sample-handoff-pasteback-present' }
    else { Write-Check FAIL 'WF-HANDOFF' '项目填写' 'sample-missing-handoff-pasteback' }
  } elseif($Mode -eq 'sample'){
    Write-Check FAIL 'WF-HANDOFF' '项目填写' 'sample-missing-handoff-card'
  }
  if(Test-Path -LiteralPath $hoSkel){
    Test-TextHas $hoSkel '把这句话发给你的 AI 工具' 'WF-HANDOFF' '项目填写' 'skeleton-handoff-lead' '项目骨架交接占位未包含「把这句话发给你的 AI 工具」'
    Test-TextHas $hoSkel '不得替用户定主题' 'WF-HANDOFF' '项目填写' 'skeleton-handoff-no-theme' '项目骨架交接占位未写「不得替用户定主题」'
    Test-TextHas $hoSkel '不能自动写回 IMA' 'WF-HANDOFF' '项目填写' 'skeleton-handoff-no-ima' '项目骨架交接占位未写「不能自动写回 IMA」'
    Test-TextHas $hoSkel '这不是官方插件' 'WF-HANDOFF' '项目填写' 'skeleton-handoff-not-plugin' '项目骨架交接占位未写「这不是官方插件」'
  } elseif($Mode -eq 'project'){
    Write-Check FAIL 'WF-HANDOFF' '项目填写' 'skeleton-missing-handoff-placeholder'
  }

  $pcCard=Join-Path $ProjectRoot 'intake\derived\plot-compile\PC-001\作业卡.md'
  $pcLed=Join-Path $ProjectRoot 'intake\derived\plot-compile\PC-001\覆盖台账.md'
  $pcSkel=Join-Path $ProjectRoot 'intake\derived\plot-compile\_PLACEHOLDER\作业卡.md'
  $pcSkelLed=Join-Path $ProjectRoot 'intake\derived\plot-compile\_PLACEHOLDER\覆盖台账.md'
  if(Test-Path -LiteralPath $pcCard){
    Test-TextHas $pcCard '不得把选段标成全文' 'WF-COMPILE' '项目填写' 'sample-compile-no-excerpt' '样例汇编作业卡未写「不得把选段标成全文」'
    Test-TextHas $pcCard '不能自动上传' 'WF-COMPILE' '项目填写' 'sample-compile-no-upload' '样例汇编作业卡未写「不能自动上传」'
    Test-TextHas $pcCard '情形 H' 'WF-COMPILE' '项目填写' 'sample-compile-case-h' '样例汇编作业卡未写「情形 H」'
    Test-TextHas $pcLed '尚无' 'WF-COMPILE' '项目填写' 'sample-compile-ledger-none' '样例覆盖台账缺少「尚无」'
    Test-TextHas $pcLed '部分' 'WF-COMPILE' '项目填写' 'sample-compile-ledger-partial' '样例覆盖台账缺少「部分」'
    Test-TextHas $pcLed '已齐备待校对' 'WF-COMPILE' '项目填写' 'sample-compile-ledger-ready' '样例覆盖台账缺少「已齐备待校对」'
    Test-TextHas $pcLed '已校对完整' 'WF-COMPILE' '项目填写' 'sample-compile-ledger-proofed' '样例覆盖台账缺少「已校对完整」'
    Test-TextHas $pcLed '不得把选段标成全文' 'WF-COMPILE' '项目填写' 'sample-compile-ledger-no-excerpt' '样例覆盖台账未写「不得把选段标成全文」'
  } elseif($Mode -eq 'sample'){
    Write-Check FAIL 'WF-COMPILE' '项目填写' 'sample-missing-compile-card'
  }
  if(Test-Path -LiteralPath $pcSkel){
    Test-TextHas $pcSkel '不得把选段标成全文' 'WF-COMPILE' '项目填写' 'skeleton-compile-no-excerpt' '项目骨架汇编占位未写「不得把选段标成全文」'
    Test-TextHas $pcSkel '不能自动上传' 'WF-COMPILE' '项目填写' 'skeleton-compile-no-upload' '项目骨架汇编占位未写「不能自动上传」'
    if(Test-Path -LiteralPath $pcSkelLed){
      Test-TextHas $pcSkelLed '尚无' 'WF-COMPILE' '项目填写' 'skeleton-compile-ledger-none' '项目骨架覆盖台账缺少「尚无」'
      Test-TextHas $pcSkelLed '部分' 'WF-COMPILE' '项目填写' 'skeleton-compile-ledger-partial' '项目骨架覆盖台账缺少「部分」'
      Test-TextHas $pcSkelLed '已齐备待校对' 'WF-COMPILE' '项目填写' 'skeleton-compile-ledger-ready' '项目骨架覆盖台账缺少「已齐备待校对」'
      Test-TextHas $pcSkelLed '已校对完整' 'WF-COMPILE' '项目填写' 'skeleton-compile-ledger-proofed' '项目骨架覆盖台账缺少「已校对完整」'
    } else { Write-Check FAIL 'WF-COMPILE' '项目填写' 'skeleton-missing-compile-ledger' }
  } elseif($Mode -eq 'project'){
    Write-Check FAIL 'WF-COMPILE' '项目填写' 'skeleton-missing-compile-placeholder'
  }

  $frStatus=Join-Path $ProjectRoot 'first-run-status.md'
  $frCard=Join-Path $ProjectRoot '新手引导进度卡.md'
  if(Test-Path -LiteralPath $frStatus){
    Test-TextHas $frStatus '走完引导不等于项目已就绪' 'WF-FIRSTRUN' '项目填写' 'sample-or-project-firstrun-not-ready' '第一次导入记录未写「走完引导不等于项目已就绪」'
    $fr=Get-Utf8 $frStatus
    if($Mode -eq 'sample'){
      if($fr -match '已完成' -or $fr -match '进行中' -or $fr -match '已跳过'){ Write-Check PASS 'WF-FIRSTRUN' '项目填写' 'sample-firstrun-has-status' }
      else { Write-Check FAIL 'WF-FIRSTRUN' '项目填写' 'sample-firstrun-missing-status-vocab' }
      Test-TextHas $frStatus '新手引导' 'WF-FIRSTRUN' '项目填写' 'sample-firstrun-mentions-guide' '样例第一次导入记录未提到新手引导'
    }
    if($Mode -eq 'project'){
      if($fr -match '尚未完成'){ Write-Check PASS 'WF-FIRSTRUN' '项目填写' 'skeleton-firstrun-not-started' }
      else { Write-Check FAIL 'WF-FIRSTRUN' '项目填写' 'skeleton-firstrun-should-be-尚未完成' }
    }
    if(Test-Path -LiteralPath $frCard){
      Test-TextHas $frCard '走完引导不等于项目已就绪' 'WF-FIRSTRUN' '项目填写' 'firstrun-card-not-ready' '新手引导进度卡未写「走完引导不等于项目已就绪」'
    } else { Write-Check FAIL 'WF-FIRSTRUN' '项目填写' 'missing-first-run-progress-card' }
  } elseif($Mode -in @('sample','project')){
    Write-Check FAIL 'WF-FIRSTRUN' '项目填写' 'missing-first-run-status'
  }

  $cpCard=Join-Path $ProjectRoot 'intake\derived\chapter-plot\CPD-001\作业卡.md'
  $cpLed=Join-Path $ProjectRoot 'intake\derived\chapter-plot\CPD-001\页清单与完整性台账.md'
  $cpCmp=Join-Path $ProjectRoot 'intake\derived\chapter-plot\CPD-001\维护对照记录.md'
  $cpSkel=Join-Path $ProjectRoot 'intake\derived\chapter-plot\_PLACEHOLDER\作业卡.md'
  $cpSkelLed=Join-Path $ProjectRoot 'intake\derived\chapter-plot\_PLACEHOLDER\页清单与完整性台账.md'
  if(Test-Path -LiteralPath $cpCard){
    Test-TextHas $cpCard '情形 I' 'WF-CHAPTER' '项目填写' 'sample-chapter-case-i' '样例整章作业卡未写「情形 I」'
    Test-TextHas $cpCard '原文整理选项' 'WF-CHAPTER' '项目填写' 'sample-chapter-option' '样例整章作业卡未写「原文整理选项」'
    Test-TextHas $cpCard '走完下载不等于已校对完整' 'WF-CHAPTER' '项目填写' 'sample-chapter-not-proofed' '样例整章作业卡未写「走完下载不等于已校对完整」'
    Test-TextHas $cpCard '不能自动上传' 'WF-CHAPTER' '项目填写' 'sample-chapter-no-upload' '样例整章作业卡未写「不能自动上传」'
    Test-TextHas $cpCard '不得再整段贴进口播稿、引用段或解说文案当成引用' 'WF-CHAPTER' '项目填写' 'sample-chapter-no-paste-back' '样例整章作业卡未写不得再贴进口播'
    if(Test-Path -LiteralPath $cpLed){
      Test-TextHas $cpLed '缺页可见' 'WF-CHAPTER' '项目填写' 'sample-chapter-ledger-missing' '样例整章台账未写「缺页可见」'
    } else { Write-Check FAIL 'WF-CHAPTER' '项目填写' 'sample-missing-chapter-ledger' }
    if(Test-Path -LiteralPath $cpCmp){
      Test-TextHas $cpCmp '哈希是否变化' 'WF-CHAPTER' '项目填写' 'sample-chapter-compare-hash' '样例维护对照未写「哈希是否变化」'
    } else { Write-Check FAIL 'WF-CHAPTER' '项目填写' 'sample-missing-chapter-compare' }
  } elseif($Mode -eq 'sample'){
    Write-Check FAIL 'WF-CHAPTER' '项目填写' 'sample-missing-chapter-card'
  }
  if(Test-Path -LiteralPath $cpSkel){
    Test-TextHas $cpSkel '尚未下载' 'WF-CHAPTER' '项目填写' 'skeleton-chapter-not-downloaded' '项目骨架整章占位未写「尚未下载」'
    Test-TextHas $cpSkel '情形 I' 'WF-CHAPTER' '项目填写' 'skeleton-chapter-case-i' '项目骨架整章占位未写「情形 I」'
    Test-TextHas $cpSkel '走完下载不等于已校对完整' 'WF-CHAPTER' '项目填写' 'skeleton-chapter-not-proofed' '项目骨架整章占位未写「走完下载不等于已校对完整」'
    if(Test-Path -LiteralPath $cpSkelLed){
      Test-TextHas $cpSkelLed '尚未下载' 'WF-CHAPTER' '项目填写' 'skeleton-chapter-ledger-not-downloaded' '项目骨架整章台账未写「尚未下载」'
    } else { Write-Check FAIL 'WF-CHAPTER' '项目填写' 'skeleton-missing-chapter-ledger' }
  } elseif($Mode -eq 'project'){
    Write-Check FAIL 'WF-CHAPTER' '项目填写' 'skeleton-missing-chapter-placeholder'
  }

  $ixTable=Join-Path $ProjectRoot 'intake\derived\source-index\SIX-001\索引总表.md'
  $ixEntry=Join-Path $ProjectRoot 'intake\derived\source-index\SIX-001\entries\WX-001.md'
  $ixSkel=Join-Path $ProjectRoot 'intake\derived\source-index\_PLACEHOLDER\索引总表.md'
  if(Test-Path -LiteralPath $ixTable){
    Test-TextHas $ixTable '情形 J' 'WF-INDEX' '项目填写' 'sample-index-case-j' '样例来源阅读索引总表未写「情形 J」'
    Test-TextHas $ixTable '一条链接对应一段节选' 'WF-INDEX' '项目填写' 'sample-index-one-to-one' '样例索引总表未写「一条链接对应一段节选」'
    Test-TextHas $ixTable '走完提取不等于已校对' 'WF-INDEX' '项目填写' 'sample-index-not-proofed' '样例索引总表未写「走完提取不等于已校对」'
    Test-TextHas $ixTable '不能自动上传' 'WF-INDEX' '项目填写' 'sample-index-no-upload' '样例索引总表未写「不能自动上传」'
    if(Test-Path -LiteralPath $ixEntry){
      Test-TextHas $ixEntry 'Markdown 段落节选' 'WF-INDEX' '项目填写' 'sample-index-entry-excerpt' '样例索引条目未写「Markdown 段落节选」'
      Test-TextHas $ixEntry '一条链接对应一段节选' 'WF-INDEX' '项目填写' 'sample-index-entry-one-to-one' '样例索引条目未写「一条链接对应一段节选」'
    } else { Write-Check FAIL 'WF-INDEX' '项目填写' 'sample-missing-index-entry' }
  } elseif($Mode -eq 'sample'){
    Write-Check FAIL 'WF-INDEX' '项目填写' 'sample-missing-index-table'
  }
  if(Test-Path -LiteralPath $ixSkel){
    Test-TextHas $ixSkel '尚无索引' 'WF-INDEX' '项目填写' 'skeleton-index-none' '项目骨架索引占位未写「尚无索引」'
    Test-TextHas $ixSkel '情形 J' 'WF-INDEX' '项目填写' 'skeleton-index-case-j' '项目骨架索引占位未写「情形 J」'
    Test-TextHas $ixSkel '走完提取不等于已校对' 'WF-INDEX' '项目填写' 'skeleton-index-not-proofed' '项目骨架索引占位未写「走完提取不等于已校对」'
    Test-TextHas $ixSkel '节选待补' 'WF-INDEX' '项目填写' 'skeleton-index-pending' '项目骨架索引占位未写「节选待补」'
  } elseif($Mode -eq 'project'){
    Write-Check FAIL 'WF-INDEX' '项目填写' 'skeleton-missing-index-placeholder'
  }

  $ulTable=Join-Path $ProjectRoot 'logs\usage\USE-001\会话总表.md'
  $ulEntry=Join-Path $ProjectRoot 'logs\usage\USE-001\entries\UL-001.md'
  $ulSkel=Join-Path $ProjectRoot 'logs\usage\_PLACEHOLDER\会话总表.md'
  if(Test-Path -LiteralPath $ulTable){
    Test-TextHas $ulTable '情形 K' 'WF-USAGE' '项目填写' 'sample-usage-case-k' '样例使用日志总表未写「情形 K」'
    Test-TextHas $ulTable '使用日志不替代迭代日志' 'WF-USAGE' '项目填写' 'sample-usage-not-replace' '样例使用日志总表未写「使用日志不替代迭代日志」'
    Test-TextHas $ulTable '不能自动从 IMA 抓取思考' 'WF-USAGE' '项目填写' 'sample-usage-no-ima' '样例使用日志总表未写「不能自动从 IMA 抓取思考」'
    Test-TextHas $ulTable '未回贴不得虚构思考' 'WF-USAGE' '项目填写' 'sample-usage-no-invent' '样例使用日志总表未写「未回贴不得虚构思考」'
    Test-TextHas $ulTable '思考过程未留存' 'WF-USAGE' '项目填写' 'sample-usage-missing-thought' '样例使用日志总表未写「思考过程未留存」'
    Test-TextHas $ulTable '写出 UTF-8 BOM' 'WF-USAGE' '项目填写' 'sample-usage-bom' '样例使用日志总表未写「写出 UTF-8 BOM」'
    if(Test-Path -LiteralPath $ulEntry){
      Test-TextHas $ulEntry '虚境回响序章门廊的风铃' 'WF-USAGE' '项目填写' 'sample-usage-entry-q' '样例使用日志条目未包含虚构提问'
      Test-TextHas $ulEntry '使用日志不替代迭代日志' 'WF-USAGE' '项目填写' 'sample-usage-entry-not-replace' '样例使用日志条目未写「使用日志不替代迭代日志」'
    } else { Write-Check FAIL 'WF-USAGE' '项目填写' 'sample-missing-usage-entry' }
  } elseif($Mode -eq 'sample'){
    Write-Check FAIL 'WF-USAGE' '项目填写' 'sample-missing-usage-table'
  }
  if(Test-Path -LiteralPath $ulSkel){
    Test-TextHas $ulSkel '尚无会话' 'WF-USAGE' '项目填写' 'skeleton-usage-none' '项目骨架使用日志占位未写「尚无会话」'
    Test-TextHas $ulSkel '待记录' 'WF-USAGE' '项目填写' 'skeleton-usage-pending' '项目骨架使用日志占位未写「待记录」'
    Test-TextHas $ulSkel '情形 K' 'WF-USAGE' '项目填写' 'skeleton-usage-case-k' '项目骨架使用日志占位未写「情形 K」'
    Test-TextHas $ulSkel '使用日志不替代迭代日志' 'WF-USAGE' '项目填写' 'skeleton-usage-not-replace' '项目骨架使用日志占位未写「使用日志不替代迭代日志」'
  } elseif($Mode -eq 'project'){
    Write-Check FAIL 'WF-USAGE' '项目填写' 'skeleton-missing-usage-placeholder'
  }


  $bkCur=Join-Path $ProjectRoot 'logs\usage\consent\current.md'
  $bkLed=Join-Path $ProjectRoot 'logs\usage\consent\ledger.md'
  $bkEn=Join-Path $ProjectRoot 'logs\usage\USE-002\entries\UL-001.md'
  $bkKw=Join-Path $ProjectRoot 'logs\usage\USE-002\backup\关键词备份.md'
  $bkConsent=Join-Path $ProjectRoot 'logs\usage\USE-002\consent.md'
  if($Mode -eq 'sample'){
    if(Test-Path -LiteralPath $bkLed){
      Test-TextHas $bkLed '已拒绝' 'WF-CONSENT' '项目填写' 'sample-consent-declined' '样例同意台账未包含已拒绝对话'
      Test-TextHas $bkLed '已开启' 'WF-CONSENT' '项目填写' 'sample-consent-enabled' '样例同意台账未包含已开启对话'
      Test-TextHas $bkLed '默认：未开启' 'WF-CONSENT' '项目填写' 'sample-consent-default-off' '样例同意台账未写「默认：未开启」'
    } else { Write-Check FAIL 'WF-CONSENT' '项目填写' 'sample-missing-consent-ledger' }
    if(Test-Path -LiteralPath $bkCur){
      Test-TextHas $bkCur '已开启' 'WF-CONSENT' '项目填写' 'sample-current-enabled' '样例当前同意记录未写已开启'
      Test-TextHas $bkCur '完成新手引导不等于已同意备份' 'WF-CONSENT' '项目填写' 'sample-current-guide-not-consent' '样例当前同意记录未写「完成新手引导不等于已同意备份」'
    } else { Write-Check FAIL 'WF-CONSENT' '项目填写' 'sample-missing-consent-current' }
    if(Test-Path -LiteralPath (Join-Path $ProjectRoot 'logs\usage\USE-DECLINE-001')){
      Write-Check FAIL 'WF-CONSENT' '项目填写' 'sample-declined-session-should-not-exist'
    } else { Write-Check PASS 'WF-CONSENT' '项目填写' 'sample-declined-has-no-session-dir' }
    if(Test-Path -LiteralPath $bkEn){
      Test-TextHas $bkEn '使用者输入' 'WF-BACKUP' '项目填写' 'sample-backup-has-input' '样例已开启条目未写「使用者输入」'
      Test-TextHas $bkEn '读取文件（路径与文件名）' 'WF-BACKUP' '项目填写' 'sample-backup-has-files' '样例已开启条目未写「读取文件（路径与文件名）」'
      Test-TextHas $bkEn '解答重点关键词' 'WF-BACKUP' '项目填写' 'sample-backup-has-keywords' '样例已开启条目未写「解答重点关键词」'
      Test-TextHas $bkEn '设定摘记.md' 'WF-BACKUP' '项目填写' 'sample-backup-file-name' '样例已开启条目未登记读取文件名'
      Test-TextHas $bkEn '门廊风铃' 'WF-BACKUP' '项目填写' 'sample-backup-keyword-value' '样例已开启条目未包含解答重点关键词'
    } else { Write-Check FAIL 'WF-BACKUP' '项目填写' 'sample-missing-enabled-backup-entry' }
    if(Test-Path -LiteralPath $bkKw){
      Test-TextHas $bkKw '解答重点关键词备份不是解说引用' 'WF-BACKUP' '项目填写' 'sample-kw-not-citation' '样例关键词备份未写「解答重点关键词备份不是解说引用」'
      Test-TextHas $bkKw '未提取/待补' 'WF-BACKUP' '项目填写' 'sample-kw-pending-vocab' '样例关键词备份未出现「未提取/待补」'
    } else { Write-Check FAIL 'WF-BACKUP' '项目填写' 'sample-missing-keyword-backup' }
    if(Test-Path -LiteralPath $bkConsent){
      Test-TextHas $bkConsent '已开启' 'WF-CONSENT' '项目填写' 'sample-session-consent-on' '样例已开启会话同意记录未写已开启'
    } else { Write-Check FAIL 'WF-CONSENT' '项目填写' 'sample-missing-session-consent' }
  }
  if($Mode -eq 'project'){
    if(Test-Path -LiteralPath $bkCur){
      Test-TextHas $bkCur '尚未询问' 'WF-CONSENT' '项目填写' 'skeleton-consent-unasked' '项目骨架同意占位未写「尚未询问」'
      Test-TextHas $bkCur '未开启' 'WF-CONSENT' '项目填写' 'skeleton-consent-off' '项目骨架同意占位未写「未开启」'
      Test-TextHas $bkCur '情形：O' 'WF-CONSENT' '项目填写' 'skeleton-consent-case-o' '项目骨架同意占位未写「情形：O」'
    } else { Write-Check FAIL 'WF-CONSENT' '项目填写' 'skeleton-missing-consent-placeholder' }
  }

  $hpCur=Join-Path $ProjectRoot 'habits\current.md'
  $hpSch=Join-Path $ProjectRoot 'habits\proposed-schemes.md'
  $hpMine=Join-Path $ProjectRoot 'habits\我的流程.md'
  $hpPlan=Join-Path $ProjectRoot 'habits\session-plan.md'
  if($Mode -eq 'sample'){
    if(Test-Path -LiteralPath $hpCur){
      Test-TextHas $hpCur '情形：P' 'WF-HABIT' '项目填写' 'sample-habit-case-p' '样例习惯记录未写「情形：P」'
      Test-TextHas $hpCur '轻量解说路径' 'WF-PROCESS' '项目填写' 'sample-habit-scheme' '样例习惯记录未写「轻量解说路径」'
      Test-TextHas $hpCur '完成习惯登记或选定方案不等于项目已就绪' 'WF-HABIT' '项目填写' 'sample-habit-not-ready' '样例习惯记录未写「完成习惯登记或选定方案不等于项目已就绪」'
      Test-TextHas $hpCur '不得替人定主题' 'WF-HABIT' '项目填写' 'sample-habit-no-theme' '样例习惯记录未写「不得替人定主题」'
      Test-TextHas $hpCur '本面板不是 Unity/IMA 官方插件' 'WF-HABIT' '项目填写' 'sample-habit-not-plugin' '样例习惯记录未写「本面板不是 Unity/IMA 官方插件」'
      Test-TextHas $hpCur '新对话须确认复用' 'WF-PROCESS' '项目填写' 'sample-habit-reuse-confirm' '样例习惯记录未写「新对话须确认复用」'
      Test-TextHas $hpCur '人工步骤 / 工作流暂无对应模块' 'WF-PROCESS' '项目填写' 'sample-habit-unmatched' '样例习惯记录未写「人工步骤 / 工作流暂无对应模块」'
    } else { Write-Check FAIL 'WF-HABIT' '项目填写' 'sample-missing-habit-current' }
    if(Test-Path -LiteralPath $hpSch){
      Test-TextHas $hpSch '按我自己输入的流程执行' 'WF-PROCESS' '项目填写' 'sample-schemes-custom' '样例流程方案候选未写「按我自己输入的流程执行」'
      Test-TextHas $hpSch '轻量解说路径' 'WF-PROCESS' '项目填写' 'sample-schemes-light' '样例流程方案候选未写「轻量解说路径」'
    } else { Write-Check FAIL 'WF-PROCESS' '项目填写' 'sample-missing-proposed-schemes' }
    if(Test-Path -LiteralPath $hpMine){
      Test-TextHas $hpMine '轻量解说路径' 'WF-PROCESS' '项目填写' 'sample-my-process-scheme' '样例「我的流程」未写「轻量解说路径」'
      Test-TextHas $hpMine '完成习惯登记或选定方案不等于项目已就绪' 'WF-HABIT' '项目填写' 'sample-my-process-not-ready' '样例「我的流程」未写「完成习惯登记或选定方案不等于项目已就绪」'
    } else { Write-Check FAIL 'WF-PROCESS' '项目填写' 'sample-missing-my-process' }
    if(Test-Path -LiteralPath $hpPlan){
      Test-TextHas $hpPlan '轻量解说路径' 'WF-PROCESS' '项目填写' 'sample-plan-scheme' '样例会话执行计划未写「轻量解说路径」'
      Test-TextHas $hpPlan '不得替人定主题' 'WF-HABIT' '项目填写' 'sample-plan-no-theme' '样例会话执行计划未写「不得替人定主题」'
    } else { Write-Check FAIL 'WF-PROCESS' '项目填写' 'sample-missing-session-plan' }
  }
  if($Mode -eq 'project'){
    if(Test-Path -LiteralPath $hpCur){
      Test-TextHas $hpCur '尚未登记' 'WF-HABIT' '项目填写' 'skeleton-habit-unregistered' '项目骨架习惯占位未写「尚未登记」'
      Test-TextHas $hpCur '待选' 'WF-PROCESS' '项目填写' 'skeleton-habit-pending' '项目骨架习惯占位未写「待选」'
      Test-TextHas $hpCur '情形：P' 'WF-HABIT' '项目填写' 'skeleton-habit-case-p' '项目骨架习惯占位未写「情形：P」'
      Test-TextHas $hpCur '完成习惯登记或选定方案不等于项目已就绪' 'WF-HABIT' '项目填写' 'skeleton-habit-not-ready' '项目骨架习惯占位未写「完成习惯登记或选定方案不等于项目已就绪」'
    } else { Write-Check FAIL 'WF-HABIT' '项目填写' 'skeleton-missing-habit-current' }
    if(Test-Path -LiteralPath $hpMine){
      Test-TextHas $hpMine '尚未登记' 'WF-HABIT' '项目填写' 'skeleton-my-process-unregistered' '项目骨架「我的流程」未写「尚未登记」'
      Test-TextHas $hpMine '待选' 'WF-PROCESS' '项目填写' 'skeleton-my-process-pending' '项目骨架「我的流程」未写「待选」'
    } else { Write-Check FAIL 'WF-PROCESS' '项目填写' 'skeleton-missing-my-process' }
    if(Test-Path -LiteralPath $hpPlan){
      Test-TextHas $hpPlan '待选' 'WF-PROCESS' '项目填写' 'skeleton-plan-pending' '项目骨架会话执行计划未写「待选」'
      Test-TextHas $hpPlan '待补' 'WF-PROCESS' '项目填写' 'skeleton-plan-todo' '项目骨架会话执行计划未写「待补」'
    } else { Write-Check FAIL 'WF-PROCESS' '项目填写' 'skeleton-missing-session-plan' }
    if(Test-Path -LiteralPath $hpSch){
      Test-TextHas $hpSch '按我自己输入的流程执行' 'WF-PROCESS' '项目填写' 'skeleton-schemes-custom' '项目骨架流程方案候选未写「按我自己输入的流程执行」'
      Test-TextHas $hpSch '尚未登记' 'WF-HABIT' '项目填写' 'skeleton-schemes-unregistered' '项目骨架流程方案候选未写「尚未登记」'
    } else { Write-Check FAIL 'WF-PROCESS' '项目填写' 'skeleton-missing-proposed-schemes' }
  }

  $dirRec=Join-Path $ProjectRoot '方向选择记录.md'
  $dirSkel=$dirRec
  if(Test-Path -LiteralPath $dirRec){
    Test-TextHas $dirRec '情形 L' 'WF-DIRECTION' '项目填写' 'project-direction-case-l' '方向选择记录未写「情形 L」'
    Test-TextHas $dirRec '读完后先选方向再开始' 'WF-DIRECTION' '项目填写' 'project-direction-choose-first' '方向选择记录未写「读完后先选方向再开始」'
    Test-TextHas $dirRec '不得替人定主题' 'WF-DIRECTION' '项目填写' 'project-direction-no-theme' '方向选择记录未写「不得替人定主题」'
    Test-TextHas $dirRec '新手引导仍优先' 'WF-DIRECTION' '项目填写' 'project-direction-guide-first' '方向选择记录未写「新手引导仍优先」'
    Test-TextHas $dirRec '多选不放开解说引用禁令' 'WF-DIRECTION' '项目填写' 'project-direction-cite-ban' '方向选择记录未写「多选不放开解说引用禁令」'
    Test-TextHas $dirRec '面板不是 Unity/IMA 官方插件' 'WF-DIRECTION' '项目填写' 'project-direction-not-plugin' '方向选择记录未写「面板不是 Unity/IMA 官方插件」'
    $dc=Get-Utf8 $dirRec
    if($Mode -eq 'sample'){
      if($dc -match '已确认'){ Write-Check PASS 'WF-DIRECTION' '项目填写' 'sample-direction-confirmed' }
      else { Write-Check FAIL 'WF-DIRECTION' '项目填写' 'sample-direction-should-be-已确认' }
      Test-TextHas $dirRec '剧情解说与文案' 'WF-DIRECTION' '项目填写' 'sample-direction-has-name' '样例方向选择记录未包含已选方向名'
    }
    if($Mode -eq 'project'){
      Test-TextHas $dirRec '尚未选择方向' 'WF-DIRECTION' '项目填写' 'skeleton-direction-none' '项目骨架方向选择占位未写「尚未选择方向」'
      Test-TextHas $dirRec '待选' 'WF-DIRECTION' '项目填写' 'skeleton-direction-pending' '项目骨架方向选择占位未写「待选」'
    }
  } elseif($Mode -eq 'sample'){
    Write-Check FAIL 'WF-DIRECTION' '项目填写' 'sample-missing-direction-record'
  } elseif($Mode -eq 'project'){
    Write-Check FAIL 'WF-DIRECTION' '项目填写' 'skeleton-missing-direction-placeholder'
  }

  $trCard=Join-Path $ProjectRoot 'intake\derived\source-trace\TR-001\作业卡.md'
  $trTable=Join-Path $ProjectRoot 'intake\derived\source-trace\TR-001\溯源总表.md'
  $trEntry=Join-Path $ProjectRoot 'intake\derived\source-trace\TR-001\entries\ST-001.md'
  $trConc=Join-Path $ProjectRoot 'intake\derived\source-trace\TR-001\结论与建议.md'
  $trSkel=Join-Path $ProjectRoot 'intake\derived\source-trace\_PLACEHOLDER\溯源总表.md'
  $trSkelCard=Join-Path $ProjectRoot 'intake\derived\source-trace\_PLACEHOLDER\作业卡.md'
  if(Test-Path -LiteralPath $trCard){
    Test-TextHas $trCard '情形 M' 'WF-TRACE' '项目填写' 'sample-trace-case-m' '样例源头直溯作业卡未写「情形 M」'
    Test-TextHas $trCard '走完溯源不等于项目已就绪' 'WF-TRACE' '项目填写' 'sample-trace-not-ready' '样例源头直溯作业卡未写「走完溯源不等于项目已就绪」'
    Test-TextHas $trCard '作品依据' 'WF-TRACE' '项目填写' 'sample-trace-has-basis' '样例源头直溯作业卡未记录作品依据'
    Test-TextHas $trCard '考据' 'WF-TRACE' '项目填写' 'sample-trace-has-research' '样例源头直溯作业卡未记录考据'
    Test-TextHas $trCard '视频文案' 'WF-TRACE' '项目填写' 'sample-trace-has-script' '样例源头直溯作业卡未记录视频文案'
    Test-TextHas $trCard '已上传' 'WF-TRACE' '项目填写' 'sample-trace-present' '样例源头直溯作业卡未写「已上传」'
    if(Test-Path -LiteralPath $trTable){
      Test-TextHas $trTable 'ST-001' 'WF-TRACE' '项目填写' 'sample-trace-has-st001' '样例源头直溯总表缺少 ST-001'
      Test-TextHas $trTable '短摘录' 'WF-TRACE' '项目填写' 'sample-trace-table-excerpt' '样例源头直溯总表未写「短摘录」'
      Test-TextHas $trTable '官方依据不足' 'WF-TRACE' '项目填写' 'sample-trace-official-missing' '样例源头直溯总表未写「官方依据不足」'
    } else { Write-Check FAIL 'WF-TRACE' '项目填写' 'sample-missing-trace-table' }
    if(Test-Path -LiteralPath $trEntry){
      Test-TextHas $trEntry '短摘录' 'WF-TRACE' '项目填写' 'sample-trace-entry-excerpt' '样例源头直溯条目未写「短摘录」'
      Test-TextHas $trEntry 'EV-002' 'WF-TRACE' '项目填写' 'sample-trace-entry-evidence' '样例符合条目未挂 evidence_id'
    } else { Write-Check FAIL 'WF-TRACE' '项目填写' 'sample-missing-trace-entry' }
    if(Test-Path -LiteralPath $trConc){
      Test-TextHas $trConc '不得替人定主题' 'WF-TRACE' '项目填写' 'sample-trace-conc-no-theme' '样例结论与建议未写「不得替人定主题」'
      Test-TextHas $trConc '没有证据不得在结论里声称官方符合' 'WF-TRACE' '项目填写' 'sample-trace-conc-no-claim' '样例结论与建议未写「没有证据不得在结论里声称官方符合」'
      Test-TextHas $trConc '事实不符' 'WF-TRACE' '项目填写' 'sample-trace-conc-fact' '样例结论与建议未区分「事实不符」'
      Test-TextHas $trConc '解释分歧' 'WF-TRACE' '项目填写' 'sample-trace-conc-interp' '样例结论与建议未区分「解释分歧」'
    } else { Write-Check FAIL 'WF-TRACE' '项目填写' 'sample-missing-trace-conclusions' }
  } elseif($Mode -eq 'sample'){
    Write-Check FAIL 'WF-TRACE' '项目填写' 'sample-missing-trace-card'
  }
  if(Test-Path -LiteralPath $trSkel){
    Test-TextHas $trSkel '尚未溯源' 'WF-TRACE' '项目填写' 'skeleton-trace-none' '项目骨架源头直溯占位未写「尚未溯源」'
    Test-TextHas $trSkel '待检' 'WF-TRACE' '项目填写' 'skeleton-trace-pending' '项目骨架源头直溯占位未写「待检」'
    Test-TextHas $trSkel '情形 M' 'WF-TRACE' '项目填写' 'skeleton-trace-case-m' '项目骨架源头直溯占位未写「情形 M」'
    if(Test-Path -LiteralPath $trSkelCard){
      Test-TextHas $trSkelCard '尚未溯源' 'WF-TRACE' '项目填写' 'skeleton-trace-card-none' '项目骨架源头直溯作业卡未写「尚未溯源」'
    }
  } elseif($Mode -eq 'project'){
    Write-Check FAIL 'WF-TRACE' '项目填写' 'skeleton-missing-trace-placeholder'
  }

  $wsCard=Join-Path $ProjectRoot 'intake\derived\workspace\WS-001\作业卡.md'
  $wsSkel=Join-Path $ProjectRoot 'knowledge\workspaces\workspace-config.md'
  $wsSkelCard=Join-Path $ProjectRoot 'intake\derived\workspace\_PLACEHOLDER\作业卡.md'
  $glossTable=Join-Path $ProjectRoot 'knowledge\glossary\术语总表.md'
  $glossIdx=Join-Path $ProjectRoot 'knowledge\glossary\index.json'
  $glossDraft=Join-Path $ProjectRoot 'knowledge\glossary\entries\TN-003.md'
  $glossPack=Join-Path $ProjectRoot 'knowledge\glossary\load-packs\LP-001.md'
  $glossSkel=Join-Path $ProjectRoot 'knowledge\glossary\术语总表.md'
  if(Test-Path -LiteralPath $wsCard){
    Test-TextHas $wsCard '走完读取不等于已核准' 'WF-WORKSPACE' '项目填写' 'sample-ingest-not-approved' '样例工作区作业卡未写「走完读取不等于已核准」'
    Test-TextHas $wsCard '走完读取不等于可引用进成片' 'WF-WORKSPACE' '项目填写' 'sample-ingest-not-citable' '样例工作区作业卡未写「走完读取不等于可引用进成片」'
    Test-TextHas $wsCard '只读取使用者声明的路径' 'WF-WORKSPACE' '项目填写' 'sample-ingest-declared' '样例工作区作业卡未写「只读取使用者声明的路径」'
    Test-TextHas $wsCard '情形 N' 'WF-WORKSPACE' '项目填写' 'sample-ingest-case-n' '样例工作区作业卡未写「情形 N」'
  } elseif($Mode -eq 'sample'){
    Write-Check FAIL 'WF-WORKSPACE' '项目填写' 'sample-missing-workspace-card'
  }
  if(Test-Path -LiteralPath $glossTable){
    Test-TextHas $glossTable '后续解读必须加载已核准术语' 'WF-GLOSSARY' '项目填写' 'sample-gloss-must-load' '样例术语总表未写「后续解读必须加载已核准术语」'
    Test-TextHas $glossTable 'AI 草稿不得当作已核准' 'WF-GLOSSARY' '项目填写' 'sample-gloss-draft-rule' '样例术语总表未写「AI 草稿不得当作已核准」'
  }
  if(Test-Path -LiteralPath $glossDraft){
    Test-TextHas $glossDraft 'AI 草稿' 'WF-GLOSSARY' '项目填写' 'sample-gloss-has-draft' '样例未包含 AI 草稿词条'
  } elseif($Mode -eq 'sample'){
    Write-Check FAIL 'WF-GLOSSARY' '项目填写' 'sample-missing-glossary-draft'
  }
  if(Test-Path -LiteralPath $glossPack){
    Test-TextHas $glossPack '已核准词条' 'WF-GLOSSARY' '项目填写' 'sample-gloss-pack-approved' '样例加载包未写「已核准词条」'
    Test-TextHas $glossPack '不能把整个工作区一次性塞进提示' 'WF-GLOSSARY' '项目填写' 'sample-gloss-pack-no-dump' '样例加载包未写「不能把整个工作区一次性塞进提示」'
  } elseif($Mode -eq 'sample'){
    Write-Check FAIL 'WF-GLOSSARY' '项目填写' 'sample-missing-glossary-loadpack'
  }
  if($Mode -eq 'sample'){
    if(Test-Path -LiteralPath $glossIdx){
      try {
        $gidx=Get-Utf8 $glossIdx | ConvertFrom-Json
        $draftAsApproved=$false
        if($gidx.entries){
          foreach($ge in @($gidx.entries)){
            $st=[string]$ge.status
            $name=[string]$ge.canonical
            if($name -eq '残响匣' -and $st -eq 'approved'){ $draftAsApproved=$true }
          }
        }
        if($draftAsApproved){ Write-Check FAIL 'WF-GLOSSARY' '项目填写' 'sample-ai-draft-counted-as-approved' }
        else { Write-Check PASS 'WF-GLOSSARY' '项目填写' 'sample-ai-draft-not-approved' }
        if($gidx.counts -and [int]$gidx.counts.approved -ge 1){ Write-Check PASS 'WF-GLOSSARY' '项目填写' 'sample-has-approved-terms' }
        else { Write-Check FAIL 'WF-GLOSSARY' '项目填写' 'sample-missing-approved-terms' }
      } catch { Write-Check FAIL 'WF-GLOSSARY' '项目填写' ('sample-glossary-index-parse-error: '+$_) }
    } else {
      Write-Check FAIL 'WF-GLOSSARY' '项目填写' 'sample-missing-glossary-index'
    }
  }
  if($Mode -eq 'project'){
    if(Test-Path -LiteralPath $wsSkel){
      Test-TextHas $wsSkel '尚未登记' 'WF-WORKSPACE' '项目填写' 'skeleton-workspace-none' '项目骨架工作区占位未写「尚未登记」'
      Test-TextHas $wsSkel '待检' 'WF-WORKSPACE' '项目填写' 'skeleton-workspace-pending' '项目骨架工作区占位未写「待检」'
      Test-TextHas $wsSkel '情形 N' 'WF-WORKSPACE' '项目填写' 'skeleton-workspace-case-n' '项目骨架工作区占位未写「情形 N」'
      if(Test-Path -LiteralPath $wsSkelCard){
        Test-TextHas $wsSkelCard '尚未登记' 'WF-WORKSPACE' '项目填写' 'skeleton-workspace-card-none' '项目骨架工作区作业卡未写「尚未登记」'
      }
    } else {
      Write-Check FAIL 'WF-WORKSPACE' '项目填写' 'skeleton-missing-workspace-placeholder'
    }
  }
  if($Mode -eq 'project'){
    if(Test-Path -LiteralPath $glossSkel){
      Test-TextHas $glossSkel '尚未建库' 'WF-GLOSSARY' '项目填写' 'skeleton-glossary-none' '项目骨架术语库占位未写「尚未建库」'
      Test-TextHas $glossSkel '待检' 'WF-GLOSSARY' '项目填写' 'skeleton-glossary-pending' '项目骨架术语库占位未写「待检」'
    } else {
      Write-Check FAIL 'WF-GLOSSARY' '项目填写' 'skeleton-missing-glossary-placeholder'
    }
  }

    $msCur=Join-Path $ProjectRoot 'intake\derived\memory-search\current.md'
  $msCand=Join-Path $ProjectRoot 'intake\derived\memory-search\candidates.md'
  $msPick=Join-Path $ProjectRoot 'intake\derived\memory-search\last-pick.md'
  $msCard=Join-Path $ProjectRoot 'intake\derived\memory-search\作业卡.md'
  $msDirty=Join-Path $ProjectRoot 'intake\raw\pages\虚境回响-序章-dirty.wiki.txt'
  $msClean=Join-Path $ProjectRoot 'intake\derived\text\虚境回响-序章.clean.txt'
  if($Mode -eq 'sample'){
    if(Test-Path -LiteralPath $msCur){
      Test-TextHas $msCur '情形：Q' 'WF-SEARCH' '项目填写' 'sample-search-case-q' '样例检索记录未写「情形：Q」'
      Test-TextHas $msCur '完成检索不等于已校对' 'WF-SEARCH' '项目填写' 'sample-search-not-proofread' '样例检索记录未写「完成检索不等于已校对」'
      Test-TextHas $msCur '完成检索不等于可引用进成片' 'WF-SEARCH' '项目填写' 'sample-search-not-citable' '样例检索记录未写「完成检索不等于可引用进成片」'
      Test-TextHas $msCur '不得编造官方原文' 'WF-SEARCH' '项目填写' 'sample-search-no-invent' '样例检索记录未写「不得编造官方原文」'
      Test-TextHas $msCur '本面板不是 Unity/IMA 官方插件' 'WF-SEARCH' '项目填写' 'sample-search-not-plugin' '样例检索记录未写「本面板不是 Unity/IMA 官方插件」'
      Test-TextHas $msCur '草稿候选' 'WF-SEARCH' '项目填写' 'sample-search-draft' '样例检索记录未写「草稿候选」'
    } else { Write-Check FAIL 'WF-SEARCH' '项目填写' 'sample-missing-search-current' }
    if(Test-Path -LiteralPath $msCand){
      Test-TextHas $msCand 'NEED_CONFIRM' 'WF-SEARCH' '项目填写' 'sample-search-need-confirm' '样例候选列表未写 NEED_CONFIRM'
    } else { Write-Check FAIL 'WF-SEARCH' '项目填写' 'sample-missing-search-candidates' }
    if(Test-Path -LiteralPath $msPick){
      Test-TextHas $msPick '已由人选定' 'WF-SEARCH' '项目填写' 'sample-search-picked' '样例选定记录未写「已由人选定」'
    } else { Write-Check FAIL 'WF-SEARCH' '项目填写' 'sample-missing-search-pick' }
    if(Test-Path -LiteralPath $msDirty){
      Test-TextHas $msDirty '\{\{' 'WF-CLEAN' '项目填写' 'sample-dirty-has-template' '样例脏稿未保留模板标记作为原始证据'
    } else { Write-Check FAIL 'WF-CLEAN' '项目填写' 'sample-missing-dirty-wiki' }
    if(Test-Path -LiteralPath $msClean){
      Test-TextHas $msClean '门廊风铃在第三声停下' 'WF-CLEAN' '项目填写' 'sample-clean-has-prose' '样例清洁稿未保留可读对白'
      $cc=Get-Utf8 $msClean
      if($cc -match '\{\{剧情框' -or $cc -match '\{\|'){ Write-Check FAIL 'WF-CLEAN' '项目填写' 'sample-clean-still-has-raw-markup' }
      else { Write-Check PASS 'WF-CLEAN' '项目填写' 'sample-clean-no-raw-template' }
    } else { Write-Check FAIL 'WF-CLEAN' '项目填写' 'sample-missing-clean-text' }
    $tn4=Join-Path $ProjectRoot 'knowledge\glossary\entries\TN-004.md'
    $tn5=Join-Path $ProjectRoot 'knowledge\glossary\entries\TN-005.md'
    $tn6=Join-Path $ProjectRoot 'knowledge\glossary\entries\TN-006.md'
    if(Test-Path -LiteralPath $tn4){ Test-TextHas $tn4 '廊钟' 'WF-SEARCH' '项目填写' 'sample-alias-tn004' '样例 TN-004 未包含别名「廊钟」' } else { Write-Check FAIL 'WF-SEARCH' '项目填写' 'sample-missing-tn004' }
    if(Test-Path -LiteralPath $tn5){ Test-TextHas $tn5 '廊钟' 'WF-SEARCH' '项目填写' 'sample-alias-tn005' '样例 TN-005 未包含别名「廊钟」' } else { Write-Check FAIL 'WF-SEARCH' '项目填写' 'sample-missing-tn005' }
    if(Test-Path -LiteralPath $tn6){ Test-TextHas $tn6 'AI 草稿' 'WF-SEARCH' '项目填写' 'sample-draft-tn006' '样例 TN-006 未标明 AI 草稿' } else { Write-Check FAIL 'WF-SEARCH' '项目填写' 'sample-missing-tn006' }
  }
  if($Mode -eq 'project'){
    if(Test-Path -LiteralPath $msCur){
      Test-TextHas $msCur '尚未检索' 'WF-SEARCH' '项目填写' 'skeleton-search-none' '项目骨架检索占位未写「尚未检索」'
      Test-TextHas $msCur '情形：Q' 'WF-SEARCH' '项目填写' 'skeleton-search-case-q' '项目骨架检索占位未写「情形：Q」'
      Test-TextHas $msCur '完成检索不等于已校对' 'WF-SEARCH' '项目填写' 'skeleton-search-not-proofread' '项目骨架检索占位未写「完成检索不等于已校对」'
    } else { Write-Check FAIL 'WF-SEARCH' '项目填写' 'skeleton-missing-search-current' }
    if(Test-Path -LiteralPath $msCand){
      Test-TextHas $msCand '尚未检索' 'WF-SEARCH' '项目填写' 'skeleton-cand-none' '项目骨架候选占位未写「尚未检索」'
    } else { Write-Check FAIL 'WF-SEARCH' '项目填写' 'skeleton-missing-search-candidates' }
    if(Test-Path -LiteralPath $msPick){
      Test-TextHas $msPick '尚未选定' 'WF-SEARCH' '项目填写' 'skeleton-pick-none' '项目骨架选定占位未写「尚未选定」'
    } else { Write-Check FAIL 'WF-SEARCH' '项目填写' 'skeleton-missing-search-pick' }
  }



  $iaDoc=Join-Path $ProjectRoot 'intake\derived\image-attribution\IA-001\归属文档.md'
  $iaGroup=Join-Path $ProjectRoot 'intake\derived\image-attribution\IA-001\事件分组.md'
  $iaLog=Join-Path $ProjectRoot 'intake\derived\image-attribution\IA-001\检索日志.md'
  $iaPick=Join-Path $ProjectRoot 'intake\derived\image-attribution\IA-001\last-pick.md'
  $iaCard=Join-Path $ProjectRoot 'intake\derived\image-attribution\IA-001\作业卡.md'
  if($Mode -eq 'sample'){
    if(Test-Path -LiteralPath $iaDoc){
      Test-TextHas $iaDoc '情形：R' 'WF-ATTR' '项目填写' 'sample-attr-case-r' '样例归属文档未写「情形：R」'
      Test-TextHas $iaDoc '完成散图归属不等于已校对' 'WF-ATTR' '项目填写' 'sample-attr-not-proofread' '样例归属文档未写「完成散图归属不等于已校对」'
      Test-TextHas $iaDoc '完成散图归属不等于可引用进成片' 'WF-ATTR' '项目填写' 'sample-attr-not-citable' '样例归属文档未写「完成散图归属不等于可引用进成片」'
      Test-TextHas $iaDoc '不得编造归属或事件' 'WF-ATTR' '项目填写' 'sample-attr-no-invent' '样例归属文档未写「不得编造归属或事件」'
      Test-TextHas $iaDoc '本面板不是 Unity/IMA 官方插件' 'WF-ATTR' '项目填写' 'sample-attr-not-plugin' '样例归属文档未写「本面板不是 Unity/IMA 官方插件」'
      Test-TextHas $iaDoc '署名人/发布者' 'WF-ATTR' '项目填写' 'sample-attr-publisher' '样例归属文档未写「署名人/发布者」'
    } else { Write-Check FAIL 'WF-ATTR' '项目填写' 'sample-missing-attr-doc' }
    if(Test-Path -LiteralPath $iaGroup){
      Test-TextHas $iaGroup 'NEED_CONFIRM' 'WF-ATTR' '项目填写' 'sample-attr-need-confirm' '样例事件分组未写 NEED_CONFIRM'
    } else { Write-Check FAIL 'WF-ATTR' '项目填写' 'sample-missing-attr-group' }
    if(Test-Path -LiteralPath $iaLog){
      Test-TextHas $iaLog '无（未检索）' 'WF-ATTR' '项目填写' 'sample-attr-no-fetch' '样例检索日志未写「无（未检索）」'
      Test-TextHas $iaLog '脚本不会上网' 'WF-ATTR' '项目填写' 'sample-attr-log-no-net' '样例检索日志未写「脚本不会上网」'
    } else { Write-Check FAIL 'WF-ATTR' '项目填写' 'sample-missing-attr-log' }
    if(Test-Path -LiteralPath $iaCard){
      Test-TextHas $iaCard '情形 R' 'WF-ATTR' '项目填写' 'sample-attr-card-case' '样例作业卡未写「情形 R」'
    } else { Write-Check FAIL 'WF-ATTR' '项目填写' 'sample-missing-attr-card' }
  } elseif($Mode -eq 'project'){
    $iaDoc=Join-Path $ProjectRoot 'intake\derived\image-attribution\_PLACEHOLDER\归属文档.md'
    $iaGroup=Join-Path $ProjectRoot 'intake\derived\image-attribution\_PLACEHOLDER\事件分组.md'
    $iaPick=Join-Path $ProjectRoot 'intake\derived\image-attribution\_PLACEHOLDER\last-pick.md'
    if(Test-Path -LiteralPath $iaDoc){
      Test-TextHas $iaDoc '尚未登记' 'WF-ATTR' '项目填写' 'skeleton-attr-none' '项目骨架归属占位未写「尚未登记」'
      Test-TextHas $iaDoc '情形：R' 'WF-ATTR' '项目填写' 'skeleton-attr-case-r' '项目骨架归属占位未写「情形：R」'
      Test-TextHas $iaDoc '完成散图归属不等于已校对' 'WF-ATTR' '项目填写' 'skeleton-attr-not-proofread' '项目骨架归属占位未写「完成散图归属不等于已校对」'
    } else { Write-Check FAIL 'WF-ATTR' '项目填写' 'skeleton-missing-attr-doc' }
    if(Test-Path -LiteralPath $iaGroup){
      Test-TextHas $iaGroup '尚未登记' 'WF-ATTR' '项目填写' 'skeleton-attr-group-none' '项目骨架事件分组占位未写「尚未登记」'
    } else { Write-Check FAIL 'WF-ATTR' '项目填写' 'skeleton-missing-attr-group' }
    if(Test-Path -LiteralPath $iaPick){
      Test-TextHas $iaPick '尚未选定' 'WF-ATTR' '项目填写' 'skeleton-attr-pick-none' '项目骨架选定占位未写「尚未选定」'
    } else { Write-Check FAIL 'WF-ATTR' '项目填写' 'skeleton-missing-attr-pick' }
  }


  $caDoc=Join-Path $ProjectRoot 'intake\derived\cover-advice\CA-001\封面建议.md'
  $caRev=Join-Path $ProjectRoot 'intake\derived\cover-advice\CA-001\文案反查记录.md'
  $caCmp=Join-Path $ProjectRoot 'intake\derived\cover-advice\CA-001\多版封面对照.md'
  $caHeat=Join-Path $ProjectRoot 'intake\derived\cover-advice\CA-001\热度与用户画像记录.md'
  $caLog=Join-Path $ProjectRoot 'intake\derived\cover-advice\CA-001\检索日志.md'
  $caPick=Join-Path $ProjectRoot 'intake\derived\cover-advice\CA-001\last-pick.md'
  $caCard=Join-Path $ProjectRoot 'intake\derived\cover-advice\CA-001\作业卡.md'
  if($Mode -eq 'sample'){
    if(Test-Path -LiteralPath $caDoc){
      Test-TextHas $caDoc '情形：S' 'WF-COVER' '项目填写' 'sample-cover-case-s' '样例封面建议未写「情形：S」'
      Test-TextHas $caDoc '完成封面建议不等于已校对' 'WF-COVER' '项目填写' 'sample-cover-not-proofread' '样例封面建议未写「完成封面建议不等于已校对」'
      Test-TextHas $caDoc '完成封面建议不等于已制作封面' 'WF-COVER' '项目填写' 'sample-cover-not-produced' '样例封面建议未写「完成封面建议不等于已制作封面」'
      Test-TextHas $caDoc '不得编造官方原文' 'WF-COVER' '项目填写' 'sample-cover-no-invent' '样例封面建议未写「不得编造官方原文」'
      Test-TextHas $caDoc '不得编造角色形象或官方配色' 'WF-COVER' '项目填写' 'sample-cover-no-color' '样例封面建议未写「不得编造角色形象或官方配色」'
      Test-TextHas $caDoc '本面板不是 Unity/IMA 官方插件' 'WF-COVER' '项目填写' 'sample-cover-not-plugin' '样例封面建议未写「本面板不是 Unity/IMA 官方插件」'
      Test-TextHas $caDoc '元素建议' 'WF-COVER' '项目填写' 'sample-cover-elements' '样例封面建议未写「元素建议」'
      Test-TextHas $caDoc '构图建议' 'WF-COVER' '项目填写' 'sample-cover-layout' '样例封面建议未写「构图建议」'
      Test-TextHas $caDoc '颜色搭配建议' 'WF-COVER' '项目填写' 'sample-cover-color' '样例封面建议未写「颜色搭配建议」'
    } else { Write-Check FAIL 'WF-COVER' '项目填写' 'sample-missing-cover-advice' }
    if(Test-Path -LiteralPath $caRev){
      Test-TextHas $caRev '文案中的线索（短）' 'WF-COVER' '项目填写' 'sample-cover-clue' '样例文案反查记录未写「文案中的线索（短）」'
    } else { Write-Check FAIL 'WF-COVER' '项目填写' 'sample-missing-cover-reverse' }
    if(Test-Path -LiteralPath $caCmp){
      Test-TextHas $caCmp 'NEED_CONFIRM' 'WF-COVER' '项目填写' 'sample-cover-need-confirm' '样例多版封面对照未写 NEED_CONFIRM'
    } else { Write-Check FAIL 'WF-COVER' '项目填写' 'sample-missing-cover-compare' }
    if(Test-Path -LiteralPath $caHeat){
      Test-TextHas $caHeat '无（未检索）' 'WF-COVER' '项目填写' 'sample-cover-heat-no-fetch' '样例热度记录未写「无（未检索）」'
      Test-TextHas $caHeat '用户画像未确认' 'WF-COVER' '项目填写' 'sample-cover-portrait' '样例热度记录未写「用户画像未确认」'
      Test-TextHas $caHeat '热度只记录实际看到的公开可见指标' 'WF-COVER' '项目填写' 'sample-cover-heat-honest' '样例热度记录未写「热度只记录实际看到的公开可见指标」'
    } else { Write-Check FAIL 'WF-COVER' '项目填写' 'sample-missing-cover-heat' }
    if(Test-Path -LiteralPath $caLog){
      Test-TextHas $caLog '无（未检索）' 'WF-COVER' '项目填写' 'sample-cover-no-fetch' '样例检索日志未写「无（未检索）」'
      Test-TextHas $caLog '脚本不会上网' 'WF-COVER' '项目填写' 'sample-cover-log-no-net' '样例检索日志未写「脚本不会上网」'
    } else { Write-Check FAIL 'WF-COVER' '项目填写' 'sample-missing-cover-log' }
    if(Test-Path -LiteralPath $caCard){
      Test-TextHas $caCard '情形 S' 'WF-COVER' '项目填写' 'sample-cover-card-case' '样例作业卡未写「情形 S」'
    } else { Write-Check FAIL 'WF-COVER' '项目填写' 'sample-missing-cover-card' }
  } elseif($Mode -eq 'project'){
    $caDoc=Join-Path $ProjectRoot 'intake\derived\cover-advice\_PLACEHOLDER\封面建议.md'
    $caCmp=Join-Path $ProjectRoot 'intake\derived\cover-advice\_PLACEHOLDER\多版封面对照.md'
    $caPick=Join-Path $ProjectRoot 'intake\derived\cover-advice\_PLACEHOLDER\last-pick.md'
    if(Test-Path -LiteralPath $caDoc){
      Test-TextHas $caDoc '尚未登记' 'WF-COVER' '项目填写' 'skeleton-cover-none' '项目骨架封面建议占位未写「尚未登记」'
      Test-TextHas $caDoc '情形：S' 'WF-COVER' '项目填写' 'skeleton-cover-case-s' '项目骨架封面建议占位未写「情形：S」'
      Test-TextHas $caDoc '完成封面建议不等于已校对' 'WF-COVER' '项目填写' 'skeleton-cover-not-proofread' '项目骨架封面建议占位未写「完成封面建议不等于已校对」'
    } else { Write-Check FAIL 'WF-COVER' '项目填写' 'skeleton-missing-cover-advice' }
    if(Test-Path -LiteralPath $caCmp){
      Test-TextHas $caCmp '尚未登记' 'WF-COVER' '项目填写' 'skeleton-cover-cmp-none' '项目骨架多版封面对照占位未写「尚未登记」'
    } else { Write-Check FAIL 'WF-COVER' '项目填写' 'skeleton-missing-cover-compare' }
    if(Test-Path -LiteralPath $caPick){
      Test-TextHas $caPick '尚未选定' 'WF-COVER' '项目填写' 'skeleton-cover-pick-none' '项目骨架选定占位未写「尚未选定」'
    } else { Write-Check FAIL 'WF-COVER' '项目填写' 'skeleton-missing-cover-pick' }
  }


$fp=Join-Path $ProjectRoot '00-project-fingerprint.md'
  Test-Labels $fp @(
    '项目名称','项目根目录','作品名','地区','平台','作品版本','语言','官方性','材料来源约定','事实分级口径','时区','不写明就会写错'
  ) 'WF-FINGERPRINT-FIELD' '项目填写' 'project-fingerprint'

  $session=Join-Path $ProjectRoot 'session-active.md'
  Test-ActiveConstraints $session $requiredConstraintIds 'WF-ACTIVE-CONSTRAINTS' '项目填写' 'project-session'
  if(Test-Path -LiteralPath $session){
    $sc=Get-Utf8 $session
    if($sc -match 'P8_av:\s*pending' -or $sc -match 'P9_publish:\s*pending'){ Write-Check PASS 'WF-ACTIVE-CONSTRAINTS' '项目填写' 'session-honest-pending-P8-P9' }
  }

  $shot=Join-Path $ProjectRoot 'pv\逐镜表.md'
  if(Test-Path -LiteralPath $shot){
    $st=Get-Utf8 $shot
    $tc=Test-TimecodeText $st
    if($tc.Count -gt 0){ Write-Check PASS 'WF-TIMECODE' '项目填写' ("timecode-found:"+$tc.Count) } else { Write-Check WARN 'WF-TIMECODE' '需要人工获取或判断' 'timecode-none' }
    if($tc.Bad -gt 0){ Write-Check FAIL 'WF-TIMECODE' '项目填写' ("timecode-invalid:"+$tc.Bad) } else { Write-Check PASS 'WF-TIMECODE' '项目填写' 'timecode-range-ok' }
    if($st -match 'OBS' -or $st -match '观察'){ Write-Check PASS 'WF-TIMECODE' '项目填写' 'shot-obs-marker' }
    if($st -match 'INF' -or $st -match '推断'){ Write-Check PASS 'WF-TIMECODE' '项目填写' 'shot-inf-marker' }
    if($st -match '未知'){ Write-Check PASS 'WF-TIMECODE' '项目填写' 'shot-unknown-allowed' }
  }

  $ops=Join-Path $ProjectRoot 'pv\操作卡.md'
  if(Test-Path -LiteralPath $ops){
    $oc=Get-Utf8 $ops
    if($oc -match '分析方式'){ Write-Check PASS 'WF-OPS-HONESTY' '项目填写' 'ops-has-method' }
    if($oc -match 'failed' -and $oc -match '逐镜完成'){ Write-Check FAIL 'WF-OPS-HONESTY' '不得由 AI 伪称完成' 'ops-failed-but-complete-claimed' }
    if($oc -match '抽帧仅辅助'){ Write-Check PASS 'WF-OPS-HONESTY' '项目填写' 'ops-frame-auxiliary' }
  }

  $imgReg=Join-Path $ProjectRoot 'images\图片登记.md'
  if(Test-Path -LiteralPath $imgReg){
    $ir=Get-Utf8 $imgReg
    if($ir -match 'IMG-'){ Write-Check PASS 'WF-FINGERPRINT-FIELD' '项目填写' 'image-ids-present' } else { Write-Check WARN 'WF-FINGERPRINT-FIELD' '项目填写' 'image-ids-none' }
  }
  $imgCov=Join-Path $ProjectRoot 'images\覆盖度.md'
  if(Test-Path -LiteralPath $imgCov){ Write-Check PASS 'WF-REPO-MISSING' '项目填写' 'image-coverage-present' }

  $xf=Join-Path $ProjectRoot 'fusion\跨模态矩阵.md'
  if(Test-Path -LiteralPath $xf){
    $xc=Get-Utf8 $xf
    if($xc -match 'conflict' -or $xc -match '矛盾'){ Write-Check PASS 'WF-TEMPLATE-SEPARATION' '项目填写' 'fusion-conflict-field' }
    if($xc -match '并排' -or $xc -match '不静默'){ Write-Check PASS 'WF-TEMPLATE-SEPARATION' '项目填写' 'fusion-no-silent-resolve' }
  }

  $mat=Join-Path $ProjectRoot 'intake\材料清单.md'
  if(Test-Path -LiteralPath $mat){
    $mc=Get-Utf8 $mat
    if($mc -match 'sha256' -or $mc -match 'SHA256'){ Write-Check PASS 'WF-FINGERPRINT-FIELD' '项目填写' 'material-hash-column' }
    if($mc -match 'obtained_at' -or $mc -match '获取'){ Write-Check PASS 'WF-FINGERPRINT-FIELD' '项目填写' 'material-time-column' }
  }

  $urlMan=Join-Path $ProjectRoot 'intake\url-manifest.md'
  if(Test-Path -LiteralPath $urlMan){
    $um=Get-Utf8 $urlMan
    if($um -match 'COMPLETE' -and $um -match 'PARTIAL' -and ($um -match 'FAILED' -or $um -match 'skipped')){
      Write-Check PASS 'WF-URL-FULLTEXT' '项目填写' 'url-manifest-has-fulltext-status-vocab'
    } elseif($um -match '\|\s*skipped\s*\|' -or $um -match '\|\s*COMPLETE\s*\|' -or $um -match '\|\s*PARTIAL\s*\|' -or $um -match '\|\s*FAILED\s*\|'){
      Write-Check PASS 'WF-URL-FULLTEXT' '项目填写' 'url-manifest-uses-fulltext-status'
    } else {
      Write-Check FAIL 'WF-URL-FULLTEXT' '项目填写' 'url-manifest-missing-COMPLETE-PARTIAL-FAILED-or-skipped'
    }
    # exact COMPLETE status cells, not "COMPLETE / PARTIAL / FAILED / skipped" vocab lists
    foreach($row in [regex]::Matches($um, '(?m)^\s*\|(?!\s*[-:| ]+\|)\s*(U-[^|]+)\|([^|]*)\|([^|]*)\|([^|]*)\|([^|]*)\|\s*COMPLETE\s*\|')){
      $uid=$row.Groups[1].Value.Trim()
      $found=$false
      $integ=Join-Path $ProjectRoot ("intake\fetch\" + $uid + "-完整性核验.md")
      if(Test-Path -LiteralPath $integ){ $found=$true }
      if($um -match [regex]::Escape($uid) -and $um -match '完整性核验'){ $found=$true }
      $fetchDir=Join-Path $ProjectRoot 'intake\fetch'
      if(-not $found -and (Test-Path -LiteralPath $fetchDir)){
        foreach($cf in @(Get-ChildItem -LiteralPath $fetchDir -Filter '*完整性核验.md' -File -ErrorAction SilentlyContinue)){
          $cc=Get-Utf8 $cf.FullName
          if($cc -and ($cc -match [regex]::Escape($uid))){ $found=$true; break }
        }
      }
      if($found){ Write-Check PASS 'WF-URL-FULLTEXT' '项目填写' ("complete-has-integrity:"+$uid) }
      else { Write-Check FAIL 'WF-URL-FULLTEXT' '项目填写' ("complete-missing-integrity:"+$uid) }
    }
  }

  $taskDir=Join-Path $ProjectRoot 'reading\ai-tasks'

  if(Test-Path -LiteralPath $taskDir){
    $taskFiles=Get-ChildItem -LiteralPath $taskDir -File -Filter '*.md' -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne '.gitkeep' }
    foreach($tf in @($taskFiles)){
      $tc=Get-Utf8 $tf.FullName
      $need=@('非目标','验收标准','风险','是否需用户批准')
      $miss=@()
      foreach($n in $need){ if($tc -notmatch [regex]::Escape($n)){ $miss += $n } }
      if($miss.Count -eq 0){ Write-Check PASS 'WF-TASK-CARD' '项目填写' ("task-card-fields-ok:"+$tf.Name) }
      else { Write-Check FAIL 'WF-TASK-CARD' '项目填写' ("task-card-missing-fields:"+$tf.Name+" :: "+($miss -join ', ')) }
      if($tc -match '记录方式' -and ($tc -match '模型' -or $tc -match '提示要点')){
        Write-Check PASS 'WF-PROVENANCE-TEMPLATE' '项目填写' ("task-card-provenance:"+$tf.Name)
      } else {
        Write-Check WARN 'WF-PROVENANCE-TEMPLATE' '项目填写' ("task-card-provenance-optional:"+$tf.Name)
      }
    }
  }

  $firstNotes=@()
  $notesDir=Join-Path $ProjectRoot 'reading\notes'
  if(Test-Path -LiteralPath $notesDir){
    $firstNotes=Get-ChildItem -LiteralPath $notesDir -File -Filter '*.md' -ErrorAction SilentlyContinue
    foreach($nf in @($firstNotes)){
      $nc=Get-Utf8 $nf.FullName
      if($nc -match '复读补注'){ Write-Check PASS 'WF-TEMPLATE-SEPARATION' '项目填写' ("note-has-reread:"+$nf.Name) }
      else { Write-Check FAIL 'WF-TEMPLATE-SEPARATION' '项目填写' ("note-missing-reread-section:"+$nf.Name) }
    }
  }

  $synDir=Join-Path $ProjectRoot 'reading\synthesis'
  if(Test-Path -LiteralPath $synDir){
    foreach($sf in @(Get-ChildItem -LiteralPath $synDir -File -Filter '*.md' -ErrorAction SilentlyContinue)){
      $scx=Get-Utf8 $sf.FullName
      if($scx -match '不是证据' -or $scx -match '不是原文证据' -or $scx -match '仅供导航' -or $scx -match '引用须回原文'){
        Write-Check PASS 'WF-TEMPLATE-SEPARATION' '项目填写' ("synthesis-not-evidence:"+$sf.Name)
      } else {
        Write-Check WARN 'WF-TEMPLATE-SEPARATION' '项目填写' ("synthesis-missing-not-evidence-disclaimer:"+$sf.Name)
      }
    }
  }

  $claimsPath=Join-Path $ProjectRoot 'data\claims.json'
  $evPath=Join-Path $ProjectRoot 'data\evidence.json'
  $srcPath=Join-Path $ProjectRoot 'data\sources.json'
  try{
    if(Test-Path -LiteralPath $srcPath){ $null=Get-Utf8 $srcPath|ConvertFrom-Json; Write-Check PASS 'WF-JSON' '项目填写' 'json:sources' }
    if(Test-Path -LiteralPath $evPath){ $null=Get-Utf8 $evPath|ConvertFrom-Json; Write-Check PASS 'WF-JSON' '项目填写' 'json:evidence' }
    if(Test-Path -LiteralPath $claimsPath){
      $claims=Get-Utf8 $claimsPath|ConvertFrom-Json
      Write-Check PASS 'WF-JSON' '项目填写' 'json:claims'
      if($claims.claims){
        $evIds=@{}
        if(Test-Path -LiteralPath $evPath){ foreach($e in (Get-Utf8 $evPath|ConvertFrom-Json).evidence){ $evIds[[string]$e.evidence_id]=$true } }
        foreach($c in $claims.claims){
          $g=[string]$c.grade
          if($g -notin @('FACT','CANON','INFER','OPINION')){ Write-Check FAIL 'WF-FACT-GRADE, WF-URL-FULLTEXT' '项目填写' ("bad-grade:"+$c.claim_id) } else { Write-Check PASS 'WF-FACT-GRADE, WF-URL-FULLTEXT' '项目填写' ("grade-ok:"+$c.claim_id) }
          if($g -in @('FACT','CANON')){
            foreach($id in @($c.evidence_ids)){
              if($evIds.ContainsKey([string]$id)){ Write-Check PASS 'WF-FACT-GRADE, WF-URL-FULLTEXT' '项目填写' ("claim-evidence:"+$c.claim_id+"->"+$id) }
              else { Write-Check FAIL 'WF-FACT-GRADE, WF-URL-FULLTEXT' '项目填写' ("missing-evidence-ref:"+$c.claim_id+"->"+$id) }
            }
          }
        }
      }
    }
  } catch { Write-Check FAIL 'WF-JSON' '项目填写' ("json-parse-error: "+$_) }
}

Write-Log ("==== SUMMARY pass="+$Pass+" warn="+$Warn+" fail="+$Fail+" ====") 'Cyan'
if($Fail -gt 0){
  Write-Log "---- FAIL details (code / owner / message) ----" 'Red'
  foreach($item in $script:FailItems){
    Write-Log (" - "+$item.Code+" / "+$item.Owner+" / "+$item.Message)
  }
  Complete-ScriptUsageLog -ExitCode 1 -Summary ("fail="+$Fail)
  Save-LogFile
  exit 1
} else {
  Complete-ScriptUsageLog -ExitCode 0 -Summary ("pass="+$Pass)
  Save-LogFile
  exit 0
}
