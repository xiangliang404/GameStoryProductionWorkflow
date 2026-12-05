#Requires -Version 5.1
# EncodingUtils.ps1
# 共用编码辅助（PowerShell 5.1）：按原始字节解码 HTTP 响应；写出 UTF-8 BOM；读取兼容带/不带 BOM 的 UTF-8。
# 不要再信任未校对的 Content 字符串。MediaWiki raw/api 缺省 UTF-8；若声明 GBK/gb2312 则用代码页 936。
# 本文件只提供函数，供其他脚本点源（dot-source）。也可单独运行：powershell -File .\scripts\EncodingUtils.ps1 -SelfTest
# 不要用无编码的 > 截取中文输出。

function Get-CharsetFromContentType {
  param([string]$ContentType = "")
  if ([string]::IsNullOrWhiteSpace($ContentType)) { return "" }
  if ($ContentType -match '(?i)charset\s*=\s*"?([A-Za-z0-9._-]+)"?') {
    return $Matches[1]
  }
  return ""
}

function Get-TextEncodingByName {
  param([string]$Name)
  if ([string]::IsNullOrWhiteSpace($Name)) { return $null }
  $n = $Name.Trim().Trim('"').ToLowerInvariant()
  switch -Regex ($n) {
    '^(utf-8|utf8)$' { return New-Object System.Text.UTF8Encoding $false }
    '^(gbk|gb2312|gbk2312|cp936|windows-936|936)$' { return [System.Text.Encoding]::GetEncoding(936) }
    '^(gb18030|54936)$' { return [System.Text.Encoding]::GetEncoding(54936) }
    '^(utf-16|utf-16le|unicode)$' { return [System.Text.Encoding]::Unicode }
    '^(utf-16be)$' { return [System.Text.Encoding]::BigEndianUnicode }
    '^(latin-?1|iso-8859-1|28591)$' { return [System.Text.Encoding]::GetEncoding(28591) }
    '^(windows-1252|cp1252|1252)$' { return [System.Text.Encoding]::GetEncoding(1252) }
    '^(system|default|ansi)$' { return [System.Text.Encoding]::Default }
    default {
      try { return [System.Text.Encoding]::GetEncoding($Name) } catch { return $null }
    }
  }
}

function Test-Utf8BytesValid {
  param([byte[]]$Bytes)
  if ($null -eq $Bytes) { return $false }
  $strict = New-Object System.Text.UTF8Encoding $false, $true
  try {
    [void]$strict.GetString($Bytes)
    return $true
  } catch {
    return $false
  }
}

function Convert-HttpBytesToText {
  param(
    [Parameter(Mandatory=$true)][byte[]]$Bytes,
    [string]$ContentType = "",
    [ValidateSet('utf8','mediawiki')]
    [string]$DefaultKind = 'utf8'
  )
  # 按原始字节解码，不要再信任未校对的 Content 字符串。
  if ($null -eq $Bytes -or $Bytes.Length -eq 0) { return "" }

  if ($Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) {
    $utf8 = New-Object System.Text.UTF8Encoding $false
    return $utf8.GetString($Bytes, 3, $Bytes.Length - 3)
  }
  if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE) {
    return [System.Text.Encoding]::Unicode.GetString($Bytes, 2, $Bytes.Length - 2)
  }
  if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFE -and $Bytes[1] -eq 0xFF) {
    return [System.Text.Encoding]::BigEndianUnicode.GetString($Bytes, 2, $Bytes.Length - 2)
  }

  $charset = Get-CharsetFromContentType $ContentType
  $enc = $null
  if ($charset) { $enc = Get-TextEncodingByName $charset }
  if ($null -eq $enc) {
    # MediaWiki raw/api 缺省 UTF-8；其他公开页同样默认 UTF-8，而不是系统 ANSI。
    $enc = New-Object System.Text.UTF8Encoding $false
  }
  return $enc.GetString($Bytes)
}

