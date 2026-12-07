#Requires -Version 5.1
# 公开仓库的自洽检查入口。只跑仓库模式、虚构样例，以及虚构评测与自检。
# 不读取真实剧情，不写 logs/，不写验证记录，不上传。
param(
  [ValidateSet('repo','sample','eval','quickstart','checklist')]
  [string]$Target
)

$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Path }
$repo = Split-Path -Parent $here

if ($Target -eq 'repo') {
  & (Join-Path $here 'Validate-Workflow.ps1') -Mode repo
} elseif ($Target -eq 'sample') {
  $sample = Join-Path $repo '样例数据\示例项目-虚境回响'
  if (-not (Test-Path -LiteralPath $sample)) {
    Write-Host '缺少虚构样例目录'
    exit 1
  }
  & (Join-Path $here 'Validate-Workflow.ps1') -ProjectRoot $sample -Mode sample
} elseif ($Target -eq 'eval') {
  & (Join-Path $here 'Test-FictionalEvalSet.ps1') -SelfTest -RepoRoot $repo
} elseif ($Target -eq 'quickstart') {
  & (Join-Path $here 'Start-DemoQuickstart.ps1') -SelfTest
} elseif ($Target -eq 'checklist') {
  & (Join-Path $here 'Add-RunChecklist.ps1') -SelfTest
} else {
  Write-Host 'Need -Target repo|sample|eval|quickstart|checklist'
  exit 2
}
