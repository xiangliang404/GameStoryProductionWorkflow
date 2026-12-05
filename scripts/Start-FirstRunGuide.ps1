# Start-FirstRunGuide.ps1
# 第一次导入：打开通俗新手引导，生成进度卡，并记录已完成或已跳过。
# 不调用外部模型，不能自动上传。走完引导不等于项目已就绪。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
  [string]$OutDir = "",
  [switch]$ShowGuide,
  [switch]$MarkComplete,
  [switch]$Skip,
  [switch]$WhatIf,
  [switch]$SelfTest
  [switch]$SkipLanguageCheck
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

function Get-RepoRoot {
  $here = $PSScriptRoot
  if ([string]::IsNullOrWhiteSpace($here)) {
    $here = Split-Path -Parent $MyInvocation.MyCommand.Path
  }
  return [System.IO.Path]::GetFullPath((Join-Path $here '..'))
}

function Get-StatusFromText([string]$Text) {
  if ([string]::IsNullOrWhiteSpace($Text)) { return $null }
  if ($Text -match '(?m)^\s*\|\s*状态\s*\|\s*([^|]+)\|') {
    return $Matches[1].Trim()
  }
  return $null
}

function New-ProgressCard([string]$Scope, [string]$Status, [string]$When, [string]$FirstImport) {
  $checkedOpen = if ($Status -in @('已完成','已跳过')) { 'x' } else { ' ' }
  $checkedRule = $checkedOpen
  $checkedQuest = if ($Status -eq '已完成') { 'x' } elseif ($Status -eq '已跳过') { 'x' } else { ' ' }
  $checkedNext = $checkedQuest
  return @"
# 新手引导进度卡

| 字段 | 值 |
|------|----|
| 范围 | $Scope |
| 状态 | $Status |
| 第一次导入 | $FirstImport |
| 推荐的第一关 | 打开虚构样例「虚境回响」，或运行 Start-FirstRunGuide.ps1 -SelfTest，或填写一张占位卡。不要进入真实作品分析。 |
| 第一关是否只使用虚构样例或占位 | yes |
| 完成或跳过时间 | $When |
| 走完引导不等于项目已就绪 | 是 |
| 记录者 |  |

## 步骤勾选

- [$checkedOpen] 已打开 ``新手引导.md``，知道这份工作流能做什么
- [$checkedRule] 已记住：AI 不得定主题；不要假装已获取或已看；选段不是全文；不能自动上传或自动写回 IMA
- [$checkedQuest] 已用虚构样例或占位走完第一关（或已选择跳过并记录）
- [$checkedNext] 已知道下一步去看 ``启动工作流.md``

说明：第一次导入时请先看新手引导。允许跳过，但必须留下记录。走完引导不等于项目已就绪。
"@
}

function New-StatusFile([string]$Scope, [string]$Status, [string]$When, [string]$FirstImport, [string]$CardRel) {
  return @"
# 第一次导入记录

| 字段 | 值 |
|------|----|
| 范围 | $Scope |
| 状态 | $Status |
| 第一次导入 | $FirstImport |
| 对应进度卡 | $CardRel |
| 完成或跳过时间 | $When |
| 走完引导不等于项目已就绪 | 是 |

新手引导完成后（或已跳过并记录后），请回到启动工作流继续。走完引导不等于项目已就绪，也不等于已经看完、读完或拿全原文。
"@
}

if ($MarkComplete -and $Skip) {
  throw "请只选择 -MarkComplete 或 -Skip 之一。"
}

$repoRoot = Get-RepoRoot
$guidePath = Join-Path $repoRoot '新手引导.md'
$panelPath = Join-Path $repoRoot 'packs\first-run\panel.html'
$now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'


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
  Write-Info "SelfTest：只用虚构占位，不进入真实作品分析，不调用外部模型。"
  $work = Join-Path ([System.IO.Path]::GetTempPath()) ("gspw-firstrun-selftest-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
  New-Item -ItemType Directory -Path $work -Force | Out-Null
  Write-Utf8 (Join-Path $work '01-项目简报.md') "# 虚构自检项目`r`n"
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
  Initialize-ScriptUsageLog -ProjectRoot $ProjectRoot -ScriptName 'Start-FirstRunGuide.ps1' -ArgumentSummary $usageSummary -IsWhatIf:$usageWhatIf -IsSelfTest:$usageSelfTest
}

$targetRoot = $ProjectRoot
if ([string]::IsNullOrWhiteSpace($targetRoot)) { $targetRoot = $repoRoot }
$targetRoot = [System.IO.Path]::GetFullPath($targetRoot)

