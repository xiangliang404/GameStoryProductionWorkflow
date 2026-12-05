#Requires -Version 5.1
# Register-CoverAdviceBatch.ps1
# 情形 S「文案反查与封面建议」：登记已写好的视频文案和/或多版封面，写出确定性清单与建议骨架（字段默认待补）。
# 稳定名称：文案反查与封面建议。脚本不得调用模型，也不得假装已经上网。
# 完成封面建议不等于已校对。完成封面建议不等于可引用进成片。完成封面建议不等于已定主题。完成封面建议不等于已制作封面。
# 不得编造官方原文。不得编造角色形象或官方配色。证据不足标未确认或待补。本面板不是 Unity/IMA 官方插件。
# 运行本批登记不得自动启动使用日志会话。建议的下一步必须是工作流步骤，不是解读主题。
# 工作流不剪辑、不导出成品封面。封面建议是包装建议，不是主题决定。
# 用法：
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Register-CoverAdviceBatch.ps1 -ProjectRoot . -Mode CopyReverse -CopyFile ".\文案.md" -WhatIf
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Register-CoverAdviceBatch.ps1 -SelfTest

[CmdletBinding()]
param(
  [string]$ProjectRoot = '',
  [ValidateSet('CopyReverse','CoverCompare','Both','Auto')]
  [string]$Mode = 'Auto',
  [string]$CopyFile = '',
  [string]$CopyText = '',
  [string]$CoverDir = '',
  [string]$Keywords = '',
  [string]$BatchId = '',
  [string]$HintText = '',
  [string]$HintFile = '',
  [switch]$OpenPanel,
  [switch]$WhatIf,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
. (Join-Path $here 'EncodingUtils.ps1')

function Write-Utf8([string]$Path, [string]$Content) {
  # 写出 UTF-8 BOM，避免中文 Windows 记事本把无 BOM 的 UTF-8 当成 ANSI/GBK。
  $enc = New-Object System.Text.UTF8Encoding $true
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path -LiteralPath $dir)) {
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
  }
  [System.IO.File]::WriteAllText($Path, $Content, $enc)
}

. (Join-Path $here 'CoverAdvice.ps1')

function Write-Info([string]$Message) { Write-Host $Message }

# 使用日志：仅在已有会话时追加脚本行；不得因本脚本自动 Start 新会话。
$usageLib = Join-Path $here 'UsageLog.ps1'
if (Test-Path -LiteralPath $usageLib) { . $usageLib }
elseif (-not (Get-Command Exit-WithUsageLog -ErrorAction SilentlyContinue)) {
  function Exit-WithUsageLog { param([int]$Code = 0, [string]$Summary = '') exit $Code }
  function Complete-ScriptUsageLog { param([int]$ExitCode = 0, [string]$Summary = '') }
  function Initialize-ScriptUsageLog { }
}

if ($OpenPanel) {
  $panel = Join-Path (Split-Path -Parent $here) 'packs\cover-advice\panel.html'
  if (Test-Path -LiteralPath $panel) {
    Start-Process -FilePath $panel
    Write-Info "已尝试打开面板：$panel"
  } else {
    Write-Info "找不到面板：$panel"
  }
  if (-not $SelfTest -and [string]::IsNullOrWhiteSpace($CopyFile) -and [string]::IsNullOrWhiteSpace($CopyText) -and [string]::IsNullOrWhiteSpace($CoverDir) -and [string]::IsNullOrWhiteSpace($ProjectRoot)) {
    Exit-WithUsageLog 0 'opened-panel-only'
  }
}