function Get-HttpResponseBytes {
  param($Response)
  if ($null -eq $Response) { throw 'HTTP 响应为空，无法按原始字节解码' }
  $stream = $null
  try { $stream = $Response.RawContentStream } catch { $stream = $null }
  if ($null -eq $stream) {
    throw '响应没有 RawContentStream，拒绝使用未校对的 Content 字符串'
  }
  if ($stream.CanSeek) { [void]$stream.Seek(0, [System.IO.SeekOrigin]::Begin) }
  $ms = New-Object System.IO.MemoryStream
  $stream.CopyTo($ms)
  return $ms.ToArray()
}

function Convert-HttpResponseToText {
  param(
    $Response,
    [ValidateSet('utf8','mediawiki')]
    [string]$DefaultKind = 'utf8'
  )
  $bytes = Get-HttpResponseBytes $Response
  if ($null -eq $bytes -or $bytes.Length -eq 0) { return "" }
  $ct = $null
  try { $ct = $Response.Headers['Content-Type'] } catch { $ct = $null }
  if ($ct -is [System.Array]) { $ct = [string]$ct[0] } else { $ct = [string]$ct }
  return (Convert-HttpBytesToText -Bytes $bytes -ContentType $ct -DefaultKind $DefaultKind)
}

function Repair-MisdecodedUtf8 {
  param(
    [string]$Text,
    [string]$WrongCharset = 'latin1'
  )
  # 把错误按 Latin-1 / 系统代码页解开的字串，按原字节纠正为 UTF-8。
  if ([string]::IsNullOrEmpty($Text)) { return $Text }
  $wrong = Get-TextEncodingByName $WrongCharset
  if ($null -eq $wrong) { return $Text }
  $bytes = $wrong.GetBytes($Text)
  if (Test-Utf8BytesValid $bytes) {
    $utf8 = New-Object System.Text.UTF8Encoding $false
    return $utf8.GetString($bytes)
  }
  return $Text
}

function Write-Utf8BomFile {
  param(
    [Parameter(Mandatory=$true)][string]$Path,
    [string]$Text = ""
  )
  # 写出 UTF-8 BOM，避免中文 Windows 记事本把无 BOM 的 UTF-8 当成 ANSI/GBK。
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path -LiteralPath $dir)) {
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
  }
  if ($null -eq $Text) { $Text = "" }
  $enc = New-Object System.Text.UTF8Encoding $true
  [System.IO.File]::WriteAllText($Path, $Text, $enc)
}

function Read-Utf8File {
  param([Parameter(Mandatory=$true)][string]$Path)
  # 读取仍兼容带/不带 BOM 的 UTF-8。
  if (-not (Test-Path -LiteralPath $Path)) { return $null }
  $bytes = [System.IO.File]::ReadAllBytes($Path)
  $utf8 = New-Object System.Text.UTF8Encoding $false
  if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
    return $utf8.GetString($bytes, 3, $bytes.Length - 3)
  }
  if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
    return [System.Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2)
  }
  return $utf8.GetString($bytes)
}

function Set-Utf8ConsoleOutput {
  try {
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [Console]::OutputEncoding = $utf8
    $script:OutputEncoding = $utf8
    Set-Variable -Name OutputEncoding -Value $utf8 -Scope Global -ErrorAction SilentlyContinue
  } catch { }
}

