#Requires -Version 5.1
# 当前版本只从 VERSION.md 的「当前版本」行读取。
# 本文件不得写死版本号。写出 UTF-8 BOM。不调用模型。不能自动上传。
# 供其他脚本点源。直接运行：powershell -File .\scripts\WorkflowVersion.ps1 -SelfTest

function Get-GspwRepoRootFromVersion {
  $here = $PSScriptRoot
  if ([string]::IsNullOrWhiteSpace($here)) {
    $here = Split-Path -Parent $MyInvocation.MyCommand.Path
  }
  return [System.IO.Path]::GetFullPath((Join-Path $here '..'))
}

function Read-GspwUtf8Text {
  param([Parameter(Mandatory = $true)][string]$Path)
  if (-not (Test-Path -LiteralPath $Path)) { return $null }
  $bytes = [System.IO.File]::ReadAllBytes($Path)
  $utf8 = New-Object System.Text.UTF8Encoding $false
  if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
    return $utf8.GetString($bytes, 3, $bytes.Length - 3)
  }
  return $utf8.GetString($bytes)
}

function Get-GspwWorkflowVersion {
  param([string]$RepoRoot = "")
  if ([string]::IsNullOrWhiteSpace($RepoRoot)) { $RepoRoot = Get-GspwRepoRootFromVersion }
  $path = Join-Path $RepoRoot 'VERSION.md'
  if (-not (Test-Path -LiteralPath $path)) { return $null }
  $text = Read-GspwUtf8Text -Path $path
  if ([string]::IsNullOrWhiteSpace($text)) { return $null }
  $m = [regex]::Match($text, '(?m)^\s*-\s*\*\*当前版本\*\*：\s*(V\d+(?:\.\d+)*)')
  if (-not $m.Success) { return $null }
  return $m.Groups[1].Value
}

function Get-GspwLiveVersionHeaderFiles {
  return @(
    'AGENTS.md','AGENTS.en.md','AGENTS.ru.md','AGENTS.ko.md','AGENTS.ja.md',
    'SKILL.md','SKILL.en.md','SKILL.ru.md','SKILL.ko.md','SKILL.ja.md',
    'README.md','README.en.md','README.ru.md','README.ko.md','README.ja.md',
    '启动工作流.md','启动工作流.en.md','启动工作流.ru.md','启动工作流.ko.md','启动工作流.ja.md',
    '使用指南.md','使用指南.en.md','使用指南.ru.md','使用指南.ko.md','使用指南.ja.md',
    '新手引导.md','新手引导.en.md','新手引导.ru.md','新手引导.ko.md','新手引导.ja.md',
    'Docs/Current/project-fingerprint.md','Docs/Current/project-fingerprint.en.md',
    'VERSION.en.md','VERSION.ru.md','VERSION.ko.md','VERSION.ja.md',
    'scripts/README.md','scripts/README.en.md','scripts/README.ru.md','scripts/README.ko.md','scripts/README.ja.md',
    'scripts/Validate-Workflow.ps1'
  )
}

function Get-GspwHeadLines {
  param([string]$Text, [int]$Count = 25)
  if ($null -eq $Text) { return '' }
  $lines = $Text -split "`r?`n", -1
  if ($lines.Count -le $Count) { return ($lines -join "`n") }
  $slice = @()
  for ($i = 0; $i -lt $Count; $i++) { $slice += $lines[$i] }
  return ($slice -join "`n")
}