$isRepo = (Test-Path -LiteralPath (Join-Path $targetRoot 'AGENTS.md')) -and (Test-Path -LiteralPath (Join-Path $targetRoot '新手引导.md'))
$isProject = (Test-Path -LiteralPath (Join-Path $targetRoot '00-project-fingerprint.md')) -or (Test-Path -LiteralPath (Join-Path $targetRoot '01-项目简报.md'))
if ($isProject) { $isRepo = $false }

if ($isRepo) {
  $scope = '工作流仓库'
  $defaultOut = Join-Path $targetRoot 'Docs\Current'
  $statusName = 'first-run-status.md'
  $cardName = '新手引导进度卡.md'
} else {
  $scope = '片子项目'
  $defaultOut = $targetRoot
  $statusName = 'first-run-status.md'
  $cardName = '新手引导进度卡.md'
}

if (-not $OutDir -or $OutDir.Trim().Length -eq 0) { $OutDir = $defaultOut }
$statusPath = Join-Path $OutDir $statusName
$cardPath = Join-Path $OutDir $cardName

$existing = Get-Utf8File $statusPath
$current = Get-StatusFromText $existing
if (-not $current) {
  $existingCard = Get-Utf8File $cardPath
  $current = Get-StatusFromText $existingCard
}

$desired = $current
$when = ""
$firstImport = "yes"
if ($MarkComplete) {
  $desired = '已完成'
  $when = "$now（Asia/Shanghai）"
  $firstImport = "no"
} elseif ($Skip) {
  $desired = '已跳过'
  $when = "$now（Asia/Shanghai）"
  $firstImport = "no"
} elseif ([string]::IsNullOrWhiteSpace($current)) {
  $desired = '尚未完成'
} else {
  $desired = $current
}

Write-Info "新手引导目标目录：$OutDir"
Write-Info ("当前记录状态：" + $(if ($current) { $current } else { '（尚无记录）' }))

if ($WhatIf) {
  Write-Info "WhatIf 计划："
  Write-Info ("  范围：$scope")
  Write-Info ("  引导文本：$guidePath")
  Write-Info ("  将写入或不覆盖 raw：只会写进度卡与第一次导入记录")
  Write-Info ("  进度卡：$cardPath")
  Write-Info ("  状态记录：$statusPath")
  Write-Info ("  计划状态：$desired")
  if ($ShowGuide) { Write-Info "  将尝试打开 新手引导.md（若有本地面板也会提示路径）。" }
  Write-Info "  不调用外部模型，不能自动上传。走完引导不等于项目已就绪。"
  Exit-WithUsageLog 0
}

# 已有完成/跳过记录且本次未要求改写时，仍可补写缺失的进度卡，但不把状态改回去
if ($current -in @('已完成','已跳过') -and -not $MarkComplete -and -not $Skip) {
  $desired = $current
  if ($existing -match '完成或跳过时间\s*\|\s*([^|]+)') { $when = $Matches[1].Trim() }
  $firstImport = "no"
}

$cardRel = $cardName
$cardText = New-ProgressCard $scope $desired $when $firstImport
$statusText = New-StatusFile $scope $desired $when $firstImport $cardRel
Write-Utf8 $cardPath $cardText
Write-Utf8 $statusPath $statusText
Write-Info "已更新新手引导记录（未调用外部模型）：$desired"
Write-Info "走完引导不等于项目已就绪。"

if ($ShowGuide) {
  if (Test-Path -LiteralPath $guidePath) {
    try { Start-Process $guidePath | Out-Null; Write-Info "已请求打开新手引导.md。" } catch { Write-Info "请手动打开：$guidePath" }
  } else {
    Write-Info "未找到新手引导.md，请确认脚本位于工作流仓库的 scripts 目录。"
  }
  if (Test-Path -LiteralPath $panelPath) {
    Write-Info "也可在浏览器中打开本地面板：$panelPath （若 file:// 下打不开，直接读 markdown 即可。）"
  }
}

if ($SelfTest) {
  $need = @('新手引导','第一次导入','走完引导不等于项目已就绪','尚未完成')
  # after default create without MarkComplete, status should be 尚未完成
  $blob = (Get-Utf8File $cardPath) + (Get-Utf8File $statusPath)
  foreach ($n in $need) {
    if ($blob.IndexOf($n) -lt 0) { Write-Info "SelfTest 失败：缺少固定用语：$n"; Exit-WithUsageLog 1 }
  }
  if ($blob.Contains('走完引导等于项目已就绪') -or $blob.Contains('引导完成即项目已就绪')) {
    Write-Info "SelfTest 失败：不得把引导完成写成项目已就绪。"
    Exit-WithUsageLog 1
  }
  Write-Info ("SelfTest 工作目录：$OutDir")
  Write-Info "SelfTest 通过：已生成虚构占位进度卡。走完引导不等于项目已就绪。"
}
Exit-WithUsageLog 0
