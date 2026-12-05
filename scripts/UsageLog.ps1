#Requires -Version 5.1
# UsageLog.ps1
# 共用使用日志辅助（PowerShell 5.1）：记录提问、选择、思考过程、脚本动作与回贴。
# V4.14 起扩展情形 O：对话备份与日志（需开启）。默认未开启。
# 脚本自动开启使用日志会话必须同时尊重同意标志；未开启则不得启动或写入备份与日志。
# 使用日志不替代迭代日志。不能自动从 IMA 抓取思考。未回贴不得虚构思考。
# 不得记密钥。不得把整章剧情正文抓进使用日志。写出 UTF-8 BOM。不能自动上传。
# 本文件只提供函数，供其他脚本点源。也可由 Start-UsageSession.ps1 / Add-UsageLog.ps1 调用。
# 隐藏链式思考若用户未回贴、也未本地直接调用模型，应标「思考过程未留存」，不得虚构。
# 完成新手引导不等于已同意备份。同意备份不等于已选方向。本面板不是 Unity/IMA 官方插件。

# 必须在脚本作用域点源 EncodingUtils。若在函数内点源，PowerShell 5.1 会把函数留在局部作用域，返回后丢失。
$script:UsageLogEncodingLib = Join-Path $PSScriptRoot 'EncodingUtils.ps1'
if ([string]::IsNullOrWhiteSpace($PSScriptRoot)) {
  $script:UsageLogEncodingLib = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'EncodingUtils.ps1'
}
if (-not (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue)) {
  if (-not (Test-Path -LiteralPath $script:UsageLogEncodingLib)) {
    throw "缺少 EncodingUtils.ps1，无法写出 UTF-8 BOM 的使用日志"
  }
  . $script:UsageLogEncodingLib
}

$script:UsageBackupLib = Join-Path $PSScriptRoot 'UsageLog-Backup.ps1'
if ([string]::IsNullOrWhiteSpace($PSScriptRoot)) {
  $script:UsageBackupLib = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'UsageLog-Backup.ps1'
}
if (Test-Path -LiteralPath $script:UsageBackupLib) {
  . $script:UsageBackupLib
}

function Import-UsageLogDependencies {
  if (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue) { return }
  if ($script:UsageLogEncodingLib -and (Test-Path -LiteralPath $script:UsageLogEncodingLib)) {
    throw "EncodingUtils 未在脚本作用域加载，请检查 UsageLog.ps1 顶部的点源。"
  }
  throw "缺少 EncodingUtils.ps1，无法写出 UTF-8 BOM 的使用日志"
}


function Get-UsageLogRoot {
  param([Parameter(Mandatory=$true)][string]$ProjectRoot)
  return (Join-Path $ProjectRoot 'logs\usage')
}

function Protect-UsageLogText {
  param([string]$Text = "", [int]$MaxChars = 1200)
  # 不得记密钥；不得把整章剧情正文抓进使用日志（超长截断）。
  if ($null -eq $Text) { return "" }
  $t = [string]$Text
  $t = [regex]::Replace($t, '(?i)((?:cookie|sessdata|api[_-]?key|password|passwd|secret|authorization))\s*[=:]\s*\S+', '$1=***')
  if ($MaxChars -gt 0 -and $t.Length -gt $MaxChars) {
    $t = $t.Substring(0, $MaxChars) + "`r`n…（已截断，使用日志不得把整章剧情正文抓进使用日志）"
  }
  return $t
}

function Test-UsageNoAutoSession {
  param([string]$ProjectRoot)
  $marker = Join-Path (Get-UsageLogRoot $ProjectRoot) '.no-auto-session'
  return (Test-Path -LiteralPath $marker)
}

function Read-UsageCurrentSessionId {
  param([string]$ProjectRoot)
  Import-UsageLogDependencies
  $cur = Join-Path (Get-UsageLogRoot $ProjectRoot) 'CURRENT.txt'
  if (-not (Test-Path -LiteralPath $cur)) { return "" }
  $t = Read-Utf8File $cur
  if ($null -eq $t) { return "" }
  return $t.Trim()
}

