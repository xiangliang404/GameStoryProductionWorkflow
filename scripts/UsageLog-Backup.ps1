# UsageLog-Backup.ps1
# 情形 O：对话备份与日志（需开启）的共用函数。由 UsageLog.ps1 在脚本作用域点源。
# 默认未开启。未同意不得自动开启使用日志，也不得写入备份或关键词文件。
# 使用日志不替代迭代日志。不能自动从 IMA 抓取思考。未回贴不得虚构思考。
# 不得记密钥。不得把整章剧情正文抓进使用日志。写出 UTF-8 BOM。不能自动上传。
# 本面板不是 Unity/IMA 官方插件。完成新手引导不等于已同意备份。同意备份不等于已选方向。
# 走完备份不等于已校对，也不等于术语已核准、章节已完整、可引用进成片、官方确认或已定主题。
# 解答重点关键词备份不是解说引用，也不能拿来定主题。脚本不得编造关键词，也不得把关键词自动写成已核准词条。
# 隐藏链式思考若用户未回贴、也未本地直接调用模型，应标「思考过程未留存」，不得虚构。

function Get-ShanghaiNowStamp {
  try {
    return [TimeZoneInfo]::ConvertTimeBySystemTimeZoneId((Get-Date), 'China Standard Time').ToString('yyyy-MM-dd HH:mm:ss')
  } catch {
    return (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
  }
}

function Get-ShanghaiNowLabel {
  return ((Get-ShanghaiNowStamp) + ' Asia/Shanghai')
}

function Get-BackupConsentDir {
  param([Parameter(Mandatory=$true)][string]$ProjectRoot)
  return (Join-Path (Get-UsageLogRoot $ProjectRoot) 'consent')
}

function Get-BackupConsentCurrentPath {
  param([Parameter(Mandatory=$true)][string]$ProjectRoot)
  return (Join-Path (Get-BackupConsentDir $ProjectRoot) 'current.md')
}

function Get-BackupConsentLedgerPath {
  param([Parameter(Mandatory=$true)][string]$ProjectRoot)
  return (Join-Path (Get-BackupConsentDir $ProjectRoot) 'ledger.md')
}

function Get-BackupConsentIndexPath {
  param([Parameter(Mandatory=$true)][string]$ProjectRoot)
  return (Join-Path (Get-BackupConsentDir $ProjectRoot) 'index.json')
}

function New-BackupConversationId {
  return ('CONV-' + (Get-Date).ToString('yyyyMMdd-HHmmss'))
}

function Get-FirstRunStatusForBackup {
  param([string]$Root)
  if ([string]::IsNullOrWhiteSpace($Root)) { return '（尚无记录）' }
  $candidates = @(
    (Join-Path $Root 'first-run-status.md'),
    (Join-Path $Root 'Docs\Current\first-run-status.md')
  )
  foreach ($p in $candidates) {
    if (Test-Path -LiteralPath $p) {
      $t = Read-Utf8File $p
      if ($t -match '(?m)^\s*\|\s*状态\s*\|\s*([^|]+)\|') { return $Matches[1].Trim() }
    }
  }
  return '（尚无记录）'
}

function Test-FirstRunAllowsBackupPrompt {
  param([string]$Root)
  $st = Get-FirstRunStatusForBackup $Root
  return ($st -eq '已完成' -or $st -eq '已跳过')
}

function Test-BackupConsentIsEnabledStatus {
  param([string]$Status)
  if ([string]::IsNullOrWhiteSpace($Status)) { return $false }
  return ($Status -eq '已开启' -or $Status -eq '用语开启')
}

function Get-BackupPhraseIntent {
  param([string]$Text = "")
  if ([string]::IsNullOrWhiteSpace($Text)) { return 'None' }
  $t = [string]$Text
  $t = $t.Trim()
  # 否定 / 关闭优先，避免把「不要开启备份」当成开启。
  if ($t -match '(不要|别|不用|无需|不必|不想|先不要|暂不|先不).{0,12}(开启|启动|打开|开始|启用).{0,12}(备份|日志)') { return 'Disable' }
  if ($t -match '(不开启|不启动|不备份|拒绝开启|拒绝启动)') { return 'Disable' }
  if ($t -match '(关闭|停止|关掉|取消|停用|不要再).{0,12}(对话)?(备份|日志(系统)?)') { return 'Disable' }
  if ($t -match '(turn\s*off|disable|stop)\s+(the\s+)?(backup|log|logging)') { return 'Disable' }
  if ($t -match '(启动|开启|打开|开始|启用).{0,16}(对话)?(备份|日志(系统)?)') { return 'Enable' }
  if ($t -match '(请|帮我|我想|我要).{0,12}(启动|开启|打开|开始|启用).{0,12}(备份|日志)') { return 'Enable' }
  if ($t -match '(enable|turn\s*on|start)\s+(the\s+)?(backup|log|logging)') { return 'Enable' }
  $enableExact = @(
    '启动备份','启动日志系统','启动日志','开启备份','开启日志','开启日志系统',
    '打开备份','打开日志','打开日志系统','启用备份','启用日志','开始备份',
    '开始记录日志','开启对话备份','启动对话备份','打开对话备份'
  )
  foreach ($e in $enableExact) { if ($t -eq $e) { return 'Enable' } }
  $disableExact = @(
    '关闭备份','关闭日志系统','关闭日志','停止备份','停止日志','关掉日志',
    '不要再备份','取消备份','停用日志'
  )
  foreach ($d in $disableExact) { if ($t -eq $d) { return 'Disable' } }
  return 'None'
}

function Test-BackupEnablePhrase {
  param([string]$Text = "")
  return ((Get-BackupPhraseIntent $Text) -eq 'Enable')
}

function Test-BackupDisablePhrase {
  param([string]$Text = "")
  return ((Get-BackupPhraseIntent $Text) -eq 'Disable')
}

function New-BackupConsentCurrentText {
  param(
    [string]$ConversationId = "",
    [string]$SessionId = "",
    [string]$Status = "尚未询问",
    [string]$ChoiceTime = "",
    [string]$LoggingStartedAt = "",
    [string]$Source = "",
    [string]$Note = ""
  )
  if ([string]::IsNullOrWhiteSpace($ConversationId)) { $ConversationId = '（尚未开始对话）' }
  if ([string]::IsNullOrWhiteSpace($SessionId)) { $SessionId = '（无）' }
  if ([string]::IsNullOrWhiteSpace($ChoiceTime)) { $ChoiceTime = '（尚未选择）' }
  if ([string]::IsNullOrWhiteSpace($LoggingStartedAt)) { $LoggingStartedAt = '（未开始）' }
  if ([string]::IsNullOrWhiteSpace($Source)) { $Source = '（无）' }
  if ([string]::IsNullOrWhiteSpace($Note)) { $Note = '默认未开启。未回答前不得默默开始记录。' }
  return @"
# 对话备份与日志同意记录

- 情形：O
- 稳定名称：对话备份与日志（需开启）
- 当前对话标识：$ConversationId
- 对应使用日志会话：$SessionId
- 状态：$Status
- 默认：未开启
- 选择时间：$ChoiceTime
- 日志起始时间：$LoggingStartedAt
- 来源：$Source
- 说明：$Note
- 完成新手引导不等于已同意备份
- 同意备份不等于已选方向
- 使用日志不替代迭代日志
- 不能自动从 IMA 抓取思考
- 未回贴不得虚构思考
- 不得记密钥
- 不得把整章剧情正文抓进使用日志
- 写出 UTF-8 BOM
- 不能自动上传
- 本面板不是 Unity/IMA 官方插件
- 走完备份不等于已校对，也不等于术语已核准、章节已完整、可引用进成片、官方确认或已定主题
- 解答重点关键词备份不是解说引用，也不能拿来定主题
"@
}

function New-BackupConsentLedgerHeader {
  return @"
# 对话备份与日志同意台账

- 情形：O
- 稳定名称：对话备份与日志（需开启）
- 默认：未开启
- 完成新手引导不等于已同意备份
- 同意备份不等于已选方向
- 使用日志不替代迭代日志
- 已拒绝的对话不得写入该次对话的使用日志条目或备份文件
- 本台账只记录是否询问与是否同意，不是对话正文备份
- 写出 UTF-8 BOM。不能自动上传。本面板不是 Unity/IMA 官方插件

| 对话标识 | 时间（Asia/Shanghai） | 状态 | 使用日志会话 | 日志起始时间 | 来源 | 说明 |
|----------|------------------------|------|--------------|--------------|------|------|
"@
}

function Parse-BackupConsentText {
  param([string]$Text = "")
  $o = @{
    ConversationId = ""
    SessionId = ""
    Status = "尚未询问"
    ChoiceTime = ""
    LoggingStartedAt = ""
    Source = ""
    Note = ""
    Raw = $Text
  }
  if ([string]::IsNullOrWhiteSpace($Text)) { return $o }
  if ($Text -match '(?m)当前对话标识[:：]\s*(.+)$') { $o.ConversationId = $Matches[1].Trim() }
  if ($Text -match '(?m)对应使用日志会话[:：]\s*(.+)$') { $o.SessionId = $Matches[1].Trim() }
  if ($Text -match '(?m)[-*]\s*状态[:：]\s*(.+)$') { $o.Status = $Matches[1].Trim() }
  if ($Text -match '(?m)选择时间[:：]\s*(.+)$') { $o.ChoiceTime = $Matches[1].Trim() }
  if ($Text -match '(?m)日志起始时间[:：]\s*(.+)$') { $o.LoggingStartedAt = $Matches[1].Trim() }
  if ($Text -match '(?m)来源[:：]\s*(.+)$') { $o.Source = $Matches[1].Trim() }
  if ($Text -match '(?m)说明[:：]\s*(.+)$') { $o.Note = $Matches[1].Trim() }
  if ($o.SessionId -eq '（无）') { $o.SessionId = "" }
  if ($o.ConversationId -eq '（尚未开始对话）') { $o.ConversationId = "" }
  if ($o.LoggingStartedAt -eq '（未开始）') { $o.LoggingStartedAt = "" }
  if ($o.ChoiceTime -eq '（尚未选择）') { $o.ChoiceTime = "" }
  return $o
}

function Read-BackupConsentState {
  param([Parameter(Mandatory=$true)][string]$ProjectRoot)
  Import-UsageLogDependencies
  $p = Get-BackupConsentCurrentPath $ProjectRoot
  if (-not (Test-Path -LiteralPath $p)) {
    return (Parse-BackupConsentText "")
  }
  return (Parse-BackupConsentText (Read-Utf8File $p))
}

function Test-BackupConsentAllowsWrite {
  param([Parameter(Mandatory=$true)][string]$ProjectRoot)
  $st = Read-BackupConsentState -ProjectRoot $ProjectRoot
  return (Test-BackupConsentIsEnabledStatus $st.Status)
}

function Initialize-BackupConsentFiles {
  param(
    [Parameter(Mandatory=$true)][string]$ProjectRoot,
    [switch]$WhatIf
  )
  Import-UsageLogDependencies
  $dir = Get-BackupConsentDir $ProjectRoot
  $cur = Get-BackupConsentCurrentPath $ProjectRoot
  $led = Get-BackupConsentLedgerPath $ProjectRoot
  $idx = Get-BackupConsentIndexPath $ProjectRoot
  $readme = Join-Path $dir 'README.md'
  if ($WhatIf) {
    Write-Host ("WHATIF: 将确保同意记录目录存在于 " + $dir + "，默认未开启。不会在未同意时写对话备份。")
    return
  }
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  if (-not (Test-Path -LiteralPath $cur)) {
    Write-Utf8BomFile -Path $cur -Text ((New-BackupConsentCurrentText) + "`r`n")
  }
  if (-not (Test-Path -LiteralPath $led)) {
    Write-Utf8BomFile -Path $led -Text ((New-BackupConsentLedgerHeader) + "`r`n")
  }
  if (-not (Test-Path -LiteralPath $idx)) {
    $obj = @{ version = 'V4.14'; case = '情形 O'; default = '未开启'; conversations = @() }
    Write-Utf8BomFile -Path $idx -Text (($obj | ConvertTo-Json -Depth 6) + "`r`n")
  }
  if (-not (Test-Path -LiteralPath $readme)) {
    $rm = @"
# 对话备份与日志同意（情形 O）

默认未开启。过完新手引导（或留下跳过记录）后，才可以在每次对话开始前询问是否开启。

- 开启：开始备份并启动日志系统
- 不开启：不备份，不启动日志系统
- 对话中输入「启动备份」「启动日志系统」「开启备份」「开启日志」等含义，可从该时点开启
- 对话中输入「关闭备份」「关闭日志系统」等含义，可从该时点停止写入
- 已拒绝的对话不写该次对话的使用日志条目或备份文件
- 使用日志不替代迭代日志
- 本面板不是 Unity/IMA 官方插件
"@
    Write-Utf8BomFile -Path $readme -Text ($rm + "`r`n")
  }
}

function Update-BackupConsentIndex {
  param(
    [Parameter(Mandatory=$true)][string]$ProjectRoot,
    $State
  )
  $idxPath = Get-BackupConsentIndexPath $ProjectRoot
  $list = @()
  if (Test-Path -LiteralPath $idxPath) {
    try {
      $raw = Read-Utf8File $idxPath
      $obj = $raw | ConvertFrom-Json
      if ($obj.conversations) { $list = @($obj.conversations) }
    } catch { $list = @() }
  }
  $found = $false
  $newList = @()
  foreach ($c in $list) {
    if ($c.ConversationId -and $State.ConversationId -and ($c.ConversationId -eq $State.ConversationId)) {
      $newList += [pscustomobject]@{
        ConversationId = $State.ConversationId
        SessionId = $State.SessionId
        Status = $State.Status
        ChoiceTime = $State.ChoiceTime
        LoggingStartedAt = $State.LoggingStartedAt
        Source = $State.Source
      }
      $found = $true
    } else {
      $newList += $c
    }
  }
  if (-not $found -and $State.ConversationId) {
    $newList += [pscustomobject]@{
      ConversationId = $State.ConversationId
      SessionId = $State.SessionId
      Status = $State.Status
      ChoiceTime = $State.ChoiceTime
      LoggingStartedAt = $State.LoggingStartedAt
      Source = $State.Source
    }
  }
  $out = [pscustomobject]@{
    version = 'V4.14'
    case = '情形 O'
    default = '未开启'
    updated = Get-ShanghaiNowLabel
    conversations = $newList
  }
  Write-Utf8BomFile -Path $idxPath -Text (($out | ConvertTo-Json -Depth 6) + "`r`n")
}

function Write-BackupConsentState {
  param(
    [Parameter(Mandatory=$true)][string]$ProjectRoot,
    [string]$ConversationId = "",
    [string]$SessionId = "",
    [Parameter(Mandatory=$true)][string]$Status,
    [string]$ChoiceTime = "",
    [string]$LoggingStartedAt = "",
    [string]$Source = "",
    [string]$Note = "",
    [switch]$AppendLedger,
    [switch]$WhatIf
  )
  Import-UsageLogDependencies
  if ($WhatIf) {
    Write-Host ("WHATIF: 将把对话 " + $ConversationId + " 的备份同意状态写成 " + $Status + "。默认未开启。写出 UTF-8 BOM。不会在未同意时写对话备份。")
    return
  }
  Initialize-BackupConsentFiles -ProjectRoot $ProjectRoot
  $text = New-BackupConsentCurrentText -ConversationId $ConversationId -SessionId $SessionId -Status $Status -ChoiceTime $ChoiceTime -LoggingStartedAt $LoggingStartedAt -Source $Source -Note $Note
  Write-Utf8BomFile -Path (Get-BackupConsentCurrentPath $ProjectRoot) -Text ($text + "`r`n")
  if ($AppendLedger) {
    $led = Get-BackupConsentLedgerPath $ProjectRoot
    $body = ""
    if (Test-Path -LiteralPath $led) { $body = Read-Utf8File $led }
    if ([string]::IsNullOrWhiteSpace($body)) { $body = (New-BackupConsentLedgerHeader) + "`r`n" }
    $sid = $(if ($SessionId) { $SessionId } else { '（无）' })
    $start = $(if ($LoggingStartedAt) { $LoggingStartedAt } else { '（未开始）' })
    $when = $(if ($ChoiceTime) { $ChoiceTime } else { Get-ShanghaiNowLabel })
    $src = $(if ($Source) { $Source } else { '（无）' })
    $note = $(if ($Note) { ($Note -replace '\|','/' -replace '\r|\n',' ') } else { '（无）' })
    $cid = $(if ($ConversationId) { $ConversationId } else { '（无）' })
    $row = '| ' + $cid + ' | ' + $when + ' | ' + $Status + ' | ' + $sid + ' | ' + $start + ' | ' + $src + ' | ' + $note + ' |'
    $body = $body.TrimEnd() + "`r`n" + $row + "`r`n"
    Write-Utf8BomFile -Path $led -Text $body
  }
  Update-BackupConsentIndex -ProjectRoot $ProjectRoot -State @{
    ConversationId = $ConversationId
    SessionId = $SessionId
    Status = $Status
    ChoiceTime = $ChoiceTime
    LoggingStartedAt = $LoggingStartedAt
    Source = $Source
  }
}

function Format-BackupFilesReadList {
  param([string]$FilesRead = "")
  if ([string]::IsNullOrWhiteSpace($FilesRead)) { return '本次未登记读取文件 / 待补' }
  $t = $FilesRead.Trim()
  if ($t -eq '本次未登记读取文件 / 待补' -or $t -eq '本次未登记读取文件' -or $t -eq '待补') {
    return '本次未登记读取文件 / 待补'
  }
  return (Protect-UsageLogText -Text $t -MaxChars 2000)
}

function Format-BackupKeywordsList {
  param([string]$Keywords = "")
  if ([string]::IsNullOrWhiteSpace($Keywords)) { return '未提取/待补' }
  $t = $Keywords.Trim()
  if ($t -eq '未提取/待补' -or $t -eq '未提取' -or $t -eq '待补') { return '未提取/待补' }
  return (Protect-UsageLogText -Text $t -MaxChars 800)
}

function Get-GlossaryTermHitsInText {
  param(
    [string]$ProjectRoot,
    [string]$Text = ""
  )
  $hits = New-Object System.Collections.ArrayList
  if ([string]::IsNullOrWhiteSpace($ProjectRoot) -or [string]::IsNullOrWhiteSpace($Text)) {
    return @()
  }
  $idx = Join-Path $ProjectRoot 'knowledge\glossary\index.json'
  if (-not (Test-Path -LiteralPath $idx)) { return @() }
  try {
    $obj = (Read-Utf8File $idx) | ConvertFrom-Json
    $terms = @()
    if ($obj.terms) { $terms = @($obj.terms) }
    elseif ($obj.items) { $terms = @($obj.items) }
    foreach ($term in $terms) {
      $name = $null
      $status = ""
      if ($term.Name) { $name = [string]$term.Name }
      elseif ($term.name) { $name = [string]$term.name }
      elseif ($term.term) { $name = [string]$term.term }
      elseif ($term.Term) { $name = [string]$term.Term }
      if ($term.Status) { $status = [string]$term.Status }
      elseif ($term.status) { $status = [string]$term.status }
      if ([string]::IsNullOrWhiteSpace($name)) { continue }
      if ($status -and $status -notmatch '已核准|approved') { continue }
      if ($Text.IndexOf($name) -ge 0) { [void]$hits.Add($name) }
    }
  } catch { return @() }
  return @($hits.ToArray())
}

function Get-BackupSessionBackupDir {
  param([string]$ProjectRoot, [string]$SessionId)
  return (Join-Path (Get-UsageSessionDir $ProjectRoot $SessionId) 'backup')
}

function Update-ConversationBackupIndexes {
  param(
    [Parameter(Mandatory=$true)][string]$ProjectRoot,
    [Parameter(Mandatory=$true)][string]$SessionId,
    [string]$EntryId = "",
    [string]$When = "",
    [string]$UserInput = "",
    [string]$FilesRead = "",
    [string]$Keywords = "",
    [string]$Type = ""
  )
  $dir = Get-BackupSessionBackupDir $ProjectRoot $SessionId
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  $idxMd = Join-Path $dir '对话备份索引.md'
  $kwMd = Join-Path $dir '关键词备份.md'
  $fileMd = Join-Path $dir '读取文件.md'
  $jsonPath = Join-Path $dir 'index.json'
  $header = @"
# 对话备份索引

- 情形：O / K
- 会话：$SessionId
- 使用日志不替代迭代日志
- 不得记密钥。不得把整章剧情正文抓进使用日志
- 解答重点关键词备份不是解说引用，也不能拿来定主题
- 脚本不得编造关键词
- 写出 UTF-8 BOM。不能自动上传

| 条目 | 时间（Asia/Shanghai） | type | 使用者输入摘要 | 读取文件 | 解答重点关键词 |
|------|------------------------|------|----------------|----------|----------------|
"@
  $body = ""
  if (Test-Path -LiteralPath $idxMd) { $body = Read-Utf8File $idxMd }
  if ([string]::IsNullOrWhiteSpace($body)) { $body = $header + "`r`n" }
  $sumIn = Protect-UsageLogText -Text (($UserInput -replace '\s+', ' ').Trim()) -MaxChars 80
  if ([string]::IsNullOrWhiteSpace($sumIn)) { $sumIn = '（无）' }
  $fr = Format-BackupFilesReadList $FilesRead
  $kw = Format-BackupKeywordsList $Keywords
  $row = '| ' + $EntryId + ' | ' + $When + ' | ' + $Type + ' | ' + ($sumIn -replace '\|','/') + ' | ' + ($fr -replace '\s+', ' ' -replace '\|','/') + ' | ' + ($kw -replace '\s+', ' ' -replace '\|','/') + ' |'
  $body = $body.TrimEnd() + "`r`n" + $row + "`r`n"
  Write-Utf8BomFile -Path $idxMd -Text $body

  $kwBody = ""
  if (Test-Path -LiteralPath $kwMd) { $kwBody = Read-Utf8File $kwMd }
  if ([string]::IsNullOrWhiteSpace($kwBody)) {
    $kwBody = "# 解答重点关键词备份`r`n`r`n- 情形：O`r`n- 会话：$SessionId`r`n- 脚本不得编造关键词，也不得把关键词自动写成已核准词条`r`n- 解答重点关键词备份不是解说引用，也不能拿来定主题`r`n- 若未提供则记「未提取/待补」`r`n- 写出 UTF-8 BOM`r`n`r`n"
  }
  $kwBody = $kwBody.TrimEnd() + "`r`n- " + $When + " / " + $EntryId + "：" + $kw + "`r`n"
  Write-Utf8BomFile -Path $kwMd -Text $kwBody

  $fBody = ""
  if (Test-Path -LiteralPath $fileMd) { $fBody = Read-Utf8File $fileMd }
  if ([string]::IsNullOrWhiteSpace($fBody)) {
    $fBody = "# 读取文件备份（路径与文件名）`r`n`r`n- 情形：O`r`n- 会话：$SessionId`r`n- 只登记路径与文件名，不把整个文件正文写入备份`r`n- 未提供时记「本次未登记读取文件 / 待补」，不得编造`r`n- 写出 UTF-8 BOM`r`n`r`n"
  }
  $fBody = $fBody.TrimEnd() + "`r`n- " + $When + " / " + $EntryId + "：" + $fr + "`r`n"
  Write-Utf8BomFile -Path $fileMd -Text $fBody

  $items = @()
  if (Test-Path -LiteralPath $jsonPath) {
    try {
      $prev = (Read-Utf8File $jsonPath) | ConvertFrom-Json
      if ($prev.items) { $items = @($prev.items) }
    } catch { $items = @() }
  }
  $items += [pscustomobject]@{
    EntryId = $EntryId
    time = $When
    type = $Type
    filesRead = $fr
    keywords = $kw
  }
  $obj = [pscustomobject]@{
    version = 'V4.14'
    case = '情形 O'
    SessionId = $SessionId
    items = $items
  }
  Write-Utf8BomFile -Path $jsonPath -Text (($obj | ConvertTo-Json -Depth 6) + "`r`n")
}

function Register-ConversationFilesRead {
  param(
    [Parameter(Mandatory=$true)][string]$ProjectRoot,
    [string]$SessionId = "",
    [string]$DeclaredPath = "",
    [string]$FilesRead = "",
    [string[]]$FileList = @(),
    [switch]$WhatIf
  )
  if (-not (Test-BackupConsentAllowsWrite -ProjectRoot $ProjectRoot)) { return $null }
  $parts = New-Object System.Collections.ArrayList
  if (-not [string]::IsNullOrWhiteSpace($DeclaredPath)) {
    [void]$parts.Add(('声明路径：' + $DeclaredPath))
  }
  if (-not [string]::IsNullOrWhiteSpace($FilesRead)) {
    foreach ($line in ($FilesRead -split '[\r\n;；]+')) {
      $s = $line.Trim()
      if ($s) { [void]$parts.Add($s) }
    }
  }
  foreach ($f in @($FileList)) {
    if ([string]::IsNullOrWhiteSpace($f)) { continue }
    $full = [string]$f
    $name = [System.IO.Path]::GetFileName($full)
    [void]$parts.Add(($full + '（文件名：' + $name + '）'))
  }
  $text = if ($parts.Count -gt 0) { ($parts.ToArray() -join "`r`n") } else { "" }
  return (Add-UsageLogEntry -ProjectRoot $ProjectRoot -SessionId $SessionId -Type Action -Actor script -Source local-script -Text '登记本次读取的文件路径与文件名' -FilesRead $text -UserInput '' -Keywords '未提取/待补' -WhatIf:$WhatIf)
}

function Write-BackupSessionConsentFile {
  param(
    [Parameter(Mandatory=$true)][string]$ProjectRoot,
    [Parameter(Mandatory=$true)][string]$SessionId,
    $State
  )
  $dir = Get-UsageSessionDir $ProjectRoot $SessionId
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path (Join-Path $dir 'entries') -Force | Out-Null }
  $p = Join-Path $dir 'consent.md'
  $text = New-BackupConsentCurrentText -ConversationId $State.ConversationId -SessionId $SessionId -Status $State.Status -ChoiceTime $State.ChoiceTime -LoggingStartedAt $State.LoggingStartedAt -Source $State.Source -Note $State.Note
  Write-Utf8BomFile -Path $p -Text ($text + "`r`n")
}

