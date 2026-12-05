#Requires -Version 5.1
# Set-ImageAttributionPick.ps1
# 情形 R：在 NEED_CONFIRM 时写入「已由人选定」的事件，或标记更换事件查询。
# 散图分类与归属文档。不得编造归属或事件。证据不足标未确认或待补。
# 完成散图归属不等于已校对。完成散图归属不等于可引用进成片。
# 本面板不是 Unity/IMA 官方插件。运行本批登记不得自动启动使用日志会话。
# 建议的下一步必须是工作流步骤，不是解读主题。
# 用法：
#   .\scripts\Set-ImageAttributionPick.ps1 -ProjectRoot . -BatchId IA-001 -Action Confirm -EventName "示例事件"
#   .\scripts\Set-ImageAttributionPick.ps1 -SelfTest

[CmdletBinding()]
param(
  [string]$ProjectRoot = '',
  [string]$BatchId = '',
  [ValidateSet('Confirm', 'ChangeQuery', 'MarkUnconfirmed')]
  [string]$Action = 'Confirm',
  [string]$EventName = '',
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
  if ($p -match '换一个事件查询|换个事件|改事件检索|重新查事件') { $Action = 'ChangeQuery' }
  elseif ($p -match '本地/网络均未确认|未确认|待补') { $Action = 'MarkUnconfirmed' }
  elseif ($p -match '确认这条事件|选定这条事件|就这个事件|用这个事件|确认事件') { $Action = 'Confirm' }
}

if ($SelfTest) {
  Write-Info 'SelfTest：情形 R Set-ImageAttributionPick。不访问网络，不调用模型。'
  $work = Join-Path ([System.IO.Path]::GetTempPath()) ('gspw-ia-pick-' + (Get-Date -Format 'yyyyMMddHHmmss'))
  if ($WhatIf) {
    Write-Info ("WhatIf：将写入选定记录到 $work")
    Exit-WithUsageLog 0 'selftest-whatif'
  }
  $batchDir = Join-Path $work 'intake\derived\image-attribution\IA-SELFTEST'
  New-Item -ItemType Directory -Path $batchDir -Force | Out-Null
  Write-Utf8 (Join-Path $batchDir '事件分组.md') @"
# 散图事件分组（情形 R）
- 情形：R
- 批次号：IA-SELFTEST
- 状态：NEED_CONFIRM
- 本面板不是 Unity/IMA 官方插件
- 不得编造归属或事件
- 证据不足标未确认或待补
- 完成散图归属不等于已校对
## 候选事件（NEED_CONFIRM 时列出，请人选定）
1. 虚构示例事件甲
2. 虚构示例事件乙
"@
  $ProjectRoot = $work
  $BatchId = 'IA-SELFTEST'
  $Action = 'Confirm'
  $EventName = '虚构示例事件甲'
}

if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
  $ProjectRoot = (Resolve-Path -LiteralPath (Join-Path $here '..')).Path
} else {
  $ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
}

# 运行本批登记不得自动启动使用日志会话。给出 -ProjectRoot 不是启动日志的许可。

if ([string]::IsNullOrWhiteSpace($BatchId)) { throw '必须提供 -BatchId' }
$batchDir = Join-Path $ProjectRoot ('intake\derived\image-attribution\' + $BatchId)
if (-not (Test-Path -LiteralPath $batchDir)) { throw ("批次目录不存在：$batchDir") }

$now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
$pickPath = Join-Path $batchDir 'last-pick.md'

if ($Action -eq 'Confirm') {
  if ([string]::IsNullOrWhiteSpace($EventName)) { throw 'Confirm 需要 -EventName' }
  $body = @"
# 散图事件选定记录（情形 R）

- 情形：R
- 批次号：$BatchId
- 动作：确认这条事件
- 状态：已由人选定
- 选定事件：$EventName
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 不得编造归属或事件
- 证据不足标未确认或待补
- 完成散图归属不等于已校对
- 完成散图归属不等于可引用进成片
- 建议的下一步必须是工作流步骤，不是解读主题
- 运行本批登记不得自动启动使用日志会话

选定后，请把归属文档中对应图片的事件名称改为上述事件，并仅在有证据时把证据状态从候选改为已核对。
"@
} elseif ($Action -eq 'ChangeQuery') {
  $body = @"
# 散图事件选定记录（情形 R）

- 情形：R
- 批次号：$BatchId
- 动作：换一个事件查询
- 状态：待重新检索
- 选定事件：
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 不得编造归属或事件
- 证据不足标未确认或待补
- 完成散图归属不等于已校对
- 建议的下一步必须是工作流步骤，不是解读主题
"@
} else {
  $body = @"
# 散图事件选定记录（情形 R）

- 情形：R
- 批次号：$BatchId
- 动作：标记未确认
- 状态：本地/网络均未确认
- 选定事件：
- 更新时间：$now Asia/Shanghai
- 本面板不是 Unity/IMA 官方插件
- 不得编造归属或事件
- 证据不足标未确认或待补
- 完成散图归属不等于已校对
- 建议的下一步必须是工作流步骤，不是解读主题
"@
}

if ($WhatIf) {
  Write-Info ("WhatIf：将写入 $pickPath")
  Write-Info $body
  Exit-WithUsageLog 0 'whatif'
}

Write-Utf8 $pickPath $body
Write-Info "已写入：$pickPath"
Write-Info '确认这条事件后，请人工或由 AI 按证据更新归属文档；仍无证据则保持未确认或待补。'

if (Get-Command Complete-ScriptUsageLog -ErrorAction SilentlyContinue) {
  Complete-ScriptUsageLog -ExitCode 0 -Summary ('action=' + $Action)
}
Exit-WithUsageLog 0 ('action=' + $Action)
