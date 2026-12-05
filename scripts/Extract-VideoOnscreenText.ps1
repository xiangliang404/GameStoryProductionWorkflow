# Extract-VideoOnscreenText.ps1
# 辅助「画面剧情文字」提取：探测工具与字幕轨、按密度抽帧、写出带时间码的帧清单和待填/OCR草稿核验表。
# 不覆盖 intake/raw 原视频。不绕过 DRM/登录。抽帧不等于看完，OCR 草稿一律待校对。
# 本脚本不能自动「看懂」视频，也不能替代人工确认模糊字。
[CmdletBinding()]
param(
  [string]$ProjectRoot = "",
  [string]$MediaId = "MED-OST",
  [string]$InputVideo = "",
  [string]$OutDir = "",
  [double]$Fps = 8,
  [switch]$AllFrames,
  [switch]$WhatIf,
  [switch]$SelfTest,
  [switch]$SkipOcr,
  [int]$TimeoutSec = 120
)

$ErrorActionPreference = 'Stop'

function Write-Info([string]$Message) {
  Write-Host $Message
}

function Test-RealExe([string]$Path) {
  if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
  if (-not (Test-Path -LiteralPath $Path)) { return $false }
  if ($Path -match '(?i)\\WindowsApps\\') { return $false }
  $item = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
  if (-not $item) { return $false }
  if ($item.Length -lt 1024) { return $false }
  return $true
}

function Find-InPath([string[]]$Names) {
  foreach ($n in $Names) {
    $cmd = Get-Command $n -ErrorAction SilentlyContinue
    if ($null -eq $cmd) { continue }
    $src = $null
    if ($cmd.Source) { $src = [string]$cmd.Source }
    elseif ($cmd.Path) { $src = [string]$cmd.Path }
    if (Test-RealExe $src) { return $src }
  }
  return $null
}

function Find-ByGlob([string[]]$Patterns) {
  foreach ($pat in $Patterns) {
    try {
      $found = Get-Item -Path $pat -ErrorAction SilentlyContinue
      if ($found) {
        foreach ($f in $found) {
          if (Test-RealExe $f.FullName) { return $f.FullName }
        }
      }
    } catch { }
  }
  return $null
}

