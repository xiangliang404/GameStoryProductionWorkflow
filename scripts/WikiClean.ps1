#Requires -Version 5.1
# WikiClean.ps1
# 共用原文清理：取页时保留原始证据，另外生成可读文本，供阅读、节选与按记忆检索使用。
# 尽量清掉模板、表格、引用标记、注释、残留 HTML、File/Image/Category 噪音与 HTML 实体。
# 清不干净的块标「待人工处理 / NeedsHuman」，不留下半残标记冒充已清洁。
# 这不是完整 MediaWiki 渲染器。不调用模型。不得编造官方原文。写出 UTF-8 BOM。
# 也可单独运行：powershell -File .\scripts\WikiClean.ps1 -SelfTest

# 不要在本库文件顶部使用 param([switch]$SelfTest)。被点源时同名 param 会把调用方的 $SelfTest 重置为 $false。
$ErrorActionPreference = 'Continue'

function Get-WikiCleanUtf8Bom {
  return (New-Object System.Text.UTF8Encoding $true)
}

function Convert-WikiHtmlEntities {
  param([string]$Text)
  if ([string]::IsNullOrEmpty($Text)) { return '' }
  $t = $Text
  $named = @{
    'nbsp'=' '; 'amp'='&'; 'lt'='<'; 'gt'='>'; 'quot'='"'; 'apos'="'";
    'ndash'='-'; 'mdash'='-'; 'hellip'='...'; 'copy'='(c)'; 'reg'='(r)';
    'middot'='·'; 'bull'='*'; 'deg'='°'; 'times'='x'; 'divide'='/';
    'lsquo'="'"; 'rsquo'="'"; 'ldquo'='"'; 'rdquo'='"'; 'trade'='(tm)'
  }
  $evalNamed = [System.Text.RegularExpressions.MatchEvaluator]{
    param($m)
    $k = $m.Groups[1].Value
    if ($script:named.ContainsKey($k)) { return [string]$script:named[$k] }
    return $m.Value
  }
  $script:named = $named
  $t = [regex]::Replace($t, '&([A-Za-z][A-Za-z0-9]{1,31});', $evalNamed)
  $evalDec = [System.Text.RegularExpressions.MatchEvaluator]{
    param($m)
    try {
      $n = [int]$m.Groups[1].Value
      if ($n -ge 32 -and $n -le 0x10FFFF) { return [char]::ConvertFromUtf32($n) }
    } catch { }
    return $m.Value
  }
  $t = [regex]::Replace($t, '&#([0-9]{1,7});', $evalDec)
  $evalHex = [System.Text.RegularExpressions.MatchEvaluator]{
    param($m)
    try {
      $n = [Convert]::ToInt32($m.Groups[1].Value, 16)
      if ($n -ge 32 -and $n -le 0x10FFFF) { return [char]::ConvertFromUtf32($n) }
    } catch { }
    return $m.Value
  }
  $t = [regex]::Replace($t, '&#x([0-9A-Fa-f]{1,6});', $evalHex)
  return $t
}

function Get-WikiCleanHumanMarker {
  param([string]$Kind)
  if ([string]::IsNullOrWhiteSpace($Kind)) { $Kind = '标记' }
  return ('【待人工处理：' + $Kind + '未能可靠清理】')
}

