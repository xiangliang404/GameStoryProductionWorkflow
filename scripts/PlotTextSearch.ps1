#Requires -Version 5.1
# PlotTextSearch.ps1
# 按记忆检索的共用函数：本地入库全文、术语别名扩展、编辑距离/字 n-gram 打分、停下请人确认。
# 脚本只做确定性收集、清理、关键词/别名扩展、模糊匹配与打分，不调用模型，不得假装理解剧情。
# 不得编造官方原文。不得把模糊联想升级成官方设定。未核准草稿只能标「草稿候选」。
# 本文件只提供函数，供 Search-PlotText.ps1 / Build-PlotTextIndex.ps1 / Set-SearchPick.ps1 点源。

if (-not $script:GspwPlotSearchLibLoaded) {
  $script:GspwPlotSearchLibLoaded = $true
}

function Get-PlotSearchUtf8Bom {
  return (New-Object System.Text.UTF8Encoding $true)
}

function Write-PlotSearchUtf8 {
  param([string]$Path, [string]$Text)
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  [System.IO.File]::WriteAllText($Path, $Text, (Get-PlotSearchUtf8Bom))
}

function Protect-PlotSearchSecretText {
  param([string]$Text)
  if ([string]::IsNullOrEmpty($Text)) { return '' }
  $t = [regex]::Replace($Text, '(?i)(SESSDATA|api[_-]?key|secret|credential|cookie)\s*[=:]\s*\S+', '$1=***')
  $t = [regex]::Replace($t, '(?i)\bBearer\s+\S+', 'Bearer ***')
  return $t
}

function Get-PlotSearchMemoryDir {
  param([string]$ProjectRoot)
  return (Join-Path $ProjectRoot 'intake\derived\memory-search')
}

function Ensure-GspwTextScoreType {
  if ('GspwTextScore' -as [type]) { return }
  Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
public static class GspwTextScore {
  public static int Levenshtein(string a, string b) {
    if (a == null) a = "";
    if (b == null) b = "";
    int n = a.Length, m = b.Length;
    if (n == 0) return m;
    if (m == 0) return n;
    int[] prev = new int[m + 1];
    int[] cur = new int[m + 1];
    for (int j = 0; j <= m; j++) prev[j] = j;
    for (int i = 1; i <= n; i++) {
      cur[0] = i;
      char ca = a[i - 1];
      for (int j = 1; j <= m; j++) {
        int cost = (ca == b[j - 1]) ? 0 : 1;
        int ins = cur[j - 1] + 1;
        int del = prev[j] + 1;
        int sub = prev[j - 1] + cost;
        int v = ins;
        if (del < v) v = del;
        if (sub < v) v = sub;
        cur[j] = v;
      }
      int[] tmp = prev; prev = cur; cur = tmp;
    }
    return prev[m];
  }
  public static double Similarity(string a, string b) {
    if (a == null) a = "";
    if (b == null) b = "";
    if (a.Length == 0 && b.Length == 0) return 1.0;
    int d = Levenshtein(a, b);
    int max = a.Length > b.Length ? a.Length : b.Length;
    if (max == 0) return 1.0;
    return 1.0 - ((double)d / (double)max);
  }
  public static double NgramJaccard(string a, string b, int n) {
    if (a == null) a = "";
    if (b == null) b = "";
    if (n < 1) n = 2;
    HashSet<string> ga = Grams(a, n);
    HashSet<string> gb = Grams(b, n);
    if (ga.Count == 0 && gb.Count == 0) return 1.0;
    if (ga.Count == 0 || gb.Count == 0) return 0.0;
    int inter = 0;
    foreach (string g in ga) { if (gb.Contains(g)) inter++; }
    int union = ga.Count + gb.Count - inter;
    if (union == 0) return 0.0;
    return (double)inter / (double)union;
  }
  static HashSet<string> Grams(string s, int n) {
    var set = new HashSet<string>();
    if (string.IsNullOrEmpty(s) || s.Length < n) {
      if (!string.IsNullOrEmpty(s)) set.Add(s);
      return set;
    }
    for (int i = 0; i <= s.Length - n; i++) set.Add(s.Substring(i, n));
    return set;
  }
  public static int CountOccurrences(string hay, string needle) {
    if (string.IsNullOrEmpty(hay) || string.IsNullOrEmpty(needle)) return 0;
    int count = 0, idx = 0;
    while (true) {
      idx = hay.IndexOf(needle, idx, StringComparison.Ordinal);
      if (idx < 0) break;
      count++;
      idx += needle.Length;
      if (idx >= hay.Length) break;
    }
    return count;
  }
  public static double BestWindowSimilarity(string hay, string needle) {
    if (string.IsNullOrEmpty(needle)) return 0.0;
    if (string.IsNullOrEmpty(hay)) return 0.0;
    if (hay.IndexOf(needle, StringComparison.Ordinal) >= 0) return 1.0;
    int nlen = needle.Length;
    int minW = nlen;
    int maxW = nlen + Math.Max(2, nlen / 5);
    if (maxW > hay.Length) maxW = hay.Length;
    if (minW > hay.Length) {
      return Math.Max(Similarity(hay, needle), NgramJaccard(hay, needle, 2));
    }
    double best = 0.0;
    int step = 1;
    if (hay.Length > 4000) step = Math.Max(1, nlen / 4);
    for (int w = minW; w <= maxW; w++) {
      for (int i = 0; i <= hay.Length - w; i += step) {
        string win = hay.Substring(i, w);
        double s = Similarity(win, needle);
        if (s > best) best = s;
        if (best >= 0.999) return best;
      }
    }
    double ng = NgramJaccard(hay, needle, (nlen >= 8 ? 3 : 2));
    if (ng > best) best = ng;
    return best;
  }
  public static string LocatorExcerpt(string hay, string needle, int radius) {
    if (string.IsNullOrEmpty(hay)) return "";
    if (radius < 16) radius = 16;
    int idx = -1;
    if (!string.IsNullOrEmpty(needle)) idx = hay.IndexOf(needle, StringComparison.Ordinal);
    if (idx < 0 && !string.IsNullOrEmpty(needle) && needle.Length >= 4) {
      int take = Math.Min(8, needle.Length);
      idx = hay.IndexOf(needle.Substring(0, take), StringComparison.Ordinal);
    }
    if (idx < 0) {
      string t = hay.Trim();
      if (t.Length <= radius * 2) return t;
      return t.Substring(0, radius * 2) + "…";
    }
    int start = idx - radius;
    if (start < 0) start = 0;
    int len = needle.Length + radius * 2;
    if (start + len > hay.Length) len = hay.Length - start;
    string slice = hay.Substring(start, len).Replace("\r", " ").Replace("\n", " ");
    slice = System.Text.RegularExpressions.Regex.Replace(slice, "\\s+", " ").Trim();
    if (start > 0) slice = "…" + slice;
    if (start + len < hay.Length) slice = slice + "…";
    return slice;
  }
}
'@
}

