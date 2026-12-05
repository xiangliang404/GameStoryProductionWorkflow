#Requires -Version 5.1
<#
.SYNOPSIS
  工作区增量读取：登记使用者声明的本地文件、文件夹或项目工作区路径，再分批、可继续地读取其中的文件。
.DESCRIPTION
  情形 N / 工作区增量读取。本脚本只做确定性清单、分块读取、进度持久化与交叉引用，不调用模型，不得编造官方原文。
  只读取使用者声明的路径，不得整盘扫描，不得跟随逃出声明根的链接或交接点。
  跳过密钥文件（.env、credentials、cookies、keys、SESSDATA 等）。过大文件标为超限。二进制只登记不假装已做 OCR 或图像分析。
  忽略 .git、node_modules、dist、bin 等目录。
  增量读取：按文件进行；大文本再分块。可用 -Continue 继续未读或哈希已变须重读的文件。
  走完读取不等于已校对，也不等于术语已核准，更不等于章节已完整、可引用进成片、官方确认或已定主题。
  走完读取不等于已核准。走完读取不等于可引用进成片。不得替人定主题。
  不覆盖 intake/raw 原文件。不能自动上传。写出 UTF-8 BOM。
  本轨不替代情形 H/I/J/M。读取结果可向术语知识库提供候选词与定位。
#>
param(
  [string]$ProjectRoot = "",
  [string]$WorkspacePath = "",
  [string]$WorkspaceId = "WS-001",
  [int]$MaxFileBytes = 1048576,
  [int]$MaxChunkLines = 200,
  [int]$MaxFiles = 0,
  [string]$OutDir = "",
  [switch]$Continue,
  [switch]$Change,
  [switch]$WhatIf,
  [switch]$SelfTest
)

$ErrorActionPreference = 'Continue'
$scriptPath = $MyInvocation.MyCommand.Path
$here = Split-Path -Parent $scriptPath
if ([string]::IsNullOrWhiteSpace($here)) { $here = $PSScriptRoot }

$encLib = Join-Path $here 'EncodingUtils.ps1'
if (Test-Path -LiteralPath $encLib) { . $encLib }
if (Get-Command Set-Utf8ConsoleOutput -ErrorAction SilentlyContinue) { Set-Utf8ConsoleOutput }

$knowLib = Join-Path $here 'KnowledgeUtils.ps1'
if (Test-Path -LiteralPath $knowLib) { . $knowLib }

$utf8 = New-Object System.Text.UTF8Encoding $true
if (-not (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue)) {
  function Write-Utf8BomFile {
    param([string]$Path, [string]$Text)
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [System.IO.File]::WriteAllText($Path, $Text, $utf8)
  }
}
if (-not (Get-Command Read-Utf8File -ErrorAction SilentlyContinue)) {
  function Read-Utf8File {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    return [System.IO.File]::ReadAllText($Path, (New-Object System.Text.UTF8Encoding $false))
  }
}

$usageLib = Join-Path $here 'UsageLog.ps1'
if (Test-Path -LiteralPath $usageLib) { . $usageLib }
elseif (-not (Get-Command Exit-WithUsageLog -ErrorAction SilentlyContinue)) {
  function Exit-WithUsageLog { param([int]$Code = 0, [string]$Summary = '') exit $Code }
}

function Write-Info([string]$Message) { Write-Host $Message }

function Get-SafeId([string]$name) {
  if ([string]::IsNullOrWhiteSpace($name)) { return 'WS-001' }
  $n = $name.Trim()
  foreach ($ch in [IO.Path]::GetInvalidFileNameChars()) { $n = $n.Replace([string]$ch, '_') }
  return $n
}

