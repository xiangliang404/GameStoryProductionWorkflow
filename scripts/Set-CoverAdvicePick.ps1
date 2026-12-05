#Requires -Version 5.1
# Set-CoverAdvicePick.ps1
# 情形 S：在 NEED_CONFIRM 时写入「已由人选定」的封面或设定，或标记更换查询。
# 文案反查与封面建议。不得编造官方原文。不得编造角色形象或官方配色。证据不足标未确认或待补。
# 完成封面建议不等于已校对。完成封面建议不等于可引用进成片。完成封面建议不等于已定主题。完成封面建议不等于已制作封面。
# 本面板不是 Unity/IMA 官方插件。运行本批登记不得自动启动使用日志会话。
# 建议的下一步必须是工作流步骤，不是解读主题。不得默默选定成片封面。工作流不剪辑、不导出成品封面。
# 用法：
#   .\scripts\Set-CoverAdvicePick.ps1 -ProjectRoot . -BatchId CA-001 -Action ConfirmCover -PickName "V1"
#   .\scripts\Set-CoverAdvicePick.ps1 -SelfTest

[CmdletBinding()]
param(
  [string]$ProjectRoot = '',
  [string]$BatchId = '',
  [ValidateSet('ConfirmCover', 'ConfirmSetting', 'ChangeQuery', 'MarkUnconfirmed')]
  [string]$Action = 'ConfirmCover',
  [string]$PickName = '',
  [string]$Phrase = '',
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

function Write-Info([string]$Message) { Write-Host $Message }

$usageLib = Join-Path $here 'UsageLog.ps1'
if (Test-Path -LiteralPath $usageLib) { . $usageLib }
elseif (-not (Get-Command Exit-WithUsageLog -ErrorAction SilentlyContinue)) {
  function Exit-WithUsageLog { param([int]$Code = 0, [string]$Summary = '') exit $Code }
  function Complete-ScriptUsageLog { param([int]$ExitCode = 0, [string]$Summary = '') }
  function Initialize-ScriptUsageLog { }
}

# 用语匹配（否定优先在调用方处理；此处只识别明确动作）
if (-not [string]::IsNullOrWhiteSpace($Phrase)) {
  $p = $Phrase.Trim()
  if ($p -match '先不要|不要文案反查|暂不对照|先不查热度|拒绝封面建议') {
    throw '该用语应视为不开启、不选定，不得当成开始或确认。'
  }
  if ($p -match '换一个查询|换一版封面查询|改关键字再查|重新查设定') { $Action = 'ChangeQuery' }
  elseif ($p -match '本地/网络均未确认|未确认|待补') { $Action = 'MarkUnconfirmed' }
  elseif ($p -match '确认这条设定|用这个设定') { $Action = 'ConfirmSetting' }
  elseif ($p -match '确认这个封面|就用这版封面|选定这版封面') { $Action = 'ConfirmCover' }
}

if ($SelfTest) {
  Write-Info 'SelfTest：情形 S Set-CoverAdvicePick。不访问网络，不调用模型。'
  $work = Join-Path ([System.IO.Path]::GetTempPath()) ('gspw-ca-pick-' + (Get-Date -Format 'yyyyMMddHHmmss'))
  if ($WhatIf) {
    Write-Info ("WhatIf：将写入选定记录到 $work")
    Exit-WithUsageLog 0 'selftest-whatif'
  }
  $batchDir = Join-Path $work 'intake\derived\cover-advice\CA-SELFTEST'
  New-Item -ItemType Directory -Path $batchDir -Force | Out-Null
  Write-Utf8 (Join-Path $batchDir '多版封面对照.md') @"
# 多版封面对照（情形 S / 多版封面对照建议）
- 情形：S
- 批次号：CA-SELFTEST
- 状态：NEED_CONFIRM
- 本面板不是 Unity/IMA 官方插件
- 不得编造官方原文
- 不得编造角色形象或官方配色
- 证据不足标未确认或待补
- 完成封面建议不等于已校对
- 完成封面建议不等于已制作封面
- 不得默默选定成片封面
## 候选（NEED_CONFIRM 时列出，请人选定）
1. 虚构封面 V1
2. 虚构封面 V2
"@
  $ProjectRoot = $work
  $BatchId = 'CA-SELFTEST'
  $Action = 'ConfirmCover'
  $PickName = '虚构封面 V1'
}

if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
  $ProjectRoot = (Resolve-Path -LiteralPath (Join-Path $here '..')).Path
} else {
  $ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
}