function Get-PlotSearchScoreThresholds {
  return @{
    TitleExact = 100
    FilenameExact = 96
    FilenamePartial = 78
    TitlePartial = 48
    HeadingMatch = 42
    BodyExactPerHit = 8
    BodyExactCap = 40
    BodySimWeight = 50
    AliasApproved = 36
    AliasDraft = 24
    PreferMin = 70
    Gap = 15
    Mid = 40
    Floor = 30
  }
}

function Get-PlotSearchCorpusDirs {
  param([string]$ProjectRoot)
  return @(
    @{ Rel = 'intake\raw\pages'; Kind = 'raw-page' },
    @{ Rel = 'intake\raw\paste'; Kind = 'raw-paste' },
    @{ Rel = 'intake\raw\text'; Kind = 'raw-text' },
    @{ Rel = 'intake\derived\text'; Kind = 'derived-text' },
    @{ Rel = 'intake\derived\chapter-plot'; Kind = 'chapter-plot' },
    @{ Rel = 'intake\derived\source-index'; Kind = 'source-index' },
    @{ Rel = 'intake\derived\excerpts'; Kind = 'screenshot-excerpt' },
    @{ Rel = 'intake\derived\onscreen-text'; Kind = 'video-onscreen' }
  )
}

function Test-PlotSearchSkipFile {
  param([string]$Path)
  $name = [IO.Path]::GetFileName($Path)
  if (Get-Command Test-SecretFileName -ErrorAction SilentlyContinue) {
    if (Test-SecretFileName $name) { return $true }
    if (Test-BinaryFileName $name) { return $true }
  } else {
    if ($name -match '(?i)(SESSDATA|api[_-]?key|\.env|credentials?|cookies?|\.pem|\.pfx|\.key)$') { return $true }
    if ($name -match '(?i)\.(png|jpg|jpeg|gif|webp|mp4|mkv|zip|7z|exe|dll|pdf)$') { return $true }
  }
  $ext = [IO.Path]::GetExtension($name)
  if ($ext -and $ext -notmatch '(?i)\.(txt|md|wiki|json)$') { return $true }
  if ($name -match '(?i)^(index|progress|inventory)\.json$') { return $true }
  return $false
}