function Remove-WikiBalancedBlocks {
  param(
    [string]$Text,
    [string]$Open,
    [string]$Close,
    [string]$Kind,
    [scriptblock]$Extractor
  )
  $result = New-Object System.Text.StringBuilder
  $needsHuman = $false
  $reasons = New-Object System.Collections.Generic.List[string]
  if ([string]::IsNullOrEmpty($Text) -or [string]::IsNullOrEmpty($Open) -or [string]::IsNullOrEmpty($Close)) {
    return @{ Text = [string]$Text; NeedsHuman = $false; Reasons = @() }
  }
  $i = 0
  $len = $Text.Length
  $oLen = $Open.Length
  $cLen = $Close.Length
  while ($i -lt $len) {
    $idx = $Text.IndexOf($Open, $i)
    if ($idx -lt 0) {
      [void]$result.Append($Text.Substring($i))
      break
    }
    [void]$result.Append($Text.Substring($i, $idx - $i))
    $depth = 1
    $pos = $idx + $oLen
    $end = -1
    while ($pos -lt $len) {
      $nextOpen = $Text.IndexOf($Open, $pos)
      $nextClose = $Text.IndexOf($Close, $pos)
      if ($nextClose -lt 0) { break }
      if ($nextOpen -ge 0 -and $nextOpen -lt $nextClose) {
        $depth++
        $pos = $nextOpen + $oLen
      } else {
        $depth--
        if ($depth -eq 0) { $end = $nextClose; break }
        $pos = $nextClose + $cLen
      }
    }
    if ($end -lt 0) {
      $needsHuman = $true
      if (-not $reasons.Contains($Kind + '未闭合')) { $reasons.Add($Kind + '未闭合') }
      [void]$result.Append((Get-WikiCleanHumanMarker ($Kind + '未闭合')))
      $i = $len
      break
    }
    $inner = $Text.Substring($idx + $oLen, $end - ($idx + $oLen))
    $repl = $null
    $blockHuman = $false
    if ($Extractor) {
      try {
        $ex = & $Extractor $inner
        if ($ex -is [hashtable]) {
          $repl = [string]$ex.Text
          $blockHuman = [bool]$ex.NeedsHuman
        } else {
          $repl = [string]$ex
        }
      } catch {
        $blockHuman = $true
      }
    }
    if ($blockHuman -or $null -eq $repl) {
      $needsHuman = $true
      if (-not $reasons.Contains($Kind)) { $reasons.Add($Kind) }
      if ([string]::IsNullOrWhiteSpace($repl)) {
        $repl = Get-WikiCleanHumanMarker $Kind
      }
    }
    [void]$result.Append($repl)
    $i = $end + $cLen
  }
  return @{ Text = $result.ToString(); NeedsHuman = $needsHuman; Reasons = @($reasons.ToArray()) }
}

function Get-WikiTemplatePlainText {
  param([string]$Inner)
  if ([string]::IsNullOrWhiteSpace($Inner)) { return @{ Text = ''; NeedsHuman = $false } }
  # 管道分段；丢弃模板名与 key=value 参数，保留不像参数的文本碎片。
  $parts = @()
  $buf = New-Object System.Text.StringBuilder
  $depthSq = 0
  $depthTpl = 0
  for ($i = 0; $i -lt $Inner.Length; $i++) {
    $ch = $Inner[$i]
    $two = ''
    if ($i + 1 -lt $Inner.Length) { $two = $Inner.Substring($i, 2) }
    if ($two -eq '{{') { $depthTpl++; [void]$buf.Append($two); $i++; continue }
    if ($two -eq '}}') { if ($depthTpl -gt 0) { $depthTpl-- }; [void]$buf.Append($two); $i++; continue }
    if ($two -eq '[[') { $depthSq++; [void]$buf.Append($two); $i++; continue }
    if ($two -eq ']]') { if ($depthSq -gt 0) { $depthSq-- }; [void]$buf.Append($two); $i++; continue }
    if ($ch -eq '|' -and $depthSq -eq 0 -and $depthTpl -eq 0) {
      $parts += ,$buf.ToString()
      [void]$buf.Clear()
      continue
    }
    [void]$buf.Append($ch)
  }
  $parts += ,$buf.ToString()
  if ($parts.Count -eq 0) { return @{ Text = ''; NeedsHuman = $false } }
  $kept = New-Object System.Collections.Generic.List[string]
  $sawNested = $false
  $start = 1
  if ($parts.Count -eq 1) { $start = 0 }
  for ($p = $start; $p -lt $parts.Count; $p++) {
    $s = $parts[$p].Trim()
    if ([string]::IsNullOrWhiteSpace($s)) { continue }
    if ($s -match '[\{\}]{2}' -or $s.Contains('{|')) { $sawNested = $true; continue }
    if ($s -match '^[A-Za-z_][\w\s]*=' -or $s -match '^[\u4e00-\u9fff]{1,12}\s*=') { continue }
    $kept.Add($s)
  }
  $text = ($kept -join ' ').Trim()
  $needs = $false
  if ($sawNested -and [string]::IsNullOrWhiteSpace($text)) { $needs = $true }
  if ($Inner.Contains('{{') -or $Inner.Contains('{|')) {
    if ([string]::IsNullOrWhiteSpace($text)) { $needs = $true }
  }
  if ($needs -and [string]::IsNullOrWhiteSpace($text)) {
    $text = Get-WikiCleanHumanMarker '模板'
  }
  return @{ Text = $text; NeedsHuman = $needs }
}