function Get-GspwStaleCurrentVersionHits {
  param([string]$Text, [string]$Current)
  $head = Get-GspwHeadLines -Text $Text -Count 25
  $patterns = @(
    @{ Name = 'frontmatter-version'; Pattern = '(?m)^version:\s*["'']?(V\d+(?:\.\d+)*)' },
    @{ Name = 'frontmatter-numeric'; Pattern = '(?m)^version:\s*["'']?(\d+\.\d+)["'']?\s*$' },
    @{ Name = 'h1-fullwidth'; Pattern = '(?m)^#\s+.*（(V\d+(?:\.\d+)*)）\s*$' },
    @{ Name = 'h1-trailing'; Pattern = '(?m)^#\s+.*\s(V\d+(?:\.\d+))\+?\s*$' },
    @{ Name = 'h1-glued'; Pattern = '(?m)^#\s+.*[）)](V\d+(?:\.\d+))\+?\s*$' },
    @{ Name = 'product-version'; Pattern = 'GameStoryProductionWorkflow\s*[（(](V\d+(?:\.\d+)*)[）)]' },
    @{ Name = 'using-zh'; Pattern = '你正在使用[^\r\n]{0,120}(V\d+(?:\.\d+)*)' },
    @{ Name = 'using-en'; Pattern = 'You are using[^\r\n]{0,80}(V\d+(?:\.\d+)*)' },
    @{ Name = 'using-ja'; Pattern = 'を使用中[^\r\n]{0,40}(V\d+(?:\.\d+)*)' },
    @{ Name = 'using-ko'; Pattern = '를 사용 중[^\r\n]{0,40}(V\d+(?:\.\d+)*)' },
    @{ Name = 'using-ru'; Pattern = 'Вы используете[^\r\n]{0,80}(V\d+(?:\.\d+)*)' },
    @{ Name = 'readme-zh'; Pattern = '当前版本\s*\*\*(V\d+(?:\.\d+)*)\*\*' },
    @{ Name = 'readme-en'; Pattern = 'Current version:\s*\*\*(V\d+(?:\.\d+)*)\*\*' },
    @{ Name = 'readme-ja'; Pattern = '現行バージョン:\s*\*\*(V\d+(?:\.\d+)*)\*\*' },
    @{ Name = 'readme-ko'; Pattern = '현재 버전:\s*\*\*(V\d+(?:\.\d+)*)\*\*' },
    @{ Name = 'readme-ru'; Pattern = 'Текущая версия:\s*\*\*(V\d+(?:\.\d+)*)\*\*' },
    @{ Name = 'version-bullet-zh'; Pattern = '(?m)^-\s*\*\*当前版本\*\*：\s*(V\d+(?:\.\d+)*)' },
    @{ Name = 'version-bullet-en'; Pattern = '(?m)^-\s*\*\*Current version\*\*:\s*(V\d+(?:\.\d+)*)' },
    @{ Name = 'version-bullet-ja'; Pattern = '(?m)^-\s*\*\*現行バージョン\*\*:\s*(V\d+(?:\.\d+)*)' },
    @{ Name = 'version-bullet-ko'; Pattern = '(?m)^-\s*\*\*현재 버전\*\*:\s*(V\d+(?:\.\d+)*)' },
    @{ Name = 'version-bullet-ru'; Pattern = '(?m)^-\s*\*\*Текущая версия\*\*:\s*(V\d+(?:\.\d+)*)' },
    @{ Name = 'fingerprint'; Pattern = '(?m)^-\s*版本：(V\d+(?:\.\d+)*)\s*$' },
    @{ Name = 'fingerprint-en'; Pattern = '(?m)^-\s*Version:\s*(V\d+(?:\.\d+)*)\s*$' },
    @{ Name = 'validator-banner'; Pattern = 'Validate-Workflow\s+(V\d+(?:\.\d+)*)' }
  )
  $hits = @()
  foreach ($pat in $patterns) {
    foreach ($m in [regex]::Matches($head, $pat.Pattern)) {
      $ver = $m.Groups[1].Value
      if ($ver -notmatch '^V') { $ver = 'V' + $ver }
      if ($ver -ne $Current) {
        $hits += ($pat.Name + '=' + $ver)
      }
    }
  }
  return $hits
}

