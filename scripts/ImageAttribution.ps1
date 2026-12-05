#Requires -Version 5.1
# ImageAttribution.ps1
# 情形 R「散图分类与归属文档」共用函数库。只做确定性清单与骨架辅助，不调用模型，不访问网络。
# 本面板不是 Unity/IMA 官方插件。不得编造归属或事件。证据不足标未确认或待补。
# 点源供其他脚本使用。单独自检：powershell -File .\scripts\ImageAttribution.ps1

$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
. (Join-Path $here 'EncodingUtils.ps1')

function Get-ImageAttributionExtensions {
  return @('.png', '.jpg', '.jpeg', '.webp', '.gif', '.bmp', '.tif', '.tiff')
}

function Get-ImageAttributionFileHash {
  param([Parameter(Mandatory = $true)][string]$Path)
  if (-not (Test-Path -LiteralPath $Path)) { return '待补' }
  try {
    $sha = Get-FileHash -LiteralPath $Path -Algorithm SHA256
    return [string]$sha.Hash
  } catch {
    return '待补'
  }
}

function New-ImageAttributionBatchId {
  param([string]$Prefix = 'IA')
  return ($Prefix + '-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
}

function Get-ImageAttributionInventory {
  param(
    [Parameter(Mandatory = $true)][string]$ImageDir
  )
  if (-not (Test-Path -LiteralPath $ImageDir)) {
    throw ("散图文件夹不存在：$ImageDir")
  }
  $exts = Get-ImageAttributionExtensions
  $items = @()
  $n = 0
  $files = @(Get-ChildItem -LiteralPath $ImageDir -File -Recurse -ErrorAction SilentlyContinue | Sort-Object FullName)
  foreach ($f in $files) {
    $ext = $f.Extension.ToLowerInvariant()
    if ($exts -notcontains $ext) { continue }
    $n++
    $items += [pscustomobject]@{
      index      = $n
      record_id  = ('IMG-ATT-{0:D3}' -f $n)
      file_name  = $f.Name
      full_path  = $f.FullName
      relative   = $f.Name
      extension  = $ext
      byte_size  = $f.Length
      sha256     = (Get-ImageAttributionFileHash -Path $f.FullName)
      mtime      = $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')
    }
  }
  return $items
}

function New-ImageAttributionSkeletonTexts {
  param(
    [Parameter(Mandatory = $true)][string]$BatchId,
    [Parameter(Mandatory = $true)]$Items,
    [string]$ImageDir = '',
    [string]$HintText = '',
    [string]$ProjectName = ''
  )
  $now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
  $hintBlock = if ([string]::IsNullOrWhiteSpace($HintText)) { '（无）' } else { $HintText.Trim() }
  $rows = @()
  foreach ($it in @($Items)) {
    $rows += ('| {0} | 待补 | 待补 | 待补 | 待补 | 待补 | 待补 | 待补 | 待补 | 待补 |' -f $it.file_name)
  }
  if ($rows.Count -eq 0) {
    $rows += '| （本批无图片文件） | 待补 | 待补 | 待补 | 待补 | 待补 | 待补 | 待补 | 待补 | 待补 |'
  }
  $rowText = [string]::Join("`r`n", $rows)
  $card = @"
# 散图分类作业卡（情形 R）

- 情形：R
- 情形 R
- 稳定名称：散图分类与归属文档
- 项目：$ProjectName
- 批次号：$BatchId
- 散图文件夹：$ImageDir
- 状态：骨架已生成
- 是否已由 AI 实际打开网页检索：否
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 不得替人定主题
- 不得编造归属或事件
- 证据不足标未确认或待补
- 完成散图归属不等于已校对
- 完成散图归属不等于可引用进成片
- 运行本批登记不得自动启动使用日志会话

## 用户提示

$hintBlock

## 限制

- 脚本不会上网，也不会调用模型。
- 未真正打开网页不得声称已核对。
- 建议的下一步必须是工作流步骤，不是解读主题。
"@

  $doc = @"
# 散图归属文档（情形 R）

- 情形：R
- 情形 R
- 稳定名称：散图分类与归属文档
- 批次号：$BatchId
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 不得编造归属或事件
- 证据不足标未确认或待补
- 完成散图归属不等于已校对
- 完成散图归属不等于可引用进成片
- 归属文档是材料整理，不是解说引用
- 建议的下一步必须是工作流步骤，不是解读主题

## 总表

| 图片文件名/路径 | 画面或文字摘要（短） | 事件名称 | 事件发生/发布的时间 | 来源类型（网站/群） | 来源名称 | 署名人/发布者 | 来源链接或定位 | 证据状态 | 分类依据 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
$rowText

证据状态只用：已核对 / 候选 / 未确认 / 待补。本地/网络均未确认时，事件相关字段保持未确认或待补。
"@

  $group = @"
# 散图事件分组（情形 R）

- 情形：R
- 稳定名称：散图分类与归属文档
- 批次号：$BatchId
- 状态：尚未分组
- 本面板不是 Unity/IMA 官方插件
- 不得编造归属或事件
- 证据不足标未确认或待补
- 完成散图归属不等于已校对
- 多条事件候选时状态写 NEED_CONFIRM，停下列出候选请人选定

## 已确认或唯一命中的事件

### 事件：（待补）

- 时间：待补
- 来源类型：待补
- 来源名称：待补
- 署名人/发布者：待补
- 图片：
  - （待补）

## 候选事件（NEED_CONFIRM 时列出，请人选定）

1. （无）

## 未归入任何事件

- （本批图片见归属文档总表；字段仍为待补时视为未归入）
"@

  $log = @"
# 散图归属检索日志（情形 R）

- 情形：R
- 批次号：$BatchId
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 不得编造归属或事件
- 证据不足标未确认或待补
- 脚本不会上网，也不会调用模型
- 未真正打开网页不得声称已核对

## 检索记录

| 时间 | 图片/范围 | 检索词 | 实际打开的页面标题 | 链接 | 看到的时间/来源/署名 | 结果 |
| --- | --- | --- | --- | --- | --- | --- |
| $now | （尚未由 AI 检索） | 待补 | 无（未检索） | 待补 | 待补 | 待补 |

若 AI 已实际检索，须追加行并写明链接；否则保持「无（未检索）」。
"@

  return [pscustomobject]@{
    Card = $card
    Doc = $doc
    Group = $group
    Log = $log
  }
}

function New-ImageAttributionRecordText {
  param(
    [Parameter(Mandatory = $true)]$Item,
    [Parameter(Mandatory = $true)][string]$BatchId
  )
  $now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
  return @"
# 散图归属单条记录（情形 R）

- 情形：R
- 记录编号：$($Item.record_id)
- 批次号：$BatchId
- 图片文件名/路径：$($Item.file_name)
- 文件哈希：$($Item.sha256)
- 画面或文字摘要（短）：待补
- 事件名称：待补
- 事件发生/发布的时间：待补
- 来源类型（网站 / 群）：待补
- 来源名称（站点名或群名）：待补
- 署名人/发布者：待补
- 来源链接或定位：待补
- 证据状态：待补
- 分类依据（图上文字、文件名、用户提示、网页检索命中）：待补
- 检索词：待补
- 实际打开过的页面：无（未检索）
- 本面板不是 Unity/IMA 官方插件
- 不得编造归属或事件
- 证据不足标未确认或待补
- 完成散图归属不等于已校对
- 完成散图归属不等于可引用进成片

## 备注

字节大小：$($Item.byte_size)；修改时间：$($Item.mtime)。不确定处一律待补。未打开网页不得写已核对。
"@
}

# 仅在直接 -File 运行时自检，点源时不执行
if ($MyInvocation.InvocationName -ne '.' -and $MyInvocation.Line -notmatch '^\s*\.\s+') {
  Write-Host "ImageAttribution.ps1 SelfTest：情形 R。不访问网络，不调用模型。"
  $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('gspw-ia-lib-' + (Get-Date -Format 'yyyyMMddHHmmss'))
  New-Item -ItemType Directory -Path $tmp -Force | Out-Null
  $png = Join-Path $tmp 'demo-event.png'
  [System.IO.File]::WriteAllBytes($png, [byte[]](0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A))
  if (-not (Test-Path -LiteralPath $png)) { throw 'SelfTest png missing' }
  $items = @(Get-ImageAttributionInventory -ImageDir $tmp)
  if ($items.Count -lt 1) { throw ('SelfTest inventory empty; files=' + ((Get-ChildItem -LiteralPath $tmp | Select-Object -ExpandProperty Name) -join ',')) }
  $texts = New-ImageAttributionSkeletonTexts -BatchId 'IA-SELFTEST' -Items $items -ImageDir $tmp -HintText 'SelfTest 虚构提示' -ProjectName 'SelfTest'
  if ($texts.Doc -notmatch '情形 R') { throw 'SelfTest doc missing 情形 R' }
  if ($texts.Doc -notmatch '不得编造归属或事件') { throw 'SelfTest missing ban phrase' }
  if ($texts.Log -notmatch '脚本不会上网') { throw 'SelfTest log missing no-network phrase' }
  Write-Host ("SelfTest OK：inventory=" + $items.Count)
}