function Get-WikiTablePlainText {
  param([string]$Inner)
  if ([string]::IsNullOrWhiteSpace($Inner)) { return @{ Text = ''; NeedsHuman = $false } }
  $needs = $false
  if ($Inner -match '\{\{' -or $Inner -match '\{\|') { $needs = $true }
  $lines = $Inner -split '[\r\n]+'
  $cells = New-Object System.Collections.Generic.List[string]
  foreach ($ln in $lines) {
    $s = $ln.Trim()
    if ([string]::IsNullOrWhiteSpace($s)) { continue }
    if ($s -match '^\{\|' -or $s -eq '|}' -or $s -match '^\|-' -or $s -match '^!\s*class' -or $s -match '^\|\+') { continue }
    $s = [regex]::Replace($s, '^(?:[|!]+\s*)', '')
    $s = $s -replace '\|\|', "`n" -replace '!!', "`n"
    foreach ($cell in ($s -split "`n")) {
      $c = $cell.Trim()
      if ($c -match '^[A-Za-z-]+=') {
        $cut = $c.IndexOf('|')
        if ($cut -ge 0) { $c = $c.Substring($cut + 1).Trim() } else { continue }
      }
      if (-not [string]::IsNullOrWhiteSpace($c)) { $cells.Add($c) }
    }
  }
  $text = ($cells -join ' ').Trim()
  if ($needs -and [string]::IsNullOrWhiteSpace($text)) { $text = Get-WikiCleanHumanMarker '表格' }
  elseif ($needs) { $text = $text + ' ' + (Get-WikiCleanHumanMarker '表格内仍有复杂标记') }
  return @{ Text = $text; NeedsHuman = $needs }
}

