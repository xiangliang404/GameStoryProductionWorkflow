# Compile-PlotFulltext.ps1
# 情形 H：建立剧情全文汇编作业、可选成套截图登记，并写出拼合/导出草稿。
# 不调用外部模型，不能自动上传。不得把选段标成全文。无 OCR 时出空白待校对卡。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
  [string]$JobId = "PC-001",
  [string]$Scope = "",
  [string]$SectionId = "",
  [ValidateSet('url','paste','video','screenshots')]
  [string]$Source = "paste",
  [string]$ImageDir = "",
  [string[]]$InputPath = @(),
  [ValidateSet('generic','viki','mediawiki-bwiki-plot')]
  [string]$Profile = "generic",
  [string]$OutDir = "",
  [switch]$Export,
  [switch]$WhatIf,
  [switch]$SelfTest,
  [switch]$SkipCopy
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

function Resolve-RepoRoot {
  $here = $PSScriptRoot
  if ([string]::IsNullOrWhiteSpace($here)) {
    $here = Split-Path -Parent $MyInvocation.MyCommand.Path
  }
  return (Join-Path $here '..')
}

function Test-OcrAvailable {
  $cmd = Get-Command tesseract -ErrorAction SilentlyContinue
  if ($cmd -and $cmd.Source -and ($cmd.Source -notmatch 'WindowsApps')) {
    return "tesseract:" + $cmd.Source
  }
  $py = Get-Command python -ErrorAction SilentlyContinue
  if ($py -and $py.Source -and ($py.Source -notmatch 'WindowsApps')) {
    try {
      $probe = & $py.Source -c "import pytesseract; print('ok')" 2>$null
      if ($LASTEXITCODE -eq 0 -and "$probe" -match 'ok') { return 'python-pytesseract' }
    } catch { }
  }
  return $null
}

function Get-ProfileHint([string]$Name) {
  switch ($Name) {
    'viki' { return '使用空白 Viki 填写档。未验证公开 API，不能自动上传。请按 packs/site-profiles/viki.md 手工对字段后上架。' }
    'mediawiki-bwiki-plot' { return '导出 wikitext 草稿，仅使用 {{剧情|...}}、{{剧情/对话|人物|对话内容}}、{{剧情/选择|...}}、{{剧情/一览}} 等外形参考。不能自动上传。' }
    default { return '默认 generic：写出 markdown、纯文本和 JSON。不能自动上传。' }
  }
}

$repoRoot = [System.IO.Path]::GetFullPath((Resolve-RepoRoot))
$ocr = Test-OcrAvailable
$now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'

