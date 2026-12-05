# Register-ScreenshotExcerpt.ps1
# 辅助「选段截图转写记笔记」：把截图登记到 intake/raw/images（不覆盖），并生成登记卡、转写校对卡、写入笔记记录草稿。
# 不依赖必须安装的 OCR。不访问真实游戏画面（SelfTest 只用虚构占位）。不能自动写回 IMA，也不能把选段标成全文已获取。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
  [string]$ImagePath = "",
  [string]$ImageId = "IMG-SX-001",
  [string]$ExcerptId = "SX-001",
  [string]$Source = "",
  [string]$SectionId = "",
  [string]$Reason = "",
  [string]$OutDir = "",
  [switch]$WhatIf,
  [switch]$SelfTest,
  [switch]$SkipCopy
)

$ErrorActionPreference = 'Stop'

function Write-Info([string]$Message) { Write-Host $Message }

function Test-RealExe([string]$Path) {
  if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
  if (-not (Test-Path -LiteralPath $Path)) { return $false }
  if ($Path -match '(?i)\\WindowsApps\\') { return $false }
  $item = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
  if (-not $item) { return $false }
  if ($item.Length -lt 1024) { return $false }
  return $true
}

function Find-Tesseract {
  $cmd = Get-Command tesseract -ErrorAction SilentlyContinue
  if ($cmd -and $cmd.Source -and (Test-RealExe ([string]$cmd.Source))) { return [string]$cmd.Source }
  $cands = @()
  if ($env:ProgramFiles) { $cands += (Join-Path $env:ProgramFiles 'Tesseract-OCR\tesseract.exe') }
  if (${env:ProgramFiles(x86)}) { $cands += (Join-Path ${env:ProgramFiles(x86)} 'Tesseract-OCR\tesseract.exe') }
  foreach ($c in $cands) { if (Test-RealExe $c) { return $c } }
  return $null
}

function Write-Utf8([string]$Path, [string]$Content) {
  # 写出 UTF-8 BOM，避免中文 Windows 记事本把无 BOM 的 UTF-8 当成 ANSI/GBK。读取仍兼容带/不带 BOM。
  $enc = New-Object System.Text.UTF8Encoding $true
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path -LiteralPath $dir)) {
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
  }
  [System.IO.File]::WriteAllText($Path, $Content, $enc)
}

function Get-FileSha256([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path)) { return 'unknown' }
  try {
    $h = Get-FileHash -LiteralPath $Path -Algorithm SHA256
    return $h.Hash.ToLower()
  } catch {
    return 'unknown'
  }
}

$tesseract = Find-Tesseract
Write-Info "工具检测："
if ($tesseract) { Write-Info ("  tesseract: " + $tesseract + "（若使用，草稿一律待校对）") } else { Write-Info "  tesseract: 未找到（将只生成空白待填转写卡，不假装已认字）" }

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
  Initialize-ScriptUsageLog -ProjectRoot $ProjectRoot -ScriptName 'Register-ScreenshotExcerpt.ps1' -ArgumentSummary $usageSummary -IsWhatIf:$usageWhatIf -IsSelfTest:$usageSelfTest
}