function Set-BackupConsent {
  param(
    [Parameter(Mandatory=$true)][string]$ProjectRoot,
    [ValidateSet('Ask','Enable','Decline','EnableByPhrase','DisableByPhrase','NewConversation')]
    [string]$Action,
    [string]$ConversationId = "",
    [string]$SessionId = "",
    [string]$Phrase = "",
    [string]$Source = "",
    [string]$Note = "",
    [switch]$WhatIf
  )
  Import-UsageLogDependencies
  $allowPrompt = Test-FirstRunAllowsBackupPrompt $ProjectRoot
  $now = Get-ShanghaiNowLabel
  $cur = Read-BackupConsentState -ProjectRoot $ProjectRoot

  if ($Action -eq 'Ask' -or $Action -eq 'Enable' -or $Action -eq 'Decline' -or $Action -eq 'EnableByPhrase') {
    if (-not $allowPrompt) {
      $msg = "新手引导仍优先。当前引导状态：" + (Get-FirstRunStatusForBackup $ProjectRoot) + "。在完成或跳过新手引导并留下记录之前，不得弹出或开启对话备份与日志。完成新手引导不等于已同意备份。"
      Write-Host $msg
      if ($WhatIf) { Write-Host "WHATIF：因新手引导未完成或未跳过，不会开启备份，也不会写对话日志。"; return @{ Ok = $false; Reason = 'first-run'; Status = '尚未询问' } }
      return @{ Ok = $false; Reason = 'first-run'; Status = '尚未询问' }
    }
  }

  if ($Action -eq 'NewConversation') {
    $cid = New-BackupConversationId
    $note2 = $(if ($Note) { $Note } else { '新对话开始，须再次询问是否开启。上次同意不自动带到本次。' })
    Write-BackupConsentState -ProjectRoot $ProjectRoot -ConversationId $cid -SessionId "" -Status '尚未询问' -ChoiceTime "" -LoggingStartedAt "" -Source $(if ($Source) { $Source } else { '新对话' }) -Note $note2 -AppendLedger -WhatIf:$WhatIf
    Write-Host ("新对话 " + $cid + "：默认未开启。每一次对话开始前都须再问是否开启备份与日志。")
    return @{ Ok = $true; ConversationId = $cid; Status = '尚未询问'; SessionId = '' }
  }

  if ([string]::IsNullOrWhiteSpace($ConversationId)) { $ConversationId = $cur.ConversationId }
  if ([string]::IsNullOrWhiteSpace($ConversationId)) { $ConversationId = New-BackupConversationId }

  if ($Action -eq 'Ask') {
    $note2 = $(if ($Note) { $Note } else { '已询问，等待使用者选择。未回答前不得默默开始记录。' })
    Write-BackupConsentState -ProjectRoot $ProjectRoot -ConversationId $ConversationId -SessionId $cur.SessionId -Status '已询问待选择' -ChoiceTime $now -LoggingStartedAt "" -Source $(if ($Source) { $Source } else { '对话开始询问' }) -Note $note2 -AppendLedger -WhatIf:$WhatIf
    Write-Host "是否开启对话备份与日志系统？开启则备份并启动日志；不开启则不备份、不启动日志系统。默认未开启。"
    Write-Host "也可在对话中输入「启动备份」「启动日志系统」「开启备份」「开启日志」等含义以开启；输入「关闭备份」「关闭日志系统」等含义以关闭。"
    Write-Host "本面板不是 Unity/IMA 官方插件。完成新手引导不等于已同意备份。同意备份不等于已选方向。"
    return @{ Ok = $true; ConversationId = $ConversationId; Status = '已询问待选择'; SessionId = $cur.SessionId }
  }

  if ($Action -eq 'Decline') {
    $note2 = $(if ($Note) { $Note } else { '使用者选择不开启。不备份，不启动日志系统。' })
    Write-BackupConsentState -ProjectRoot $ProjectRoot -ConversationId $ConversationId -SessionId "" -Status '已拒绝' -ChoiceTime $now -LoggingStartedAt "" -Source $(if ($Source) { $Source } else { '询问后拒绝' }) -Note $note2 -AppendLedger -WhatIf:$WhatIf
    Write-Host ("对话 " + $ConversationId + " 已拒绝：不备份，不启动日志系统。不会写入该次对话的使用日志条目。")
    return @{ Ok = $true; ConversationId = $ConversationId; Status = '已拒绝'; SessionId = '' }
  }

  if ($Action -eq 'DisableByPhrase') {
    $sid = $(if ($SessionId) { $SessionId } else { $cur.SessionId })
    $note2 = $(if ($Note) { $Note } else { '对话中用语关闭。从此刻停止写入，不得回填、不删除已写下的条目。' })
    Write-BackupConsentState -ProjectRoot $ProjectRoot -ConversationId $ConversationId -SessionId $sid -Status '用语关闭' -ChoiceTime $now -LoggingStartedAt $cur.LoggingStartedAt -Source $(if ($Source) { $Source } elseif ($Phrase) { $Phrase } else { '用语关闭' }) -Note $note2 -AppendLedger -WhatIf:$WhatIf
    if (-not $WhatIf -and $sid) {
      Write-BackupSessionConsentFile -ProjectRoot $ProjectRoot -SessionId $sid -State @{ ConversationId = $ConversationId; Status = '用语关闭'; ChoiceTime = $now; LoggingStartedAt = $cur.LoggingStartedAt; Source = $Source; Note = $note2 }
    }
    Write-Host ("对话 " + $ConversationId + " 已用语关闭：从此刻停止写入备份与日志。")
    return @{ Ok = $true; ConversationId = $ConversationId; Status = '用语关闭'; SessionId = $sid }
  }

  # Enable / EnableByPhrase
  $status = $(if ($Action -eq 'EnableByPhrase') { '用语开启' } else { '已开启' })
  $src = $(if ($Source) { $Source } elseif ($Action -eq 'EnableByPhrase') { $(if ($Phrase) { $Phrase } else { '用语开启' }) } else { '询问后开启' })
  $note2 = $(if ($Note) { $Note } elseif ($Action -eq 'EnableByPhrase') { '对话中用语开启。只从开启时点开始记录，不得编造或回填此前未记录的回合。' } else { '使用者选择开启。开始备份并启动日志系统。' })
  $sid = $SessionId
  if ([string]::IsNullOrWhiteSpace($sid)) { $sid = $cur.SessionId }
  if ($WhatIf) {
    Write-Host ("WHATIF: 将开启对话备份与日志（" + $status + "），对话 " + $ConversationId + "。写出 UTF-8 BOM。只从开启时点开始记录。")
    Write-BackupConsentState -ProjectRoot $ProjectRoot -ConversationId $ConversationId -SessionId $sid -Status $status -ChoiceTime $now -LoggingStartedAt $now -Source $src -Note $note2 -AppendLedger -WhatIf
    return @{ Ok = $true; ConversationId = $ConversationId; Status = $status; SessionId = $sid; WhatIf = $true }
  }
  if ([string]::IsNullOrWhiteSpace($sid)) {
    $sid = New-UsageSession -ProjectRoot $ProjectRoot
  }
  Write-BackupConsentState -ProjectRoot $ProjectRoot -ConversationId $ConversationId -SessionId $sid -Status $status -ChoiceTime $now -LoggingStartedAt $now -Source $src -Note $note2 -AppendLedger
  Write-BackupSessionConsentFile -ProjectRoot $ProjectRoot -SessionId $sid -State @{ ConversationId = $ConversationId; Status = $status; ChoiceTime = $now; LoggingStartedAt = $now; Source = $src; Note = $note2 }
  $bdir = Get-BackupSessionBackupDir $ProjectRoot $sid
  if (-not (Test-Path -LiteralPath $bdir)) { New-Item -ItemType Directory -Path $bdir -Force | Out-Null }
  Write-Host ("对话 " + $ConversationId + " 已开启备份与日志（" + $status + "），会话 " + $sid + "。只从此时开始记录。")
  return @{ Ok = $true; ConversationId = $ConversationId; Status = $status; SessionId = $sid }
}