function Write-UsageCurrentSessionId {
  param([string]$ProjectRoot, [string]$SessionId)
  Import-UsageLogDependencies
  $root = Get-UsageLogRoot $ProjectRoot
  if (-not (Test-Path -LiteralPath $root)) { New-Item -ItemType Directory -Path $root -Force | Out-Null }
  Write-Utf8BomFile -Path (Join-Path $root 'CURRENT.txt') -Text ($SessionId.Trim() + "`r`n")
}

function Get-UsageSessionDir {
  param([string]$ProjectRoot, [string]$SessionId)
  return (Join-Path (Get-UsageLogRoot $ProjectRoot) $SessionId)
}

function New-UsageSessionId {
  return ('USE-' + (Get-Date).ToString('yyyyMMdd-HHmmss'))
}

function Get-UsageSessionHeaderLines {
  param(
    [string]$SessionId,
    [string]$OpenedAt,
    [string]$OpenMode,
    [string]$Status = '进行中'
  )
  return @(
    ("# 使用日志会话 " + $SessionId),
    '',
    '- 情形：K',
    '- 使用日志不替代迭代日志。不得用对话记录代替迭代日志。',
    '- 不能自动从 IMA 抓取思考（也不能从 DeepSeek / 豆包 / 文心内部自动抓取）。',
    '- 未回贴不得虚构思考。隐藏思考未回贴时标「思考过程未留存」。',
    '- 不得记密钥（Cookie / SESSDATA / API 密钥 / 密码）。',
    '- 不得把整章剧情正文抓进使用日志；只记动作元数据、短摘要与定位。',
    '- 写出 UTF-8 BOM。不能自动上传。使用日志不是解说引用，也不能拿来宣称章节已完整或已看片。',
    ("- 开启时间：" + $OpenedAt),
    ("- 开启方式：" + $OpenMode),
    ("- 状态：" + $Status),
    '',
    '| 条目 | 时间（Asia/Shanghai） | type | actor | source | 是否含思考过程 | 关联作业 | 摘要 |',
    '|------|------------------------|------|-------|--------|----------------|----------|------|'
  )
}

function New-UsageSession {
  param(
    [Parameter(Mandatory=$true)][string]$ProjectRoot,
    [string]$SessionId = "",
    [switch]$AutoStarted,
    [switch]$WhatIf
  )
  Import-UsageLogDependencies
  if ([string]::IsNullOrWhiteSpace($SessionId)) { $SessionId = New-UsageSessionId }
  $dir = Get-UsageSessionDir $ProjectRoot $SessionId
  $openedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' Asia/Shanghai'
  $openMode = $(if ($AutoStarted) { '自动开启' } else { '人工开启' })
  if ($WhatIf) {
    Write-Host ("WHATIF: 将在项目内创建使用日志会话 " + $SessionId + "（" + $openMode + "），写出 UTF-8 BOM。不会自动上传。")
    return $SessionId
  }
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path (Join-Path $dir 'entries') -Force | Out-Null }
  $table = Join-Path $dir '会话总表.md'
  if (-not (Test-Path -LiteralPath $table)) {
    $lines = Get-UsageSessionHeaderLines -SessionId $SessionId -OpenedAt $openedAt -OpenMode $openMode
    Write-Utf8BomFile -Path $table -Text (($lines -join "`r`n") + "`r`n")
  }
  Write-UsageCurrentSessionId -ProjectRoot $ProjectRoot -SessionId $SessionId
  Write-Host ("USAGE SESSION " + $openMode + "：" + $dir)
  return $SessionId
}

function Resolve-UsageSessionId {
  param(
    [Parameter(Mandatory=$true)][string]$ProjectRoot,
    [string]$SessionId = "",
    [switch]$AutoStartIfMissing,
    [switch]$WhatIf
  )
  if (-not [string]::IsNullOrWhiteSpace($SessionId)) { return $SessionId }
  $cur = Read-UsageCurrentSessionId $ProjectRoot
  if (-not [string]::IsNullOrWhiteSpace($cur)) { return $cur }
  if ($AutoStartIfMissing) {
    return (New-UsageSession -ProjectRoot $ProjectRoot -AutoStarted -WhatIf:$WhatIf)
  }
  return ""
}