function Find-FFmpeg {
  $p = Find-InPath @('ffmpeg')
  if ($p) { return $p }
  $patterns = @()
  if ($env:ProgramFiles) { $patterns += (Join-Path $env:ProgramFiles 'ffmpeg\bin\ffmpeg.exe') }
  if (${env:ProgramFiles(x86)}) { $patterns += (Join-Path ${env:ProgramFiles(x86)} 'ffmpeg\bin\ffmpeg.exe') }
  if ($env:LOCALAPPDATA) {
    $patterns += (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\ffmpeg.exe')
    $patterns += (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages\Gyan.FFmpeg*\ffmpeg*\bin\ffmpeg.exe')
  }
  $patterns += 'C:\ffmpeg\bin\ffmpeg.exe'
  return Find-ByGlob $patterns
}

function Find-FFprobe {
  $p = Find-InPath @('ffprobe')
  if ($p) { return $p }
  $ff = Find-FFmpeg
  if ($ff) {
    $cand = Join-Path (Split-Path -Parent $ff) 'ffprobe.exe'
    if (Test-RealExe $cand) { return $cand }
  }
  $patterns = @()
  if ($env:ProgramFiles) { $patterns += (Join-Path $env:ProgramFiles 'ffmpeg\bin\ffprobe.exe') }
  if ($env:LOCALAPPDATA) {
    $patterns += (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\ffprobe.exe')
    $patterns += (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages\Gyan.FFmpeg*\ffmpeg*\bin\ffprobe.exe')
  }
  $patterns += 'C:\ffmpeg\bin\ffprobe.exe'
  return Find-ByGlob $patterns
}

function Find-Tesseract {
  $p = Find-InPath @('tesseract')
  if ($p) { return $p }
  $patterns = @()
  if ($env:ProgramFiles) { $patterns += (Join-Path $env:ProgramFiles 'Tesseract-OCR\tesseract.exe') }
  if (${env:ProgramFiles(x86)}) { $patterns += (Join-Path ${env:ProgramFiles(x86)} 'Tesseract-OCR\tesseract.exe') }
  return Find-ByGlob $patterns
}

function Find-Python {
  $p = Find-InPath @('python','py')
  if ($p) { return $p }
  $candidates = @()
  if ($env:LOCALAPPDATA) {
    $candidates += (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python*\python.exe')
  }
  $candidates += 'C:\Python*\python.exe'
  $candidates += 'D:\360安全浏览器下载\项目\Python\python.exe'
  return Find-ByGlob $candidates
}

function Test-PythonOcr([string]$PythonExe) {
  if (-not $PythonExe) { return $null }
  $code = "import sys; mods=[]" + "; " + "mods += [n for n in ('pytesseract','easyocr') if __import__('pkgutil').find_loader(n)]" + "; sys.stdout.write(','.join(mods))"
  try {
    $out = & $PythonExe -c $code 2>$null
    if ($out -and $out.Trim().Length -gt 0) { return $out.Trim() }
  } catch { }
  return $null
}

function Get-CommonFont {
  $cands = @(
    'C:\Windows\Fonts\arial.ttf',
    'C:\Windows\Fonts\Arial.ttf',
    'C:\Windows\Fonts\simhei.ttf',
    'C:\Windows\Fonts\msyh.ttc',
    'C:\Windows\Fonts\calibri.ttf'
  )
  foreach ($c in $cands) {
    if (Test-Path -LiteralPath $c) { return $c }
  }
  return $null
}

function Invoke-External {
  param(
    [string]$FilePath,
    [string[]]$ArgumentList,
    [int]$Timeout = 120
  )
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $FilePath
  $psi.UseShellExecute = $false
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.CreateNoWindow = $true
  $quoted = @()
  foreach ($a in $ArgumentList) {
    if ($null -eq $a) { continue }
    $s = [string]$a
    if ($s -match '[\s"]') { $quoted += '"' + ($s -replace '"','\"') + '"' } else { $quoted += $s }
  }
  $psi.Arguments = ($quoted -join ' ')
  $p = New-Object System.Diagnostics.Process
  $p.StartInfo = $psi
  [void]$p.Start()
  $stdout = $p.StandardOutput.ReadToEnd()
  $stderr = $p.StandardError.ReadToEnd()
  if (-not $p.WaitForExit($Timeout * 1000)) {
    try { $p.Kill() } catch { }
    throw "命令超时（$Timeout 秒）：$FilePath $($psi.Arguments)"
  }
  return [pscustomobject]@{
    ExitCode = $p.ExitCode
    StdOut = $stdout
    StdErr = $stderr
    Command = "$FilePath $($psi.Arguments)"
  }
}

function Convert-SecondsToTc([double]$Seconds) {
  if ($Seconds -lt 0) { $Seconds = 0 }
  $h = [int][math]::Floor($Seconds / 3600)
  $m = [int][math]::Floor(($Seconds % 3600) / 60)
  $s = [int][math]::Floor($Seconds % 60)
  $ms = [int][math]::Round(($Seconds - [math]::Floor($Seconds)) * 1000)
  if ($ms -ge 1000) { $s += 1; $ms = 0 }
  return ('{0:00}:{1:00}:{2:00}.{3:000}' -f $h,$m,$s,$ms)
}

function Write-Utf8([string]$Path, [string]$Content) {
  # 写出 UTF-8 BOM，避免中文 Windows 记事本把无 BOM 的 UTF-8 当成 ANSI/GBK。读取仍兼容带/不带 BOM。
  $enc = New-Object System.Text.UTF8Encoding $true
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path -LiteralPath $dir)) {
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
  }
  [System.IO.File]::WriteAllText($Path, $Content, $enc)
}

function Resolve-OutDir {
  if ($OutDir -and $OutDir.Trim().Length -gt 0) { return $OutDir }
  if ($ProjectRoot -and $ProjectRoot.Trim().Length -gt 0) {
    return (Join-Path $ProjectRoot ("intake\derived\onscreen-text\" + $MediaId))
  }
  throw "请指定 -OutDir 或同时给出 -ProjectRoot 与 -MediaId。"
}

function Test-NotOverwritingRaw([string]$TargetDir, [string]$VideoPath) {
  if (-not $VideoPath) { return }
  if (-not (Test-Path -LiteralPath $VideoPath)) { return }
  if ((Test-Path -LiteralPath $TargetDir)) {
    $leaf = Split-Path -Leaf $VideoPath
    $destVideo = Join-Path $TargetDir $leaf
    if (Test-Path -LiteralPath $destVideo) {
      try {
        if ((Resolve-Path -LiteralPath $destVideo).Path -eq (Resolve-Path -LiteralPath $VideoPath).Path) {
          throw "拒绝覆盖原视频：$VideoPath"
        }
      } catch {
        if ($_.Exception.Message -match '拒绝覆盖') { throw }
      }
    }
  }
}

$ffmpeg = Find-FFmpeg
$ffprobe = Find-FFprobe
$tesseract = Find-Tesseract
$python = Find-Python
$pythonOcr = $null
if ($python -and -not $SkipOcr) { $pythonOcr = Test-PythonOcr $python }

Write-Info "工具检测："
if ($ffmpeg) { Write-Info ("  ffmpeg   : " + $ffmpeg) } else { Write-Info "  ffmpeg   : 未找到（自动抽帧不可用，请人工导出发带时间码的帧）" }
if ($ffprobe) { Write-Info ("  ffprobe  : " + $ffprobe) } else { Write-Info "  ffprobe  : 未找到" }
if ($tesseract) { Write-Info ("  tesseract: " + $tesseract) } else { Write-Info "  tesseract: 未找到" }
if ($python) { Write-Info ("  python   : " + $python) } else { Write-Info "  python   : 未找到（或不使用 WindowsApps 占位）" }
if ($pythonOcr) { Write-Info ("  python OCR 模块: " + $pythonOcr) } else { Write-Info "  python OCR 模块: 未检测到已安装的 pytesseract/easyocr" }

$usageHere = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($usageHere)) { $usageHere = Split-Path -Parent $MyInvocation.MyCommand.Path }
$usageLib = Join-Path $usageHere 'UsageLog.ps1'
if (Test-Path -LiteralPath $usageLib) { . $usageLib }
elseif (-not (Get-Command Exit-WithUsageLog -ErrorAction SilentlyContinue)) {
  function Exit-WithUsageLog { param([int]$Code = 0, [string]$Summary = '') exit $Code }
}
if (Get-Command Initialize-ScriptUsageLog -ErrorAction SilentlyContinue) {
  $usageWhatIf = $false
  $usageSelfTest = $false
  if (Get-Variable -Name WhatIf -ErrorAction SilentlyContinue) { $usageWhatIf = [bool]$WhatIf }
  if (Get-Variable -Name SelfTest -ErrorAction SilentlyContinue) { $usageSelfTest = [bool]$SelfTest }
  $usageSummary = 'WhatIf=' + $(if ($usageWhatIf) { 'yes' } else { 'no' }) + '; SelfTest=' + $(if ($usageSelfTest) { 'yes' } else { 'no' })
  Initialize-ScriptUsageLog -ProjectRoot $ProjectRoot -ScriptName 'Extract-VideoOnscreenText.ps1' -ArgumentSummary $usageSummary -IsWhatIf:$usageWhatIf -IsSelfTest:$usageSelfTest
}

if ($SelfTest) {
  Write-Info "SelfTest：只使用本地生成的极短虚构素材，不会下载或处理真实剧情视频。"
  if (-not $ffmpeg -or -not $ffprobe) {
    Write-Info "SelfTest 失败：未找到 ffmpeg/ffprobe。回退：请人按「模板-出字时段核验表」导出带时间码的帧并手工转写。不要假装已经取到画面文字。"
    Exit-WithUsageLog 1
  }
  $work = Join-Path ([System.IO.Path]::GetTempPath()) ("gspw-ost-selftest-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
  New-Item -ItemType Directory -Path $work -Force | Out-Null
  $clip = Join-Path $work 'xuanying-selftest.mp4'
  $font = Get-CommonFont
  if ($WhatIf) {
    Write-Info "WhatIf：将在临时目录生成约 2 秒的黑色测试片（可选 drawtext 写入 ASCII 占位 Xuanying），然后按 -Fps 抽帧并写出空白/待校对核验表。"
    Write-Info ("WhatIf 计划目录：$work")
    if ($font) { Write-Info ("WhatIf 可用字体：$font") } else { Write-Info "WhatIf：未找到常见字体，将只生成纯色测试片。" }
    Write-Info "WhatIf：不执行写入。"
    Exit-WithUsageLog 0
  }
  Write-Info "正在生成极短 SelfTest 素材…"
  $inputArgs = @('-hide_banner','-loglevel','error','-y','-f','lavfi','-i','color=c=black:s=320x180:d=2:r=10')
  if ($font) {
    $fontEsc = ($font -replace '\\','/').Replace(':','\:')
    $vf = "drawtext=fontfile='$fontEsc':text='Xuanying':x=(w-text_w)/2:y=(h-text_h)/2:fontsize=28:fontcolor=white:enable='lt(t,1)'"
    $inputArgs += @('-vf', $vf)
  }
  $inputArgs += @('-pix_fmt','yuv420p', $clip)
  $gen = Invoke-External -FilePath $ffmpeg -ArgumentList $inputArgs -Timeout $TimeoutSec
  if ($gen.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $clip)) {
    Write-Info "带文字的测试片生成失败，改用纯色 2 秒素材继续检测抽帧。"
    Write-Info $gen.StdErr
    $inputArgs = @('-hide_banner','-loglevel','error','-y','-f','lavfi','-i','color=c=black:s=320x180:d=2:r=10','-pix_fmt','yuv420p', $clip)
    $gen = Invoke-External -FilePath $ffmpeg -ArgumentList $inputArgs -Timeout $TimeoutSec
    if ($gen.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $clip)) {
      Write-Info "SelfTest 失败：无法生成测试素材。"
      Write-Info $gen.StdErr
      Exit-WithUsageLog 1
    }
  }
  $InputVideo = $clip
  $OutDir = Join-Path $work 'derived'
  if ($MediaId -eq 'MED-OST' -or [string]::IsNullOrWhiteSpace($MediaId)) { $MediaId = 'MED-OST-SELFTEST' }
}

if (-not $InputVideo -or -not (Test-Path -LiteralPath $InputVideo)) {
  if ($WhatIf) {
    Write-Info "WhatIf：未提供已存在的 -InputVideo。实际运行时将：检测 ffmpeg/ffprobe → 探测字幕轨 → 按 -Fps 或 -AllFrames 抽帧到 derived → 写出帧清单和待填/待校对核验表。找不到 ffmpeg 则失败并请人导帧。"
    Exit-WithUsageLog 0
  }
  Write-Info "失败：找不到输入视频。请用 -InputVideo 指定本地文件，或先运行 -SelfTest。"
  Write-Info "若视频受 DRM / 登录墙保护，不要绕过，状态应记为 FAILED 或 PENDING_HUMAN。"
  Exit-WithUsageLog 1
}

if ($Fps -le 0 -and -not $AllFrames) {
  Write-Info "失败：-Fps 必须大于 0，或改用 -AllFrames。"
  Exit-WithUsageLog 1
}

$dest = Resolve-OutDir
Test-NotOverwritingRaw $dest $InputVideo
$frameDir = Join-Path $dest 'frames'
$probeFile = Join-Path $dest '探测记录.md'
$listFile = Join-Path $dest '帧清单.md'
$tableFile = Join-Path $dest '出字时段核验表.md'

if ($AllFrames) { $density = '每一帧（-AllFrames）' } else { $density = "每秒 $Fps 帧（-Fps $Fps）" }

if ($WhatIf) {
  Write-Info "WhatIf 计划："
  Write-Info ("  输入：$InputVideo")
  Write-Info ("  输出：$dest")
  Write-Info ("  密度：$density")
  Write-Info "  步骤：ffprobe 探测时长与字幕轨 → 如有字幕轨则尝试导出到 derived（不覆盖 raw）→ ffmpeg 抽帧 → 写探测记录/帧清单/核验表 → 若有 OCR 则填写待校对草稿。"
  Write-Info "  不会覆盖原视频，也不会把 ASR 写成画面文字。"
  Exit-WithUsageLog 0
}

if (-not $ffmpeg -or -not $ffprobe) {
  Write-Info "失败：未找到 ffmpeg/ffprobe，无法自动抽帧。回退：请人导出带时间码的帧到 $frameDir ，并用「模板-出字时段核验表」转写。不要把状态标为 COMPLETE。"
  Exit-WithUsageLog 1
}

if (-not (Test-Path -LiteralPath $frameDir)) {
  New-Item -ItemType Directory -Path $frameDir -Force | Out-Null
}

$probeArgs = @(
  '-hide_banner','-loglevel','error',
  '-show_entries','format=duration,filename,format_name:stream=index,codec_type,codec_name,duration,width,height,r_frame_rate:stream_tags=language,title',
  '-of','json',
  $InputVideo
)
$probe = Invoke-External -FilePath $ffprobe -ArgumentList $probeArgs -Timeout $TimeoutSec
$probeJson = $probe.StdOut
$duration = $null
if ($probeJson -match '"duration"\s*:\s*"?([0-9.]+)') {
  $duration = [double]$Matches[1]
}
$hasSub = $false
if ($probeJson -match '"codec_type"\s*:\s*"subtitle"') { $hasSub = $true }
$subExport = '无'
if ($hasSub) {
  $subPath = Join-Path $dest 'embedded-subtitles.vtt'
  $subArgs = @('-hide_banner','-loglevel','error','-y','-i', $InputVideo, '-map','0:s:0', $subPath)
  $subRun = Invoke-External -FilePath $ffmpeg -ArgumentList $subArgs -Timeout $TimeoutSec
  if ($subRun.ExitCode -eq 0 -and (Test-Path -LiteralPath $subPath)) {
    $subExport = "已导出内嵌第 0 条字幕轨到 $subPath（来源=媒体内字幕轨，不是烧录画面文字）"
  } else {
    $subExport = "探测到字幕轨，但导出失败（见日志）。仍须另外核验烧录画面文字。"
  }
}

$ffArgs = @('-hide_banner','-loglevel','error','-y','-i', $InputVideo)
if ($AllFrames) {
  $ffArgs += @('-vsync','0', (Join-Path $frameDir 'frame_%06d.png'))
} else {
  $ffArgs += @('-vf', ("fps=" + $Fps), (Join-Path $frameDir 'frame_%06d.png'))
}
$ex = Invoke-External -FilePath $ffmpeg -ArgumentList $ffArgs -Timeout $TimeoutSec
if ($ex.ExitCode -ne 0) {
  Write-Info "抽帧失败："
  Write-Info $ex.StdErr
  Exit-WithUsageLog 1
}

$frames = @(Get-ChildItem -LiteralPath $frameDir -Filter 'frame_*.png' | Sort-Object Name)
if ($frames.Count -eq 0) {
  Write-Info "抽帧后未找到 PNG 帧文件。"
  Exit-WithUsageLog 1
}

function Get-OcrText([string]$ImagePath) {
  if ($SkipOcr) { return $null }
  if ($script:tesseract) {
    try {
      $r = Invoke-External -FilePath $script:tesseract -ArgumentList @($ImagePath,'stdout','-l','eng') -Timeout $TimeoutSec
      if ($r.ExitCode -eq 0) { return ($r.StdOut.Trim()) }
    } catch { }
  }
  if ($script:python -and $script:pythonOcr -and ($script:pythonOcr -match 'pytesseract')) {
    $escaped = $ImagePath.Replace('\','\\').Replace("'","''")
    $py = "import pytesseract; print(pytesseract.image_to_string(r'$escaped'))"
    try {
      $r = Invoke-External -FilePath $script:python -ArgumentList @('-c', $py) -Timeout $TimeoutSec
      if ($r.ExitCode -eq 0) { return ($r.StdOut.Trim()) }
    } catch { }
  }
  return $null
}

# 让 OCR 函数能读到检测结果
$script:tesseract = $tesseract
$script:python = $python
$script:pythonOcr = $pythonOcr

$rows = @()
$i = 0
foreach ($f in $frames) {
  $i++
  if ($AllFrames) {
    if ($duration -and $frames.Count -gt 1) {
      $sec = $duration * (($i - 1) / $frames.Count)
    } elseif ($duration) { $sec = 0 }
    else { $sec = [double]($i - 1) }
  } else {
    $sec = [double]($i - 1) / $Fps
  }
  $tc = Convert-SecondsToTc $sec
  $ocr = Get-OcrText $f.FullName
  $draft = ''
  $src = '未填'
  $st = '待核'
  if ($null -ne $ocr -and $ocr.Length -gt 0) {
    $draft = ($ocr -replace '\r?\n',' ').Trim()
    $src = 'OCR待校对'
    $st = '待核'
  }
  $fid = 'FR-' + $i.ToString('000')
  $rows += [pscustomobject]@{
    Id = $fid
    Tc = $tc
    File = ('frames/' + $f.Name)
    Draft = $draft
    Source = $src
    Status = $st
  }
}

if ($duration) { $durText = Convert-SecondsToTc $duration } else { $durText = 'unknown（探测未给出时长，不得假装已知）' }
$ocrDesc = '无'
if ($tesseract) { $ocrDesc = 'tesseract（草稿一律待校对）' }
elseif ($pythonOcr) { $ocrDesc = "Python $pythonOcr（草稿一律待校对）" }

if ($hasSub) { $subDetect = '探测到内嵌字幕轨' } else { $subDetect = '未探测到内嵌字幕轨（仍可能有烧录画面文字）' }

$probeMd = @"
# 探测记录

- media_id：$MediaId
- 输入：$InputVideo
- 时长：$durText
- 抽帧密度/方法：$density
- 抽出帧数：$($frames.Count)
- 字幕轨：$subDetect
- 字幕导出：$subExport
- ffmpeg：$ffmpeg
- ffprobe：$ffprobe
- OCR：$ocrDesc
- 说明：抽帧与取字草稿不等于已看完整视频，也不等于 PV 视听解读完成。看不清的字禁止猜。本记录不处理真实受保护流。
"@
Write-Utf8 $probeFile $probeMd

$listLines = @(
  '# 帧清单',
  '',
  ('媒体：`media_id` = ' + $MediaId),
  ('抽帧密度/方法：' + $density),
  ('片长：' + $durText),
  'OCR 草稿（如有）一律待校对，不能直接当作已核。',
  '',
  '## 帧清单（抽样）',
  '',
  '| frame_id | 时间码 | 帧文件 | 画面文字（草稿） | 草稿来源 | 核对状态 | 备注 |',
  '|----------|--------|--------|------------------|----------|----------|------|'
)
foreach ($r in $rows) {
  $cell = ($r.Draft -replace '\|','\|')
  $listLines += ('| ' + $r.Id + ' | ' + $r.Tc + ' | ' + $r.File + ' | ' + $cell + ' | ' + $r.Source + ' | ' + $r.Status + ' |  |')
}
Write-Utf8 $listFile (($listLines -join "`r`n") + "`r`n")

$table = @"
# 出字时段 / 逐帧核验表

媒体：``media_id`` = $MediaId
抽帧密度/方法：$density
片长：$durText
说明：下面的出字时段表在自动抽帧后留空，供按帧合并连续相同文字并核对应起始/结束帧。不要把 30fps 下完全相同的字抄成几十行；也不要把只抽了前几秒写成 COMPLETE。OCR 草稿见帧清单，一律待校对。不要把 ASR 填进本表冒充画面文字。

## 出字时段（合并后）

| ost_id | tc_in | tc_out | 画面文字 | 起始帧 | 结束帧 | 中间抽查帧 | 核对状态 | 来源分层 | 备注 |
|--------|-------|--------|----------|--------|--------|------------|----------|----------|------|
|  |  |  |  |  |  |  | 待核 | 待分 | 请按帧清单合并后填写 |

## 时间轴覆盖

| 区间 tc_in | 区间 tc_out | 结论 | 依据 |
|------------|-------------|------|------|
| 00:00:00.000 | $durText | 未检查 | 抽帧已完成，出字与空白段尚未人工/校对确认 |

## 首末出字

- 第一条出字：（待填；若全片确认无字，须在核对后写「已检查且无画面文字」）
- 最后一条出字：（待填）

## 本片状态

``PARTIAL``

未完成原因：已自动抽帧并（如可用）给出 OCR 待校对草稿，但出字时段合并、起始/结束帧核对、空白段「确认无字 / 未检查」以及模糊字确认尚未完成。不得把本脚本输出直接改成 COMPLETE。
"@
Write-Utf8 $tableFile $table

Write-Info "完成（仍为 PARTIAL，待按帧核对）："
Write-Info ("  探测：$probeFile")
Write-Info ("  帧清单：$listFile")
Write-Info ("  核验表：$tableFile")
Write-Info ("  帧数：$($frames.Count)  目录：$frameDir")
if ($SelfTest) {
  Write-Info ("SelfTest 工作目录：$dest")
  Write-Info "SelfTest 通过：已生成极短测试素材、完成抽帧并写出核验表。未将草稿标为已核，也未下载真实剧情视频。"
}
Exit-WithUsageLog 0
