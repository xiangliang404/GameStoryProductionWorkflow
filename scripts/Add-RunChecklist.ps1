#Requires -Version 5.1
# 最小运行清单。仅当该项目已开启对话备份与日志时写入。
# 默认未开启。不得记密钥。不得记录解锁材料。不得把整章剧情正文写入运行清单。
# 不调用模型，不能自动上传。使用日志不替代迭代日志。不得替人定主题。
param(
  [string]$ProjectRoot = "",
  [string]$RepoRoot = "",
  [string]$HostName = "",
  [string]$Model = "",
  [string]$PromptBrief = "",
  [string]$PathsRead = "",
  [string]$ToolIoIds = "",
  [string]$GateResult = "",
  [switch]$WhatIf,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Path }
$encLib = Join-Path $here 'EncodingUtils.ps1'
if (-not (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue)) { . $encLib }
$usageLib = Join-Path $here 'UsageLog.ps1'
if (-not (Get-Command Test-BackupConsentAllowsWrite -ErrorAction SilentlyContinue)) { . $usageLib }
$verLib = Join-Path $here 'WorkflowVersion.ps1'
if (-not (Get-Command Get-GspwWorkflowVersion -ErrorAction SilentlyContinue)) { . $verLib }
if ([string]::IsNullOrWhiteSpace($RepoRoot)) { $RepoRoot = Get-GspwRepoRootFromVersion }

function Protect-RunChecklistField {
  param([string]$Text, [int]$Max = 240)
  if ([string]::IsNullOrWhiteSpace($Text)) { return '未知/待补' }
  if ($Text -match '(?i)(password|passwd|api[_-]?key|cookie|sessdata|authorization|secret|unlock|口令|解锁)') {
    return '（已省略：不得记录密钥或解锁材料）'
  }
  $t = [string]$Text
  if ($t.Length -gt $Max) {
    $t = $t.Substring(0, $Max) + '…（已截断，不得把整章剧情正文写入运行清单）'
  }
  return $t
}

function New-RunChecklistText {
  param(
    [string]$VersionText,
    [string]$When,
    [string]$HostValue,
    [string]$ModelValue,
    [string]$PromptValue,
    [string]$PathsValue,
    [string]$ToolValue,
    [string]$GateValue
  )
  $lines = @(
    '# 最小运行清单',
    '',
    '- 情形：O（仅在备份与日志已开启时写入）',
    '- 默认未开启。未开启不得写入本清单。',
    '- 不得记密钥。不得记录解锁材料。不得把整章剧情正文写入运行清单。',
    '- 使用日志不替代迭代日志。不能自动从 IMA 抓取思考。',
    '- 不得替人定主题。人工终审仍待完成（human_final_review: pending）。',
    '- 跑通不等于任务成功。',
    ('- 工作流版本：' + $VersionText),
    ('- 时间（Asia/Shanghai）：' + $When),
    ('- 宿主：' + $HostValue),
    ('- 模型：' + $ModelValue),
    ('- 提示要点：' + $PromptValue),
    ('- 读取路径标识：' + $PathsValue),
    ('- 工具输入输出标识：' + $ToolValue),
    ('- 门禁结果：' + $GateValue),
    '- 本清单不是解说引用，也不能拿来定主题。'
  )
  return (($lines -join "`r`n") + "`r`n")
}

function Invoke-AddRunChecklist {
  param(
    [string]$Root,
    [string]$VersionRoot,
    [string]$HostValue,
    [string]$ModelValue,
    [string]$PromptValue,
    [string]$PathsValue,
    [string]$ToolValue,
    [string]$GateValue,
    [bool]$IsWhatIf
  )
  if (-not (Test-BackupConsentAllowsWrite -ProjectRoot $Root)) {
    return @{
      Code = 2
      Path = ''
      Text = '未开启备份与日志，不写运行清单。默认未开启仍正确。'
    }
  }
  $ver = Get-GspwWorkflowVersion -RepoRoot $VersionRoot
  if ([string]::IsNullOrWhiteSpace($ver)) { $ver = '未知/待补' }
  $when = '未知/待补'
  if (Get-Command Get-ShanghaiNowLabel -ErrorAction SilentlyContinue) { $when = Get-ShanghaiNowLabel }
  $body = New-RunChecklistText -VersionText $ver -When $when `
    -HostValue (Protect-RunChecklistField $HostValue) `
    -ModelValue (Protect-RunChecklistField $ModelValue) `
    -PromptValue (Protect-RunChecklistField $PromptValue) `
    -PathsValue (Protect-RunChecklistField $PathsValue) `
    -ToolValue (Protect-RunChecklistField $ToolValue) `
    -GateValue (Protect-RunChecklistField $GateValue)
  $dir = Join-Path $Root 'logs\usage\run-checklists'
  $name = 'RC-' + (Get-Date).ToString('yyyyMMdd-HHmmss') + '.md'
  $path = Join-Path $dir $name
  if ($IsWhatIf) {
    return @{ Code = 0; Path = $path; Text = ('WHATIF 将写入运行清单（UTF-8 BOM）：' + $path) }
  }
  Write-Utf8BomFile -Path $path -Text $body
  return @{ Code = 0; Path = $path; Text = ('WROTE ' + $path) }
}