function Get-NextUsageEntryId {
  param([string]$SessionDir)
  $entryDir = Join-Path $SessionDir 'entries'
  $max = 0
  if (Test-Path -LiteralPath $entryDir) {
    Get-ChildItem -LiteralPath $entryDir -Filter 'UL-*.md' -ErrorAction SilentlyContinue | ForEach-Object {
      if ($_.BaseName -match '^UL-(\d+)$') {
        $n = [int]$Matches[1]
        if ($n -gt $max) { $max = $n }
      }
    }
  }
  return ('UL-' + ($max + 1).ToString('000'))
}

function Add-UsageLogEntry {
  param(
    [Parameter(Mandatory=$true)][string]$ProjectRoot,
    [string]$SessionId = "",
    [Parameter(Mandatory=$true)][ValidateSet('Question','Choice','Thought','Action','Result','PasteBack')]
    [string]$Type,
    [ValidateSet('user','ai','script')]
    [string]$Actor = 'user',
    [ValidateSet('local-script','pasted-back','manual','handoff')]
    [string]$Source = 'manual',
    [string]$Text = "",
    [string]$Question = "",
    [string]$Choice = "",
    [string]$Thought = "",
    [string]$Result = "",
    [string]$JobId = "",
    [string]$HasThought = "",
    [string]$UserInput = "",
    [string]$FilesRead = "",
    [string]$Keywords = "",
    [switch]$AutoStartIfMissing,
    [switch]$WhatIf
  )
  Import-UsageLogDependencies
  if (Get-Command Test-BackupConsentAllowsWrite -ErrorAction SilentlyContinue) {
    if (-not (Test-BackupConsentAllowsWrite -ProjectRoot $ProjectRoot)) {
      if ($WhatIf) {
        Write-Host "WHATIF: 当前对话未开启备份与日志，不会写入使用日志或备份。"
        return @{ SessionId = ''; EntryId = 'UL-BLOCKED'; Path = ''; Blocked = $true }
      }
      throw "当前对话尚未开启备份与日志系统。默认未开启。请先完成或跳过新手引导后选择开启，或在对话中输入启动备份 / 启动日志系统等含义后再登记。"
    }
  }
  $sid = Resolve-UsageSessionId -ProjectRoot $ProjectRoot -SessionId $SessionId -AutoStartIfMissing:$AutoStartIfMissing -WhatIf:$WhatIf
  if ([string]::IsNullOrWhiteSpace($sid)) {
    throw "没有当前使用日志会话。请先运行 Start-UsageSession.ps1，或加上会自动开启会话的 -ProjectRoot。"
  }
  $q = Protect-UsageLogText $Question
  $c = Protect-UsageLogText $Choice
  $th = Protect-UsageLogText $Thought
  $r = Protect-UsageLogText $Result
  $body = Protect-UsageLogText $Text
  $ui = $UserInput
  if ([string]::IsNullOrWhiteSpace($ui)) {
    if ($Type -eq 'Question' -and -not [string]::IsNullOrWhiteSpace($q)) { $ui = $q }
    elseif ($Actor -eq 'user' -and -not [string]::IsNullOrWhiteSpace($body)) { $ui = $body }
  }
  $ui = Protect-UsageLogText $ui
  if ([string]::IsNullOrWhiteSpace($ui)) { $ui = '（未提供 / 待补）' }
  $fr = $FilesRead
  $kw = $Keywords
  if (Get-Command Format-BackupFilesReadList -ErrorAction SilentlyContinue) {
    $fr = Format-BackupFilesReadList $FilesRead
    $kw = Format-BackupKeywordsList $Keywords
    $hitSrc = $ui + "`r`n" + $r + "`r`n" + $body
    $hits = Get-GlossaryTermHitsInText -ProjectRoot $ProjectRoot -Text $hitSrc
    if ($hits -and $hits.Count -gt 0) {
      $kw = $kw + "`r`n词库命中（非新编，未自动核准）：" + ($hits -join '；')
    }
  } else {
    if ([string]::IsNullOrWhiteSpace($fr)) { $fr = '本次未登记读取文件 / 待补' }
    if ([string]::IsNullOrWhiteSpace($kw)) { $kw = '未提取/待补' }
  }
  $script:__BackupUserInput = $ui
  $script:__BackupFilesRead = $fr
  $script:__BackupKeywords = $kw
  switch ($Type) {
    'Question' { if ([string]::IsNullOrWhiteSpace($q)) { $q = $body } }
    'Choice'   { if ([string]::IsNullOrWhiteSpace($c)) { $c = $body } }
    'Thought'  { if ([string]::IsNullOrWhiteSpace($th)) { $th = $body } }
    'Result'   { if ([string]::IsNullOrWhiteSpace($r)) { $r = $body } }
    'PasteBack'{ if ([string]::IsNullOrWhiteSpace($body) -and $r) { $body = $r } }
  }
  $flag = $HasThought
  if ([string]::IsNullOrWhiteSpace($flag)) {
    if ($Type -eq 'Thought' -and -not [string]::IsNullOrWhiteSpace($th)) { $flag = '是' }
    elseif ($Type -eq 'PasteBack' -and [string]::IsNullOrWhiteSpace($th)) { $flag = '思考过程未留存' }
    elseif (-not [string]::IsNullOrWhiteSpace($th)) { $flag = '是' }
    else { $flag = '否' }
  }
  $now = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' Asia/Shanghai'
  $summarySrc = $(if ($body) { $body } elseif ($q) { $q } elseif ($c) { $c } elseif ($th) { $th } elseif ($r) { $r } else { $Type })
  $summary = Protect-UsageLogText -Text (($summarySrc -replace '\s+', ' ').Trim()) -MaxChars 80
  $job = $(if ($JobId) { $JobId } else { '（无）' })
  $dir = Get-UsageSessionDir $ProjectRoot $sid
  if ($WhatIf) {
    Write-Host ("WHATIF: 将向会话 " + $sid + " 追加 " + $Type + " / " + $Actor + " / " + $Source + "，摘要：" + $summary + "。写出 UTF-8 BOM。未回贴不得虚构思考。")
    return @{ SessionId = $sid; EntryId = 'UL-WHATIF'; Path = '' }
  }
  if (-not (Test-Path -LiteralPath (Join-Path $dir 'entries'))) { New-Item -ItemType Directory -Path (Join-Path $dir 'entries') -Force | Out-Null }
  $eid = Get-NextUsageEntryId $dir
  $entryPath = Join-Path $dir ('entries\' + $eid + '.md')
  $entryLines = @(
    ("# 使用日志条目 " + $eid),
    '',
    '| 字段 | 值 |',
    '|------|----|',
    ("| entry_id | " + $eid + " |"),
    ("| session_id | " + $sid + " |"),
    ("| time | " + $now + " |"),
    ("| type | " + $Type + " |"),
    ("| actor | " + $Actor + " |"),
    ("| source | " + $Source + " |"),
    ("| 关联作业 id | " + $job + " |"),
    ("| 是否含思考过程 | " + $flag + " |"),
    '',
    '## 使用者输入',
    $script:__BackupUserInput,
    '',
    '## 读取文件（路径与文件名）',
    $script:__BackupFilesRead,
    '',
    '## 解答重点关键词',
    $script:__BackupKeywords,
    '',
    '## 提问',
    $(if ($q) { $q } else { '（无）' }),
    '',
    '## 选择',
    $(if ($c) { $c } else { '（无）' }),
    '',
    '## 思考过程',
    $(if ($th) { $th } else { $flag }),
    '',
    '## 结论 / 结果',
    $(if ($r) { $r } else { '（无）' }),
    '',
    '## 正文 / 摘要',
    $(if ($body) { $body } else { '（无）' }),
    '',
    '使用日志不替代迭代日志。不能自动从 IMA 抓取思考。未回贴不得虚构思考。不得记密钥。不得把整章剧情正文抓进使用日志。写出 UTF-8 BOM。不能自动上传。'
  )
  Write-Utf8BomFile -Path $entryPath -Text (($entryLines -join "`r`n") + "`r`n")

  $table = Join-Path $dir '会话总表.md'
  $tableText = ""
  if (Test-Path -LiteralPath $table) { $tableText = Read-Utf8File $table }
  if ([string]::IsNullOrWhiteSpace($tableText)) {
    $tableText = ((Get-UsageSessionHeaderLines -SessionId $sid -OpenedAt $now -OpenMode '自动开启') -join "`r`n") + "`r`n"
  }
  $row = '| ' + $eid + ' | ' + $now + ' | ' + $Type + ' | ' + $Actor + ' | ' + $Source + ' | ' + $flag + ' | ' + $job + ' | ' + ($summary -replace '\|','/') + ' |'
  if ($tableText.TrimEnd().Length -gt 0) { $tableText = $tableText.TrimEnd() + "`r`n" }
  $tableText = $tableText + $row + "`r`n"
  Write-Utf8BomFile -Path $table -Text $tableText
  if (Get-Command Update-ConversationBackupIndexes -ErrorAction SilentlyContinue) {
    Update-ConversationBackupIndexes -ProjectRoot $ProjectRoot -SessionId $sid -EntryId $eid -When $now -UserInput $script:__BackupUserInput -FilesRead $script:__BackupFilesRead -Keywords $script:__BackupKeywords -Type $Type
  }
  Write-Host ("USAGE LOG " + $eid + " " + $Type + " -> " + $entryPath)
  return @{ SessionId = $sid; EntryId = $eid; Path = $entryPath }
}

function Initialize-ScriptUsageLog {
  param(
    [string]$ProjectRoot = "",
    [string]$ScriptName = "",
    [string]$ArgumentSummary = "",
    [bool]$IsWhatIf = $false,
    [bool]$IsSelfTest = $false
  )
  $script:__UsageLog = @{ Enabled = $false }
  if ([string]::IsNullOrWhiteSpace($ProjectRoot)) { return }
  if (-not (Test-Path -LiteralPath $ProjectRoot)) { return }
  if (Test-UsageNoAutoSession $ProjectRoot) { return }
  if (Get-Command Test-BackupConsentAllowsWrite -ErrorAction SilentlyContinue) {
    if (-not (Test-BackupConsentAllowsWrite -ProjectRoot $ProjectRoot)) { return }
  }
  try {
    Import-UsageLogDependencies
    $mode = @()
    if ($IsSelfTest) { $mode += 'SelfTest' }
    if ($IsWhatIf) { $mode += 'WhatIf' }
    if ($mode.Count -eq 0) { $mode += '执行' }
    $text = Protect-UsageLogText ("脚本：" + $ScriptName + "；模式：" + ($mode -join ',') + "；参数摘要：" + $ArgumentSummary)
    $sid = New-UsageSession -ProjectRoot $ProjectRoot -AutoStarted
    $ent = Add-UsageLogEntry -ProjectRoot $ProjectRoot -SessionId $sid -Type Action -Actor script -Source local-script -Text $text -Result '' -AutoStartIfMissing
    $script:__UsageLog = @{ Enabled = $true; ProjectRoot = $ProjectRoot; SessionId = $sid; ScriptName = $ScriptName; StartId = $ent.EntryId }
  } catch {
    Write-Host ("USAGE LOG 初始化失败（不中断主脚本）：" + $_.Exception.Message)
    $script:__UsageLog = @{ Enabled = $false }
  }
}

function Complete-ScriptUsageLog {
  param([int]$ExitCode = 0, [string]$Summary = "")
  if ($null -eq $script:__UsageLog -or -not $script:__UsageLog.Enabled) { return }
  try {
    $text = Protect-UsageLogText ("脚本：" + $script:__UsageLog.ScriptName + " 结束；退出码=" + $ExitCode + "；" + $Summary)
    [void](Add-UsageLogEntry -ProjectRoot $script:__UsageLog.ProjectRoot -SessionId $script:__UsageLog.SessionId -Type Result -Actor script -Source local-script -Text $text -Result $text)
  } catch {
    Write-Host ("USAGE LOG 结束记录失败：" + $_.Exception.Message)
  }
}

function Exit-WithUsageLog {
  param([int]$Code = 0, [string]$Summary = "")
  Complete-ScriptUsageLog -ExitCode $Code -Summary $Summary
  exit $Code
}

function Convert-PasteBackToUsageFields {
  param([string]$Text)
  # 尝试从回贴中取出提问/选择/思考/结论；没有思考过程就标未留存，不得虚构。
  $q=''; $c=''; $th=''; $r=''
  if ($Text -match '(?s)本次提问[:：]\s*(.+?)(?=(?:用户选择|思考过程|结论|结果)\s*[:：]|$)') { $q = $Matches[1].Trim() }
  if ($Text -match '(?s)用户选择[:：]\s*(.+?)(?=(?:思考过程|结论|结果|本次提问)\s*[:：]|$)') { $c = $Matches[1].Trim() }
  if ($Text -match '(?s)思考过程[:：]\s*(.+?)(?=(?:结论|结果|本次提问|用户选择)\s*[:：]|$)') { $th = $Matches[1].Trim() }
  if ($Text -match '(?s)(?:结论|结果)[:：]\s*(.+?)$') { $r = $Matches[1].Trim() }
  $emptyThought = [string]::IsNullOrWhiteSpace($th) -or $th -match '思考过程未留存' -or $th -match '未写出' -or $th -match '未提供'
  $flag = $(if ($emptyThought) { '思考过程未留存' } else { '是' })
  if ($emptyThought) { $th = '思考过程未留存' }
  return @{ Question=$q; Choice=$c; Thought=$th; Result=$r; HasThought=$flag }
}

function Invoke-UsageLogSelfTest {
  Import-UsageLogDependencies
  $root = Join-Path ([System.IO.Path]::GetTempPath()) ('gspw-usage-selftest-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $root -Force | Out-Null
  $fail = @()
  try {
    Write-Utf8BomFile (Join-Path $root 'first-run-status.md') "| 状态 | 已完成 |`r`n| 走完引导不等于项目已就绪 | 是 |`r`n"
    if (Get-Command Set-BackupConsent -ErrorAction SilentlyContinue) {
      [void](Set-BackupConsent -ProjectRoot $root -Action Enable -ConversationId 'CONV-USAGE-SELFTEST')
    }
    $sid = New-UsageSession -ProjectRoot $root -SessionId 'USE-SELFTEST'
    [void](Add-UsageLogEntry -ProjectRoot $root -SessionId $sid -Type Question -Actor user -Source manual -Text '虚境回响序章的门廊风铃是否要先做来源索引？')
    [void](Add-UsageLogEntry -ProjectRoot $root -SessionId $sid -Type Choice -Actor user -Source manual -Text '先建索引，再决定是否下载整章。')
    [void](Add-UsageLogEntry -ProjectRoot $root -SessionId $sid -Type Thought -Actor ai -Source manual -Text '先对照公开页节选，避免把未核对原文写进解说。（虚构思考过程，不是真实作品）')
    [void](Add-UsageLogEntry -ProjectRoot $root -SessionId $sid -Type Action -Actor script -Source local-script -Text '运行 Build-WikiExcerptIndex -WhatIf（虚构）' -JobId 'SIX-001')
    [void](Add-UsageLogEntry -ProjectRoot $root -SessionId $sid -Type Result -Actor script -Source local-script -Result '计划通过，未访问真实站点。')
    $secret = Add-UsageLogEntry -ProjectRoot $root -SessionId $sid -Type Action -Actor script -Source local-script -Text '探测失败 SESSDATA=abc123secret Cookie=zzz API_KEY=abcd'
    $long = '风铃在门廊轻响。' * 400
    $cut = Add-UsageLogEntry -ProjectRoot $root -SessionId $sid -Type Result -Actor script -Source local-script -Text $long
    $parsedMissing = Convert-PasteBackToUsageFields "本次提问：要不要先索引？`r`n用户选择：先索引`r`n结论：等回贴"
    if ($parsedMissing.HasThought -ne '思考过程未留存') { $fail += '未回贴时应标思考过程未留存，不得虚构思考' }
    $parsedHas = Convert-PasteBackToUsageFields "本次提问：Q`r`n用户选择：C`r`n思考过程：先核对照。`r`n结论：可以建索引。"
    if ($parsedHas.HasThought -ne '是' -or $parsedHas.Thought -notmatch '先核对照') { $fail += '回贴中的思考过程未被读取' }
    [void](Add-UsageLogEntry -ProjectRoot $root -SessionId $sid -Type PasteBack -Actor ai -Source pasted-back -Question $parsedMissing.Question -Choice $parsedMissing.Choice -Thought $parsedMissing.Thought -Result $parsedMissing.Result -HasThought $parsedMissing.HasThought)

    $table = Join-Path (Get-UsageSessionDir $root $sid) '会话总表.md'
    $needFiles = @(
      $table,
      (Join-Path (Get-UsageSessionDir $root $sid) 'entries\UL-001.md'),
      (Join-Path (Get-UsageSessionDir $root $sid) 'entries\UL-002.md'),
      (Join-Path (Get-UsageSessionDir $root $sid) 'entries\UL-003.md'),
      (Join-Path (Get-UsageSessionDir $root $sid) 'entries\UL-004.md')
    )
    foreach ($f in $needFiles) {
      if (-not (Test-Path -LiteralPath $f)) { $fail += ("缺少文件：" + $f); continue }
      $bytes = [System.IO.File]::ReadAllBytes($f)
      if (-not ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)) {
        $fail += ("未写出 UTF-8 BOM：" + $f)
      }
    }
    $q1 = Read-Utf8File (Join-Path (Get-UsageSessionDir $root $sid) 'entries\UL-001.md')
    if ($q1 -notmatch '虚境回响序章的门廊风铃') { $fail += '中文提问回读乱码或丢失' }
    $tbl = Read-Utf8File $table
    foreach ($ph in @('使用日志不替代迭代日志','不能自动从 IMA 抓取思考','未回贴不得虚构思考','不得记密钥','不得把整章剧情正文抓进使用日志','写出 UTF-8 BOM','思考过程未留存')) {
      if ($tbl -notmatch [regex]::Escape($ph)) { $fail += ("总表缺少：" + $ph) }
    }
    $secTxt = Read-Utf8File $secret.Path
    if ($secTxt -match 'abc123secret' -or $secTxt -match 'API_KEY=abcd') { $fail += '密钥未被遮罩，不得记密钥未生效' }
    if ($secTxt -notmatch 'SESSDATA=\*\*\*') { $fail += 'SESSDATA 未按规则遮罩' }
    $cutTxt = Read-Utf8File $cut.Path
    if ($cutTxt -notmatch '已截断，使用日志不得把整章剧情正文抓进使用日志') { $fail += '超长正文未被截断' }
    if ($cutTxt.Contains($long)) { $fail += '整章级长文被完整写入使用日志' }
    Write-Host 'SELFTEST 提问 / 选择 / 思考 / 脚本动作已写入'
    Write-Host 'SELFTEST 写出 UTF-8 BOM 且中文回读不乱'
    Write-Host 'SELFTEST 未回贴标「思考过程未留存」，不得虚构思考'
  } finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue }
  }
  if ($fail.Count -gt 0) {
    Write-Host 'USAGE LOG SELFTEST FAIL:'
    foreach ($f in $fail) { Write-Host (" - " + $f) }
    return $false
  }
  Write-Host 'UsageLog SELFTEST PASS（虚构数据，不访问真实站点，不能自动从 IMA 抓取思考）'
  return $true
}

if ($MyInvocation.InvocationName -ne '.' -and $args -contains '-SelfTest') {
  if (Invoke-UsageLogSelfTest) { exit 0 } else { exit 1 }
}
