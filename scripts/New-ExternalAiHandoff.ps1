# New-ExternalAiHandoff.ps1
# 生成交给 IMA / DeepSeek / 豆包 / 文心等外部 AI 的交接指令与本地面板。
# 只生成指令和卡片，不调用任何外部模型，不能自动写回 IMA。这不是官方插件。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
  [string]$Task = "",
  [ValidateSet('ima','deepseek','doubao','wenxin','generic')]
  [string]$Tool = "generic",
  [string]$SectionId = "",
  [string]$SkillPackPath = "",
  [string]$OutDir = "",
  [string]$OutFile = "",
  [string]$HandoffId = "HO-001",
  [string]$NextStep = "",
  [switch]$Copy,
  [switch]$ShowPanel,
  [switch]$WhatIf,
  [switch]$SelfTest,
  [switch]$ImportPasteBack,
  [string]$PasteFile = ""
)

$ErrorActionPreference = 'Stop'

function Write-Info([string]$Message) { Write-Host $Message }

function Write-Utf8([string]$Path, [string]$Content) {
  # 写出 UTF-8 BOM，避免中文 Windows 记事本把无 BOM 的 UTF-8 当成 ANSI/GBK。读取仍兼容带/不带 BOM。
  $enc = New-Object System.Text.UTF8Encoding $true
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path -LiteralPath $dir)) {
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
  }
  [System.IO.File]::WriteAllText($Path, $Content, $enc)
}

function Get-Utf8File([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path)) { return $null }
  $bytes = [System.IO.File]::ReadAllBytes($Path)
  $utf8 = New-Object System.Text.UTF8Encoding $false
  if ($bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191) {
    return $utf8.GetString($bytes, 3, $bytes.Length - 3)
  }
  return $utf8.GetString($bytes)
}

function Resolve-SkillPackPath {
  if ($SkillPackPath -and $SkillPackPath.Trim().Length -gt 0) {
    return $SkillPackPath
  }
  $here = $PSScriptRoot
  if ([string]::IsNullOrWhiteSpace($here)) {
    $here = Split-Path -Parent $MyInvocation.MyCommand.Path
  }
  return (Join-Path $here '..\packs\external-ai')
}

function Get-ToolLabel([string]$Name) {
  switch ($Name) {
    'ima' { return 'IMA 笔记' }
    'deepseek' { return 'DeepSeek' }
    'doubao' { return '豆包' }
    'wenxin' { return '文心' }
    default { return '通用外部 AI 工具' }
  }
}

function Get-ToolTip([string]$Name) {
  switch ($Name) {
    'ima' { return '请把 skill.md（可选 AGENT.md / SOUL.md / USER.md）上传或粘贴到 IMA Copilot 可引用处，再粘贴本指令。结果由人手工粘回仓库。不能自动写回 IMA。这不是官方插件。' }
    'deepseek' { return '请在 DeepSeek 新建对话，先上传或粘贴 skill.md，或直接使用下面已包含技能要点的完整指令。不要把本地路径当成可打开的网址。这不是官方插件。' }
    'doubao' { return '请在豆包中手动粘贴或上传 skill.md 与本指令。这不是官方插件。' }
    'wenxin' { return '请在文心中手动粘贴或上传 skill.md 与本指令。这不是官方插件。' }
    default { return '请把完整指令粘贴到你的 AI 工具。若工具支持上传文件，也可先上传 skill.md。这不是官方插件。不能自动写回 IMA。' }
  }
}

$packRoot = [System.IO.Path]::GetFullPath((Resolve-SkillPackPath))
$skillFile = Join-Path $packRoot 'skill.md'
$panelTemplate = Join-Path $packRoot 'panel.html'

Write-Info "技能包目录：$packRoot"