# 运行本批登记不得自动启动使用日志会话。给出 -ProjectRoot 不是启动日志的许可。

if ([string]::IsNullOrWhiteSpace($BatchId)) { throw '必须提供 -BatchId' }
$batchDir = Join-Path $ProjectRoot ('intake\derived\cover-advice\' + $BatchId)
if (-not (Test-Path -LiteralPath $batchDir)) { throw ("批次目录不存在：$batchDir") }

$now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
$pickPath = Join-Path $batchDir 'last-pick.md'

if ($Action -eq 'ConfirmCover') {
  if ([string]::IsNullOrWhiteSpace($PickName)) { throw 'ConfirmCover 需要 -PickName' }
  $body = @"
# 文案反查与封面建议选定记录（情形 S）

- 情形：S
- 批次号：$BatchId
- 动作：确认这个封面
- 状态：已由人选定
- 选定封面或设定：$PickName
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

选定后，请把多版封面对照中对应版本的证据状态仅在有依据时从候选改为已核对。这不等于已制作封面，也不等于已发布。
"@
} elseif ($Action -eq 'ConfirmSetting') {
  if ([string]::IsNullOrWhiteSpace($PickName)) { throw 'ConfirmSetting 需要 -PickName' }
  $body = @"
# 文案反查与封面建议选定记录（情形 S）

- 情形：S
- 批次号：$BatchId
- 动作：确认这条设定
- 状态：已由人选定
- 选定封面或设定：$PickName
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

选定后，请把文案反查记录中对应设定页仅在有依据时从候选改为已核对。封面建议是包装建议，不是主题决定。
"@
} elseif ($Action -eq 'ChangeQuery') {
  $body = @"
# 文案反查与封面建议选定记录（情形 S）

- 情形：S
- 批次号：$BatchId
- 动作：换一个查询
- 状态：更换查询
- 选定封面或设定：
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 不得替人定主题
- 不得默默选定成片封面
- 不得编造官方原文
- 不得编造角色形象或官方配色
- 证据不足标未确认或待补
- 完成封面建议不等于已校对
- 完成封面建议不等于已制作封面
- 建议的下一步必须是工作流步骤，不是解读主题
- 运行本批登记不得自动启动使用日志会话
- 工作流不剪辑、不导出成品封面

请按新的文案线索、关键字或封面范围重新检索；先前候选不得直接写成已核对。
"@
} else {
  $body = @"
# 文案反查与封面建议选定记录（情形 S）

- 情形：S
- 批次号：$BatchId
- 动作：本地/网络均未确认
- 状态：本地/网络均未确认
- 选定封面或设定：
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 不得替人定主题
- 不得默默选定成片封面
- 不得编造官方原文
- 不得编造角色形象或官方配色
- 证据不足标未确认或待补
- 完成封面建议不等于已校对
- 完成封面建议不等于已制作封面
- 建议的下一步必须是工作流步骤，不是解读主题
- 运行本批登记不得自动启动使用日志会话
- 工作流不剪辑、不导出成品封面

字段保持未确认或待补。不得把未确认写成已核对。
"@
}

Write-Info ("文案反查与封面建议 / 情形 S / $Action / $BatchId")
if ($WhatIf) {
  Write-Info "WhatIf：将写入 $pickPath"
  Write-Info 'WhatIf：不访问网络，不调用模型，不自动启动使用日志会话。'
  if (Get-Command Complete-ScriptUsageLog -ErrorAction SilentlyContinue) {
    Complete-ScriptUsageLog -ExitCode 0 -Summary 'whatif'
  }
  Exit-WithUsageLog 0 'whatif'
}

Write-Utf8 $pickPath $body
Write-Info "已写出：$pickPath"
Write-Info '完成封面建议不等于已校对，也不等于已制作封面。本面板不是 Unity/IMA 官方插件。'

if (Get-Command Complete-ScriptUsageLog -ErrorAction SilentlyContinue) {
  Complete-ScriptUsageLog -ExitCode 0 -Summary ('pick=' + $Action + '; batch=' + $BatchId)
}
Exit-WithUsageLog 0 ('pick=' + $Action)
