#Requires -Version 5.1
# Register-ImageAttributionBatch.ps1
# 情形 R「散图分类与归属文档」：扫描散图文件夹，写出确定性清单与归属骨架（字段默认待补）。
# 稳定名称：散图分类与归属文档。脚本不得调用模型，也不得假装已经上网。
# 完成散图归属不等于已校对。完成散图归属不等于可引用进成片。不得编造归属或事件。
# 证据不足标未确认或待补。本面板不是 Unity/IMA 官方插件。
# 运行本批登记不得自动启动使用日志会话。建议的下一步必须是工作流步骤，不是解读主题。
# 用法：
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Register-ImageAttributionBatch.ps1 -ProjectRoot . -ImageDir "D:\散图" -WhatIf
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Register-ImageAttributionBatch.ps1 -SelfTest

[CmdletBinding()]
param(
  [string]$ProjectRoot = '',
  [string]$ImageDir = '',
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

. (Join-Path $here 'ImageAttribution.ps1')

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
  $panel = Join-Path (Split-Path -Parent $here) 'packs\image-attribution\panel.html'
  if (Test-Path -LiteralPath $panel) {
    Start-Process -FilePath $panel
    Write-Info "已尝试打开面板：$panel"
  } else {
    Write-Info "找不到面板：$panel"
  }
  if (-not $SelfTest -and [string]::IsNullOrWhiteSpace($ImageDir) -and [string]::IsNullOrWhiteSpace($ProjectRoot)) {
    Exit-WithUsageLog 0 'opened-panel-only'
  }
}

if ($SelfTest) {
  Write-Info 'SelfTest：情形 R 散图分类与归属文档。只用本地虚构占位，不访问网络，不调用模型。'
  $work = Join-Path ([System.IO.Path]::GetTempPath()) ('gspw-ia-selftest-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
  if ($WhatIf) {
    Write-Info ("WhatIf：将在临时目录创建虚构占位图片并生成归属骨架。计划目录：$work")
    Write-Info 'WhatIf：不访问网络，不调用模型，不启动使用日志会话。'
    Exit-WithUsageLog 0 'selftest-whatif'
  }
  New-Item -ItemType Directory -Path $work -Force | Out-Null
  $imgDir = Join-Path $work 'images'
  New-Item -ItemType Directory -Path $imgDir -Force | Out-Null
  $png1 = Join-Path $imgDir 'sample-event-a.png'
  $png2 = Join-Path $imgDir 'sample-event-b.png'
  [System.IO.File]::WriteAllBytes($png1, [byte[]](0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A))
  [System.IO.File]::WriteAllBytes($png2, [byte[]](0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A))
  $proj = Join-Path $work 'project'
  New-Item -ItemType Directory -Path (Join-Path $proj 'intake\derived\image-attribution') -Force | Out-Null
  $ProjectRoot = $proj
  $ImageDir = $imgDir
  $BatchId = 'IA-SELFTEST'
  $HintText = 'SelfTest 虚构提示：网站待补；群待补；署名待补'
}

if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
  $ProjectRoot = (Resolve-Path -LiteralPath (Join-Path $here '..')).Path
} else {
  $ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
}

# 运行本批登记不得自动启动使用日志会话。给出 -ProjectRoot 不是启动日志的许可。

if ([string]::IsNullOrWhiteSpace($ImageDir)) {
  throw '必须提供 -ImageDir（散图文件夹）。可先 -OpenPanel 查看说明。'
}
$ImageDir = (Resolve-Path -LiteralPath $ImageDir).Path

if (-not [string]::IsNullOrWhiteSpace($HintFile)) {
  if (-not (Test-Path -LiteralPath $HintFile)) { throw ("HintFile 不存在：$HintFile") }
  $HintText = (Read-Utf8File $HintFile)
}

if ([string]::IsNullOrWhiteSpace($BatchId)) {
  $BatchId = New-ImageAttributionBatchId
}

$outRoot = Join-Path $ProjectRoot ('intake\derived\image-attribution\' + $BatchId)
Write-Info ("散图分类与归属文档 / 情形 R / 批次 $BatchId")
Write-Info ("ImageDir=$ImageDir")
Write-Info ("OutDir=$outRoot")
Write-Info '脚本不会上网，也不会调用模型。未真正打开网页不得声称已核对。'

$items = @(Get-ImageAttributionInventory -ImageDir $ImageDir)
Write-Info ("扫描到图片文件：$($items.Count)")

if ($WhatIf) {
  Write-Info 'WhatIf：将写出作业卡、归属文档、事件分组、检索日志、inventory.json 与 records/ 单条骨架。'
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
$texts = New-ImageAttributionSkeletonTexts -BatchId $BatchId -Items $items -ImageDir $ImageDir -HintText $HintText -ProjectName $projName
Write-Utf8 (Join-Path $outRoot '作业卡.md') $texts.Card
Write-Utf8 (Join-Path $outRoot '归属文档.md') $texts.Doc
Write-Utf8 (Join-Path $outRoot '事件分组.md') $texts.Group
Write-Utf8 (Join-Path $outRoot '检索日志.md') $texts.Log

foreach ($it in $items) {
  $rec = New-ImageAttributionRecordText -Item $it -BatchId $BatchId
  Write-Utf8 (Join-Path $recordsDir ($it.record_id + '.md')) $rec
}

$inventory = [pscustomobject]@{
  case           = '情形 R'
  stable_name    = '散图分类与归属文档'
  batch_id       = $BatchId
  image_dir      = $ImageDir
  generated_at   = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
  timezone       = 'Asia/Shanghai'
  script_browses = $false
  script_calls_llm = $false
  note           = '字段默认待补。AI 须按协议上网核对；未打开网页不得声称已核对。不得编造归属或事件。'
  items          = $items
}
$jsonPath = Join-Path $outRoot 'inventory.json'
$json = $inventory | ConvertTo-Json -Depth 6
Write-Utf8 $jsonPath $json

Write-Info "已写出：$outRoot"
Write-Info '下一步：由读完工作流的 AI 按 packs/image-attribution/protocol.md 打开图片并上网核对；多候选则 NEED_CONFIRM 请人选定。'
Write-Info '完成散图归属不等于已校对，也不等于可引用进成片。本面板不是 Unity/IMA 官方插件。'

if (Get-Command Complete-ScriptUsageLog -ErrorAction SilentlyContinue) {
  Complete-ScriptUsageLog -ExitCode 0 -Summary ('batch=' + $BatchId + '; images=' + $items.Count)
}
Exit-WithUsageLog 0 ('batch=' + $BatchId)