if ($SelfTest) {
  Write-Info "SelfTest：只用虚构占位任务，不调用外部 AI，不读取真实剧情。"
  $work = Join-Path ([System.IO.Path]::GetTempPath()) ("gspw-handoff-selftest-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
  if (-not $Task) { $Task = '根据虚构选段 SX-001 的登记字段，列出转写校对卡里仍为「未打开 / 待校对」的项，不要补写剧情，不得替用户定主题。' }
  if (-not $SectionId) { $SectionId = 'CH00-S04' }
  if (-not $NextStep) { $NextStep = '请用户打开对应截图后校对转写，再决定是否填写初看笔记。不要把选段标成全文。' }
  $HandoffId = 'HO-SELFTEST'
  $Tool = 'generic'
  $OutDir = Join-Path $work 'derived'
  $ProjectRoot = $work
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
  Initialize-ScriptUsageLog -ProjectRoot $ProjectRoot -ScriptName 'New-ExternalAiHandoff.ps1' -ArgumentSummary $usageSummary -IsWhatIf:$usageWhatIf -IsSelfTest:$usageSelfTest
}

if ([string]::IsNullOrWhiteSpace($Task)) {
  $Task = '（请把本轮要做的一项可验证任务写在这里。一次只做这一项。）'
}
if ([string]::IsNullOrWhiteSpace($SectionId)) { $SectionId = '未知' }
if ([string]::IsNullOrWhiteSpace($NextStep)) {
  $NextStep = '完成后请告诉用户：建议下一步做哪一项工作流动作（例如校对转写、填写初看、对照门禁、继续下一节）。不要建议主题或象征结论。'
}

if (-not $OutDir -or $OutDir.Trim().Length -eq 0) {
  if ($OutFile -and $OutFile.Trim().Length -gt 0) {
    $OutDir = Split-Path -Parent $OutFile
  } elseif ($ProjectRoot -and $ProjectRoot.Trim().Length -gt 0) {
    $OutDir = Join-Path $ProjectRoot ("intake\derived\handoff\" + $HandoffId)
  } else {
    throw "请指定 -OutDir、-OutFile，或同时给出 -ProjectRoot。"
  }
}

$skillBody = Get-Utf8File $skillFile
if (-not $skillBody) {
  Write-Info "警告：未找到 skill.md，完整指令将只包含内置铁规则摘要。请检查 -SkillPackPath 或仓库 packs/external-ai/skill.md。"
  $skillBody = @"
# 内置铁规则摘要（未读到外部 skill.md 文件时使用）
- 不得替用户定主题
- 不能自动写回 IMA
- 这不是官方插件
- 一次只做一项任务；不得假装已获取或已看；选段不得冒充全文；初看只能由人写
"@
}

$toolLabel = Get-ToolLabel $Tool
$toolTip = Get-ToolTip $Tool
$now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'

$fullInstruction = @"
把这句话发给你的 AI 工具，剩下的交给它。

你正在协助 GameStoryProductionWorkflow（游戏剧情解析与解说）。这不是官方插件。不能自动写回 IMA。不得替用户定主题。

【目标工具】$toolLabel
【使用提示】$toolTip
【节次】$SectionId
【本轮唯一任务】$Task

【必须遵守】
- 不得替用户定主题
- 不能自动写回 IMA
- 这不是官方插件
- 一次只做上面这一项任务，做完即停，不要扩张范围
- 不得假装已获取全文、已看完视频或已读完未提供的材料
- 选段或摘录不得冒充某一章已完整获取
- 不要把你的判断写进初看栏；初看只能由用户自己写
- 看不清就标「无法辨认」，禁止猜字
- 建议的下一步必须是工作流步骤（校对、写初看、跑门禁、继续某一节），不要写解读主题
- 后续解读必须加载已核准术语。AI 草稿不得当作已核准。未核准草稿须标明不得当作已定论。不能把整个工作区一次性塞进提示。多选不放开解说引用禁令。不得编造官方原文。
- 对话备份与日志（需开启）（情形 O）默认未开启。过完新手引导后，每一次对话开始前须询问是否开启；开启才备份并启动日志系统，不开启则不备份、不启动日志系统。未回答前不得默默开始记录。对话中输入「启动备份」「启动日志系统」「开启备份」「开启日志」等含义可从该时点开启，不得回填；「关闭备份」「关闭日志系统」等含义可关闭。完成新手引导不等于已同意备份。同意备份不等于已选方向。本面板不是 Unity/IMA 官方插件。使用日志不替代迭代日志。不得记密钥。不得把整章剧情正文抓进使用日志。
- 按记忆检索、打分、再请你确认（情形 Q）是按需考据工具，不是每次启动都要问的步骤；完成检索不等于已校对，也不等于可引用进成片；不得编造官方原文。日常习惯与流程方案（情形 P）：过完新手引导并先回答是否备份（开启或拒绝都算已回答）后，请先输入你的日常习惯与流程，再给出若干方案供人选定，或按我自己输入的流程执行，然后按该选择与目标继续。未回答前不得默默选定方案。不得发明工作流里不存在的能力；无对应模块的步骤标「人工步骤 / 工作流暂无对应模块」。不得自动批准方案，不得替人定主题。完成习惯登记或选定方案不等于已定主题，也不等于可引用进成片。若已有「我的流程」，建议的下一步必须来自该执行计划中的工作流步骤，不是解读主题。本面板不是 Unity/IMA 官方插件。

【请按此可粘贴格式回报】（请写进回复，便于人粘回工作流使用日志）
1. 本次提问：
2. 用户选择：
3. 思考过程：（请写出你愿意公开的推理。本工作流不能自动从 IMA 抓取思考，也不能从 DeepSeek / 豆包 / 文心内部自动抓取隐藏链式思考；未写出则只能记「思考过程未留存」，未回贴不得虚构思考。）
4. 结论 / 结果：
4b. 解答重点关键词：（若本轮已开启对话备份，请列出；没有则写「未提取/待补」，不得编造。解答重点关键词备份不是解说引用，也不能拿来定主题。）
4c. 本次读取的文件路径与文件名：（只写路径和文件名，不写整个文件正文；没有则写「本次未登记读取文件 / 待补」。）
5. 未完成或无法验证的项：
6. 建议的下一步工作流步骤：$NextStep

【技能要点（因你通常无法打开用户的本地路径，已粘贴如下。也可以改由用户先上传 packs/external-ai/skill.md）】

$skillBody
"@

$shortInstruction = @"
把这句话发给你的 AI 工具，剩下的交给它。

请先阅读用户上传或粘贴给你的 skill.md（GameStoryProductionWorkflow 外部协作技能要点）。那是本地文件，不是公开网址；不要臆造文档链接，也打开不了用户电脑上的路径。

读完后只做这一项任务：
【节次】$SectionId
【本轮唯一任务】$Task

必须遵守：不得替用户定主题；不能自动写回 IMA；这不是官方插件；一次只做这一项；不得假装已获取或已看；选段不得冒充全文；初看只能由人写；后续解读必须加载已核准术语；AI 草稿不得当作已核准；未核准草稿须标明不得当作已定论；不能把整个工作区一次性塞进提示；多选不放开解说引用禁令。对话备份与日志（需开启）默认未开启；启动备份或启动日志系统等含义可从该时点开启；写结论时填写解答重点关键词；本面板不是 Unity/IMA 官方插件。按记忆检索、打分、再请你确认（情形 Q）是按需考据工具，不是每次启动都要问的步骤；完成检索不等于已校对，也不等于可引用进成片；不得编造官方原文。日常习惯与流程方案（情形 P）：请先输入你的日常习惯与流程；可按我自己输入的流程执行；不得发明不存在的能力；无对应模块标「人工步骤 / 工作流暂无对应模块」；不得自动批准方案；不得替人定主题。

完成后请按「本次提问 / 用户选择 / 思考过程 / 结论」的可粘贴格式回报（不能自动从 IMA 抓取思考；未回贴不得虚构思考），并建议下一步工作流步骤：$NextStep
"@

if ($WhatIf) {
  Write-Info "WhatIf 计划："
  Write-Info ("  工具：$Tool ($toolLabel)")
  Write-Info ("  节次：$SectionId")
  Write-Info ("  任务：$Task")
  Write-Info ("  技能包：$packRoot")
  Write-Info ("  输出目录：$OutDir")
  Write-Info "  将写出：交接指令卡、完整粘贴指令、简短指令（请先上传 skill.md）、回贴记录草稿、本地面板。"
  if ($Copy) { Write-Info "  将尝试用 Set-Clipboard 复制完整指令；失败则提示手动复制。" }
  if ($ShowPanel) { Write-Info "  将用系统默认浏览器打开本地面板。" }
  Write-Info "  不会调用任何外部 AI，不能自动写回 IMA。这不是官方插件。"
  Exit-WithUsageLog 0
}

$card = @"
# 外部 AI 交接指令卡

| 字段 | 值 |
|------|----|
| handoff_id | $HandoffId |
| 目标工具 | $Tool |
| 任务（一句话） | $Task |
| 章节 / 节次 | $SectionId |
| 要阅读的技能包 | packs/external-ai/skill.md（外部工具读不了本地路径时，请用完整粘贴指令，或由用户上传该文件） |
| 必须遵守的约束 | 不得替用户定主题；不能自动写回 IMA；一次只做本项任务；不得假装已获取或已看；选段不得冒充全文；初看只能由人写；后续解读必须加载已核准术语；AI 草稿不得当作已核准；未核准草稿须标明不得当作已定论；不能把整个工作区一次性塞进提示；多选不放开解说引用禁令 |
| 期望回报格式 | 本次提问 / 用户选择 / 思考过程 / 结论 / 未完成项 / 建议的下一步工作流步骤（不能自动从 IMA 抓取思考；未回贴不得虚构思考） |
| 建议的下一步（工作流步骤） | $NextStep |
| 完整指令文件 | 指令-完整粘贴.md |
| 简短指令（请先上传 skill.md）文件 | 指令-请先阅读skill.md.md |
| 本地面板 | panel.html |
| 生成时间 | $now（Asia/Shanghai） |
| 状态 | 已生成指令待粘贴 |
| 这不是官方插件 | 是 |
| 不能自动写回 IMA | 是 |

把这句话发给你的 AI 工具，剩下的交给它。结果须经人核对后再写入本仓库笔记。
"@

$pasteBack = @"
# 外部 AI 回贴记录

| 字段 | 值 |
|------|----|
| handoff_id | $HandoffId |
| 来源工具 | $Tool |
| 回贴时间 | |
| 是否已对照铁规则抽查 | no |
| 是否把主题定论写进了初看栏 | no |
| 是否把选段标成了全文 | no |
| 是否声称已看完或已获取未提供的材料 | no |
| 写入的笔记路径或 note_id | |
| 建议的下一步是否被用户接受 | pending |
| 核对者 | |

## 回贴原文

（在此粘贴外部 AI 的回复。不得替用户定主题。不要在仓库样例里粘贴真实作品剧情正文。）
请尽量包含：本次提问、用户选择、思考过程、结论。不能自动从 IMA 抓取思考。若无思考过程，入库时标「思考过程未留存」，未回贴不得虚构思考。

## 本次提问

## 用户选择

## 思考过程

（没有则写：思考过程未留存）

## 结论

## 人工核对摘记

- 采用的部分：
- 需要改写或丢弃的部分：
- 下一步工作流步骤：
"@

Write-Utf8 (Join-Path $OutDir '交接指令卡.md') $card
Write-Utf8 (Join-Path $OutDir '指令-完整粘贴.md') $fullInstruction
Write-Utf8 (Join-Path $OutDir '指令-请先阅读skill.md.md') $shortInstruction
Write-Utf8 (Join-Path $OutDir '回贴记录.md') $pasteBack
if ($OutFile -and $OutFile.Trim().Length -gt 0) {
  Write-Utf8 $OutFile $fullInstruction
}

$panelSrc = Get-Utf8File $panelTemplate
if (-not $panelSrc) {
  Write-Info "警告：未找到 panel.html 模板，将写一份纯文本说明代替面板。"
  $panelSrc = "<!DOCTYPE html><html lang='zh-Hans'><head><meta charset='utf-8'><title>接入外部 AI 工具</title></head><body><h1>接入外部 AI 工具</h1><p>把这句话发给你的 AI 工具，剩下的交给它</p><pre id='instruction'></pre></body></html>"
}
function Protect-Html([string]$s) {
  return (($s -replace '&','&amp;') -replace '<','&lt;') -replace '>','&gt;'
}
$panelOut = $panelSrc.Replace('<!--INSTRUCTION-->', (Protect-Html $fullInstruction))
$panelOut = $panelOut.Replace('<!--NEXT-->', (Protect-Html $NextStep))
$panelPath = Join-Path $OutDir 'panel.html'
Write-Utf8 $panelPath $panelOut

if (Get-Command Add-UsageLogEntry -ErrorAction SilentlyContinue) {
  try {
    [void](Add-UsageLogEntry -ProjectRoot $ProjectRoot -Type Action -Actor script -Source handoff -Text ("已生成外部 AI 交接指令 " + $HandoffId + "，目标工具=" + $Tool) -JobId $HandoffId -HasThought '思考过程未留存' -AutoStartIfMissing)
  } catch { Write-Info ("使用日志记录失败：" + $_.Exception.Message) }
}

if ($ImportPasteBack) {
  if (-not $ProjectRoot) { throw "ImportPasteBack 需要 -ProjectRoot。" }
  $pf = $PasteFile
  if (-not $pf -or $pf.Trim().Length -eq 0) { $pf = Join-Path $OutDir '回贴记录.md' }
  if (-not (Test-Path -LiteralPath $pf)) { throw "找不到回贴文件：$pf" }
  $raw = Get-Utf8File $pf
  $parsed = Convert-PasteBackToUsageFields $raw
  [void](Add-UsageLogEntry -ProjectRoot $ProjectRoot -Type PasteBack -Actor ai -Source pasted-back -Text $raw -Question $parsed.Question -Choice $parsed.Choice -Thought $parsed.Thought -Result $parsed.Result -HasThought $parsed.HasThought -JobId $HandoffId -AutoStartIfMissing)
  Write-Info ("已把回贴写入使用日志。是否含思考过程：" + $parsed.HasThought)
}

Write-Info "已生成交接文件（未调用外部 AI）："
Write-Info ("  " + (Join-Path $OutDir '交接指令卡.md'))
Write-Info ("  " + (Join-Path $OutDir '指令-完整粘贴.md'))
Write-Info ("  " + (Join-Path $OutDir '指令-请先阅读skill.md.md'))
Write-Info ("  " + (Join-Path $OutDir '回贴记录.md'))
Write-Info ("  " + $panelPath)

if ($Copy) {
  try {
    Set-Clipboard -Value $fullInstruction
    Write-Info "已将完整指令写入剪贴板（Set-Clipboard）。"
  } catch {
    Write-Info "Set-Clipboard 失败。请打开 panel.html 点「复制指令」，或全选「指令-完整粘贴.md」后手动复制。"
  }
}

if ($ShowPanel) {
  try {
    Start-Process $panelPath | Out-Null
    Write-Info "已请求打开本地面板。若剪贴板在 file:// 下不可用，请全选后手动复制。"
  } catch {
    Write-Info "无法自动打开面板。请用浏览器打开：$panelPath"
  }
}

if ($SelfTest) {
  $ok = (Test-Path -LiteralPath (Join-Path $OutDir '交接指令卡.md')) -and (Test-Path -LiteralPath $panelPath)
  $txt = Get-Utf8File (Join-Path $OutDir '指令-完整粘贴.md')
  $panelTxt = Get-Utf8File $panelPath
  $need = @('把这句话发给你的 AI 工具','不得替用户定主题','不能自动写回 IMA','这不是官方插件','不能自动从 IMA 抓取思考','未回贴不得虚构思考','思考过程未留存','后续解读必须加载已核准术语','AI 草稿不得当作已核准','不能把整个工作区一次性塞进提示','对话备份与日志（需开启）','启动备份','启动日志系统','解答重点关键词','本面板不是 Unity/IMA 官方插件','按记忆检索、打分、再请你确认','日常习惯与流程方案','请先输入你的日常习惯与流程','按我自己输入的流程执行','人工步骤 / 工作流暂无对应模块')
  foreach ($n in $need) {
    if ($txt.IndexOf($n) -lt 0 -or $panelTxt.IndexOf($n) -lt 0) {
      Write-Info "SelfTest 失败：指令或面板缺少固定用语：$n"
      Exit-WithUsageLog 1
    }
  }
  if (-not $ok) { Write-Info "SelfTest 失败：未写出卡片或面板。"; Exit-WithUsageLog 1 }
  Write-Info ("SelfTest 工作目录：$OutDir")
  Write-Info "SelfTest 通过：已生成虚构占位指令与面板。未调用外部 AI，不能自动写回 IMA。这不是官方插件。"
}
Exit-WithUsageLog 0
