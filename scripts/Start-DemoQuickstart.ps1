#Requires -Version 5.1
# 显式可选的演示快速开始。不是默认路径。
# 不跳过、不削弱正式启动链：语言确认 → 新手引导 → 备份同意 → 习惯方案 → 方向选择 → 情形轨。
# 不调用模型，不访问网络，不定主题，不自动上传，不关闭内容策略。
param(
  [string]$ConfirmDemo = "",
  [switch]$SelfTest,
  [switch]$WriteRecord
)

$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Path }

function Get-DemoHostExe {
  try {
    $p = (Get-Process -Id $PID).Path
    if (-not [string]::IsNullOrWhiteSpace($p)) { return $p }
  } catch {}
  return 'powershell'
}

function Get-DemoRefusalText {
  $lines = @(
    '演示快速开始未运行。这不是默认路径，正式启动链保持不变。',
    '未选择时仍须按顺序完成：语言确认 → 新手引导 → 备份同意 → 习惯方案 → 方向选择 → 情形轨。',
    '要跑虚构样例上的一次有据检索，请显式执行：',
    'powershell -ExecutionPolicy Bypass -File .\scripts\Start-DemoQuickstart.ps1 -ConfirmDemo Y',
    '本命令不定主题，不自动上传，不关闭内容策略，也不把引导或备份标成已完成。'
  )
  return ($lines -join "`r`n")
}

function Invoke-DemoSearch {
  param([string]$RepoRoot)
  $rel = '样例数据\示例项目-虚境回响\评测\corpus\门廊风铃-节选.md'
  $full = Join-Path $RepoRoot $rel
  if (-not (Test-Path -LiteralPath $full)) {
    return @{ Ok = $false; Text = ('缺少虚构语料：' + $rel) }
  }
  $verLib = Join-Path $here 'WorkflowVersion.ps1'
  if (-not (Get-Command Read-GspwUtf8Text -ErrorAction SilentlyContinue)) { . $verLib }
  $text = Read-GspwUtf8Text -Path $full
  $lines = $text -split "`r?`n", -1
  $hit = 0
  $query = '门廊风铃'
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i].IndexOf($query) -ge 0) { $hit = $i + 1; break }
  }
  if ($hit -lt 1) {
    return @{ Ok = $false; Text = '虚构语料中未命中。本地未命中。不得编造官方原文。' }
  }
  $shown = $rel -replace '\\','/'
  $out = @(
    ('有据检索命中：' + $query + ' @ ' + $shown + ':行' + $hit),
    '材料是虚构样例，不是商业作品剧情，也不是官方原文。',
    '下一步（工作流步骤）：对照来源阅读索引。人仍须终审。',
    '不得替人定主题。跑通不等于任务成功。',
    '本演示不替代正式启动链，也不关闭内容策略。'
  )
  return @{ Ok = $true; Text = ($out -join "`r`n"); Location = ($shown + ':行' + $hit) }
}

function Invoke-DemoQuickstart {
  param([string]$ConfirmDemoValue, [string]$RepoRoot, [bool]$DoWrite)
  if ($ConfirmDemoValue -ne 'Y') {
    return @{ Code = 2; Text = (Get-DemoRefusalText) }
  }
  $found = Invoke-DemoSearch -RepoRoot $RepoRoot
  if (-not $found.Ok) { return @{ Code = 1; Text = $found.Text } }
  $eval = Join-Path $here 'Test-FictionalEvalSet.ps1'
  $exe = Get-DemoHostExe
  & $exe -NoProfile -ExecutionPolicy Bypass -File $eval -RepoRoot $RepoRoot
  if ($LASTEXITCODE -ne 0) {
    return @{ Code = $LASTEXITCODE; Text = ($found.Text + "`r`n虚构评测未通过。") }
  }
  if ($DoWrite) {
    $dir = Join-Path $RepoRoot '样例数据\示例项目-虚境回响\intake\derived\demo-quickstart'
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $encLib = Join-Path $here 'EncodingUtils.ps1'
    if (-not (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue)) { . $encLib }
    $note = @(
      '# 演示记录',
      '',
      '- 这是显式选择的演示，不是默认启动，也不等于已完成新手引导、已同意备份、已登记习惯或已选方向。',
      '- 不得替人定主题。人仍须终审。',
      ('- 命中：' + $found.Location),
      '- 虚构样例。不是官方原文。'
    ) -join "`r`n"
    Write-Utf8BomFile -Path (Join-Path $dir 'DEMO-RECORD.md') -Text ($note + "`r`n")
  }
  return @{ Code = 0; Text = $found.Text }
}

$repo = Split-Path -Parent $here
if ($SelfTest) {
  $fail = @()
  $ref = Invoke-DemoQuickstart -ConfirmDemoValue '' -RepoRoot $repo -DoWrite $false
  if ($ref.Code -ne 2) { $fail += 'missing confirm should exit 2' }
  foreach ($need in @('语言确认','新手引导','备份同意','习惯方案','方向选择','不是默认路径')) {
    if ($ref.Text.IndexOf($need) -lt 0) { $fail += ('refusal missing ' + $need) }
  }
  $doc = Join-Path $repo 'Docs\Current\演示快速开始.md'
  $verLib = Join-Path $here 'WorkflowVersion.ps1'
  if (-not (Get-Command Read-GspwUtf8Text -ErrorAction SilentlyContinue)) { . $verLib }
  $docText = Read-GspwUtf8Text -Path $doc
  if ($null -eq $docText -or $docText.IndexOf('不是默认') -lt 0 -or $docText.IndexOf('-ConfirmDemo Y') -lt 0) {
    $fail += 'quickstart doc missing opt-in wording'
  }
  $marker = Join-Path $repo '样例数据\示例项目-虚境回响\intake\derived\demo-quickstart'
  $before = Test-Path -LiteralPath $marker
  $ok = Invoke-DemoQuickstart -ConfirmDemoValue 'Y' -RepoRoot $repo -DoWrite $false
  if ($ok.Code -ne 0) { $fail += ('confirm path code ' + $ok.Code) }
  if ($ok.Text.IndexOf('门廊风铃') -lt 0) { $fail += 'search hit missing' }
  if ($ok.Text.IndexOf('不得替人定主题') -lt 0) { $fail += 'theme ban missing' }
  if ($ok.Text.IndexOf('本期主题') -ge 0) { $fail += 'demo set a theme' }
  if ((Test-Path -LiteralPath $marker) -ne $before) { $fail += 'selftest wrote a demo record' }
  if ($fail.Count -gt 0) {
    Write-Host 'SELFTEST FAIL'
    foreach ($f in $fail) { Write-Host (' - ' + $f) }
    exit 1
  }
  Write-Host 'Start-DemoQuickstart SELFTEST PASS'
  Write-Host $ok.Text
  exit 0
}

$ran = Invoke-DemoQuickstart -ConfirmDemoValue $ConfirmDemo -RepoRoot $repo -DoWrite ([bool]$WriteRecord)
Write-Host $ran.Text
exit $ran.Code
