#Requires -Version 5.1
# CoverAdvice.ps1
# 情形 S「文案反查与封面建议」共用函数库。只做确定性清单与骨架辅助，不调用模型，不访问网络。
# 本面板不是 Unity/IMA 官方插件。不得编造官方原文。不得编造角色形象或官方配色。证据不足标未确认或待补。
# 完成封面建议不等于已校对。完成封面建议不等于已制作封面。工作流不剪辑、不导出成品封面。
# 点源供其他脚本使用。单独自检：powershell -File .\scripts\CoverAdvice.ps1

$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
. (Join-Path $here 'EncodingUtils.ps1')

function Get-CoverAdviceExtensions {
  return @('.png', '.jpg', '.jpeg', '.webp', '.gif', '.bmp', '.tif', '.tiff')
}

function Get-CoverAdviceFileHash {
  param([Parameter(Mandatory = $true)][string]$Path)
  if (-not (Test-Path -LiteralPath $Path)) { return '待补' }
  try {
    $sha = Get-FileHash -LiteralPath $Path -Algorithm SHA256
    return [string]$sha.Hash
  } catch {
    return '待补'
  }
}

function New-CoverAdviceBatchId {
  param([string]$Prefix = 'CA')
  return ($Prefix + '-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
}

function Resolve-CoverAdviceMode {
  param(
    [string]$Mode = 'Auto',
    [string]$CopyFile = '',
    [string]$CopyText = '',
    [string]$CoverDir = '',
    [string]$Keywords = ''
  )
  $hasCopy = -not [string]::IsNullOrWhiteSpace($CopyFile) -or -not [string]::IsNullOrWhiteSpace($CopyText)
  $hasCover = -not [string]::IsNullOrWhiteSpace($CoverDir)
  $m = if ([string]::IsNullOrWhiteSpace($Mode)) { 'Auto' } else { $Mode.Trim() }
  if ($m -eq 'Auto') {
    if ($hasCopy -and $hasCover) { return 'Both' }
    if ($hasCover) { return 'CoverCompare' }
    return 'CopyReverse'
  }
  return $m
}

function Get-CoverAdviceModeLabel {
  param([string]$Mode)
  switch ($Mode) {
    'CopyReverse' { return '文案反查封面建议' }
    'CoverCompare' { return '多版封面对照建议' }
    'Both' { return '文案反查封面建议；多版封面对照建议' }
    default { return ($Mode + ' / 文案反查与封面建议') }
  }
}

function Get-CoverAdviceInventory {
  param(
    [string]$CoverDir = ''
  )
  $items = @()
  if ([string]::IsNullOrWhiteSpace($CoverDir)) { return $items }
  if (-not (Test-Path -LiteralPath $CoverDir)) {
    throw ("封面文件夹不存在：$CoverDir")
  }
  $exts = Get-CoverAdviceExtensions
  $n = 0
  $files = @(Get-ChildItem -LiteralPath $CoverDir -File -Recurse -ErrorAction SilentlyContinue | Sort-Object FullName)
  foreach ($f in $files) {
    $ext = $f.Extension.ToLowerInvariant()
    if ($exts -notcontains $ext) { continue }
    $n++
    $items += [pscustomobject]@{
      index      = $n
      record_id  = ('COV-{0:D3}' -f $n)
      version_id = ('V{0}' -f $n)
      file_name  = $f.Name
      full_path  = $f.FullName
      relative   = $f.Name
      extension  = $ext
      byte_size  = $f.Length
      sha256     = (Get-CoverAdviceFileHash -Path $f.FullName)
      mtime      = $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')
    }
  }
  return $items
}

function New-CoverAdviceSkeletonTexts {
  param(
    [Parameter(Mandatory = $true)][string]$BatchId,
    [string]$Mode = 'Auto',
    [Parameter(Mandatory = $true)]$Items,
    [string]$CopyFile = '',
    [string]$CopyText = '',
    [string]$CoverDir = '',
    [string]$Keywords = '',
    [string]$HintText = '',
    [string]$ProjectName = ''
  )
  $now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
  $hintBlock = if ([string]::IsNullOrWhiteSpace($HintText)) { '（无）' } else { $HintText.Trim() }
  $modeLabel = Get-CoverAdviceModeLabel -Mode $Mode
  $copySrc = if (-not [string]::IsNullOrWhiteSpace($CopyFile)) { $CopyFile } elseif (-not [string]::IsNullOrWhiteSpace($CopyText)) { '（对话粘贴 / -CopyText）' } else { '待补' }
  $kw = if ([string]::IsNullOrWhiteSpace($Keywords)) { '待补' } else { $Keywords.Trim() }
  $coverDirShow = if ([string]::IsNullOrWhiteSpace($CoverDir)) { '（无）' } else { $CoverDir }

  $rows = @()
  foreach ($it in @($Items)) {
    $rows += ('| {0} | {1} | 待补 | {2} | 待补 | 待补 | 待补 | 待补 | 用户画像未确认 | 待补 | 待补 |' -f $it.version_id, $it.file_name, $kw)
  }
  if ($rows.Count -eq 0) {
    $rows += ('| （本批无封面文件） | 待补 | 待补 | {0} | 待补 | 待补 | 待补 | 待补 | 用户画像未确认 | 待补 | 待补 |' -f $kw)
  }
  $rowText = [string]::Join("`r`n", $rows)

  $card = @"
# 文案反查与封面建议作业卡（情形 S）

- 情形：S
- 情形 S
- 稳定名称：文案反查与封面建议
- 项目：$ProjectName
- 批次号：$BatchId
- 模式：$modeLabel
- 文案来源/文件：$copySrc
- 封面文件夹：$coverDirShow
- 本期关键字：$kw
- 状态：骨架已生成
- 是否已由 AI 实际打开网页检索：否
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 不得替人定主题
- 封面建议是包装建议，不是主题决定
- 不得编造官方原文
- 不得编造角色形象或官方配色
- 证据不足标未确认或待补
- 完成封面建议不等于已校对
- 完成封面建议不等于可引用进成片
- 完成封面建议不等于已定主题
- 完成封面建议不等于已制作封面
- 工作流不剪辑、不导出成品封面
- 运行本批登记不得自动启动使用日志会话

## 用户提示

$hintBlock

## 限制

- 脚本不会上网，也不会调用模型。
- 未真正打开网页不得声称已核对。
- 热度只记录实际看到的公开可见指标。
- 用户画像未确认时不得从刻板印象推断用户画像。
- 不得绕过登录墙。
- 建议的下一步必须是工作流步骤，不是解读主题。
"@

  $rev = @"
# 文案反查记录（情形 S / 文案反查封面建议）

- 情形：S
- 情形 S
- 稳定名称：文案反查与封面建议
- 批次号：$BatchId
- 文案来源/文件：$copySrc
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 不得编造官方原文
- 不得编造角色形象或官方配色
- 证据不足标未确认或待补
- 完成封面建议不等于已校对
- 完成封面建议不等于可引用进成片

## 总表

| 文案来源/文件 | 文案中的线索（短） | Wiki 页面标题与链接 | 剧情设定 | 剧情内容（短摘录+定位） | 角色形象 | 角色设定 | 证据状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| $copySrc | 待补 | 待补 | 待补 | 待补 | 待补 | 待补 | 待补 |

证据状态只用：已核对 / 候选 / 未确认 / 待补。Wiki 未描述外观或配色时，角色形象与设定保持待补或未确认。多条 Wiki 命中时状态写 NEED_CONFIRM，请人选定。都对不上写「本地/网络均未确认」。
"@

  $advice = @"
# 封面建议（情形 S / 文案反查封面建议）

- 情形：S
- 情形 S
- 稳定名称：文案反查与封面建议
- 批次号：$BatchId
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 不得替人定主题
- 封面建议是包装建议，不是主题决定
- 不得编造官方原文
- 不得编造角色形象或官方配色
- 证据不足标未确认或待补
- 完成封面建议不等于已校对
- 完成封面建议不等于已定主题
- 完成封面建议不等于已制作封面
- 工作流不剪辑、不导出成品封面

## 元素建议

| 建议（人物/道具/场景/符号） | 建议依据 | 证据状态 |
| --- | --- | --- |
| 待补 | 待补 | 待补 |

## 构图建议

| 建议（主体位置/留白/文字安全区） | 建议依据 | 证据状态 |
| --- | --- | --- |
| 待补 | 待补 | 待补 |

## 颜色搭配建议

| 主色 | 辅色 | 对比色 | 建议依据 | 证据状态 |
| --- | --- | --- | --- | --- |
| 待补 | 待补 | 待补 | 待补 | 待补 |

每条建议必须写依据：文案线索、Wiki 短摘录+定位，或画面可见的形象线索。Wiki 未描述外观或配色时标待补或未确认。建议是候选，供人选择。
"@

  $cmp = @"
# 多版封面对照（情形 S / 多版封面对照建议）

- 情形：S
- 情形 S
- 稳定名称：文案反查与封面建议
- 批次号：$BatchId
- 本期关键字：$kw
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 不得替人定主题
- 不得默默选定成片封面
- 不得编造官方原文
- 证据不足标未确认或待补
- 完成封面建议不等于已制作封面
- 工作流不剪辑、不导出成品封面

## 总表

| 封面版本编号 | 文件名/路径 | 画面可见元素短摘要 | 本期关键字 | 与剧情设定的对照 | 平台（B站 / 抖音） | 公开热度（仅实际看到的） | 观察时间 | 用户画像（仅公开页面写明的） | 对照建议 | 证据状态 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
$rowText

证据状态只用：已核对 / 候选 / 未确认 / 待补。几版封面都说得通时状态写 NEED_CONFIRM，停下列出候选请人选定。都对不上写「本地/网络均未确认」。热度只记录实际看到的公开可见指标。不得从刻板印象推断用户画像。
"@

  $heat = @"
# 热度与用户画像记录（情形 S）

- 情形：S
- 情形 S
- 稳定名称：文案反查与封面建议
- 批次号：$BatchId
- 本期关键字：$kw
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 热度只记录实际看到的公开可见指标
- 用户画像未确认
- 不得从刻板印象推断用户画像
- 不得绕过登录墙
- 未真正打开网页不得声称已核对
- 不得编造官方原文
- 证据不足标未确认或待补

## 公开热度（仅实际看到的）

| 时间 | 平台（B站 / 抖音） | 检索词或关键字 | 实际打开的页面标题 | 链接 | 看到的公开指标（播放/点赞/评论等） | 观察时间 | 结果 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| $now | 待补 | $kw | 无（未检索） | 待补 | 待补 | 待补 | 待补 |

未打开页面不得填写编造的数字、排行或趋势。创作者中心等登录墙后的数据不得获取。

## 用户画像（仅公开页面写明的）

- 公开页面是否写明受众信息：否
- 用户画像：用户画像未确认
- 依据：待补

没有公开页面写明的受众信息时，保持「用户画像未确认」或「待补」。不得从刻板印象推断用户画像。
"@

  $log = @"
# 文案反查与封面建议检索日志（情形 S）

- 情形：S
- 情形 S
- 批次号：$BatchId
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 不得编造官方原文
- 不得编造角色形象或官方配色
- 证据不足标未确认或待补
- 脚本不会上网，也不会调用模型
- 未真正打开网页不得声称已核对
- 热度只记录实际看到的公开可见指标
- 不得绕过登录墙

## 检索记录

| 时间 | 范围（文案线索/封面/关键字） | 检索词 | 实际打开的页面标题 | 链接 | 看到的要点 | 结果 |
| --- | --- | --- | --- | --- | --- | --- |
| $now | （尚未由 AI 检索） | 待补 | 无（未检索） | 待补 | 待补 | 待补 |

若 AI 已实际检索，须追加行并写明链接；否则保持「无（未检索）」。
"@

  $pick = @"
# 文案反查与封面建议选定记录（情形 S）

- 情形：S
- 批次号：$BatchId
- 动作：（尚未选定）
- 状态：尚未选定
- 选定封面或设定：
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 不得替人定主题
- 不得默默选定成片封面
- 不得编造官方原文
- 不得编造角色形象或官方配色
- 证据不足标未确认或待补
- 完成封面建议不等于已校对
- 完成封面建议不等于可引用进成片
- 完成封面建议不等于已定主题
- 完成封面建议不等于已制作封面
- 建议的下一步必须是工作流步骤，不是解读主题
- 运行本批登记不得自动启动使用日志会话
- 工作流不剪辑、不导出成品封面

真人选定后应改写为「已由人选定」。可用用语「确认这个封面」或「确认这条设定」。
"@

  return [pscustomobject]@{
    Card = $card
    Reverse = $rev
    Advice = $advice
    Compare = $cmp
    Heat = $heat
    Log = $log
    Pick = $pick
  }
}

function New-CoverAdviceCoverRecordText {
  param(
    [Parameter(Mandatory = $true)]$Item,
    [Parameter(Mandatory = $true)][string]$BatchId,
    [string]$Keywords = ''
  )
  $now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
  $kw = if ([string]::IsNullOrWhiteSpace($Keywords)) { '待补' } else { $Keywords.Trim() }
  return @"
# 多版封面单条记录（情形 S）

- 情形：S
- 记录编号：$($Item.record_id)
- 封面版本编号：$($Item.version_id)
- 批次号：$BatchId
- 文件名/路径：$($Item.file_name)
- 文件哈希：$($Item.sha256)
- 画面可见元素短摘要：待补
- 本期关键字：$kw
- 与剧情设定的对照：待补
- 平台（B站 / 抖音）：待补
- 公开热度（仅实际看到的）：待补
- 观察时间：待补
- 用户画像（仅公开页面写明的）：用户画像未确认
- 对照建议：待补
- 证据状态：待补
- 本面板不是 Unity/IMA 官方插件
- 不得替人定主题
- 不得默默选定成片封面
- 不得编造官方原文
- 不得编造角色形象或官方配色
- 证据不足标未确认或待补
- 完成封面建议不等于已校对
- 完成封面建议不等于已制作封面
- 工作流不剪辑、不导出成品封面
- 热度只记录实际看到的公开可见指标
- 不得从刻板印象推断用户画像

## 备注

字节大小：$($Item.byte_size)；修改时间：$($Item.mtime)。不确定处一律待补。未打开网页不得写已核对。
"@
}

# 仅在直接 -File 运行时自检，点源时不执行
if ($MyInvocation.InvocationName -ne '.' -and $MyInvocation.Line -notmatch '^\s*\.\s+') {
  Write-Host "CoverAdvice.ps1 SelfTest：情形 S。不访问网络，不调用模型。"
  $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('gspw-ca-lib-' + (Get-Date -Format 'yyyyMMddHHmmss'))
  New-Item -ItemType Directory -Path $tmp -Force | Out-Null
  $png = Join-Path $tmp 'demo-cover-v1.png'
  [System.IO.File]::WriteAllBytes($png, [byte[]](0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A))
  if (-not (Test-Path -LiteralPath $png)) { throw 'SelfTest png missing' }
  $items = @(Get-CoverAdviceInventory -CoverDir $tmp)
  if ($items.Count -lt 1) { throw ('SelfTest inventory empty; files=' + ((Get-ChildItem -LiteralPath $tmp | Select-Object -ExpandProperty Name) -join ',')) }
  $texts = New-CoverAdviceSkeletonTexts -BatchId 'CA-SELFTEST' -Mode 'Both' -Items $items -CopyText 'SelfTest 虚构文案占位' -CoverDir $tmp -Keywords '廊钟 夜修' -HintText 'SelfTest 虚构提示' -ProjectName 'SelfTest'
  if ($texts.Card -notmatch '情形 S') { throw 'SelfTest card missing 情形 S' }
  if ($texts.Advice -notmatch '不得编造角色形象或官方配色') { throw 'SelfTest missing ban phrase' }
  if ($texts.Log -notmatch '脚本不会上网') { throw 'SelfTest log missing no-network phrase' }
  if ($texts.Heat -notmatch '用户画像未确认') { throw 'SelfTest heat missing 用户画像未确认' }
  if ($texts.Heat -notmatch '热度只记录实际看到的公开可见指标') { throw 'SelfTest heat missing heat phrase' }
  Write-Host ("SelfTest OK：inventory=" + $items.Count)
}