function Invoke-RunChecklistSelfTest {
  $fail = @()
  $base = Join-Path ([System.IO.Path]::GetTempPath()) ('gspw-rc-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $base -Force | Out-Null
  try {
    $off = Invoke-AddRunChecklist -Root $base -VersionRoot $RepoRoot -HostValue 'test-host' -ModelValue '' -PromptValue '要点' -PathsValue 'corpus.md' -ToolValue 'search:id' -GateValue 'hit' -IsWhatIf $false
    if ($off.Code -ne 2) { $fail += 'default-off should refuse' }
    $written = @(Get-ChildItem -LiteralPath $base -Recurse -Filter 'RC-*.md' -File -ErrorAction SilentlyContinue)
    if ($written.Count -ne 0) { $fail += 'refused run still wrote a checklist' }

    $consentDir = Join-Path $base 'logs\usage\consent'
    New-Item -ItemType Directory -Path $consentDir -Force | Out-Null
    $consent = "# consent`r`n- 状态：已开启`r`n- 默认：未开启`r`n"
    Write-Utf8BomFile -Path (Join-Path $consentDir 'current.md') -Text $consent
    $secret = 'API_KEY=' + 'SUPERSECRETVALUE'
    $long = ('门廊风铃' * 80)
    $on = Invoke-AddRunChecklist -Root $base -VersionRoot $RepoRoot -HostValue 'test-host' -ModelValue '' -PromptValue $secret -PathsValue $long -ToolValue 'tool:demo-1' -GateValue 'gap' -IsWhatIf $false
    if ($on.Code -ne 0) { $fail += ('enabled write code ' + $on.Code) }
    if (-not (Test-Path -LiteralPath $on.Path)) { $fail += 'checklist missing' }
    else {
      $txt = Read-GspwUtf8Text -Path $on.Path
      if ($txt.IndexOf('SUPERSECRETVALUE') -ge 0) { $fail += 'secret was stored' }
      if ($txt.IndexOf('不得记密钥') -lt 0) { $fail += 'secret ban missing' }
      if ($txt.IndexOf('不得把整章剧情正文') -lt 0) { $fail += 'plot ban missing' }
      if ($txt.IndexOf('未知/待补') -lt 0) { $fail += 'unknown model not marked' }
      if ($txt.IndexOf($long) -ge 0) { $fail += 'plot-length text was stored whole' }
      if ($txt.IndexOf('已截断') -lt 0) { $fail += 'long field was not truncated' }
      if ($txt.IndexOf('不得替人定主题') -lt 0) { $fail += 'theme ban missing' }
    }
  } finally {
    Remove-Item -LiteralPath $base -Recurse -Force -ErrorAction SilentlyContinue
  }
  if ($fail.Count -gt 0) {
    Write-Host 'SELFTEST FAIL'
    foreach ($f in $fail) { Write-Host (' - ' + $f) }
    return $false
  }
  Write-Host 'Add-RunChecklist SELFTEST PASS'
  return $true
}

if ($SelfTest) {
  if (Invoke-RunChecklistSelfTest) { exit 0 } else { exit 1 }
}
if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
  Write-Host '需要 -ProjectRoot。未开启备份时不会写入。'
  exit 2
}
$ran = Invoke-AddRunChecklist -Root $ProjectRoot -VersionRoot $RepoRoot -HostValue $HostName -ModelValue $Model -PromptValue $PromptBrief -PathsValue $PathsRead -ToolValue $ToolIoIds -GateValue $GateResult -IsWhatIf ([bool]$WhatIf)
Write-Host $ran.Text
exit $ran.Code