function Convert-WikiReadable {
  param([string]$Text)
  $needsHuman = $false
  $reasons = New-Object System.Collections.Generic.List[string]
  if ([string]::IsNullOrEmpty($Text)) {
    return @{ Text = ''; NeedsHuman = $false; Reasons = @(); Residual = '' }
  }
  $t = $Text.Replace("`r`n", "`n").Replace("`r", "`n")

  $t = [regex]::Replace($t, '(?s)<!--.*?-->', '')
  $t = [regex]::Replace($t, '(?is)<ref\b[^>]*/\s*>', '')
  $t = [regex]::Replace($t, '(?is)<ref\b[^>]*>.*?</ref>', '')
  $t = [regex]::Replace($t, '(?is)</?references\b[^>]*>', '')
  $t = [regex]::Replace($t, '(?is)<nowiki\b[^>]*>.*?</nowiki>', '')
  $t = [regex]::Replace($t, '(?is)<pre\b[^>]*>.*?</pre>', { param($m) return ("`n" + (Get-WikiCleanHumanMarker 'pre/代码块') + "`n") })

  $t = [regex]::Replace($t, '(?i)\[\[(?:File|Image|文件|图像|图片)\s*:[^\]]*\]\]', '')
  $t = [regex]::Replace($t, '(?i)\[\[(?:Category|分类)\s*:[^\]]*\]\]', '')
  $t = [regex]::Replace($t, '(?i)^\s*(?:File|Image|文件|图像|图片)\s*:.+$', '', 'Multiline')

  $tpl = Remove-WikiBalancedBlocks -Text $t -Open '{{' -Close '}}' -Kind '模板' -Extractor ${function:Get-WikiTemplatePlainText}
  $t = [string]$tpl.Text
  if ($tpl.NeedsHuman) { $needsHuman = $true; foreach ($r in @($tpl.Reasons)) { if (-not $reasons.Contains($r)) { $reasons.Add($r) } } }

  $tbl = Remove-WikiBalancedBlocks -Text $t -Open '{|' -Close '|}' -Kind '表格' -Extractor ${function:Get-WikiTablePlainText}
  $t = [string]$tbl.Text
  if ($tbl.NeedsHuman) { $needsHuman = $true; foreach ($r in @($tbl.Reasons)) { if (-not $reasons.Contains($r)) { $reasons.Add($r) } } }

  $t = [regex]::Replace($t, '\[\[([^\]|]+)\|([^\]]+)\]\]', '$2')
  $t = [regex]::Replace($t, '\[\[([^\]]+)\]\]', '$1')
  $t = [regex]::Replace($t, '\[https?://[^\s\]]+\s+([^\]]+)\]', '$1')
  $t = [regex]::Replace($t, '\[https?://[^\s\]]+\]', '')

  $t = $t.Replace(", '').Replace(", '').Replace("''", '')
  $t = [regex]::Replace($t, '(?i)__(?:TOC|NOTOC|FORCETOC|NOEDITSECTION|NEWSECTIONLINK|NONEWSECTIONLINK|NOGALLERY|HIDDENCAT|INDEX|NOINDEX|STATICREDIRECT)__', '')
  $t = [regex]::Replace($t, '<[^>]+>', '')
  $t = Convert-WikiHtmlEntities $t

  # 半残标记不得假装已清洁：改写成待人工处理，而不是留下 {{、{|、<ref 等。
  $residualMap = @(
    @{ Re='\{\{'; Kind='模板' },
    @{ Re='\}\}'; Kind='模板' },
    @{ Re='\{\|'; Kind='表格' },
    @{ Re='\|\}'; Kind='表格' },
    @{ Re='(?i)<ref'; Kind='引用标记' },
    @{ Re='(?i)</ref>'; Kind='引用标记' },
    @{ Re='\[\['; Kind='链接' },
    @{ Re='\]\]'; Kind='链接' },
    @{ Re='(?i)<(?:div|span|table|tr|td|th|gallery|includeonly|noinclude|onlyinclude)'; Kind='HTML' }
  )
  foreach ($rm in $residualMap) {
    if ([regex]::IsMatch($t, $rm.Re)) {
      $needsHuman = $true
      $k = [string]$rm.Kind
      if (-not $reasons.Contains($k)) { $reasons.Add($k) }
      $t = [regex]::Replace($t, $rm.Re + '[^
]{0,200}', (Get-WikiCleanHumanMarker $k))
    }
  }

  $t = [regex]::Replace($t, '[ 	]+
', "`n")
  $t = [regex]::Replace($t, '
{3,}', "`n`n")
  $t = $t.Trim()
  $residual = ''
  if ($t -match '\{\{|\}\}|\{\||\|\}|</?ref|\[\[|\]\]') { $residual = 'markup' }
  return @{
    Text = $t
    NeedsHuman = $needsHuman
    Reasons = @($reasons.ToArray())
    Residual = $residual
  }
}

function Get-WikiCleanDerivedPath {
  param(
    [string]$OutFile = '',
    [string]$ProjectRoot = ''
  )
  $base = 'page'
  if ($OutFile) { $base = [IO.Path]::GetFileNameWithoutExtension($OutFile) }
  if ([string]::IsNullOrWhiteSpace($base)) { $base = 'page' }
  if (-not [string]::IsNullOrWhiteSpace($ProjectRoot)) {
    return (Join-Path $ProjectRoot ('intake\derived	ext' + $base + '.clean.txt'))
  }
  if ($OutFile) {
    $dir = Split-Path -Parent $OutFile
    if ([string]::IsNullOrWhiteSpace($dir)) { $dir = (Get-Location).Path }
    return (Join-Path $dir ($base + '.clean.txt'))
  }
  return ''
}

function Write-WikiCleanDerived {
  param(
    [string]$RawText,
    [string]$OutFile,
    [switch]$WhatIf
  )
  $r = Convert-WikiReadable -Text $RawText
  $header = @(
    '# 可读文本（由 WikiClean 从原始证据生成）',
    '',
    '- 这不是完整 MediaWiki 渲染器。',
    '- 不得把本文件当成已校对完整，也不得当成可引用进成片的原文证明。',
    '- 不得编造官方原文。'
  )
  if ($r.NeedsHuman) {
    $why = '未标明'
    if ($r.Reasons -and $r.Reasons.Count -gt 0) { $why = ($r.Reasons -join '、') }
    $header += ('- 状态：待人工处理 / NeedsHuman（' + $why + '）')
  } else {
    $header += '- 状态：已做可读清理（仍须人工抽查）'
  }
  $header += ''
  $body = (($header -join "`r`n") + "`r`n" + [string]$r.Text)
  if ($WhatIf) {
    Write-Host ('WHATIF would write clean text: ' + $OutFile + ' chars=' + $r.Text.Length + ' needsHuman=' + $r.NeedsHuman)
    return $r
  }
  $dir = Split-Path -Parent $OutFile
  if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  [System.IO.File]::WriteAllText($OutFile, $body, (Get-WikiCleanUtf8Bom))
  Write-Host ('WROTE-CLEAN ' + $OutFile + ' chars=' + $r.Text.Length + ' needsHuman=' + $r.NeedsHuman)
  return $r
}

function Invoke-WikiCleanSelfTest {
  $fail = @()
  $dirty = @"
== 门廊 ==
<!-- 隐藏注释不应出现 -->
{{剧情框|角色=守铃|门廊风铃在第三声停下，守铃才准许通行。}}
{| class="wikitable"
|-
| 名称 || 青庭守铃
|-
| 地点 || [[回声湾|湾口]]
|}
正文里还有&nbsp;残响工坊的钟声，以及&amp;符号。
<ref>虚构注释，不应当作正文</ref>
[[File:fake.png|thumb|示意图]]
[[Category:虚构分类]]
普通链接[[青庭守铃]]还在。
{{未闭合模板
"@
  $rawCopy = $dirty
  $r = Convert-WikiReadable -Text $dirty
  if ($rawCopy -ne $dirty) { $fail += '清理过程改写了入参外部的原始字符串约定（调用方应自行保留 raw）' }
  if ($dirty -notmatch '\{\{剧情框') { $fail += '测试用脏稿本身丢失模板，用例无效' }
  if ($r.Text -match '\{\{' -or $r.Text -match '\{\|' -or $r.Text -match '<ref' -or $r.Text -match '\[\[File:' ) {
    $fail += ('清洁结果仍留下半残标记：' + $r.Text)
  }
  if ($r.Text -notmatch '门廊风铃在第三声停下') { $fail += '未能从模板中取出可读对白' }
  if ($r.Text -notmatch '青庭守铃') { $fail += '未能从表格取出单元格文本' }
  if ($r.Text -notmatch '湾口') { $fail += '未能把管道链接收成可见标签' }
  if ($r.Text -notmatch '残响工坊的钟声') { $fail += '正文丢失' }
  if ($r.Text -match '&nbsp;' -or $r.Text -match '&amp;') { $fail += 'HTML 实体未解码' }
  if ($r.Text -notmatch '残响工坊的钟声，以及&符号' -and $r.Text -notmatch '以及&符号') {
    if ($r.Text -notmatch '以及&') { $fail += ('实体解码后未见预期文本：' + $r.Text) }
  }
  if ($r.Text -match '虚构注释，不应当作正文') { $fail += '引用标记正文不应进入可读文本' }
  if ($r.Text -match '隐藏注释不应出现') { $fail += '注释未被移除' }
  if ($r.Text -notmatch '待人工处理') { $fail += '未闭合模板应标待人工处理，而不是留下半残标记' }
  if (-not $r.NeedsHuman) { $fail += '未闭合模板未设置 NeedsHuman' }

  $tmp = Join-Path $env:TEMP ('gspw-wikiclean-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp -Force | Out-Null
  try {
    $rawPath = Join-Path $tmp 'xuanying-dirty.txt'
    $enc = Get-WikiCleanUtf8Bom
    [System.IO.File]::WriteAllText($rawPath, $dirty, $enc)
    $cleanPath = Get-WikiCleanDerivedPath -OutFile $rawPath
    $null = Write-WikiCleanDerived -RawText $dirty -OutFile $cleanPath
    $rawReread = [System.IO.File]::ReadAllText($rawPath, $enc)
    if ($rawReread -ne $dirty) { $fail += '写出清洁稿时改写了原始证据文件' }
    if (-not (Test-Path -LiteralPath $cleanPath)) { $fail += '未写出清洁派生文件' }
    $cleanReread = [System.IO.File]::ReadAllText($cleanPath, $enc)
    if ($cleanReread -match '\{\{剧情框') { $fail += '派生清洁稿仍含原始模板标记' }
    if ($cleanReread -notmatch '待人工处理') { $fail += '派生清洁稿未标明待人工处理' }
  } finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
  }

  if ($fail.Count -gt 0) {
    Write-Host 'WikiClean SELFTEST FAIL:'
    foreach ($f in $fail) { Write-Host (' - ' + $f) }
    return $false
  }
  Write-Host 'WikiClean SELFTEST PASS（保留原始证据；清洁稿清掉模板/表格/引用/实体；清不干净标待人工处理；这不是完整 MediaWiki 渲染器）'
  return $true
}

$gspwWikiCleanDotSourced = ($MyInvocation.InvocationName -eq '.') -or ($MyInvocation.Line -match '^\s*\.\s+')
if (-not $gspwWikiCleanDotSourced) {
  $wantSelfTest = $false
  foreach ($a in $args) { if ([string]$a -eq '-SelfTest') { $wantSelfTest = $true } }
  if ($wantSelfTest) {
    $encLib = Join-Path $PSScriptRoot 'EncodingUtils.ps1'
    if (Test-Path -LiteralPath $encLib) {
      . $encLib
      if (Get-Command Set-Utf8ConsoleOutput -ErrorAction SilentlyContinue) { Set-Utf8ConsoleOutput }
    }
    if (Invoke-WikiCleanSelfTest) { exit 0 } else { exit 1 }
  }
}