if ($SelfTest) {
  Write-Info "SelfTest：只用本地虚构占位，不读取真实游戏画面或真实作品截图。"
  $work = Join-Path ([System.IO.Path]::GetTempPath()) ("gspw-sx-selftest-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
  if ($WhatIf) {
    Write-Info ("WhatIf：将在临时目录创建虚构占位文件，并生成选段登记卡、转写校对卡、写入笔记记录草稿。计划目录：$work")
    Write-Info "WhatIf：不复制真实截图，不调用 OCR，不写回 IMA。"
    Exit-WithUsageLog 0
  }
  New-Item -ItemType Directory -Path $work -Force | Out-Null
  $placeholder = Join-Path $work 'IMG-SX-SELFTEST.placeholder.txt'
  Write-Utf8 $placeholder "# 虚构 SelfTest 占位，不是游戏截图。`r`nmedia: 虚境回响教学用`r`n"
  $ImagePath = $placeholder
  $ImageId = 'IMG-SX-SELFTEST'
  $ExcerptId = 'SX-SELFTEST'
  $Source = '其他（SelfTest 虚构占位）'
  $SectionId = 'CH00-S04'
  $Reason = '要记进笔记（SelfTest 教学标签，非 AI 判断）'
  $OutDir = Join-Path $work 'derived'
  $SkipCopy = $true
  $ProjectRoot = $work
}

if ($WhatIf -and -not $SelfTest) {
  Write-Info "WhatIf 计划："
  Write-Info ("  ProjectRoot：$ProjectRoot")
  Write-Info ("  ImagePath：$ImagePath")
  Write-Info ("  ImageId：$ImageId  ExcerptId：$ExcerptId")
  Write-Info ("  Source：$Source  SectionId：$SectionId  Reason：$Reason")
  Write-Info "  步骤：若提供已存在的图片且未指定 -SkipCopy，则复制到 intake\\raw\\images（目标已存在则失败，不覆盖）→ 在 intake\\derived\\excerpts\\<excerpt_id>\\ 写出登记卡、空白或待校对转写卡、写入笔记记录草稿。"
  Write-Info "  不会把选段标成全文已获取，不会自动写回 IMA，也不会在未打开图片时声称已转写。"
  Exit-WithUsageLog 0
}

if (-not $OutDir -or $OutDir.Trim().Length -eq 0) {
  if (-not $ProjectRoot -or $ProjectRoot.Trim().Length -eq 0) {
    throw "请指定 -OutDir，或同时给出 -ProjectRoot 与 -ExcerptId。"
  }
  $OutDir = Join-Path $ProjectRoot ("intake\derived\excerpts\" + $ExcerptId)
}

$destImage = $null
$sha = 'unknown'
if (-not $SkipCopy -and $ImagePath -and (Test-Path -LiteralPath $ImagePath)) {
  if (-not $ProjectRoot) { throw "复制截图到 raw 需要 -ProjectRoot。" }
  $rawDir = Join-Path $ProjectRoot 'intake\raw\images'
  if (-not (Test-Path -LiteralPath $rawDir)) {
    New-Item -ItemType Directory -Path $rawDir -Force | Out-Null
  }
  $ext = [System.IO.Path]::GetExtension($ImagePath)
  if ([string]::IsNullOrWhiteSpace($ext)) { $ext = '.bin' }
  $destImage = Join-Path $rawDir ($ImageId + $ext)
  if (Test-Path -LiteralPath $destImage) {
    Write-Info "失败：目标已存在，拒绝覆盖 raw：$destImage"
    Exit-WithUsageLog 1
  }
  Copy-Item -LiteralPath $ImagePath -Destination $destImage
  $sha = Get-FileSha256 $destImage
  Write-Info ("已复制到 raw（未覆盖）：$destImage")
} elseif ($ImagePath -and (Test-Path -LiteralPath $ImagePath)) {
  $destImage = $ImagePath
  $sha = Get-FileSha256 $ImagePath
} else {
  $destImage = '（未提供或未找到源文件；只生成卡片草稿）'
}

$sourceText = $Source
if ([string]::IsNullOrWhiteSpace($sourceText)) { $sourceText = '（待人填写：游戏内剧情界面 / 自行拍摄 / 社交转发 / 笔记软件 / 其他）' }
$sectionText = $SectionId
if ([string]::IsNullOrWhiteSpace($sectionText)) { $sectionText = '未知' }
$reasonText = $Reason
if ([string]::IsNullOrWhiteSpace($reasonText)) { $reasonText = '（待人填写原话或短标签：重要 / 不理解 / 可能伏笔 / 要记进笔记 / 其他。AI 不得代填判断）' }

$relPath = $destImage
if ($ProjectRoot -and $destImage -and ($destImage -ne '（未提供或未找到源文件；只生成卡片草稿）')) {
  if ($destImage.ToLower().StartsWith($ProjectRoot.ToLower())) {
    $relPath = $destImage.Substring($ProjectRoot.Length).TrimStart('\','/')
  }
}

$reg = @"
# 选段截图登记

| 字段 | 值 |
|------|----|
| excerpt_id | $ExcerptId |
| image_id | $ImageId |
| 文件路径 | ``$relPath`` |
| sha256 或占位说明 | $sha |
| 截图来源 | $sourceText |
| 对应 chapter_id | （若已知请补） |
| 对应 section_id | $sectionText |
| 点选原因 | $reasonText |
| 点选原因原话或短标签 | $reasonText |
| 指定转写区域 | （待人确认：全部可见剧情正文 / 仅圈选部分 / 待人指认） |
| 图中其他元素 | （若有 UI、水印、转发卡片或评论，不要当剧情正文） |
| 登记时间 | $((Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))（Asia/Shanghai） |
| 选段状态 | 已登记待转写 |
| 不得标成该章或该页已完整获取 | 是 |
"@
Write-Utf8 (Join-Path $OutDir '登记.md') $reg

$card = @"
# 选段转写校对卡

| 字段 | 值 |
|------|----|
| excerpt_id | $ExcerptId |
| image_id | $ImageId |
| 是否已打开该截图 | no |
| 转写方法 | （打开截图后再填：人工对照 / 已打开图片后的协助抄录 / OCR 草稿） |
| OCR 工具 | $(if ($tesseract) { '本机检测到 tesseract，但仍须先打开图片再跑，草稿一律待校对。本脚本默认不自动 OCR。' } else { '无' }) |
| 转写草稿 | |
| 看不清或无法辨认处 | |
| 未纳入转写的界面文字 | |
| 待人指认 | |
| 校对者 | |
| 校对时间 | |
| 校对后正文 | |
| 转写状态 | 未打开 |

说明：未打开截图不得声称已转写。未校对不得把草稿当作正式笔记原文。看不清须标无法辨认，禁止猜字。本卡不是初看笔记。
"@
Write-Utf8 (Join-Path $OutDir '转写校对卡.md') $card

$join = @"
# 选段写入笔记记录

| 字段 | 值 |
|------|----|
| excerpt_id | $ExcerptId |
| image_id | $ImageId |
| 对应 section_id | $sectionText |
| 点选原因（照登记原样） | $reasonText |
| 已校对正文（短摘或定位） | （校对前留空） |
| 写入的笔记路径或 note_id | （例如 reading/notes/NOTE-….md） |
| 写入位置 | 选段摘录 / 原文证据；不得写入初看感受栏冒充判断 |
| 初看是否已由人另行填写 | no |
| 是否同时人工粘贴到 IMA 或其他笔记软件 | no |
| 对照目的地说明 | 可选人工粘贴；工作流不自动写回 IMA |
| 写入时间 | |
| 选段仍不得宣称该章全文已获取 | 是 |
"@
Write-Utf8 (Join-Path $OutDir '写入笔记记录.md') $join

Write-Info "已生成草稿（转写状态仍为未打开，不得当作已完成）："
Write-Info ("  " + (Join-Path $OutDir '登记.md'))
Write-Info ("  " + (Join-Path $OutDir '转写校对卡.md'))
Write-Info ("  " + (Join-Path $OutDir '写入笔记记录.md'))
if ($SelfTest) {
  Write-Info ("SelfTest 工作目录：$OutDir")
  Write-Info "SelfTest 通过：已用虚构占位生成三张草稿卡。未打开真实截图，未调用 OCR，未宣称全文，未写回 IMA。"
}
Exit-WithUsageLog 0