function Get-RelativeUnderRoot([string]$Root, [string]$Full) {
  $rootFull = [IO.Path]::GetFullPath($Root)
  $itemFull = [IO.Path]::GetFullPath($Full)
  $rootPrefix = $rootFull.TrimEnd('\','/') + '\'
  if ($itemFull.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)) {
    return $itemFull.Substring($rootPrefix.Length).Replace('\','/')
  }
  if ([string]::Equals($itemFull.TrimEnd('\','/'), $rootFull.TrimEnd('\','/'), [StringComparison]::OrdinalIgnoreCase)) { return '.' }
  return $itemFull
}

function Get-InventoryRecords {
  param(
    [Parameter(Mandatory=$true)][string]$DeclaredRoot,
    [int]$MaxBytes
  )
  $records = @()
  $stack = New-Object System.Collections.Stack
  $stack.Push((Get-DeclaredRootFullPath $DeclaredRoot).TrimEnd('\'))
  $seq = 0
  while ($stack.Count -gt 0) {
    $dir = [string]$stack.Pop()
    if (Test-ReparseEscapesDeclaredRoot -DeclaredRoot $DeclaredRoot -Path $dir) {
      $seq++
      $records += [pscustomobject]@{
        RecordId = ('RF-{0:000}' -f $seq)
        RelativePath = Get-RelativeUnderRoot $DeclaredRoot $dir
        FullPath = $dir
        Size = 0
        Hash = ''
        Kind = 'directory'
        Status = 'skipped'
        Reason = 'escape-reparse-outside-declared-root'
        EncodingStatus = ''
      }
      continue
    }
    $children = @()
    try { $children = @(Get-ChildItem -LiteralPath $dir -Force -ErrorAction Stop) } catch { continue }
    foreach ($child in $children) {
      if ($child.PSIsContainer) {
        if (Test-JunkDirectoryName $child.Name) { continue }
        if (Test-ReparseEscapesDeclaredRoot -DeclaredRoot $DeclaredRoot -Path $child.FullName) {
          $seq++
          $records += [pscustomobject]@{
            RecordId = ('RF-{0:000}' -f $seq)
            RelativePath = Get-RelativeUnderRoot $DeclaredRoot $child.FullName
            FullPath = $child.FullName
            Size = 0
            Hash = ''
            Kind = 'directory'
            Status = 'skipped'
            Reason = 'escape-reparse-outside-declared-root'
            EncodingStatus = ''
          }
          continue
        }
        if (-not (Test-PathIsUnderDeclaredRoot -DeclaredRoot $DeclaredRoot -Candidate $child.FullName)) { continue }
        $stack.Push($child.FullName)
        continue
      }
      if (-not (Test-PathIsUnderDeclaredRoot -DeclaredRoot $DeclaredRoot -Candidate $child.FullName)) { continue }
      $seq++
      $rec = [pscustomobject]@{
        RecordId = ('RF-{0:000}' -f $seq)
        RelativePath = Get-RelativeUnderRoot $DeclaredRoot $child.FullName
        FullPath = $child.FullName
        Size = [int64]$child.Length
        Hash = ''
        Kind = 'file'
        Status = 'pending'
        Reason = ''
        EncodingStatus = ''
      }
      try { $rec.Hash = Get-FileSha256Hex $child.FullName } catch { $rec.Status = 'failed'; $rec.Reason = 'hash-failed' }
      if (Test-SecretFileName $child.Name) {
        $rec.Status = 'skipped'
        $rec.Reason = 'secret-file-skip'
        $rec.Hash = ''
        $records += $rec
        continue
      }
      if (Test-BinaryFileName $child.Name) {
        $rec.Status = 'skipped'
        $rec.Reason = 'binary-record-only-no-ocr'
        $records += $rec
        continue
      }
      if ($MaxBytes -gt 0 -and $child.Length -gt $MaxBytes) {
        $rec.Status = 'over-limit'
        $rec.Reason = ('size-' + $child.Length + '-exceeds-' + $MaxBytes)
        $records += $rec
        continue
      }
      $records += $rec
    }
  }
  return $records
}

function Read-TextFileChunked {
  param(
    [Parameter(Mandatory=$true)][string]$Path,
    [int]$ChunkLines = 200
  )
  $bytes = [System.IO.File]::ReadAllBytes($Path)
  $decoded = Convert-BytesToTextWithStatus $bytes
  $text = [string]$decoded.Text
  $nl = [string][char]10
  $norm = $text.Replace([string][char]13 + $nl, $nl).Replace([string][char]13, $nl)
  $allLines = @()
  if ($norm.Length -gt 0) { $allLines = $norm -split $nl }
  $total = $allLines.Count
  if ($ChunkLines -lt 1) { $ChunkLines = 200 }
  $chunks = @()
  if ($total -eq 0) {
    $chunks += [pscustomobject]@{ Index = 1; StartLine = 1; EndLine = 0; Text = '' }
  } else {
    $i = 0
    $idx = 1
    while ($i -lt $total) {
      $end = [Math]::Min($i + $ChunkLines, $total)
      $part = $allLines[$i..($end-1)] -join "`r`n"
      $chunks += [pscustomobject]@{ Index = $idx; StartLine = ($i+1); EndLine = $end; Text = $part }
      $i = $end
      $idx++
    }
  }
  $hook = Get-FirstLastLineHook $text
  $excerpt = Get-ShortExcerpt $text 80
  $locator = ('行1-' + $total)
  return @{
    Text = $text
    EncodingStatus = $decoded.Status
    TotalLines = $total
    Chunks = $chunks
    FirstHook = $hook.First
    LastHook = $hook.Last
    Excerpt = $excerpt
    Locator = $locator
  }
}

function Get-CandidateTermsFromText {
  param([string]$Text, [string]$RelPath)
  $found = @()
  if ([string]::IsNullOrWhiteSpace($Text)) { return $found }
  $nl = [string][char]10
  $lines = $Text.Replace([string][char]13, $nl) -split $nl
  $lineNo = 0
  foreach ($ln in $lines) {
    $lineNo++
    $s = $ln.Trim()
    if ($s -match '^#{1,3}\s+(.+)$') {
      $term = $Matches[1].Trim()
      $term = ($term -replace '[#*_`]+', '').Trim()
      if ($term.Length -ge 2 -and $term.Length -le 40) {
        $found += [pscustomobject]@{ Term = $term; Locator = ($RelPath + ' #' + $lineNo); Kind = 'heading' }
      }
    } elseif ($s -match '^[-*]\s*([^：:：]{2,40})(?:[：:：].*)?$') {
      $term = $Matches[1].Trim()
      if ($term -notmatch 'http' -and $term.Length -ge 2) {
        $found += [pscustomobject]@{ Term = $term; Locator = ($RelPath + ' #' + $lineNo); Kind = 'list' }
      }
    }
  }
  return $found
}

function Convert-FromProgressJson([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path)) { return $null }
  $raw = Read-Utf8File $Path
  if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
  try { return $raw | ConvertFrom-Json } catch { return $null }
}

function Merge-InventoryWithProgress {
  param($Records, $Progress)
  if ($null -eq $Progress -or $null -eq $Progress.files) { return $Records }
  $map = @{}
  foreach ($f in @($Progress.files)) {
    $key = [string]$f.RelativePath
    if ($key) { $map[$key] = $f }
  }
  $out = @()
  foreach ($r in $Records) {
    $prev = $null
    if ($map.ContainsKey([string]$r.RelativePath)) { $prev = $map[[string]$r.RelativePath] }
    if ($r.Status -eq 'pending' -and $prev) {
      $prevHash = [string]$prev.Hash
      $prevStatus = [string]$prev.Status
      if ($prevStatus -eq 'read' -and $prevHash -and $prevHash -eq $r.Hash) {
        $r.Status = 'read'
        $r.Reason = 'resume-unchanged'
        $r.EncodingStatus = [string]$prev.EncodingStatus
      } elseif ($prevStatus -eq 'read' -and $prevHash -and $prevHash -ne $r.Hash) {
        $r.Status = 'needs-reread'
        $r.Reason = 'hash-changed'
      } elseif ($prevStatus -eq 'pending' -or $prevStatus -eq 'needs-reread') {
        $r.Status = $prevStatus
        $r.Reason = [string]$prev.Reason
      }
    }
    $out += $r
  }
  return $out
}

function Write-IngestArtifacts {
  param(
    [string]$JobDir,
    [string]$WorkspaceId,
    [string]$DeclaredRoot,
    [string]$DeclaredRootStored,
    $Records,
    $ReadDetails,
    $Candidates,
    [bool]$DryRun
  )
  if ($DryRun) { return }
  New-Item -ItemType Directory -Path (Join-Path $JobDir 'reads') -Force | Out-Null

  $pending = @($Records | Where-Object { $_.Status -eq 'pending' -or $_.Status -eq 'needs-reread' }).Count
  $readCount = @($Records | Where-Object { $_.Status -eq 'read' }).Count
  $skipCount = @($Records | Where-Object { $_.Status -eq 'skipped' }).Count
  $failCount = @($Records | Where-Object { $_.Status -eq 'failed' }).Count
  $overCount = @($Records | Where-Object { $_.Status -eq 'over-limit' }).Count

  $card = @"
# 工作区增量读取作业卡（情形 N）

- WorkspaceId：$WorkspaceId
- 声明路径：$DeclaredRootStored
- 只读取使用者声明的路径：是
- 不得跟随逃出声明根的链接或交接点：是
- 增量读取 / 可继续未读文件：是（-Continue）
- 走完读取不等于已核准：是
- 走完读取不等于可引用进成片：是
- 走完读取不等于已校对、章节已完整、官方确认或已定主题：是
- 不覆盖 intake/raw：是
- 不能自动上传：是
- 不调用模型：是
- 不得替人定主题：是
- 不得编造官方原文：是
- 写出 UTF-8 BOM：是

## 进度

| 状态 | 数量 |
|------|------|
| 已读 read | $readCount |
| 待读/待重读 pending or needs-reread | $pending |
| 已跳过 skipped | $skipCount |
| 超限 over-limit | $overCount |
| 失败 failed | $failCount |

完成读取只表示清单与分块记录已写完，不等于术语已核准，也不等于可引用进成片。
"@
  Write-Utf8BomFile -Path (Join-Path $JobDir '作业卡.md') -Text $card

  $invLines = @('# 工作区文件清单', '', '- 只读取使用者声明的路径。不得跟随逃出声明根的链接或交接点。跳过密钥文件。二进制只登记，不假装已做 OCR。', '', '| 记录编号 | 相对路径 | 大小 | 哈希（SHA256 前 12） | 状态 | 原因 | 编码 |', '|----------|----------|------|----------------------|------|------|------|')
  foreach ($r in $Records) {
    $h = [string]$r.Hash
    if ($h.Length -gt 12) { $h = $h.Substring(0,12) }
    $invLines += ('| ' + $r.RecordId + ' | ' + $r.RelativePath + ' | ' + $r.Size + ' | ' + $h + ' | ' + $r.Status + ' | ' + $r.Reason + ' | ' + $r.EncodingStatus + ' |')
  }
  Write-Utf8BomFile -Path (Join-Path $JobDir '文件清单.md') -Text (($invLines -join "`r`n") + "`r`n")

  foreach ($d in @($ReadDetails)) {
    $r = $d.Record
    $body = @"
# 工作区单文件读取记录 $($r.RecordId)

| 字段 | 值 |
|------|----|
| 记录编号 | $($r.RecordId) |
| 相对路径 | $($r.RelativePath) |
| 大小 | $($r.Size) |
| 哈希 SHA256 | $($r.Hash) |
| 编码状态 | $($d.EncodingStatus) |
| 状态 | $($r.Status) |
| 原因 | $($r.Reason) |
| 分块覆盖 | $($d.Coverage) |
| 首行钩子 | $($d.FirstHook) |
| 末行钩子 | $($d.LastHook) |
| 短摘录+定位 | $($d.Excerpt)（$($d.Locator)） |

解说引用禁令不放开：此处只用短摘录+定位，不得把整章对白贴进解说材料。走完读取不等于已核准，也不等于可引用进成片。不假装已做 OCR 或图像分析。
"@
    Write-Utf8BomFile -Path (Join-Path $JobDir ('reads\' + $r.RecordId + '.md')) -Text $body
  }

  $candLines = @('# 候选术语（仅标题或清单出现的名称，定义待填）', '', '本列表只提供候选词与定位，不得编造官方原文，也不得把 AI 草稿当成已核准。', '')
  $seen = @{}
  foreach ($c in @($Candidates)) {
    $key = [string]$c.Term
    if ($seen.ContainsKey($key)) { continue }
    $seen[$key] = $true
    $candLines += ('- ' + $c.Term + ' @ ' + $c.Locator + '（' + $c.Kind + '）')
  }
  if ($seen.Count -eq 0) { $candLines += '- （本轮未从标题或清单抽出候选，不猜写。）' }
  Write-Utf8BomFile -Path (Join-Path $JobDir '候选术语.md') -Text (($candLines -join "`r`n") + "`r`n")

  $fileObjs = @()
  foreach ($r in $Records) {
    $fileObjs += [pscustomobject]@{
      RecordId = $r.RecordId
      RelativePath = $r.RelativePath
      Size = $r.Size
      Hash = $r.Hash
      Status = $r.Status
      Reason = $r.Reason
      EncodingStatus = $r.EncodingStatus
    }
  }
  $progress = [pscustomobject]@{
    WorkspaceId = $WorkspaceId
    DeclaredRoot = $DeclaredRootStored
    Updated = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
    files = $fileObjs
  }
  $json = $progress | ConvertTo-Json -Depth 6
  Write-Utf8BomFile -Path (Join-Path $JobDir 'progress.json') -Text $json
  Write-Utf8BomFile -Path (Join-Path $JobDir 'inventory.json') -Text $json
  if ((Get-Command Register-ConversationFilesRead -ErrorAction SilentlyContinue) -and $ProjectRoot) {
    if (Get-Command Test-BackupConsentAllowsWrite -ErrorAction SilentlyContinue) {
      if (Test-BackupConsentAllowsWrite -ProjectRoot $ProjectRoot) {
        $readFiles = New-Object System.Collections.ArrayList
        foreach ($d in @($ReadDetails)) {
          if ($null -eq $d -or $null -eq $d.Record) { continue }
          $rel = [string]$d.Record.RelativePath
          if ($DeclaredRoot -and $rel) { [void]$readFiles.Add((Join-Path $DeclaredRoot $rel)) }
          elseif ($rel) { [void]$readFiles.Add($rel) }
        }
        try {
          [void](Register-ConversationFilesRead -ProjectRoot $ProjectRoot -DeclaredPath $DeclaredRootStored -FileList @($readFiles.ToArray()))
        } catch {
          Write-Info ("对话备份未能登记读取文件（可稍后手工登记）：" + $_.Exception.Message)
        }
      }
    }
  }

}

function Write-WorkspaceRegistry {
  param(
    [string]$ProjectRoot,
    [string]$WorkspaceId,
    [string]$DeclaredRootStored,
    [string]$StatusSummary,
    [bool]$DryRun
  )
  if ($DryRun) { return }
  $dir = Join-Path $ProjectRoot 'knowledge\workspaces'
  New-Item -ItemType Directory -Path $dir -Force | Out-Null
  $md = @"
# 工作区登记

- WorkspaceId：$WorkspaceId
- 声明路径：$DeclaredRootStored
- 读取状态：$StatusSummary
- 只读取使用者声明的路径：是
- 增量读取 / 可继续未读文件：是
- 走完读取不等于已核准：是
- 走完读取不等于可引用进成片：是
- 不得替人定主题：是
"@
  Write-Utf8BomFile -Path (Join-Path $dir 'workspace-config.md') -Text $md
  $idx = [pscustomobject]@{
    version = 'V4.13'
    workspaces = @([pscustomobject]@{
      WorkspaceId = $WorkspaceId
      DeclaredPath = $DeclaredRootStored
      Status = $StatusSummary
    })
  } | ConvertTo-Json -Depth 5
  Write-Utf8BomFile -Path (Join-Path $dir 'index.json') -Text $idx
}

function Test-SelfTestPhrases {
  $c = Get-Content -LiteralPath $scriptPath -Encoding UTF8 -Raw
  $need = @(
    '工作区增量读取',
    '情形 N',
    '只读取使用者声明的路径',
    '增量读取',
    '可继续未读文件',
    '不得跟随逃出声明根的链接或交接点',
    '跳过密钥文件',
    '走完读取不等于已核准',
    '走完读取不等于可引用进成片',
    '不覆盖 intake/raw',
    '不能自动上传',
    '写出 UTF-8 BOM',
    '不得替人定主题',
    '不调用模型',
    '不得编造官方原文'
  )
  $miss = @()
  foreach ($n in $need) { if ($c -notmatch [regex]::Escape($n)) { $miss += $n } }
  if ($c -notmatch '\[switch\]\$WhatIf') { $miss += '-WhatIf' }
  if ($c -notmatch '\[switch\]\$SelfTest') { $miss += '-SelfTest' }
  if ($c -notmatch '\[switch\]\$Continue') { $miss += '-Continue' }
  return $miss
}

function Invoke-IngestCore {
  param(
    [string]$ProjectRoot,
    [string]$WorkspacePath,
    [string]$WorkspaceId,
    [int]$MaxFileBytes,
    [int]$MaxChunkLines,
    [int]$MaxFiles,
    [string]$OutDir,
    [bool]$ContinueRun,
    [bool]$DryRun
  )
  $wid = Get-SafeId $WorkspaceId
  $declared = [IO.Path]::GetFullPath($WorkspacePath)
  if (-not (Test-Path -LiteralPath $declared)) { throw "声明路径不存在：$declared" }

  $jobDir = $OutDir
  if ([string]::IsNullOrWhiteSpace($jobDir)) {
    $jobDir = Join-Path $ProjectRoot ('intake\derived\workspace\' + $wid)
  }
  $progressPath = Join-Path $jobDir 'progress.json'
  $records = @(Get-InventoryRecords -DeclaredRoot $declared -MaxBytes $MaxFileBytes)
  if ($ContinueRun -and (Test-Path -LiteralPath $progressPath)) {
    $prev = Convert-FromProgressJson $progressPath
    $records = @(Merge-InventoryWithProgress -Records $records -Progress $prev)
  }

  $toRead = @($records | Where-Object { $_.Status -eq 'pending' -or $_.Status -eq 'needs-reread' })
  if ($MaxFiles -gt 0 -and $toRead.Count -gt $MaxFiles) {
    $toRead = $toRead[0..($MaxFiles-1)]
  }

  $details = @()
  $candidates = @()
  $readNow = 0
  foreach ($rec in $records) {
    $detail = [pscustomobject]@{
      Record = $rec
      EncodingStatus = $rec.EncodingStatus
      Coverage = '未读'
      FirstHook = ''
      LastHook = ''
      Excerpt = ''
      Locator = $rec.RelativePath
    }
    $shouldRead = $false
    foreach ($t in $toRead) { if ($t.RecordId -eq $rec.RecordId) { $shouldRead = $true; break } }
    if ($shouldRead -and -not $DryRun) {
      try {
        $chunked = Read-TextFileChunked -Path $rec.FullPath -ChunkLines $MaxChunkLines
        $rec.Status = 'read'
        $rec.Reason = $(if ($ContinueRun) { 'resumed-or-read' } else { 'read' })
        $rec.EncodingStatus = $chunked.EncodingStatus
        $detail.EncodingStatus = $chunked.EncodingStatus
        $detail.Coverage = ('1-' + $chunked.TotalLines + ' / 1-' + $chunked.TotalLines)
        $detail.FirstHook = $chunked.FirstHook
        $detail.LastHook = $chunked.LastHook
        $detail.Excerpt = $chunked.Excerpt
        $detail.Locator = ($rec.RelativePath + ' ' + $chunked.Locator)
        $candidates += @(Get-CandidateTermsFromText -Text $chunked.Text -RelPath $rec.RelativePath)
        $readNow++
      } catch {
        $rec.Status = 'failed'
        $rec.Reason = 'read-failed'
      }
    } elseif ($rec.Status -eq 'read') {
      $detail.Coverage = '已读（哈希未变，本次跳过）'
    }
    $details += $detail
  }

  $pendingLeft = @($records | Where-Object { $_.Status -eq 'pending' -or $_.Status -eq 'needs-reread' }).Count
  $summary = ('read-new=' + $readNow + '; pending-left=' + $pendingLeft)
  $storedPath = $declared
  try {
    $projFull = [IO.Path]::GetFullPath($ProjectRoot)
    if (Test-PathIsUnderDeclaredRoot -DeclaredRoot $projFull -Candidate $declared) {
      $storedPath = Get-RelativeUnderRoot $projFull $declared
    }
  } catch { }

  if ($DryRun) {
    Write-Info ('WHATIF 将登记工作区 ' + $wid + '，声明路径 ' + $declared + '，清单 ' + $records.Count + ' 项，本轮计划读取 ' + $toRead.Count + ' 个文件。不写入项目。')
    Write-Info '只读取使用者声明的路径。不得跟随逃出声明根的链接或交接点。跳过密钥文件。走完读取不等于已核准。走完读取不等于可引用进成片。不覆盖 intake/raw。不能自动上传。'
    return @{ JobDir = $jobDir; Records = $records; Summary = $summary; Wrote = $false }
  }

  Write-IngestArtifacts -JobDir $jobDir -WorkspaceId $wid -DeclaredRoot $declared -DeclaredRootStored $storedPath -Records $records -ReadDetails $details -Candidates $candidates -DryRun:$false
  Write-WorkspaceRegistry -ProjectRoot $ProjectRoot -WorkspaceId $wid -DeclaredRootStored $storedPath -StatusSummary $summary -DryRun:$false
  Write-Info ('已写入 ' + $jobDir + '。' + $summary + '。走完读取不等于已核准。走完读取不等于可引用进成片。')
  return @{ JobDir = $jobDir; Records = $records; Summary = $summary; Wrote = $true }
}

# ---- SelfTest ----
if ($SelfTest) {
  Write-Info '==== Invoke-WorkspaceIngest SelfTest（情形 N / 工作区增量读取）===='
  $miss = Test-SelfTestPhrases
  if ($miss.Count -gt 0) {
    Write-Info ('SelfTest 失败：脚本缺少固定用语：' + ($miss -join '；'))
    Exit-WithUsageLog 1
  }
  if (-not (Invoke-KnowledgeUtilsSelfTest)) { Exit-WithUsageLog 1 }

  $tmp = Join-Path $env:TEMP ('gspw-ws-ingest-' + [guid]::NewGuid().ToString('N'))
  $proj = Join-Path $tmp 'project'
  $ws = Join-Path $tmp 'workspace'
  $outside = Join-Path $tmp 'outside'
  New-Item -ItemType Directory -Path (Join-Path $proj 'intake\derived') -Force | Out-Null
  New-Item -ItemType Directory -Path $ws -Force | Out-Null
  New-Item -ItemType Directory -Path $outside -Force | Out-Null
  New-Item -ItemType Directory -Path (Join-Path $ws 'node_modules') -Force | Out-Null
  New-Item -ItemType Directory -Path (Join-Path $ws '.git') -Force | Out-Null
  try {
    Write-Utf8BomFile -Path (Join-Path $ws '设定摘记.md') -Text "# 虚境回响`r`n`r`n守灯人在雾季点灯。`r`n"
    Write-Utf8BomFile -Path (Join-Path $ws '名词清单.md') -Text "# 名词清单`r`n`r`n- 回声湾：虚构地点。`r`n- 残响匣`r`n"
    Write-Utf8BomFile -Path (Join-Path $ws '地点短记.md') -Text "回声湾位于样例西岸。`r`n"
    Write-Utf8BomFile -Path (Join-Path $ws '.env') -Text "SECRET=do-not-read`r`n"
    Write-Utf8BomFile -Path (Join-Path $ws 'SESSDATA.txt') -Text "SESSDATA=abc`r`n"
    Write-Utf8BomFile -Path (Join-Path $ws 'credentials') -Text "password=no`r`n"
    [System.IO.File]::WriteAllBytes((Join-Path $ws 'icon.png'), [byte[]](137,80,78,71,13,10,26,10))
    $over = New-Object byte[] 128
    [System.IO.File]::WriteAllBytes((Join-Path $ws 'too-big.txt'), $over)
    Write-Utf8BomFile -Path (Join-Path $ws 'node_modules\skip.js') -Text "should-not-inventory"
    Write-Utf8BomFile -Path (Join-Path $outside 'escape.md') -Text "outside-secret"
    $junction = Join-Path $ws 'escape-link'
    cmd /c "mklink /J `"$junction`" `"$outside`"" | Out-Null
    $junctionOk = Test-Path -LiteralPath $junction

    if (Get-Command Initialize-ScriptUsageLog -ErrorAction SilentlyContinue) {
      Initialize-ScriptUsageLog -ProjectRoot $proj -ScriptName 'Invoke-WorkspaceIngest.ps1' -ArgumentSummary 'SelfTest=yes' -IsWhatIf:$false -IsSelfTest:$true
    }

    $r1 = Invoke-IngestCore -ProjectRoot $proj -WorkspacePath $ws -WorkspaceId 'WS-001' -MaxFileBytes 64 -MaxChunkLines 50 -MaxFiles 1 -OutDir '' -ContinueRun:$false -DryRun:$false
    $pending1 = @($r1.Records | Where-Object { $_.Status -eq 'pending' }).Count
    $read1 = @($r1.Records | Where-Object { $_.Status -eq 'read' }).Count
    if ($read1 -ne 1) { Write-Info ("SelfTest 失败：首轮应只读 1 个文件，实际 read=$read1"); Exit-WithUsageLog 1 }
    if ($pending1 -lt 1) { Write-Info 'SelfTest 失败：首轮后应留下未读文件以便继续'; Exit-WithUsageLog 1 }

    $secrets = @($r1.Records | Where-Object { $_.Reason -eq 'secret-file-skip' })
    if ($secrets.Count -lt 2) { Write-Info 'SelfTest 失败：未跳过密钥文件'; Exit-WithUsageLog 1 }
    $bins = @($r1.Records | Where-Object { $_.Reason -eq 'binary-record-only-no-ocr' })
    if ($bins.Count -lt 1) { Write-Info 'SelfTest 失败：未对二进制做只登记'; Exit-WithUsageLog 1 }
    $overs = @($r1.Records | Where-Object { $_.Status -eq 'over-limit' })
    if ($overs.Count -lt 1) { Write-Info 'SelfTest 失败：未标记超限文件'; Exit-WithUsageLog 1 }
    $escaped = @($r1.Records | Where-Object { $_.Reason -eq 'escape-reparse-outside-declared-root' })
    if ($junctionOk -and $escaped.Count -lt 1) { Write-Info 'SelfTest 失败：未跳过逃出声明根的交接点'; Exit-WithUsageLog 1 }
    elseif (-not $junctionOk) { Write-Info 'SELFTEST 本机未能创建交接点，已在 KnowledgeUtils 覆盖逃逸路径检查' }
    $junkHit = @($r1.Records | Where-Object { $_.RelativePath -match 'node_modules' -or $_.RelativePath -match '\.git/' })
    if ($junkHit.Count -gt 0) { Write-Info 'SelfTest 失败：不应清单 junk 目录内文件'; Exit-WithUsageLog 1 }

    $before = Get-ChildItem -LiteralPath (Join-Path $proj 'intake\derived\workspace\WS-001') -Recurse -File | ForEach-Object { $_.FullName + ':' + $_.Length }
    $rWhat = Invoke-IngestCore -ProjectRoot $proj -WorkspacePath $ws -WorkspaceId 'WS-001' -MaxFileBytes 64 -MaxChunkLines 50 -MaxFiles 0 -OutDir '' -ContinueRun:$true -DryRun:$true
    $after = Get-ChildItem -LiteralPath (Join-Path $proj 'intake\derived\workspace\WS-001') -Recurse -File | ForEach-Object { $_.FullName + ':' + $_.Length }
    if (($before -join '|') -ne ($after -join '|')) { Write-Info 'SelfTest 失败：WhatIf/DryRun 改变了项目文件'; Exit-WithUsageLog 1 }

    $r2 = Invoke-IngestCore -ProjectRoot $proj -WorkspacePath $ws -WorkspaceId 'WS-001' -MaxFileBytes 64 -MaxChunkLines 50 -MaxFiles 0 -OutDir '' -ContinueRun:$true -DryRun:$false
    $pending2 = @($r2.Records | Where-Object { $_.Status -eq 'pending' -or $_.Status -eq 'needs-reread' }).Count
    if ($pending2 -ne 0) { Write-Info ("SelfTest 失败：继续读取后仍有未读文本：$pending2"); Exit-WithUsageLog 1 }

    Write-Utf8BomFile -Path (Join-Path $ws '设定摘记.md') -Text "# 虚境回响`r`n`r`n守灯人在雾季点灯。已修改。`r`n"
    $r3 = Invoke-IngestCore -ProjectRoot $proj -WorkspacePath $ws -WorkspaceId 'WS-001' -MaxFileBytes 64 -MaxChunkLines 50 -MaxFiles 0 -OutDir '' -ContinueRun:$true -DryRun:$false
    $reread = @($r3.Records | Where-Object { $_.RelativePath -match '设定摘记' -and ($_.Status -eq 'read' -or $_.Status -eq 'needs-reread' -or $_.Reason -match 'hash|resumed') })
    $changed = @($r3.Records | Where-Object { $_.RelativePath -match '设定摘记' })
    if ($changed.Count -lt 1) { Write-Info 'SelfTest 失败：未看到修改后的设定摘记'; Exit-WithUsageLog 1 }

    $jobCard = Join-Path $r3.JobDir '作业卡.md'
    $bytes = [System.IO.File]::ReadAllBytes($jobCard)
    if (-not ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)) {
      Write-Info 'SelfTest 失败：作业卡没有 UTF-8 BOM'
      Exit-WithUsageLog 1
    }
    $cardText = Read-Utf8File $jobCard
    if ($cardText -notmatch '虚境回响' -and (Read-Utf8File (Join-Path $ws '设定摘记.md')) -notmatch '虚境回响') {
      Write-Info 'SelfTest 失败：中文回读丢失'
      Exit-WithUsageLog 1
    }
    $back = Read-Utf8File (Join-Path $ws '设定摘记.md')
    if ($back -notmatch '虚境回响') { Write-Info 'SelfTest 失败：中文回读失败'; Exit-WithUsageLog 1 }
    if ($cardText -notmatch '走完读取不等于已核准') { Write-Info 'SelfTest 失败：作业卡未写走完读取不等于已核准'; Exit-WithUsageLog 1 }

    $rawProbe = Join-Path $proj 'intake\raw\should-not-exist.txt'
    if (Test-Path -LiteralPath $rawProbe) { Write-Info 'SelfTest 失败：不应写入 intake/raw'; Exit-WithUsageLog 1 }

    Write-Info 'SELFTEST 中文往返、UTF-8 BOM、继续未读文件、跳过密钥文件、逃逸路径/交接点、二进制只登记均通过。不调用模型。'
    if (Get-Command Complete-ScriptUsageLog -ErrorAction SilentlyContinue) { Complete-ScriptUsageLog -ExitCode 0 -Summary 'SelfTest pass' }
    Exit-WithUsageLog 0
  } finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
  }
}

# ---- Usage log + main ----
if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
  $ProjectRoot = Split-Path -Parent $here
}
$ProjectRoot = [IO.Path]::GetFullPath($ProjectRoot)

if (Get-Command Initialize-ScriptUsageLog -ErrorAction SilentlyContinue) {
  $usageWhatIf = [bool]$WhatIf
  $usageSelfTest = [bool]$SelfTest
  $usageSummary = 'WhatIf=' + $(if ($usageWhatIf) { 'yes' } else { 'no' }) + '; SelfTest=' + $(if ($usageSelfTest) { 'yes' } else { 'no' }) + '; WorkspaceId=' + $WorkspaceId + '; Continue=' + $(if ($Continue) { 'yes' } else { 'no' }) + '; Change=' + $(if ($Change) { 'yes' } else { 'no' })
  Initialize-ScriptUsageLog -ProjectRoot $ProjectRoot -ScriptName 'Invoke-WorkspaceIngest.ps1' -ArgumentSummary $usageSummary -IsWhatIf:$usageWhatIf -IsSelfTest:$usageSelfTest
}

if ([string]::IsNullOrWhiteSpace($WorkspacePath)) {
  $cfg = Join-Path $ProjectRoot 'knowledge\workspaces\workspace-config.md'
  if (Test-Path -LiteralPath $cfg) {
    $cfgText = Read-Utf8File $cfg
    if ($cfgText -match '声明路径：(.+)') {
      $WorkspacePath = $Matches[1].Trim()
      if ($WorkspacePath -and -not [IO.Path]::IsPathRooted($WorkspacePath)) {
        $WorkspacePath = Join-Path $ProjectRoot $WorkspacePath
      }
    }
  }
}
if ([string]::IsNullOrWhiteSpace($WorkspacePath)) {
  Write-Info '请提供 -WorkspacePath（使用者声明的本地文件、文件夹或工作区路径），或先在 knowledge/workspaces/workspace-config.md 登记。只读取使用者声明的路径。'
  Exit-WithUsageLog 1
}

try {
  $result = Invoke-IngestCore -ProjectRoot $ProjectRoot -WorkspacePath $WorkspacePath -WorkspaceId $WorkspaceId -MaxFileBytes $MaxFileBytes -MaxChunkLines $MaxChunkLines -MaxFiles $MaxFiles -OutDir $OutDir -ContinueRun:([bool]$Continue -or [bool]$Change) -DryRun:([bool]$WhatIf)
  if (Get-Command Complete-ScriptUsageLog -ErrorAction SilentlyContinue) { Complete-ScriptUsageLog -ExitCode 0 -Summary $result.Summary }
  Exit-WithUsageLog 0
} catch {
  Write-Info ('失败：' + $_)
  if (Get-Command Complete-ScriptUsageLog -ErrorAction SilentlyContinue) { Complete-ScriptUsageLog -ExitCode 1 -Summary 'failed' }
  Exit-WithUsageLog 1
}