function Invoke-BackupConsentSelfTest {
  Import-UsageLogDependencies
  $root = Join-Path ([System.IO.Path]::GetTempPath()) ('gspw-backup-selftest-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $root -Force | Out-Null
  $fail = New-Object System.Collections.ArrayList
  $projectSnapshot = @{}
  try {
    function Assert-NoUsageSession([string]$Base) {
      $usage = Join-Path $Base 'logs\usage'
      if (-not (Test-Path -LiteralPath $usage)) { return }
      Get-ChildItem -LiteralPath $usage -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'USE-*' } | ForEach-Object {
        [void]$fail.Add('不应出现使用日志会话目录：' + $_.FullName)
      }
    }

    # 0) 默认未开启：脚本 -ProjectRoot 不得自动写日志
    $offRoot = Join-Path $root 'default-off'
    New-Item -ItemType Directory -Path $offRoot -Force | Out-Null
    Write-Utf8BomFile (Join-Path $offRoot 'first-run-status.md') "| 状态 | 已完成 |`r`n| 走完引导不等于项目已就绪 | 是 |`r`n"
    Initialize-ScriptUsageLog -ProjectRoot $offRoot -ScriptName 'SelfTest-DefaultOff' -ArgumentSummary 'default-off' -IsWhatIf:$false -IsSelfTest:$true
    if (Test-BackupConsentAllowsWrite $offRoot) { [void]$fail.Add('默认状态不应允许写入') }
    Assert-NoUsageSession $offRoot
    Complete-ScriptUsageLog -ExitCode 0 -Summary 'should-not-write'
    Assert-NoUsageSession $offRoot
    Write-Host 'SELFTEST 默认未开启时不写备份或日志'

    # 1) 新手引导未完成不得询问或开启
    $blockRoot = Join-Path $root 'block-firstrun'
    New-Item -ItemType Directory -Path $blockRoot -Force | Out-Null
    Write-Utf8BomFile (Join-Path $blockRoot 'first-run-status.md') "| 状态 | 尚未完成 |`r`n| 走完引导不等于项目已就绪 | 是 |`r`n"
    $blocked = Set-BackupConsent -ProjectRoot $blockRoot -Action Enable
    if ($blocked.Ok) { [void]$fail.Add('新手引导未完成时不应允许开启') }
    Assert-NoUsageSession $blockRoot
    Write-Host 'SELFTEST 新手引导仍优先：未完成或未跳过时不得开启备份'

    # 2) WhatIf 不写真实项目（用探测目录核对）
    $whatRoot = Join-Path $root 'whatif'
    New-Item -ItemType Directory -Path $whatRoot -Force | Out-Null
    Write-Utf8BomFile (Join-Path $whatRoot 'first-run-status.md') "| 状态 | 已跳过 |`r`n| 走完引导不等于项目已就绪 | 是 |`r`n"
    $before = @()
    if (Test-Path -LiteralPath $whatRoot) {
      $before = @(Get-ChildItem -LiteralPath $whatRoot -Recurse -File | ForEach-Object { $_.FullName + ':' + $_.Length + ':' + $_.LastWriteTimeUtc.Ticks })
    }
    [void](Set-BackupConsent -ProjectRoot $whatRoot -Action Enable -WhatIf)
    $after = @(Get-ChildItem -LiteralPath $whatRoot -Recurse -File | ForEach-Object { $_.FullName + ':' + $_.Length + ':' + $_.LastWriteTimeUtc.Ticks })
    $newFiles = Compare-Object $before $after | Where-Object { $_.SideIndicator -eq '=>' }
    if ($newFiles) { [void]$fail.Add('WhatIf 写入了项目文件') }
    Write-Host 'SELFTEST WhatIf 不写项目文件'

    # 3) 拒绝：只写同意台账，不写该对话的使用日志会话
    $decRoot = Join-Path $root 'declined'
    New-Item -ItemType Directory -Path $decRoot -Force | Out-Null
    Write-Utf8BomFile (Join-Path $decRoot 'first-run-status.md') "| 状态 | 已完成 |`r`n| 走完引导不等于项目已就绪 | 是 |`r`n"
    $ask = Set-BackupConsent -ProjectRoot $decRoot -Action Ask
    $dec = Set-BackupConsent -ProjectRoot $decRoot -Action Decline -ConversationId $ask.ConversationId
    if ($dec.Status -ne '已拒绝') { [void]$fail.Add('拒绝状态未写成已拒绝') }
    Assert-NoUsageSession $decRoot
    try {
      [void](Add-UsageLogEntry -ProjectRoot $decRoot -Type Question -Actor user -Source manual -Text '这句不应被写入' -UserInput '这句不应被写入' -AutoStartIfMissing)
      [void]$fail.Add('已拒绝后仍写入了使用日志条目')
    } catch {
      if ($_.Exception.Message -notmatch '尚未开启备份与日志') { [void]$fail.Add('已拒绝后的拒绝信息不符合预期：' + $_.Exception.Message) }
    }
    Assert-NoUsageSession $decRoot
    $led = Read-Utf8File (Get-BackupConsentLedgerPath $decRoot)
    if ($led -notmatch '已拒绝') { [void]$fail.Add('拒绝未记入同意台账') }
    Write-Host 'SELFTEST 拒绝后不写该对话的日志文件'

    # 4) 开启后开始记录：中文往返、BOM、字段
    $onRoot = Join-Path $root 'enabled'
    New-Item -ItemType Directory -Path $onRoot -Force | Out-Null
    Write-Utf8BomFile (Join-Path $onRoot 'first-run-status.md') "| 状态 | 已完成 |`r`n| 走完引导不等于项目已就绪 | 是 |`r`n"
    $en = Set-BackupConsent -ProjectRoot $onRoot -Action Enable
    if (-not $en.Ok -or -not (Test-BackupConsentAllowsWrite $onRoot)) { [void]$fail.Add('开启后仍不允许写入') }
    $sid = $en.SessionId
    $e1 = Add-UsageLogEntry -ProjectRoot $onRoot -SessionId $sid -Type Question -Actor user -Source manual -UserInput '虚境回响序章的门廊风铃要不要先建来源索引？' -Text '虚境回响序章的门廊风铃要不要先建来源索引？' -FilesRead "D:\demo\虚境回响\设定摘记.md（文件名：设定摘记.md）" -Keywords "门廊风铃；来源索引；虚境回响"
    $e2 = Add-UsageLogEntry -ProjectRoot $onRoot -SessionId $sid -Type Result -Actor ai -Source manual -Result '建议先走情形 J，不得把选段标成全文。' -UserInput '虚境回响序章的门廊风铃要不要先建来源索引？' -FilesRead "D:\demo\虚境回响\设定摘记.md（文件名：设定摘记.md）" -Keywords "情形 J；选段不得冒充全文"
    $entry1 = Join-Path (Get-UsageSessionDir $onRoot $sid) ('entries\' + $e1.EntryId + '.md')
    $bytes = [System.IO.File]::ReadAllBytes($entry1)
    if (-not ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)) { [void]$fail.Add('开启后的条目未写出 UTF-8 BOM') }
    $t1 = Read-Utf8File $entry1
    foreach ($ph in @('虚境回响序章的门廊风铃','解答重点关键词','门廊风铃；来源索引；虚境回响','设定摘记.md','使用者输入','读取文件')) {
      if ($t1.IndexOf($ph) -lt 0) { [void]$fail.Add('开启后的条回读缺少：' + $ph) }
    }
    $kwIdx = Read-Utf8File (Join-Path (Get-BackupSessionBackupDir $onRoot $sid) '关键词备份.md')
    if ($kwIdx -notmatch '解答重点关键词备份不是解说引用') { [void]$fail.Add('关键词备份区缺少必要说明') }
    if ($kwIdx -notmatch '门廊风铃') { [void]$fail.Add('关键词备份未记下已提供的关键词') }
    Write-Host 'SELFTEST 开启后开始记录，中文回读不乱且写出 UTF-8 BOM'

    # 5) 密钥遮罩与整章截断仍有效
    $sec = Add-UsageLogEntry -ProjectRoot $onRoot -SessionId $sid -Type Action -Actor script -Source local-script -Text '探测失败 SESSDATA=abc123secret Cookie=zzz API_KEY=abcd' -UserInput 'SESSDATA=abc123secret'
    $secTxt = Read-Utf8File $sec.Path
    if ($secTxt -match 'abc123secret' -or $secTxt -match 'API_KEY=abcd') { [void]$fail.Add('密钥未被遮罩') }
    if ($secTxt -notmatch 'SESSDATA=\*\*\*') { [void]$fail.Add('SESSDATA 未按规则遮罩') }
    $long = '风铃在门廊轻响。' * 400
    $cut = Add-UsageLogEntry -ProjectRoot $onRoot -SessionId $sid -Type Result -Actor script -Source local-script -Text $long -UserInput $long
    $cutTxt = Read-Utf8File $cut.Path
    if ($cutTxt -notmatch '已截断，使用日志不得把整章剧情正文抓进使用日志') { [void]$fail.Add('超长正文未被截断') }
    if ($cutTxt.Contains($long)) { [void]$fail.Add('整章级长文被完整写入备份或日志') }
    Write-Host 'SELFTEST 密钥遮罩与整章截断仍有效'

    # 6) 未提供关键词时不得编造
    $emptyKw = Add-UsageLogEntry -ProjectRoot $onRoot -SessionId $sid -Type Result -Actor ai -Source manual -Result '只说明下一步是核对清单。' -UserInput '还没有关键词' -Keywords ""
    $emptyTxt = Read-Utf8File $emptyKw.Path
    if ($emptyTxt -notmatch '未提取/待补') { [void]$fail.Add('未提供关键词时未标「未提取/待补」') }
    if ($emptyTxt -match '自动生成关键词|编造关键词') { [void]$fail.Add('出现了编造关键词的痕迹') }
    Write-Host 'SELFTEST 未提供关键词时记「未提取/待补」，不编造'

    # 7) 中途用语开启：不得回填此前回合
    $midRoot = Join-Path $root 'mid-enable'
    New-Item -ItemType Directory -Path $midRoot -Force | Out-Null
    Write-Utf8BomFile (Join-Path $midRoot 'first-run-status.md') "| 状态 | 已跳过 |`r`n| 走完引导不等于项目已就绪 | 是 |`r`n"
    $midAsk = Set-BackupConsent -ProjectRoot $midRoot -Action Ask
    $early = '这一句在开启之前，不得被回填进日志。'
    try {
      [void](Add-UsageLogEntry -ProjectRoot $midRoot -Type Question -Actor user -Source manual -UserInput $early -Text $early -AutoStartIfMissing)
      [void]$fail.Add('未开启时不应写入先前回合')
    } catch { }
    Assert-NoUsageSession $midRoot
    if (-not (Test-BackupEnablePhrase '请帮我启动备份以及启动日志系统')) { [void]$fail.Add('含义匹配未识别开启用语') }
    if (-not (Test-BackupDisablePhrase '请关闭日志系统')) { [void]$fail.Add('含义匹配未识别关闭用语') }
    if ((Get-BackupPhraseIntent '先不要开启备份') -eq 'Enable') { [void]$fail.Add('把否定句误判为开启') }
    $midEn = Set-BackupConsent -ProjectRoot $midRoot -Action EnableByPhrase -ConversationId $midAsk.ConversationId -Phrase '请帮我启动备份以及启动日志系统'
    $midSid = $midEn.SessionId
    [void](Add-UsageLogEntry -ProjectRoot $midRoot -SessionId $midSid -Type Question -Actor user -Source manual -UserInput '请帮我启动备份以及启动日志系统' -Text '请帮我启动备份以及启动日志系统' -Keywords '未提取/待补')
    [void](Add-UsageLogEntry -ProjectRoot $midRoot -SessionId $midSid -Type Result -Actor ai -Source manual -Result '已从此时开始记录。' -Keywords '从开启时点开始')
    $midDir = Get-UsageSessionDir $midRoot $midSid
    $allMid = ""
    Get-ChildItem -LiteralPath (Join-Path $midDir 'entries') -Filter 'UL-*.md' | ForEach-Object { $allMid += (Read-Utf8File $_.FullName) }
    if ($allMid -match [regex]::Escape($early)) { [void]$fail.Add('用语开启后回填了此前未记录的回合') }
    if ($allMid -notmatch '已从此时开始记录') { [void]$fail.Add('用语开启后的新回合未被记录') }
    Write-Host 'SELFTEST 对话中用语开启只从该时点开始，不得回填先前回合'

    # 8) 新对话必须再问，不沿用上次开启
    $again = Set-BackupConsent -ProjectRoot $midRoot -Action NewConversation
    if ($again.Status -ne '尚未询问') { [void]$fail.Add('新对话未回到尚未询问') }
    if (Test-BackupConsentAllowsWrite $midRoot) { [void]$fail.Add('新对话开始后不应沿用上次开启状态') }
    Write-Host 'SELFTEST 新对话开始前须再问，不沿用上次同意'

    # 9) 路径与文件名登记
    $reg = Register-ConversationFilesRead -ProjectRoot $onRoot -SessionId $sid -DeclaredPath 'D:\demo\虚境回响' -FileList @('D:\demo\虚境回响\地点短记.md')
    $regTxt = Read-Utf8File $reg.Path
    if ($regTxt -notmatch '地点短记.md' -or $regTxt -notmatch '声明路径') { [void]$fail.Add('未登记读取文件的路径与文件名') }
    Write-Host 'SELFTEST 开启后可登记读取文件的路径与文件名'

    # 10) 已有 K 自检在同意开启的临时目录上仍通过
    $kRoot = Join-Path $root 'k-compat'
    New-Item -ItemType Directory -Path $kRoot -Force | Out-Null
    Write-Utf8BomFile (Join-Path $kRoot 'first-run-status.md') "| 状态 | 已完成 |`r`n| 走完引导不等于项目已就绪 | 是 |`r`n"
    [void](Set-BackupConsent -ProjectRoot $kRoot -Action Enable)
    # 直接复用条目格式检查：再写一条提问
    [void](Add-UsageLogEntry -ProjectRoot $kRoot -Type Thought -Actor ai -Source manual -Thought '先对照公开页节选。（虚构思考过程，不是真实作品）')
    Write-Host 'SELFTEST 情形 K 在已开启同意后仍可写入思考过程字段'
  } finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue }
  }
  if ($fail.Count -gt 0) {
    Write-Host 'BACKUP CONSENT SELFTEST FAIL:'
    foreach ($f in $fail) { Write-Host (" - " + $f) }
    return $false
  }
  Write-Host 'BackupConsent SELFTEST PASS（虚构数据，不访问真实站点。默认未开启。本面板不是 Unity/IMA 官方插件。）'
  return $true
}