if ($SelfTest) {
  Write-Info 'SelfTest：情形 S 文案反查与封面建议。只用本地虚构占位，不访问网络，不调用模型。'
  $work = Join-Path ([System.IO.Path]::GetTempPath()) ('gspw-ca-selftest-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
  if ($WhatIf) {
    Write-Info ("WhatIf：将在临时目录创建虚构文案与封面并生成建议骨架。计划目录：$work")
    Write-Info 'WhatIf：不访问网络，不调用模型，不启动使用日志会话。'
    Exit-WithUsageLog 0 'selftest-whatif'
  }
  New-Item -ItemType Directory -Path $work -Force | Out-Null
  $imgDir = Join-Path $work 'covers'
  New-Item -ItemType Directory -Path $imgDir -Force | Out-Null
  $png1 = Join-Path $imgDir 'demo-cover-v1.png'
  $png2 = Join-Path $imgDir 'demo-cover-v2.png'
  [System.IO.File]::WriteAllBytes($png1, [byte[]](0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A))
  [System.IO.File]::WriteAllBytes($png2, [byte[]](0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A))
  $copyPath = Join-Path $work 'demo-script.md'
  $enc = New-Object System.Text.UTF8Encoding $true
  [System.IO.File]::WriteAllText($copyPath, "虚构教学口播草稿：廊钟在第三声停下之后的检修告示。这不是正式主题裁定。`r`n", $enc)
  $proj = Join-Path $work 'project'
  New-Item -ItemType Directory -Path (Join-Path $proj 'intake\derived\cover-advice') -Force | Out-Null
  $ProjectRoot = $proj
  $CopyFile = $copyPath
  $CoverDir = $imgDir
  $Keywords = '廊钟 夜修'
  $BatchId = 'CA-SELFTEST'
  $Mode = 'Both'
  $HintText = 'SelfTest 虚构提示：Wiki 待补；热度待补；用户画像未确认'
}

if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
  $ProjectRoot = (Resolve-Path -LiteralPath (Join-Path $here '..')).Path
} else {
  $ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
}

# 运行本批登记不得自动启动使用日志会话。给出 -ProjectRoot 不是启动日志的许可。

if (-not [string]::IsNullOrWhiteSpace($HintFile)) {
  if (-not (Test-Path -LiteralPath $HintFile)) { throw ("HintFile 不存在：$HintFile") }
  $HintText = (Read-Utf8File $HintFile)
}

if (-not [string]::IsNullOrWhiteSpace($CopyFile)) {
  $CopyFile = (Resolve-Path -LiteralPath $CopyFile).Path
  if ([string]::IsNullOrWhiteSpace($CopyText)) {
    $CopyText = (Read-Utf8File $CopyFile)
  }
}

$resolvedMode = Resolve-CoverAdviceMode -Mode $Mode -CopyFile $CopyFile -CopyText $CopyText -CoverDir $CoverDir -Keywords $Keywords
$hasCopy = -not [string]::IsNullOrWhiteSpace($CopyFile) -or -not [string]::IsNullOrWhiteSpace($CopyText)
$hasCover = -not [string]::IsNullOrWhiteSpace($CoverDir)
if ($resolvedMode -eq 'CopyReverse' -and -not $hasCopy) {
  throw '模式「文案反查封面建议」必须提供 -CopyFile 或 -CopyText（已写好的视频文案）。可先 -OpenPanel 查看说明。'
}
if ($resolvedMode -eq 'CoverCompare' -and -not $hasCover) {
  throw '模式「多版封面对照建议」必须提供 -CoverDir（多版封面文件夹）。可先 -OpenPanel 查看说明。'
}
if ($resolvedMode -eq 'Both' -and (-not $hasCopy -or -not $hasCover)) {
  throw '两种模式一起时必须同时提供文案（-CopyFile 或 -CopyText）与 -CoverDir。'
}
if (-not $hasCopy -and -not $hasCover) {
  throw '必须提供已写好的视频文案（-CopyFile 或 -CopyText）和/或封面文件夹（-CoverDir）。可先 -OpenPanel 查看说明。'
}

if ($hasCover) {
  $CoverDir = (Resolve-Path -LiteralPath $CoverDir).Path
}

if ([string]::IsNullOrWhiteSpace($BatchId)) {
  $BatchId = New-CoverAdviceBatchId
}