function Invoke-GspwLiveVersionHeaderChecks {
  param(
    [string]$RepoRoot = "",
    [string]$Current = ""
  )
  if ([string]::IsNullOrWhiteSpace($RepoRoot)) { $RepoRoot = Get-GspwRepoRootFromVersion }
  if ([string]::IsNullOrWhiteSpace($Current)) { $Current = Get-GspwWorkflowVersion -RepoRoot $RepoRoot }
  $results = @()
  foreach ($rel in (Get-GspwLiveVersionHeaderFiles)) {
    $full = Join-Path $RepoRoot ($rel -replace '/','\')
    if (-not (Test-Path -LiteralPath $full)) {
      $results += [pscustomobject]@{ Ok = $false; Message = ('live-header-missing:' + $rel) }
      continue
    }
    $text = Read-GspwUtf8Text -Path $full
    if ($text -notmatch 'VERSION\.md') {
      $results += [pscustomobject]@{ Ok = $false; Message = ('live-header-no-version-source:' + $rel) }
      continue
    }
    $hits = @(Get-GspwStaleCurrentVersionHits -Text $text -Current $Current)
    if ($hits.Count -gt 0) {
      $results += [pscustomobject]@{ Ok = $false; Message = ('stale-current-version:' + $rel + ' :: ' + ($hits -join ', ')) }
    } else {
      $results += [pscustomobject]@{ Ok = $true; Message = ('live-header-follows-VERSION.md:' + $rel) }
    }
  }
  $helper = Join-Path $RepoRoot 'scripts\WorkflowVersion.ps1'
  $helperText = Read-GspwUtf8Text -Path $helper
  if ($helperText -match 'V\d+\.\d+') {
    $results += [pscustomobject]@{ Ok = $false; Message = 'workflow-version-script-hardcodes-version' }
  } else {
    $results += [pscustomobject]@{ Ok = $true; Message = 'workflow-version-script-has-no-version-literal' }
  }
  return $results
}

function Invoke-WorkflowVersionSelfTest {
  $fail = @()
  $root = Get-GspwRepoRootFromVersion
  $ver = Get-GspwWorkflowVersion -RepoRoot $root
  if ([string]::IsNullOrWhiteSpace($ver) -or $ver -notmatch '^V\d+\.\d+$') {
    $fail += 'VERSION.md current version line did not parse'
  }
  $helper = Join-Path $root 'scripts\WorkflowVersion.ps1'
  $helperText = Read-GspwUtf8Text -Path $helper
  if ($helperText -match 'V\d+\.\d+') { $fail += 'helper hardcodes a version literal' }
  $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('gspw-ver-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp -Force | Out-Null
  try {
    $enc = New-Object System.Text.UTF8Encoding $true
    $fake = Join-Path $tmp 'VERSION.md'
    $probe = 'V' + '9' + '.' + '1'
    $older = 'V' + '1' + '.' + '2'
    $body = "# probe`r`n- **当前版本**：" + $probe + "（测试）`r`n"
    [System.IO.File]::WriteAllText($fake, $body, $enc)
    $parsed = Get-GspwWorkflowVersion -RepoRoot $tmp
    if ($parsed -ne $probe) { $fail += 'temp VERSION.md parse failed' }
    $stale = "---`r`nversion: " + $older + "`r`n---`r`n# Title " + $older + "`r`n"
    $hits = @(Get-GspwStaleCurrentVersionHits -Text $stale -Current $probe)
    if ($hits.Count -lt 1) { $fail += 'stale header was not detected' }
    $okText = "version_source: VERSION.md`r`n# Title`r`n当前版本以 VERSION.md 为准。`r`n"
    $okHits = @(Get-GspwStaleCurrentVersionHits -Text $okText -Current $probe)
    if ($okHits.Count -ne 0) { $fail += 'deferring header was flagged' }
  } finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
  }
  if ($fail.Count -gt 0) {
    Write-Host 'SELFTEST FAIL'
    foreach ($f in $fail) { Write-Host (' - ' + $f) }
    return $false
  }
  Write-Host ('WorkflowVersion SELFTEST PASS version=' + $ver)
  return $true
}

if ($MyInvocation.InvocationName -ne '.' -and $args -contains '-SelfTest') {
  if (Invoke-WorkflowVersionSelfTest) { exit 0 } else { exit 1 }
}