function Get-PlotSearchFileKind {
  param([string]$FullPath, [string]$ProjectRoot, [string]$DeclaredKind)
  $rel = $FullPath
  try {
    $root = [IO.Path]::GetFullPath($ProjectRoot).TrimEnd('\','/') + '\'
    $fp = [IO.Path]::GetFullPath($FullPath)
    if ($fp.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) { $rel = $fp.Substring($root.Length) }
  } catch { }
  $n = [IO.Path]::GetFileName($FullPath)
  if ($n -match '(?i)\.clean\.txt$' -or $rel -match '(?i)\\derived\\text\\') { return 'derived-clean' }
  if ($DeclaredKind) { return $DeclaredKind }
  return 'local-text'
}

function Get-PlotSearchTitleGuess {
  param([string]$Path, [string]$Text)
  $name = [IO.Path]::GetFileNameWithoutExtension($Path)
  $name = $name -replace '\.clean$',''
  $heading = ''
  if ($Text) {
    foreach ($ln in ($Text -split '[\r\n]+')) {
      $s = $ln.Trim()
      if ($s -match '^(={2,})\s*(.+?)\s*\1$') { $heading = $Matches[2].Trim(); break }
      elseif ($s -match '^#{1,6}\s+(.+)$') { $heading = $Matches[1].Trim(); break }
    }
  }
  return @{ Title = $name; FirstHeading = $heading }
}

function Get-PlotSearchHeadings {
  param([string]$Text)
  $hs = @()
  if (-not $Text) { return $hs }
  foreach ($ln in ($Text -split '[\r\n]+')) {
    $s = $ln.Trim()
    if ($s -match '^(={2,})\s*(.+?)\s*\1$') { $hs += ,$Matches[2].Trim() }
    elseif ($s -match '^#{1,6}\s+(.+)$') { $hs += ,$Matches[1].Trim() }
  }
  return $hs
}

function Read-PlotSearchFileText {
  param([string]$Path)
  if (-not (Test-Path -LiteralPath $Path)) { return '' }
  try {
    $bytes = [IO.File]::ReadAllBytes($Path)
    if (Get-Command Convert-BytesToTextWithStatus -ErrorAction SilentlyContinue) {
      $dec = Convert-BytesToTextWithStatus $bytes
      return [string]$dec.Text
    }
    $enc = New-Object System.Text.UTF8Encoding $false, $false
    return $enc.GetString($bytes)
  } catch { return '' }
}

function Get-PlotSearchBodyText {
  param([string]$Text)
  if ([string]::IsNullOrEmpty($Text)) { return '' }
  # 去掉本仓库清洁稿文件头，避免检索命中说明文字。
  $nl = [string][char]10
  $t = $Text.Replace([string][char]13, $nl)
  if ($t.StartsWith('# 可读文本（由 WikiClean')) {
    $idx = $t.IndexOf($nl + $nl)
    if ($idx -ge 0) {
      $rest = $t.Substring($idx).Trim()
      if ($rest) { return $rest }
    }
  }
  return $t
}

function Collect-PlotSearchCorpus {
  param([string]$ProjectRoot)
  $items = @()
  if (-not $ProjectRoot -or -not (Test-Path -LiteralPath $ProjectRoot)) { return $items }
  $seen = @{}
  $cleanLib = Join-Path $PSScriptRoot 'WikiClean.ps1'
  if ((Test-Path -LiteralPath $cleanLib) -and -not (Get-Command Convert-WikiReadable -ErrorAction SilentlyContinue)) { . $cleanLib }
  $ku = Join-Path $PSScriptRoot 'KnowledgeUtils.ps1'
  if ((Test-Path -LiteralPath $ku) -and -not (Get-Command Test-SecretFileName -ErrorAction SilentlyContinue)) { . $ku }

  foreach ($d in (Get-PlotSearchCorpusDirs $ProjectRoot)) {
    $dir = Join-Path $ProjectRoot $d.Rel
    if (-not (Test-Path -LiteralPath $dir)) { continue }
    $files = @(Get-ChildItem -LiteralPath $dir -Recurse -File -ErrorAction SilentlyContinue)
    foreach ($f in $files) {
      $fp = $f.FullName
      if (Test-PlotSearchSkipFile $fp) { continue }
      if (Get-Command Test-JunkDirectoryName -ErrorAction SilentlyContinue) {
        $skipJunk = $false
        $p = $f.Directory
        while ($p) {
          if (Test-JunkDirectoryName $p.Name) { $skipJunk = $true; break }
          if ([string]::Equals($p.FullName.TrimEnd('\','/'), ([IO.Path]::GetFullPath($ProjectRoot).TrimEnd('\','/')), [StringComparison]::OrdinalIgnoreCase)) { break }
          $p = $p.Parent
        }
        if ($skipJunk) { continue }
      }
      $key = $fp.ToLowerInvariant()
      if ($seen.ContainsKey($key)) { continue }
      $seen[$key] = $true
      $raw = Read-PlotSearchFileText $fp
      $kind = Get-PlotSearchFileKind $fp $ProjectRoot $d.Kind
      $body = Get-PlotSearchBodyText $raw
      $usedClean = $false
      if ($kind -ne 'derived-clean' -and (Get-Command Convert-WikiReadable -ErrorAction SilentlyContinue)) {
        if ($body -match '\{\{|\{\||\[\[|</?ref\b|&[a-z]+;') {
          $cr = Convert-WikiReadable -Text $body
          $body = [string]$cr.Text
          $usedClean = $true
        }
      }
      $guess = Get-PlotSearchTitleGuess $fp $body
      $rel = $fp
      try {
        $root = [IO.Path]::GetFullPath($ProjectRoot).TrimEnd('\','/') + '\'
        $full = [IO.Path]::GetFullPath($fp)
        if ($full.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) { $rel = $full.Substring($root.Length) }
      } catch { }
      $items += ,@{
        Path = $fp
        RelPath = $rel
        Kind = $kind
        Title = [string]$guess.Title
        FirstHeading = [string]$guess.FirstHeading
        Headings = @(Get-PlotSearchHeadings $body)
        Text = $body
        UsedCleaner = $usedClean
        Length = $body.Length
      }
    }
  }
  return $items
}

function Load-PlotSearchGlossaryAliases {
  param([string]$ProjectRoot)
  $terms = @()
  $idx = Join-Path $ProjectRoot 'knowledge\glossary\index.json'
  $entryDir = Join-Path $ProjectRoot 'knowledge\glossary\entries'
  $enc = Get-PlotSearchUtf8Bom
  if (Test-Path -LiteralPath $idx) {
    try {
      $json = [IO.File]::ReadAllText($idx, $enc)
      $obj = $json | ConvertFrom-Json
      foreach ($e in @($obj.entries)) {
        $status = [string]$e.status
        $isDraft = $false
        if ($status -match '(?i)draft|草稿') { $isDraft = $true }
        elseif ($status -match '(?i)approved|已核准') { $isDraft = $false }
        else { $isDraft = $true }
        $aliases = @()
        $rawA = [string]$e.aliases
        if ($rawA) {
          foreach ($part in ($rawA -split '[;；,，/|]+')) {
            $t = $part.Trim()
            if ($t) { $aliases += $t }
          }
        }
        $terms += ,@{
          TermId = [string]$e.term_id
          Canonical = [string]$e.canonical
          Aliases = $aliases
          Status = $status
          IsDraft = $isDraft
          Path = [string]$e.path
        }
      }
    } catch { }
  }
  if ($terms.Count -eq 0 -and (Test-Path -LiteralPath $entryDir)) {
    $files = @(Get-ChildItem -LiteralPath $entryDir -File -Filter '*.md' -ErrorAction SilentlyContinue)
    foreach ($f in $files) {
      $txt = Read-PlotSearchFileText $f.FullName
      $tid = ''; $can = ''; $aliasRaw = ''; $status = ''
      foreach ($ln in ($txt -split '[\r\n]+')) {
        if ($ln -match '\|\s*词条编号\s*\|\s*([^|]+)\|') { $tid = $Matches[1].Trim() }
        elseif ($ln -match '\|\s*规范名称\s*\|\s*([^|]+)\|') { $can = $Matches[1].Trim() }
        elseif ($ln -match '\|\s*别名或译名\s*\|\s*([^|]+)\|') { $aliasRaw = $Matches[1].Trim() }
        elseif ($ln -match '\|\s*状态\s*\|\s*([^|]+)\|') { $status = $Matches[1].Trim() }
      }
      $isDraft = $true
      if ($status -match '已核准') { $isDraft = $false }
      if ($status -match '草稿') { $isDraft = $true }
      $aliases = @()
      foreach ($part in ($aliasRaw -split '[;；,，/|]+')) { $t = $part.Trim(); if ($t) { $aliases += $t } }
      if ($can) {
        $terms += ,@{ TermId=$tid; Canonical=$can; Aliases=$aliases; Status=$status; IsDraft=$isDraft; Path=$f.FullName }
      }
    }
  }
  return $terms
}

function Expand-PlotSearchQuery {
  param(
    [string]$Query,
    [System.Array]$Terms
  )
  $q = if ($Query) { $Query.Trim() } else { '' }
  $expanded = @()
  $seen = @{}
  function Add-Exp([string]$Text, [string]$How, [bool]$Draft, [string]$TermId, [string]$Canonical) {
    if ([string]::IsNullOrWhiteSpace($Text)) { return }
    $k = $Text.ToLowerInvariant()
    if ($script:seen.ContainsKey($k)) { return }
    $script:seen[$k] = $true
    $script:expanded += ,@{
      Text = $Text
      How = $How
      IsDraft = $Draft
      TermId = $TermId
      Canonical = $Canonical
    }
  }
  $script:expanded = @()
  $script:seen = @{}
  Add-Exp $q '原查询' $false '' ''
  foreach ($term in @($Terms)) {
    $names = @([string]$term.Canonical)
    if ($term.Aliases) { $names += @($term.Aliases) }
    $hit = $false
    foreach ($n in $names) {
      if ([string]::IsNullOrWhiteSpace($n)) { continue }
      if ($q -eq $n) { $hit = $true; break }
      if ($q.Length -ge 2 -and $n.IndexOf($q) -ge 0) { $hit = $true; break }
      if ($n.Length -ge 2 -and $q.IndexOf($n) -ge 0) { $hit = $true; break }
    }
    if ($hit) {
      $howBase = $(if ($term.IsDraft) { '草稿候选' } else { '术语别名' })
      Add-Exp ([string]$term.Canonical) $howBase ([bool]$term.IsDraft) ([string]$term.TermId) ([string]$term.Canonical)
      foreach ($a in @($term.Aliases)) {
        Add-Exp $a $howBase ([bool]$term.IsDraft) ([string]$term.TermId) ([string]$term.Canonical)
      }
    }
  }
  return @($script:expanded)
}

function Get-PlotSearchNeedleSet {
  param([System.Array]$Expanded)
  $needles = @()
  foreach ($e in @($Expanded)) {
    if ($e.Text -and $e.Text.Trim().Length -ge 1) { $needles += ,[string]$e.Text.Trim() }
  }
  return $needles
}

function Score-PlotSearchItem {
  param(
    [hashtable]$Item,
    [string]$Query,
    [System.Array]$Needles,
    [System.Array]$Expanded
  )
  Ensure-GspwTextScoreType
  $th = Get-PlotSearchScoreThresholds
  $title = [string]$Item.Title
  $fileName = [IO.Path]::GetFileNameWithoutExtension($Item.Path)
  $fileName = $fileName -replace '\.clean$',''
  $text = [string]$Item.Text
  $heads = @($Item.Headings)
  $q = $Query.Trim()

  $titleExact = $false
  $fileExact = $false
  $filePartial = $false
  $titlePartial = $false
  $headingHit = $false
  $headingName = ''
  $bodyCount = 0
  $bestSim = 0.0
  $aliasHow = ''
  $aliasDraft = $false
  $matchedNeedle = $q

  foreach ($n in @($Needles)) {
    if ([string]::IsNullOrWhiteSpace($n)) { continue }
    if ($title -eq $n -or $fileName -eq $n) {
      if ($title -eq $n) { $titleExact = $true }
      if ($fileName -eq $n) { $fileExact = $true }
      $matchedNeedle = $n
    } elseif ($fileName -and ($fileName.IndexOf($n) -ge 0 -or $n.IndexOf($fileName) -ge 0)) {
      $filePartial = $true
      if ($matchedNeedle -eq $q) { $matchedNeedle = $n }
    } elseif ($title -and ($title.IndexOf($n) -ge 0 -or ($n.Length -ge 2 -and $title.Length -ge 2 -and $n.IndexOf($title) -ge 0))) {
      $titlePartial = $true
      if ($matchedNeedle -eq $q) { $matchedNeedle = $n }
    }
    foreach ($h in $heads) {
      if ($h -and ($h -eq $n -or $h.IndexOf($n) -ge 0)) {
        $headingHit = $true
        $headingName = $h
      }
    }
    if ($text -and $n.Length -ge 1) {
      $c = [GspwTextScore]::CountOccurrences($text, $n)
      if ($c -gt $bodyCount) { $bodyCount = $c; $matchedNeedle = $n }
    }
  }

  if ($q.Length -ge 8 -and $text) {
    $hay = $text
    if ($hay.Length -gt 12000) { $hay = $hay.Substring(0, 12000) }
    $bestSim = [GspwTextScore]::BestWindowSimilarity($hay, $q)
  } elseif ($q.Length -ge 2 -and $text) {
    $bestSim = [GspwTextScore]::NgramJaccard($text, $q, 2)
    if ($bodyCount -gt 0) { $bestSim = [Math]::Max($bestSim, 1.0) }
  }

  foreach ($e in @($Expanded)) {
    if ($e.How -eq '原查询') { continue }
    $n = [string]$e.Text
    $hitAlias = $false
    if ($title -eq $n -or $fileName -eq $n) { $hitAlias = $true }
    elseif ($text -and $n -and $text.IndexOf($n) -ge 0) { $hitAlias = $true }
    elseif ($title -and $n -and $title.IndexOf($n) -ge 0) { $hitAlias = $true }
    if ($hitAlias) {
      $aliasHow = [string]$e.How
      if ($e.IsDraft) { $aliasDraft = $true }
      if ($e.Canonical) { $matchedNeedle = [string]$e.Canonical }
    }
  }

  $nameScore = 0
  $why = @()
  if ($titleExact) { $nameScore = [Math]::Max($nameScore, [int]$th.TitleExact); $why += '标题完全匹配' }
  if ($fileExact) { $nameScore = [Math]::Max($nameScore, [int]$th.FilenameExact); $why += '文件名完全匹配' }
  if ($filePartial -and -not $fileExact -and -not $titleExact) { $nameScore = [Math]::Max($nameScore, [int]$th.FilenamePartial); $why += '文件名部分匹配' }
  if ($titlePartial -and -not $titleExact) { $nameScore = [Math]::Max($nameScore, [int]$th.TitlePartial); $why += '标题部分匹配' }
  if ($headingHit -and -not $titleExact) { $nameScore = [Math]::Max($nameScore, [int]$th.HeadingMatch); $why += ('小标题匹配：' + $headingName) }

  $bodyScore = 0
  if ($bodyCount -gt 0) {
    $bodyScore += [Math]::Min([int]$th.BodyExactCap, $bodyCount * [int]$th.BodyExactPerHit)
    $why += ('正文出现 ' + $bodyCount + ' 次')
  }
  if ($bestSim -ge 0.72) {
    $bodyScore += [int]([Math]::Round($bestSim * [int]$th.BodySimWeight))
    $why += ('相似程度 ' + ('{0:N2}' -f $bestSim))
  } elseif ($bestSim -ge 0.55 -and $q.Length -ge 8) {
    $bodyScore += [int]([Math]::Round($bestSim * ([int]$th.BodySimWeight * 0.7)))
    $why += ('近句相似 ' + ('{0:N2}' -f $bestSim))
  }

  $aliasScore = 0
  if ($aliasHow) {
    if ($aliasDraft) { $aliasScore = [int]$th.AliasDraft; $why += '草稿候选（未核准，不得升级成官方设定）' }
    else { $aliasScore = [int]$th.AliasApproved; $why += '术语别名扩展' }
  }

  $score = $nameScore + $bodyScore
  if ($aliasScore -gt 0 -and $score -lt ($aliasScore + $bodyScore + 10)) {
    $score = [Math]::Max($score, $aliasScore + $bodyScore)
  }
  if ($score -gt 100) { $score = 100 }

  $locator = ''
  if ($text) {
    $needleForLoc = $matchedNeedle
    if ($q.Length -ge 8) { $needleForLoc = $q }
    $locator = [GspwTextScore]::LocatorExcerpt($text, $needleForLoc, 36)
    $locator = Protect-PlotSearchSecretText $locator
    if ($locator.Length -gt 160) { $locator = $locator.Substring(0, 160) + '…' }
  }

  return @{
    Score = [int]$score
    Why = ($why -join '；')
    BodyCount = $bodyCount
    Similarity = $bestSim
    TitleExact = $titleExact
    FilenameExact = $fileExact
    HeadingHit = $headingHit
    HeadingName = $headingName
    AliasHow = $aliasHow
    AliasDraft = $aliasDraft
    Locator = $locator
    MatchedNeedle = $matchedNeedle
  }
}

function Resolve-PlotSearchDecision {
  param([System.Array]$Ranked)
  $th = Get-PlotSearchScoreThresholds
  $list = @($Ranked | Sort-Object { - [int]$_.Score })
  if ($list.Count -eq 0) {
    return @{ Status = 'MISS'; Message = '本地未命中'; Prefer = $null; Candidates = @() }
  }
  $top = $list[0]
  $second = $null
  if ($list.Count -gt 1) { $second = $list[1] }
  $topScore = [int]$top.Score
  $secondScore = 0
  if ($second) { $secondScore = [int]$second.Score }

  if ($topScore -lt [int]$th.Floor) {
    return @{ Status = 'MISS'; Message = '本地未命中'; Prefer = $null; Candidates = $list }
  }
  $gap = $topScore - $secondScore
  $close = $false
  if ($second -and $secondScore -ge [int]$th.Mid -and $gap -lt [int]$th.Gap) { $close = $true }
  if ($close) {
    return @{ Status = 'NEED_CONFIRM'; Message = '多条候选分数接近，请先选定后再继续查'; Prefer = $null; Candidates = $list }
  }
  if ($topScore -ge [int]$th.PreferMin) {
    return @{ Status = 'PREFERRED'; Message = '一条候选明显领先'; Prefer = $top; Candidates = $list }
  }
  if ($topScore -ge [int]$th.Mid) {
    return @{ Status = 'NEED_CONFIRM'; Message = '有候选但不足以自动优先，请先选定'; Prefer = $null; Candidates = $list }
  }
  return @{ Status = 'MISS'; Message = '本地未命中'; Prefer = $null; Candidates = $list }
}

function New-PlotSearchSiteUrl {
  param([string]$WikiRoot, [string]$Query, [string]$Kind)
  if ([string]::IsNullOrWhiteSpace($WikiRoot) -or [string]::IsNullOrWhiteSpace($Query)) { return '' }
  $root = $WikiRoot.TrimEnd('/')
  $enc = [Uri]::EscapeDataString($Query)
  if ($Kind -eq 'opensearch') {
    return ($root + '/api.php?action=opensearch&search=' + $enc + '&limit=8&namespace=0&format=json')
  }
  return ($root + '/api.php?action=query&list=search&srsearch=' + $enc + '&srlimit=8&srnamespace=0&format=json')
}

function Convert-PlotSearchSiteCandidates {
  param([string]$Json, [string]$Source)
  $out = @()
  if ([string]::IsNullOrWhiteSpace($Json)) { return $out }
  try {
    $obj = $Json | ConvertFrom-Json
    if ($Source -eq 'opensearch' -and $obj -is [System.Array] -and $obj.Count -ge 2) {
      foreach ($title in @($obj[1])) {
        $out += ,@{ Title = [string]$title; Mark = '未确认站点候选'; NotOriginal = $true }
      }
    } elseif ($obj.query -and $obj.query.search) {
      foreach ($hit in @($obj.query.search)) {
        $out += ,@{ Title = [string]$hit.title; Mark = '未确认站点候选'; NotOriginal = $true }
      }
    }
  } catch { }
  return $out
}

function Write-PlotSearchIndex {
  param([string]$ProjectRoot, [System.Array]$Corpus, [switch]$WhatIf)
  $dir = Get-PlotSearchMemoryDir $ProjectRoot
  $path = Join-Path $dir 'index.json'
  $rows = @()
  foreach ($c in @($Corpus)) {
    $rows += ,@{
      relPath = [string]$c.RelPath
      kind = [string]$c.Kind
      title = [string]$c.Title
      firstHeading = [string]$c.FirstHeading
      length = [int]$c.Length
    }
  }
  $obj = @{
    version = 'V4.16'
    updated = ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' Asia/Shanghai')
    count = $rows.Count
    note = '本地检索索引指针。不含密钥。完成检索不等于已校对，也不等于可引用进成片。'
    files = $rows
  }
  $json = $obj | ConvertTo-Json -Depth 6
  if ($WhatIf) { return $path }
  Write-PlotSearchUtf8 -Path $path -Text $json
  return $path
}

function Write-PlotSearchResultFiles {
  param(
    [string]$ProjectRoot,
    [string]$Query,
    [string]$Mode,
    [hashtable]$Decision,
    [System.Array]$Expanded,
    [switch]$WhatIf
  )
  $dir = Get-PlotSearchMemoryDir $ProjectRoot
  $now = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' Asia/Shanghai'
  $status = [string]$Decision.Status
  $cands = @($Decision.Candidates)
  $show = @($cands | Select-Object -First 12)

  $expLines = @()
  foreach ($e in @($Expanded)) {
    $mark = [string]$e.How
    if ($e.IsDraft) { $mark = '草稿候选' }
    $expLines += ('- ' + $e.Text + '（' + $mark + '）')
  }
  if ($expLines.Count -eq 0) { $expLines = @('- （无扩展）') }

  $cur = @(
    '# 按记忆检索（当前查询）',
    '',
    '- 情形：Q',
    '- 情形 Q',
    '- 稳定名称：按记忆检索、打分、再请你确认',
    '- 查询：' + (Protect-PlotSearchSecretText $Query),
    '- 模式：' + $Mode,
    '- 状态：' + $status,
    '- 说明：' + $Decision.Message,
    '- 更新时间：' + $now,
    '- 本面板不是 Unity/IMA 官方插件',
    '- 不得编造官方原文',
    '- 不得把模糊联想升级成官方设定',
    '- 完成检索不等于已校对',
    '- 完成检索不等于可引用进成片',
    '- 完成检索不等于已定主题',
    '- 运行检索不得自动启动使用日志会话',
    '',
    '## 查询扩展',
    ''
  ) + $expLines + @(
    '',
    '## 门槛（文档化）',
    '',
    '- 标题或文件名完全匹配分数最高。',
    '- 其次看正文出现次数和相似程度。',
    '- 小标题或部分标题匹配更靠后。',
    '- 优先线 PreferMin=70，分差 Gap=15，中间线 Mid=40，底线 Floor=30。',
    '- 一条明显领先且分差足够：状态 PREFERRED。',
    '- 多条中高分接近：状态 NEED_CONFIRM，停下列出名称、位置、为何命中和定位摘录，请你选定。',
    '- 都不够线：状态 MISS，如实写「本地未命中」，可能没有独立页面，或还没进库；不是内容不存在的报错。',
    '',
    '未核准术语只能标「草稿候选」。站点搜索标题只标「未确认站点候选」，不能当成原文。选定之后再用已有的来源阅读索引和源头直溯往下核对。建议的下一步必须是工作流步骤，不是解读主题。'
  )
  $candLines = @(
    '# 检索候选列表',
    '',
    '- 情形：Q',
    '- 查询：' + (Protect-PlotSearchSecretText $Query),
    '- 状态：' + $status,
    '- 更新时间：' + $now,
    '- 短摘录只用于定位，不得整段复制对白或歌词当作解说引用。',
    '- 完成检索不等于已校对，也不等于可引用进成片。',
    '',
    '| 次序 | 分数 | 名称 | 位置 | 为何命中 | 定位摘录 |',
    '|------|------|------|------|----------|----------|'
  )
  $i = 0
  foreach ($c in $show) {
    $i++
    $name = [string]$c.Title
    $loc = ([string]$c.Locator) -replace '\|','/'
    $why = ([string]$c.Why) -replace '\|','/'
    $rel = ([string]$c.RelPath) -replace '\\','/'
    $candLines += ('| ' + $i + ' | ' + $c.Score + ' | ' + $name + ' | ' + $rel + ' | ' + $why + ' | ' + $loc + ' |')
  }
  if ($show.Count -eq 0) {
    $candLines += '| （无） | 0 | 本地未命中 | （无） | 可能没有独立页面，或还没进库 | （无） |'
  }
  $candLines += ''
  $candLines += '若状态是 NEED_CONFIRM，请用 `Search-PlotText.ps1 -Select`、`Set-SearchPick.ps1` 或导入面板选择后再继续查。不要把未确认站点候选写成原文。'

  $pickPath = Join-Path $dir 'last-pick.md'
  $pickText = $null
  if ($status -eq 'PREFERRED' -and $Decision.Prefer) {
    $p = $Decision.Prefer
    $pickText = @(
      '# 检索选定记录',
      '',
      '- 情形：Q',
      '- 状态：已优先给出（仍可改选）',
      '- 查询：' + (Protect-PlotSearchSecretText $Query),
      '- 选定名称：' + $p.Title,
      '- 位置：' + $p.RelPath,
      '- 分数：' + $p.Score,
      '- 为何命中：' + $p.Why,
      '- 定位摘录：' + $p.Locator,
      '- 新对话须确认是否复用上次选定或开始新查询：是',
      '- 更新时间：' + $now,
      '- 完成检索不等于已校对，也不等于可引用进成片，更不等于已定主题。',
      '- 不得编造官方原文。不得把模糊联想升级成官方设定。',
      '- 建议下一步：打开命中文件，需要时建立或阅读来源阅读索引节选，再运行源头直溯。这些是工作流步骤，不是解读主题。'
    ) -join "`r`n"
  }

  if ($WhatIf) { return @{ Dir = $dir } }
  Write-PlotSearchUtf8 -Path (Join-Path $dir 'current.md') -Text (($cur -join "`r`n") + "`r`n")
  Write-PlotSearchUtf8 -Path (Join-Path $dir 'candidates.md') -Text (($candLines -join "`r`n") + "`r`n")
  if ($pickText) { Write-PlotSearchUtf8 -Path $pickPath -Text ($pickText + "`r`n") }
  return @{ Dir = $dir }
}

function Format-PlotSearchConsole {
  param([string]$Query, [hashtable]$Decision, [System.Array]$Expanded, [System.Array]$SiteCands)
  $lines = @()
  $lines += ('RESULT status=' + $Decision.Status + ' query=' + $Query)
  $lines += ('MESSAGE ' + $Decision.Message)
  if ($Decision.Status -eq 'MISS') {
    $lines += '本地未命中。可能没有独立页面，或还没进本地全文库。下一步：改写查询、补入库文本，或在你提供维基根时可选做站点搜索（只拉标题候选，仍须确认，不能把搜索结果当成原文）。这不是内容不存在的报错。'
  }
  if ($Decision.Prefer) {
    $p = $Decision.Prefer
    $lines += ('PREFERRED name=' + $p.Title + ' score=' + $p.Score + ' path=' + $p.RelPath)
    $lines += ('WHY ' + $p.Why)
    $lines += ('LOCATOR ' + $p.Locator)
  }
  $i = 0
  foreach ($c in @($Decision.Candidates | Select-Object -First 12)) {
    $i++
    $draft = ''
    if ($c.AliasDraft) { $draft = ' [草稿候选]' }
    $lines += ('CANDIDATE ' + $i + ' score=' + $c.Score + ' name=' + $c.Title + ' path=' + $c.RelPath + $draft)
    $lines += ('  why=' + $c.Why)
    $lines += ('  locator=' + $c.Locator)
  }
  foreach ($s in @($SiteCands)) {
    $lines += ('SITE_CANDIDATE title=' + $s.Title + ' mark=未确认站点候选（不能当成原文）')
  }
  $lines += '完成检索不等于已校对，也不等于可引用进成片，更不等于已定主题。不得编造官方原文。'
  $lines += '选定之后建议：打开命中文件，再用来源阅读索引与源头直溯核对。建议的下一步必须是工作流步骤，不是解读主题。'
  return $lines
}

function Invoke-PlotSearchCore {
  param(
    [string]$ProjectRoot,
    [string]$Query,
    [string]$Mode = 'Auto',
    [switch]$RebuildIndex,
    [switch]$WhatIf
  )
  $corpus = @(Collect-PlotSearchCorpus -ProjectRoot $ProjectRoot)
  $terms = @(Load-PlotSearchGlossaryAliases -ProjectRoot $ProjectRoot)
  $expanded = @(Expand-PlotSearchQuery -Query $Query -Terms $terms)
  $needles = @(Get-PlotSearchNeedleSet $expanded)
  $ranked = @()
  foreach ($item in $corpus) {
    $sc = Score-PlotSearchItem -Item $item -Query $Query -Needles $needles -Expanded $expanded
    if ([int]$sc.Score -le 0) { continue }
    $row = @{}
    foreach ($k in $item.Keys) { $row[$k] = $item[$k] }
    foreach ($k in $sc.Keys) { $row[$k] = $sc[$k] }
    $ranked += ,$row
  }
  $ranked = @($ranked | Sort-Object { - [int]$_.Score })
  $decision = Resolve-PlotSearchDecision -Ranked $ranked
  if ($RebuildIndex -and -not $WhatIf) {
    [void](Write-PlotSearchIndex -ProjectRoot $ProjectRoot -Corpus $corpus)
  }
  return @{
    Corpus = $corpus
    Expanded = $expanded
    Decision = $decision
  }
}