if ($SelfTest) {
  Write-Info "SelfTest：只用虚构占位，不读取真实游戏截图，不调用外部模型，不能自动上传。"
  $work = Join-Path ([System.IO.Path]::GetTempPath()) ("gspw-compile-selftest-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
  New-Item -ItemType Directory -Path (Join-Path $work 'shots') -Force | Out-Null
  $png = [Convert]::FromBase64String('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+X89QAAAAASUVORK5CYII=')
  [System.IO.File]::WriteAllBytes((Join-Path $work 'shots\page-01.png'), $png)
  [System.IO.File]::WriteAllBytes((Join-Path $work 'shots\page-02.png'), $png)
  $ProjectRoot = $work
  $JobId = 'PC-SELFTEST'
  $Scope = 'chapter:CH00'
  $SectionId = 'CH00-S01'
  $Source = 'screenshots'
  $ImageDir = Join-Path $work 'shots'
  $Profile = 'generic'
  $Export = $true
  $SkipCopy = $false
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
  Initialize-ScriptUsageLog -ProjectRoot $ProjectRoot -ScriptName 'Compile-PlotFulltext.ps1' -ArgumentSummary $usageSummary -IsWhatIf:$usageWhatIf -IsSelfTest:$usageSelfTest
}

if ([string]::IsNullOrWhiteSpace($Scope)) { $Scope = 'section:未知' }
if ([string]::IsNullOrWhiteSpace($SectionId)) { $SectionId = '未知' }
if ([string]::IsNullOrWhiteSpace($JobId)) { $JobId = 'PC-001' }

if (-not $OutDir -or $OutDir.Trim().Length -eq 0) {
  if (-not $ProjectRoot -or $ProjectRoot.Trim().Length -eq 0) {
    throw "请指定 -OutDir，或同时给出 -ProjectRoot。"
  }
  $OutDir = Join-Path $ProjectRoot ("intake\derived\plot-compile\" + $JobId)
}

$rawImageDir = ""
if ($ProjectRoot -and $ProjectRoot.Trim().Length -gt 0) {
  $rawImageDir = Join-Path $ProjectRoot 'intake\raw\images'
}

$profileHint = Get-ProfileHint $Profile
$ocrNote = if ($ocr) { "已检测到 OCR（$ocr）。若生成草稿，一律待校对，不能直接标已校对完整。" } else { "未检测到 OCR（未假定本机有 Tesseract）。页清单转写栏留空，由人对照抄录，状态为待校对或未打开。" }

if ($WhatIf) {
  Write-Info "WhatIf 计划："
  Write-Info ("  作业：$JobId")
  Write-Info ("  范围：$Scope")
  Write-Info ("  节次：$SectionId")
  Write-Info ("  来源：$Source（优先顺序仍是 url → paste → video → 成套截图；本参数只表示本轮登记的来源）")
  Write-Info ("  档案：$Profile")
  Write-Info ("  输出目录：$OutDir")
  if ($ImageDir) { Write-Info ("  截图目录：$ImageDir") }
  if ($rawImageDir) { Write-Info ("  raw 图片目录：$rawImageDir（已存在则不覆盖）") }
  Write-Info ("  OCR：$ocrNote")
  Write-Info ("  将写出：作业卡、覆盖台账、页清单（若为成套截图）、拼合记录、人工上架记录" + $(if ($Export) { "、导出草稿" } else { "" }) + "。")
  Write-Info "  不会调用外部模型，不能自动上传。不得把选段标成全文。不会把作业标成已校对完整。"
  Exit-WithUsageLog 0
}

$pageRows = @()
$copied = 0
$skipped = 0
$imageFiles = @()
if ($Source -eq 'screenshots') {
  $dirs = @()
  if ($ImageDir -and $ImageDir.Trim().Length -gt 0) { $dirs += $ImageDir }
  foreach ($p in @($InputPath)) {
    if (-not $p) { continue }
    if (Test-Path -LiteralPath $p -PathType Container) { $dirs += $p }
    elseif (Test-Path -LiteralPath $p -PathType Leaf) { $imageFiles += (Get-Item -LiteralPath $p) }
  }
  foreach ($d in $dirs) {
    if (-not (Test-Path -LiteralPath $d)) { throw "找不到截图目录：$d" }
    $imageFiles += Get-ChildItem -LiteralPath $d -File | Where-Object { $_.Extension -match '\.(png|jpg|jpeg|webp|gif|bmp)$' } | Sort-Object Name
  }
  $n = 0
  foreach ($img in $imageFiles) {
    $n++
    $pageId = "PG-{0:000}" -f $n
    $destName = "{0}-{1}-{2}" -f $JobId, $pageId, $img.Name
    $dest = if ($rawImageDir) { Join-Path $rawImageDir $destName } else { "" }
    $copyStatus = "未复制"
    if ($SkipCopy) { $copyStatus = "SkipCopy" }
    elseif ($dest) {
      if (-not (Test-Path -LiteralPath $rawImageDir)) {
        New-Item -ItemType Directory -Path $rawImageDir -Force | Out-Null
      }
      if (Test-Path -LiteralPath $dest) {
        $copyStatus = "目标已存在，未覆盖"
        $skipped++
      } else {
        Copy-Item -LiteralPath $img.FullName -Destination $dest
        $copyStatus = "已复制到 raw"
        $copied++
      }
    }
    $pageRows += [pscustomobject]@{
      PageId = $pageId; Index = $n; Name = $img.Name; Dest = $destName; CopyStatus = $copyStatus
    }
  }
}

$sectionStatus = '尚无'
if ($pageRows.Count -gt 0) { $sectionStatus = '已齐备待校对' }
# 缺页未登记时不可标已校对完整；SelfTest 的占位图也未经人校对
$jobStatus = if ($pageRows.Count -gt 0) { '已齐备待校对' } else { '部分' }

$inventoryMd = @"
# 成套截图页清单（$JobId）

不得把选段标成全文。看不清标「无法辨认」，禁止猜字。OCR 草稿一律待校对。

$ocrNote

| page_id | 页序 | 来源文件或 image_id | 对应 section_id | 首行 | 末行 | 转写状态 | 缺页？ | 说明 |
|---------|------|---------------------|-----------------|------|------|----------|--------|------|
"@
if ($pageRows.Count -eq 0) {
  $inventoryMd += "| （无） |  |  | $SectionId |  |  | 未打开 |  | 本轮未登记成套截图。状态可为尚无或部分。 |`r`n"
} else {
  foreach ($r in $pageRows) {
    $inventoryMd += ("| {0} | {1} | {2} | {3} | 待填 | 待填 | 未打开 / 待校对 | no | {4} |`r`n" -f $r.PageId, $r.Index, $r.Dest, $SectionId, $r.CopyStatus)
  }
}

$card = @"
# 剧情全文汇编作业卡（$JobId）

| 字段 | 值 |
|------|----|
| job_id | $JobId |
| 对应情形 | 情形 H（不是情形 F） |
| 作业范围 | $Scope |
| 节次 | $SectionId |
| 范围说明 | 范围是一章时不得当成全作；范围是全作时，任何在范围内的章未齐都不能标已校对完整 |
| 来源计划（按优先顺序） | url（intake-url-fulltext）→ paste → video（intake-video-onscreen-text）→ 成套截图 |
| 本轮登记来源 | $Source |
| 站点导出档案 | $Profile |
| 覆盖状态汇总 | $jobStatus |
| 是否宣称 COMPLETE | no |
| 不得把选段标成全文 | 是 |
| 不能自动上传 | 是 |
| OCR | $ocrNote |
| 生成时间 | $now（Asia/Shanghai） |
| 下一步工作流步骤 | 打开截图或原文后转写并校对；记下首末行；缺页保持可见。不要把作业标成已校对完整，除非人已校对范围内每一页/段。 |

$profileHint
"@

$ledger = @"
# 剧情全文覆盖台账（$JobId）

本表用于情形 H。不得把选段标成全文。不能自动上传。合法状态：尚无 / 部分 / 已齐备待校对 / 已校对完整。

| section_id | 状态 | 页/段数 | 缺号（MISSING） | 失败（FAILED） | 部分（PARTIAL） | 首行核验 | 末行核验 | 校对者 | 说明 |
|------------|------|---------|-----------------|----------------|-----------------|----------|----------|--------|------|
| $SectionId | $sectionStatus | $($pageRows.Count) |  |  |  | 未记 | 未记 |  | 尚未经人校对，不能标已校对完整。 |

选段摘录不得把本行升为已校对完整。
"@

$merge = @"
# 全文拼合记录（$JobId）

| 字段 | 值 |
|------|----|
| job_id | $JobId |
| 拼合时间 | $now（Asia/Shanghai） |
| 采用的来源优先级 | url → paste → video → 成套截图 |
| 本轮来源 | $Source |
| 冲突如何处理 | 并排保留，不静默删除一方 |
| 是否写入初看栏 | no |
| 不得把选段标成全文 | 是 |
| 不能自动上传 | 是 |

## 拼合草稿

（待人把已校对正文按章 / 节 / 说话人整理到这里。未打开或未校对的页不要写成已校对完整。）

## 未完成项

- MISSING：
- FAILED：
- 待校对：本轮登记的页/段均待校对。
"@

$upload = @"
# 人工上架记录（$JobId）

| 字段 | 值 |
|------|----|
| job_id | $JobId |
| 目标站点或档案 | $Profile |
| 上架方式 | 手工复制 / 手工上传 |
| 上架时间 |  |
| 上架范围 | $Scope / $SectionId |
| 对应导出文件 |  |
| 结果 | pending |
| 不能自动上传 | 是 |
| 记录者 |  |

工作流不能自动上传。未由人实际上架前，结果保持 pending。
"@

Write-Utf8 (Join-Path $OutDir '作业卡.md') $card
Write-Utf8 (Join-Path $OutDir '覆盖台账.md') $ledger
Write-Utf8 (Join-Path $OutDir '成套截图页清单.md') $inventoryMd
Write-Utf8 (Join-Path $OutDir '拼合记录.md') $merge
Write-Utf8 (Join-Path $OutDir '人工上架记录.md') $upload

if ($Export) {
  $exportDir = Join-Path $OutDir 'export'
  $md = @"
# 上架稿草稿（$JobId / $Profile）

范围：$Scope / $SectionId
状态：待校对（不能标已校对完整）
不能自动上传。不得把选段标成全文。

本草稿没有填入真实作品剧情。请在人校对后，按章 / 节 / 说话人写入正文。
"@
  $txt = "job=$JobId`r`nscope=$Scope`r`nsection=$SectionId`r`nstatus=待校对`r`n不能自动上传`r`n不得把选段标成全文`r`n"
  $json = @"
{"job_id":"$JobId","scope":"$Scope","section_id":"$SectionId","profile":"$Profile","proof_status":"待校对","can_auto_upload":false,"lines":[]}
"@
  Write-Utf8 (Join-Path $exportDir 'plot.md') $md
  Write-Utf8 (Join-Path $exportDir 'plot.txt') $txt
  Write-Utf8 (Join-Path $exportDir 'plot.json') $json
  if ($Profile -eq 'mediawiki-bwiki-plot') {
    $wiki = @"
<!-- 上架稿草稿 $JobId；待校对；不能自动上传；不得把选段标成全文。请在校对后替换为已核验正文。 -->
{{剧情|（待填）}}
{{剧情/对话|（人物待填）|（对话待填）}}
{{剧情/对话||（旁白待填，人物栏留空）}}
{{剧情/选择|（选项一待填）|（选项二待填）}}
<!-- 战斗提示：（待填） -->
<!-- 交互说明：（待填） -->
{{剧情/一览}}
"@
    Write-Utf8 (Join-Path $exportDir 'plot.wikitext') $wiki
  }
}

Write-Info "已生成汇编作业文件（未调用外部模型，不能自动上传）："
Write-Info ("  " + $OutDir)
if ($Source -eq 'screenshots') { Write-Info ("  截图复制：成功 $copied，已存在未覆盖 $skipped") }
Write-Info ("  OCR：$ocrNote")

if ($SelfTest) {
  $needFiles = @('作业卡.md','覆盖台账.md','成套截图页清单.md','拼合记录.md','人工上架记录.md','export\plot.md','export\plot.txt','export\plot.json')
  foreach ($f in $needFiles) {
    $p = Join-Path $OutDir $f
    if (-not (Test-Path -LiteralPath $p)) { Write-Info "SelfTest 失败：缺少 $f"; Exit-WithUsageLog 1 }
  }
  $blob = (Get-Utf8File (Join-Path $OutDir '作业卡.md')) + (Get-Utf8File (Join-Path $OutDir '覆盖台账.md'))
  $need = @('不得把选段标成全文','已校对完整','不能自动上传','情形 H','尚无','部分','已齐备待校对')
  foreach ($n in $need) {
    if ($blob.IndexOf($n) -lt 0) { Write-Info "SelfTest 失败：缺少固定用语：$n"; Exit-WithUsageLog 1 }
  }
  if ($blob -match '是否宣称 COMPLETE \| yes' -or ($blob.Contains('| 已校对完整 |') -and $blob.Contains("| $SectionId | 已校对完整"))) {
    Write-Info "SelfTest 失败：虚构自检不得把作业标成已校对完整。"
    Exit-WithUsageLog 1
  }
  Write-Info ("SelfTest 工作目录：$OutDir")
  Write-Info "SelfTest 通过：已生成虚构占位作业。未调用外部模型，不能自动上传。不得把选段标成全文。"
}
Exit-WithUsageLog 0