function Invoke-EncodingUtilsSelfTest {
  $sample = '虚境回响/序章'
  $utf8 = New-Object System.Text.UTF8Encoding $false
  $bytes = $utf8.GetBytes($sample)
  $fail = @()

  $got = Convert-HttpBytesToText -Bytes $bytes -ContentType 'text/plain' -DefaultKind utf8
  if ($got -ne $sample) { $fail += "UTF-8 字节解码得到：$got" } else { Write-Host 'SELFTEST 中文字节 UTF-8 解码 OK' }

  $got2 = Convert-HttpBytesToText -Bytes $bytes -ContentType 'text/x-wiki; charset=UTF-8' -DefaultKind mediawiki
  if ($got2 -ne $sample) { $fail += "charset=UTF-8 解码失败：$got2" }

  $got3 = Convert-HttpBytesToText -Bytes $bytes -ContentType 'text/plain' -DefaultKind mediawiki
  if ($got3 -ne $sample) { $fail += "MediaWiki 缺省 UTF-8 解码失败：$got3" }

  $gbk = [System.Text.Encoding]::GetEncoding(936)
  $gbkBytes = $gbk.GetBytes($sample)
  $got4 = Convert-HttpBytesToText -Bytes $gbkBytes -ContentType 'text/html; charset=gbk' -DefaultKind utf8
  if ($got4 -ne $sample) { $fail += "声明 GBK/代码页 936 解码失败：$got4" } else { Write-Host 'SELFTEST 声明 GBK（代码页 936）解码 OK' }

  $latin1 = [System.Text.Encoding]::GetEncoding(28591)
  $wrongLatin = $latin1.GetString($bytes)
  $fixedLatin = Repair-MisdecodedUtf8 -Text $wrongLatin -WrongCharset 'latin1'
  if ($fixedLatin -ne $sample) { $fail += "Latin-1 误解码未能纠正：$fixedLatin" } else { Write-Host 'SELFTEST 错误按 Latin-1 解的字节已纠正' }

  $sysEnc = [System.Text.Encoding]::Default
  $wrongSys = $sysEnc.GetString($bytes)
  $fixedSys = Repair-MisdecodedUtf8 -Text $wrongSys -WrongCharset 'system'
  $roundtrip = $sysEnc.GetBytes($wrongSys)
  $canRoundTrip = ($roundtrip.Length -eq $bytes.Length)
  if ($canRoundTrip) {
    for ($i = 0; $i -lt $bytes.Length; $i++) {
      if ($roundtrip[$i] -ne $bytes[$i]) { $canRoundTrip = $false; break }
    }
  }
  if ($canRoundTrip) {
    if ($fixedSys -ne $sample) { $fail += "系统代码页误解码未能纠正：$fixedSys" } else { Write-Host ("SELFTEST 错误按系统代码页（{0}）解的字节已纠正" -f $sysEnc.CodePage) }
  } else {
    Write-Host ("SELFTEST 系统代码页（{0}）对该批 UTF-8 字节无法无损往返，生产路径改为按原始字节解码；Latin-1 纠正已覆盖" -f $sysEnc.CodePage)
  }

  $tmp = Join-Path $env:TEMP ('gspw-encoding-selftest-' + [guid]::NewGuid().ToString('N') + '.md')
  try {
    Write-Utf8BomFile -Path $tmp -Text ($sample + "`r`n")
    $outBytes = [System.IO.File]::ReadAllBytes($tmp)
    if (-not ($outBytes.Length -ge 3 -and $outBytes[0] -eq 0xEF -and $outBytes[1] -eq 0xBB -and $outBytes[2] -eq 0xBF)) {
      $fail += '写出文件没有 UTF-8 BOM'
    }
    $back = Read-Utf8File -Path $tmp
    $backNorm = $back.TrimEnd("`r","`n")
    if ($backNorm -ne $sample) { $fail += "回读乱码或内容不符：$backNorm" } else { Write-Host 'SELFTEST 写出 UTF-8 BOM 且回读不乱' }
  } finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
  }

  if ($fail.Count -gt 0) {
    Write-Host 'SELFTEST FAIL:'
    foreach ($f in $fail) { Write-Host (" - " + $f) }
    return $false
  }
  Write-Host 'EncodingUtils SELFTEST PASS（no network request was made）'
  return $true
}

# 仅在以 -File 直接运行并带 -SelfTest 时自检；被点源时不执行。
if ($MyInvocation.InvocationName -ne '.' -and $args -contains '-SelfTest') {
  if (Invoke-EncodingUtilsSelfTest) { exit 0 } else { exit 1 }
}