$outRoot = Join-Path $ProjectRoot ('intake\derived\cover-advice\' + $BatchId)
$modeLabel = Get-CoverAdviceModeLabel -Mode $resolvedMode
Write-Info ("文案反查与封面建议 / 情形 S / 批次 $BatchId")
Write-Info ("Mode=$resolvedMode / $modeLabel")
Write-Info ("CopyFile=$CopyFile")
Write-Info ("CoverDir=$CoverDir")
Write-Info ("OutDir=$outRoot")
Write-Info '脚本不会上网，也不会调用模型。未真正打开网页不得声称已核对。'
Write-Info '工作流不剪辑、不导出成品封面。封面建议是包装建议，不是主题决定。'

$items = @()
if ($hasCover) {
  $items = @(Get-CoverAdviceInventory -CoverDir $CoverDir)
}
Write-Info ("扫描到封面文件：$($items.Count)")

if ($WhatIf) {
  Write-Info 'WhatIf：将写出作业卡、文案反查记录、封面建议、多版封面对照、热度与用户画像记录、检索日志、inventory.json 与 records/ 单条骨架。'
  Write-Info 'WhatIf：不访问网络，不调用模型，不覆盖 intake/raw，不自动启动使用日志会话。'
  if (Get-Command Complete-ScriptUsageLog -ErrorAction SilentlyContinue) {
    Complete-ScriptUsageLog -ExitCode 0 -Summary 'whatif'
  }
  Exit-WithUsageLog 0 'whatif'
}

New-Item -ItemType Directory -Path $outRoot -Force | Out-Null
$recordsDir = Join-Path $outRoot 'records'
New-Item -ItemType Directory -Path $recordsDir -Force | Out-Null

$projName = Split-Path -Leaf $ProjectRoot
$texts = New-CoverAdviceSkeletonTexts -BatchId $BatchId -Mode $resolvedMode -Items $items -CopyFile $CopyFile -CopyText $CopyText -CoverDir $CoverDir -Keywords $Keywords -HintText $HintText -ProjectName $projName
Write-Utf8 (Join-Path $outRoot '作业卡.md') $texts.Card
Write-Utf8 (Join-Path $outRoot '文案反查记录.md') $texts.Reverse
Write-Utf8 (Join-Path $outRoot '封面建议.md') $texts.Advice
Write-Utf8 (Join-Path $outRoot '多版封面对照.md') $texts.Compare
Write-Utf8 (Join-Path $outRoot '热度与用户画像记录.md') $texts.Heat
Write-Utf8 (Join-Path $outRoot '检索日志.md') $texts.Log
Write-Utf8 (Join-Path $outRoot 'last-pick.md') $texts.Pick

if (-not [string]::IsNullOrWhiteSpace($CopyText)) {
  $snippet = $CopyText.Trim()
  if ($snippet.Length -gt 800) { $snippet = $snippet.Substring(0, 800) + "`r`n…（骨架仅保存短摘录，不是解说引用）" }
  $copyNote = @"
# 已登记文案短摘录（情形 S）

- 情形：S
- 批次号：$BatchId
- 文案来源/文件：$(if ($CopyFile) { $CopyFile } else { '（对话粘贴 / -CopyText）' })
- 本面板不是 Unity/IMA 官方插件
- 不得编造官方原文
- 短摘录只用于定位，不是解说引用
- 完成封面建议不等于可引用进成片

$snippet
"@
  Write-Utf8 (Join-Path $outRoot 'registered-copy.md') $copyNote
}

foreach ($it in $items) {
  $rec = New-CoverAdviceCoverRecordText -Item $it -BatchId $BatchId -Keywords $Keywords
  Write-Utf8 (Join-Path $recordsDir ($it.record_id + '.md')) $rec
}

$inventory = [pscustomobject]@{
  case             = '情形 S'
  stable_name      = '文案反查与封面建议'
  mode             = $resolvedMode
  mode_label       = $modeLabel
  batch_id         = $BatchId
  copy_file        = $CopyFile
  cover_dir        = $CoverDir
  keywords         = $Keywords
  generated_at     = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
  timezone         = 'Asia/Shanghai'
  script_browses   = $false
  script_calls_llm = $false
  note             = '字段默认待补。AI 须按协议上网核对；未打开网页不得声称已核对。不得编造官方原文。不得编造角色形象或官方配色。热度只记录实际看到的公开可见指标。工作流不剪辑、不导出成品封面。'
  covers           = $items
}
$jsonPath = Join-Path $outRoot 'inventory.json'
$json = $inventory | ConvertTo-Json -Depth 6
Write-Utf8 $jsonPath $json

Write-Info "已写出：$outRoot"
Write-Info '下一步：由读完工作流的 AI 按 packs/cover-advice/protocol.md 根据文案线索反查公开 Wiki，或对照多版封面与公开热度；多候选则 NEED_CONFIRM 请人选定。'
Write-Info '完成封面建议不等于已校对，也不等于可引用进成片，更不等于已制作封面。本面板不是 Unity/IMA 官方插件。'

if (Get-Command Complete-ScriptUsageLog -ErrorAction SilentlyContinue) {
  Complete-ScriptUsageLog -ExitCode 0 -Summary ('batch=' + $BatchId + '; covers=' + $items.Count)
}
Exit-WithUsageLog 0 ('batch=' + $BatchId)
