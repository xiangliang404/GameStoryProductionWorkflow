#Requires -Version 5.1
# KnowledgeUtils.ps1
# 共用辅助：声明路径约束、密钥文件跳过、交接点逃逸检查、哈希与短摘录。
# 只读取使用者声明的路径，不得跟随逃出声明根的链接或交接点，不得整盘扫描。
# 本文件只提供函数，供工作区增量读取与术语知识库脚本点源。也可单独运行：powershell -File .\scripts\KnowledgeUtils.ps1 -SelfTest
# 写出 UTF-8 BOM。不调用模型。不得编造官方原文。

function Get-DeclaredRootFullPath {
  param([Parameter(Mandatory=$true)][string]$Path)
  $full = [System.IO.Path]::GetFullPath($Path)
  if ($full.Length -gt 0 -and $full[-1] -ne [System.IO.Path]::DirectorySeparatorChar -and $full[-1] -ne [System.IO.Path]::AltDirectorySeparatorChar) {
    $full = $full + [System.IO.Path]::DirectorySeparatorChar
  }
  return $full
}

function Test-PathIsUnderDeclaredRoot {
  param(
    [Parameter(Mandatory=$true)][string]$DeclaredRoot,
    [Parameter(Mandatory=$true)][string]$Candidate
  )
  if ([string]::IsNullOrWhiteSpace($DeclaredRoot) -or [string]::IsNullOrWhiteSpace($Candidate)) { return $false }
  try {
    $root = Get-DeclaredRootFullPath $DeclaredRoot
    $cand = [System.IO.Path]::GetFullPath($Candidate)
  } catch { return $false }
  $rootTrim = $root.TrimEnd('\','/')
  if ([string]::Equals($cand, $rootTrim, [StringComparison]::OrdinalIgnoreCase)) { return $true }
  if (-not $root.EndsWith('\')) { $root = $root + '\' }
  return $cand.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)
}

function Get-FinalPathSafe {
  param([string]$Path)
  if ([string]::IsNullOrWhiteSpace($Path)) { return $null }
  if (-not (Test-Path -LiteralPath $Path)) { return $null }
  if (-not ("GspwPathNative" -as [type])) {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class GspwPathNative {
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
  private static extern IntPtr CreateFileW(string lpFileName, uint dwDesiredAccess, uint dwShareMode, IntPtr lpSecurityAttributes, uint dwCreationDisposition, uint dwFlagsAndAttributes, IntPtr hTemplateFile);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
  private static extern bool GetFinalPathNameByHandleW(IntPtr hFile, StringBuilder lpszFilePath, uint cchFilePath, uint dwFlags);
  [DllImport("kernel32.dll", SetLastError = true)]
  private static extern bool CloseHandle(IntPtr hObject);
  private const uint FILE_FLAG_BACKUP_SEMANTICS = 0x02000000;
  private const uint OPEN_EXISTING = 3;
  private const uint FILE_SHARE_READ = 1;
  private const uint FILE_SHARE_WRITE = 2;
  private const uint FILE_SHARE_DELETE = 4;
  public static string GetFinalPath(string path) {
    IntPtr h = CreateFileW(path, 0, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, IntPtr.Zero, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, IntPtr.Zero);
    if (h == new IntPtr(-1)) { return null; }
    try {
      StringBuilder sb = new StringBuilder(2048);
      if (!GetFinalPathNameByHandleW(h, sb, (uint)sb.Capacity, 0)) { return null; }
      string s = sb.ToString();
      if (s.StartsWith(@"\\?\")) { s = s.Substring(4); }
      return s;
    } finally { CloseHandle(h); }
  }
}
"@
  }
  try { return [GspwPathNative]::GetFinalPath($Path) } catch { return $null }
}

function Test-ReparseEscapesDeclaredRoot {
  param(
    [Parameter(Mandatory=$true)][string]$DeclaredRoot,
    [Parameter(Mandatory=$true)][string]$Path
  )
  if (-not (Test-Path -LiteralPath $Path)) { return $false }
  try {
    $item = Get-Item -LiteralPath $Path -Force
  } catch { return $false }
  if (-not ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) { return $false }
  $final = Get-FinalPathSafe $Path
  if ([string]::IsNullOrWhiteSpace($final)) { return $true }
  return -not (Test-PathIsUnderDeclaredRoot -DeclaredRoot $DeclaredRoot -Candidate $final)
}

function Test-JunkDirectoryName {
  param([string]$Name)
  if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
  $n = $Name.Trim()
  $junk = @('.git','.svn','.hg','node_modules','dist','bin','obj','__pycache__','.vs','.next','.cache','coverage','target')
  foreach ($j in $junk) { if ([string]::Equals($n, $j, [StringComparison]::OrdinalIgnoreCase)) { return $true } }
  return $false
}

function Test-SecretFileName {
  param([string]$Name)
  if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
  $n = $Name.Trim()
  if ($n -eq '.env' -or $n.StartsWith('.env.', [StringComparison]::OrdinalIgnoreCase)) { return $true }
  if ($n -match '(?i)^(credentials?|cookies?|secrets?|id_rsa|id_dsa|sessdata)(\.|$)') { return $true }
  if ($n -match '(?i)(SESSDATA|api[_-]?key|secret|credential|cookie)') { return $true }
  if ($n -match '(?i)\.(pem|pfx|p12|key)$') { return $true }
  return $false
}

function Test-BinaryFileName {
  param([string]$Name)
  if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
  $ext = [System.IO.Path]::GetExtension($Name)
  if ([string]::IsNullOrWhiteSpace($ext)) { return $false }
  $bin = @('.exe','.dll','.png','.jpg','.jpeg','.gif','.webp','.bmp','.ico','.mp4','.mkv','.avi','.mov','.mp3','.wav','.zip','.7z','.rar','.pdf','.woff','.woff2','.ttf','.otf','.bin','.dat','.pdb','.obj','.lib')
  foreach ($e in $bin) { if ([string]::Equals($ext, $e, [StringComparison]::OrdinalIgnoreCase)) { return $true } }
  return $false
}

function Get-FileSha256Hex {
  param([Parameter(Mandatory=$true)][string]$Path)
  if (-not (Test-Path -LiteralPath $Path)) { return '' }
  $hash = Get-FileHash -LiteralPath $Path -Algorithm SHA256
  return [string]$hash.Hash
}

function Get-ShortExcerpt {
  param(
    [string]$Text,
    [int]$MaxLen = 80
  )
  if ([string]::IsNullOrEmpty($Text)) { return '' }
  $t = ($Text -replace '\s+', ' ').Trim()
  if ($t.Length -gt $MaxLen) { return ($t.Substring(0, $MaxLen) + '…') }
  return $t
}

function Get-FirstLastLineHook {
  param([string]$Text)
  $first = ''
  $last = ''
  if ([string]::IsNullOrEmpty($Text)) { return @{ First = ''; Last = '' } }
  $nl = [string][char]10
  $lines = $Text.Replace([string][char]13, $nl) -split $nl
  foreach ($ln in $lines) {
    $s = $ln.Trim()
    if (-not [string]::IsNullOrWhiteSpace($s)) {
      if ($first -eq '') { $first = Get-ShortExcerpt $s 60 }
      $last = Get-ShortExcerpt $s 60
    }
  }
  return @{ First = $first; Last = $last }
}

function Convert-BytesToTextWithStatus {
  param([byte[]]$Bytes)
  $status = 'utf-8'
  if ($null -eq $Bytes -or $Bytes.Length -eq 0) { return @{ Text = ''; Status = 'empty' } }
  $utf8 = New-Object System.Text.UTF8Encoding $false, $true
  if ($Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) {
    try { return @{ Text = $utf8.GetString($Bytes, 3, $Bytes.Length - 3); Status = 'utf-8-bom' } } catch { }
  }
  if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE) {
    return @{ Text = [System.Text.Encoding]::Unicode.GetString($Bytes, 2, $Bytes.Length - 2); Status = 'utf-16le' }
  }
  $strictOk = $false
  $text = $null
  try { $text = $utf8.GetString($Bytes); $strictOk = $true } catch { $strictOk = $false }
  if ($strictOk) { return @{ Text = $text; Status = 'utf-8' } }
  try {
    $gbk = [System.Text.Encoding]::GetEncoding(936)
    return @{ Text = $gbk.GetString($Bytes); Status = 'decoded-as-gbk-needs-check' }
  } catch {
    return @{ Text = ''; Status = 'failed' }
  }
}

function Invoke-KnowledgeUtilsSelfTest {
  $fail = @()
  $tmp = Join-Path $env:TEMP ('gspw-knowledge-utils-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp -Force | Out-Null
  try {
    $root = Join-Path $tmp 'declared'
    $outside = Join-Path $tmp 'outside'
    New-Item -ItemType Directory -Path $root -Force | Out-Null
    New-Item -ItemType Directory -Path $outside -Force | Out-Null
    $insideFile = Join-Path $root '设定摘记.md'
    if (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue) {
      Write-Utf8BomFile -Path $insideFile -Text "虚境回响`r`n"
    } else {
      $enc = New-Object System.Text.UTF8Encoding $true
      [System.IO.File]::WriteAllText($insideFile, "虚境回响`r`n", $enc)
    }
    if (-not (Test-PathIsUnderDeclaredRoot -DeclaredRoot $root -Candidate $insideFile)) { $fail += '声明根内路径判定失败' }
    $outFile = Join-Path $outside 'escape.md'
    [System.IO.File]::WriteAllText($outFile, 'outside')
    if (Test-PathIsUnderDeclaredRoot -DeclaredRoot $root -Candidate $outFile) { $fail += '声明根外路径未被拒绝' }
    $up = Join-Path $root '..\outside\escape.md'
    if (Test-PathIsUnderDeclaredRoot -DeclaredRoot $root -Candidate $up) { $fail += '相对逃逸路径未被拒绝' }

    $junction = Join-Path $root 'escape-link'
    $created = $false
    cmd /c "mklink /J `"$junction`" `"$outside`"" | Out-Null
    if (Test-Path -LiteralPath $junction) { $created = $true }
    if ($created) {
      if (-not (Test-ReparseEscapesDeclaredRoot -DeclaredRoot $root -Path $junction)) { $fail += '逃出声明根的交接点未被识别' }
    } else {
      Write-Host 'SELFTEST 本机未能创建交接点，已用相对逃逸路径覆盖声明根检查'
    }

    if (-not (Test-SecretFileName '.env')) { $fail += '未识别 .env 为密钥文件' }
    if (-not (Test-SecretFileName 'SESSDATA.txt')) { $fail += '未识别 SESSDATA 为密钥文件' }
    if (-not (Test-SecretFileName 'credentials')) { $fail += '未识别 credentials 为密钥文件' }
    if (Test-SecretFileName '设定摘记.md') { $fail += '误把普通文本当成密钥文件' }
    if (-not (Test-JunkDirectoryName 'node_modules')) { $fail += '未识别 node_modules' }
    if (-not (Test-BinaryFileName 'icon.png')) { $fail += '未识别二进制扩展名' }

    $bytes = [System.IO.File]::ReadAllBytes($insideFile)
    $decoded = Convert-BytesToTextWithStatus $bytes
    if ($decoded.Text.Trim() -ne '虚境回响') { $fail += ("中文回读失败：" + $decoded.Text) }
    if ($decoded.Status -ne 'utf-8-bom') { $fail += ("编码状态应为 utf-8-bom，实际：" + $decoded.Status) }
    $ex = Get-ShortExcerpt '虚境回响 短摘录' 80
    if ($ex -notmatch '虚境回响') { $fail += '短摘录丢失中文' }
  } finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
  }
  if ($fail.Count -gt 0) {
    Write-Host 'KnowledgeUtils SELFTEST FAIL:'
    foreach ($f in $fail) { Write-Host (" - " + $f) }
    return $false
  }
  Write-Host 'KnowledgeUtils SELFTEST PASS（只读取使用者声明的路径；不得跟随逃出声明根的链接或交接点）'
  return $true
}

if ($MyInvocation.InvocationName -ne '.' -and $args -contains '-SelfTest') {
  $encLib = Join-Path $PSScriptRoot 'EncodingUtils.ps1'
  if (Test-Path -LiteralPath $encLib) { . $encLib }
  if (Invoke-KnowledgeUtilsSelfTest) { exit 0 } else { exit 1 }
}
