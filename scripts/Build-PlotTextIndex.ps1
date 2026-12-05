#Requires -Version 5.1
<#
.SYNOPSIS
  为已入库的剧情文本建立或刷新本地检索指针（不爬取全站）。
.DESCRIPTION
  情形 Q 的辅助脚本。只扫描已经入库的页面、章节全文、来源节选、截图转写、视频画面文字。
  不调用模型。不覆盖 intake/raw。写出 UTF-8 BOM。运行本脚本不得自动启动使用日志会话。
.PARAMETER ProjectRoot
  片子项目根目录。
.PARAMETER WhatIf
  只演练，不写文件。
.PARAMETER SelfTest
  转交 Search-PlotText.ps1 -SelfTest。
#>
param(
  [string]$ProjectRoot = '',
  [switch]$WhatIf,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Continue'
$here = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($here)) { $here = Split-Path -Parent $MyInvocation.MyCommand.Path }
$encLib = Join-Path $here 'EncodingUtils.ps1'
if (Test-Path -LiteralPath $encLib) { . $encLib; if (Get-Command Set-Utf8ConsoleOutput -ErrorAction SilentlyContinue) { Set-Utf8ConsoleOutput } }
$cleanLib = Join-Path $here 'WikiClean.ps1'
if (Test-Path -LiteralPath $cleanLib) { . $cleanLib }
$ku = Join-Path $here 'KnowledgeUtils.ps1'
if (Test-Path -LiteralPath $ku) { . $ku }
$lib = Join-Path $here 'PlotTextSearch.ps1'
if (-not (Test-Path -LiteralPath $lib)) { Write-Host 'FAIL: missing PlotTextSearch.ps1'; exit 2 }
. $lib
$search = Join-Path $here 'Search-PlotText.ps1'

Write-Host '==== Build-PlotTextIndex ===='
Write-Host ('Time:   ' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' Asia/Shanghai')
Write-Host '按记忆检索、打分、再请你确认（情形 Q）。本脚本只刷新本地指针。完成检索不等于已校对，也不等于可引用进成片。运行检索不得自动启动使用日志会话。不得编造官方原文。本面板不是 Unity/IMA 官方插件。建议的下一步必须是工作流步骤，不是解读主题。'

if ($SelfTest) {
  $p = Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File', $search, '-SelfTest') -Wait -PassThru -NoNewWindow
  exit $p.ExitCode
}
if (-not $ProjectRoot) { Write-Host 'FAIL: 需要 -ProjectRoot'; exit 2 }
if (-not (Test-Path -LiteralPath $ProjectRoot)) { Write-Host ('FAIL: 找不到项目目录 ' + $ProjectRoot); exit 2 }
$corpus = @(Collect-PlotSearchCorpus -ProjectRoot $ProjectRoot)
Write-Host ('CORPUS files=' + $corpus.Count)
if ($WhatIf) {
  Write-Host ('WHATIF would write ' + (Join-Path (Get-PlotSearchMemoryDir $ProjectRoot) 'index.json') + ' count=' + $corpus.Count)
  exit 0
}
$path = Write-PlotSearchIndex -ProjectRoot $ProjectRoot -Corpus $corpus
Write-Host ('WROTE ' + $path)
exit 0
