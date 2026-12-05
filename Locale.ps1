#Requires -Version 5.1
# Locale.ps1
# 界面语言资源加载、选择与确认（PowerShell 5.1）。
# 启动时必须先选语言并确认，未确认不得进入新手引导之后的步骤。
# 上次确认的语言可作为默认项，但仍须确认（或明确确认「使用上次语言」）。
# 写出 UTF-8 BOM。不调用模型。不能自动上传。本文件供其他脚本点源。
# 也可单独运行：powershell -File .\scripts\Locale.ps1 -SelfTest

# 本文件只提供函数，供其他脚本点源（dot-source）。也可单独运行：powershell -File .\scripts\Locale.ps1 -SelfTest

$script:GspwLocaleCodes = @('zh-Hans', 'en', 'ru', 'ko', 'ja')
$script:GspwLocaleLabels = @{
  'zh-Hans' = '简体中文'
  'en'      = 'English'
  'ru'      = 'Русский'
  'ko'      = '한국어'
  'ja'      = '日本語'
}
$script:GspwLocaleAliases = @{
  'zh' = 'zh-Hans'; 'zh-cn' = 'zh-Hans'; 'zh_hans' = 'zh-Hans'; 'cn' = 'zh-Hans'; 'chinese' = 'zh-Hans'; '中文' = 'zh-Hans'; '简体中文' = 'zh-Hans'
  'en' = 'en'; 'english' = 'en'; 'eng' = 'en'
  'ru' = 'ru'; 'russian' = 'ru'; 'рус' = 'ru'; 'русский' = 'ru'
  'ko' = 'ko'; 'kr' = 'ko'; 'korean' = 'ko'; '한국어' = 'ko'; '한국' = 'ko'
  'ja' = 'ja'; 'jp' = 'ja'; 'japanese' = 'ja'; '日本語' = 'ja'; 'にほんご' = 'ja'
}

function Get-GspwRepoRootFromLocale {
  $here = $PSScriptRoot
  if ([string]::IsNullOrWhiteSpace($here)) {
    $here = Split-Path -Parent $MyInvocation.MyCommand.Path
  }
  return [System.IO.Path]::GetFullPath((Join-Path $here '..'))
}

function Resolve-GspwLocaleCode {
  param([string]$InputText)
  if ([string]::IsNullOrWhiteSpace($InputText)) { return $null }
  $t = $InputText.Trim()
  if ($t -match '^\d+$') {
    $n = [int]$t
    if ($n -ge 1 -and $n -le $script:GspwLocaleCodes.Count) {
      return $script:GspwLocaleCodes[$n - 1]
    }
    return $null
  }
  $key = $t.ToLowerInvariant()
  if ($script:GspwLocaleAliases.ContainsKey($key)) { return $script:GspwLocaleAliases[$key] }
  if ($script:GspwLocaleAliases.ContainsKey($t)) { return $script:GspwLocaleAliases[$t] }
  foreach ($code in $script:GspwLocaleCodes) {
    if ($t -eq $code -or $t -eq $script:GspwLocaleLabels[$code]) { return $code }
  }
  return $null
}

function Get-GspwLocaleLabel {
  param([Parameter(Mandatory = $true)][string]$Code)
  $c = Resolve-GspwLocaleCode $Code
  if (-not $c) { return $Code }
  return $script:GspwLocaleLabels[$c]
}

function Get-GspwLocaleFileName {
  param([Parameter(Mandatory = $true)][string]$Code)
  $c = Resolve-GspwLocaleCode $Code
  if (-not $c) { throw "未知语言代码：$Code" }
  return ("ui.{0}.json" -f $c)
}

function Get-GspwLanguageStatePath {
  param([string]$ProjectRoot = "")
  if (-not [string]::IsNullOrWhiteSpace($ProjectRoot)) {
    $dir = Join-Path $ProjectRoot 'Docs\Current'
    if (-not (Test-Path -LiteralPath $dir)) {
      $dir = $ProjectRoot
    }
    return (Join-Path $dir 'ui-language.json')
  }
  $repo = Get-GspwRepoRootFromLocale
  $dir = Join-Path $repo 'Docs\Current'
  return (Join-Path $dir 'ui-language.json')
}

function Read-GspwLanguageState {
  param([string]$ProjectRoot = "")
  $path = Get-GspwLanguageStatePath -ProjectRoot $ProjectRoot
  if (-not (Test-Path -LiteralPath $path)) { return $null }
  if (-not (Get-Command Read-Utf8File -ErrorAction SilentlyContinue)) {
    $bytes = [System.IO.File]::ReadAllBytes($path)
    $utf8 = New-Object System.Text.UTF8Encoding $false
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191) {
      $raw = $utf8.GetString($bytes, 3, $bytes.Length - 3)
    } else {
      $raw = $utf8.GetString($bytes)
    }
  } else {
    $raw = Read-Utf8File $path
  }
  if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
  try {
    return ($raw | ConvertFrom-Json)
  } catch {
    return $null
  }
}

function Save-GspwLanguageState {
  param(
    [Parameter(Mandatory = $true)][string]$Code,
    [string]$ProjectRoot = "",
    [switch]$WhatIf
  )
  $c = Resolve-GspwLocaleCode $Code
  if (-not $c) { throw "无法保存未知语言：$Code" }
  $path = Get-GspwLanguageStatePath -ProjectRoot $ProjectRoot
  $obj = [ordered]@{
    schema           = 'gspw-ui-language/v1'
    code             = $c
    label            = (Get-GspwLocaleLabel $c)
    confirmed        = $true
    confirmedAt      = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    note             = 'Language must be confirmed each session (or explicitly reuse last). Unconfirmed choice must not proceed.'
  }
  $json = ($obj | ConvertTo-Json -Depth 5)
  if ($WhatIf) {
    Write-Host ("WHATIF：将写入语言状态 {0}" -f $path)
    return $path
  }
  if (-not (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue)) {
    $enc = New-Object System.Text.UTF8Encoding $true
    $dir = Split-Path -Parent $path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
      New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    [System.IO.File]::WriteAllText($path, $json + "`r`n", $enc)
  } else {
    Write-Utf8BomFile -Path $path -Content ($json + "`r`n")
  }
  return $path
}

function Get-GspwUiStrings {
  param(
    [string]$Code = 'zh-Hans',
    [string]$RepoRoot = ""
  )
  $c = Resolve-GspwLocaleCode $Code
  if (-not $c) { $c = 'zh-Hans' }
  if ([string]::IsNullOrWhiteSpace($RepoRoot)) { $RepoRoot = Get-GspwRepoRootFromLocale }
  $file = Join-Path $RepoRoot ('locales\' + (Get-GspwLocaleFileName $c))
  if (-not (Test-Path -LiteralPath $file)) {
    throw ("缺少语言资源文件：{0}" -f $file)
  }
  if (Get-Command Read-Utf8File -ErrorAction SilentlyContinue) {
    $raw = Read-Utf8File $file
  } else {
    $bytes = [System.IO.File]::ReadAllBytes($file)
    $utf8 = New-Object System.Text.UTF8Encoding $false
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191) {
      $raw = $utf8.GetString($bytes, 3, $bytes.Length - 3)
    } else {
      $raw = $utf8.GetString($bytes)
    }
  }
  return ($raw | ConvertFrom-Json)
}

function Format-GspwUiString {
  param(
    [Parameter(Mandatory = $true)][string]$Template,
    [hashtable]$Tokens = @{}
  )
  $s = $Template
  foreach ($k in $Tokens.Keys) {
    $s = $s.Replace(('{' + $k + '}'), [string]$Tokens[$k])
  }
  return $s
}

function Test-GspwYesNo {
  param([string]$InputText)
  if ([string]::IsNullOrWhiteSpace($InputText)) { return $null }
  $t = $InputText.Trim().ToLowerInvariant()
  $yes = @('y', 'yes', 'ok', 'confirm', 'confirmed', '是', '确认', '確定', '好', '네', '확인', '예', 'да', 'д', 'ага', 'подтвердить', 'はい', '確認')
  $no = @('n', 'no', 'cancel', 'again', '否', '不', '重新选择', '重选', '아니', '아니요', '다시', 'нет', 'н', 'выбрать снова', 'いいえ', '選び直す', 'やめる')
  if ($yes -contains $t) { return $true }
  if ($no -contains $t) { return $false }
  if ($t -match '^(确认|確定|사용|подтверд|confirm)') { return $true }
  if ($t -match '^(重新|重选|다시|выбрать|choose|選び)') { return $false }
  return $null
}

function Show-GspwLanguageMenu {
  param(
    [string]$PrefCode = "",
    [object]$Ui = $null
  )
  if ($null -eq $Ui) { $Ui = Get-GspwUiStrings -Code $(if ($PrefCode) { $PrefCode } else { 'zh-Hans' }) }
  Write-Host ''
  Write-Host ('==== {0} ====' -f $Ui.languageSelect.title)
  Write-Host $Ui.languageSelect.prompt
  Write-Host $Ui.languageSelect.optionsHint
  $i = 1
  foreach ($code in $script:GspwLocaleCodes) {
    $mark = ''
    if ($PrefCode -and ((Resolve-GspwLocaleCode $PrefCode) -eq $code)) { $mark = ' *' }
    Write-Host ("  {0}) {1}{2}" -f $i, $script:GspwLocaleLabels[$code], $mark)
    $i++
  }
  Write-Host $Ui.languageSelect.beforeOtherSteps
}

function Confirm-GspwLanguageChoice {
  param(
    [Parameter(Mandatory = $true)][string]$Code,
    [string]$Answer = "",
    [switch]$Interactive
  )
  $c = Resolve-GspwLocaleCode $Code
  if (-not $c) { return $false }
  $ui = Get-GspwUiStrings -Code $c
  $label = Get-GspwLocaleLabel $c
  $prompt = Format-GspwUiString -Template $ui.languageSelect.confirmPrompt -Tokens @{ label = $label }
  Write-Host $prompt
  Write-Host $ui.languageSelect.confirmHint
  $ans = $Answer
  if ($Interactive -and [string]::IsNullOrWhiteSpace($ans)) {
    $ans = Read-Host 'Confirm'
  }
  $yn = Test-GspwYesNo $ans
  if ($yn -eq $true) { return $true }
  if ($yn -eq $false) { return $false }
  return $false
}

function Invoke-GspwLanguageSelect {
  param(
    [string]$ProjectRoot = "",
    [string]$Select = "",
    [string]$Confirm = "",
    [switch]$UseLast,
    [switch]$Interactive,
    [switch]$WhatIf,
    [switch]$ForceAsk
  )
  $state = Read-GspwLanguageState -ProjectRoot $ProjectRoot
  $lastCode = $null
  if ($state -and $state.code) { $lastCode = Resolve-GspwLocaleCode ([string]$state.code) }

  # Explicit reuse of last language still requires confirmation.
  if ($UseLast) {
    if (-not $lastCode) { throw '没有上次确认的语言，无法 -UseLast' }
    $ok = $false
    if (-not [string]::IsNullOrWhiteSpace($Confirm)) {
      $ok = [bool](Confirm-GspwLanguageChoice -Code $lastCode -Answer $Confirm)
    } elseif ($Interactive) {
      $ui = Get-GspwUiStrings -Code $lastCode
      $label = Get-GspwLocaleLabel $lastCode
      Write-Host (Format-GspwUiString -Template $ui.languageSelect.useLastPrompt -Tokens @{ label = $label })
      $ans = Read-Host 'Confirm'
      $ok = [bool](Confirm-GspwLanguageChoice -Code $lastCode -Answer $ans)
    } else {
      throw '使用上次语言时仍须确认：请传 -Confirm Y，或 -Interactive'
    }
    if (-not $ok) {
      Write-Host (Get-GspwUiStrings -Code $(if ($lastCode) { $lastCode } else { 'zh-Hans' })).languageSelect.cancelled
      return $null
    }
    $path = Save-GspwLanguageState -Code $lastCode -ProjectRoot $ProjectRoot -WhatIf:$WhatIf
    Write-Host (Format-GspwUiString -Template (Get-GspwUiStrings -Code $lastCode).languageSelect.saved -Tokens @{ label = (Get-GspwLocaleLabel $lastCode) })
    return @{ Code = $lastCode; Label = (Get-GspwLocaleLabel $lastCode); StatePath = $path; Confirmed = $true }
  }

  $chosen = $null
  if (-not [string]::IsNullOrWhiteSpace($Select)) {
    $chosen = Resolve-GspwLocaleCode $Select
    if (-not $chosen) { throw ("无效语言选择：{0}" -f $Select) }
  } elseif ($Interactive) {
    while ($true) {
      Show-GspwLanguageMenu -PrefCode $lastCode
      $pick = Read-Host 'Language'
      $chosen = Resolve-GspwLocaleCode $pick
      if ($chosen) { break }
      Write-Host (Get-GspwUiStrings -Code 'zh-Hans').languageSelect.invalid
    }
  } elseif ($lastCode -and -not $ForceAsk) {
    # Offer last language but still require confirm — do not silently proceed.
    throw '已有上次语言，但仍须确认。请使用 -UseLast -Confirm Y，或 -Select <code> -Confirm Y，或 -Interactive / -ForceAsk。'
  } else {
    Show-GspwLanguageMenu -PrefCode $lastCode
    throw '必须先选择语言。请使用 -Select <1-5|code> -Confirm Y，或 -Interactive。'
  }

  $confirmed = $false
  if (-not [string]::IsNullOrWhiteSpace($Confirm)) {
    $confirmed = [bool](Confirm-GspwLanguageChoice -Code $chosen -Answer $Confirm)
  } elseif ($Interactive) {
    $confirmed = [bool](Confirm-GspwLanguageChoice -Code $chosen -Interactive)
  } else {
    throw '已选择语言但尚未确认。请传 -Confirm Y 或使用 -Interactive。未确认不得继续。'
  }

  if (-not $confirmed) {
    Write-Host (Get-GspwUiStrings -Code $chosen).languageSelect.cancelled
    return $null
  }

  $path = Save-GspwLanguageState -Code $chosen -ProjectRoot $ProjectRoot -WhatIf:$WhatIf
  $ui = Get-GspwUiStrings -Code $chosen
  Write-Host (Format-GspwUiString -Template $ui.languageSelect.saved -Tokens @{ label = (Get-GspwLocaleLabel $chosen) })
  return @{ Code = $chosen; Label = (Get-GspwLocaleLabel $chosen); StatePath = $path; Confirmed = $true }
}

function Assert-GspwLanguageConfirmed {
  param(
    [string]$ProjectRoot = "",
    [switch]$RequireSessionFlag
  )
  $state = Read-GspwLanguageState -ProjectRoot $ProjectRoot
  if (-not $state -or -not $state.confirmed -or -not $state.code) {
    throw '尚未确认界面语言。请先运行 scripts/Start-LanguageSelect.ps1（选择后必须再确认）。'
  }
  return (Resolve-GspwLocaleCode ([string]$state.code))
}

function Invoke-LocaleSelfTest {
  Write-Host '==== Locale.ps1 SelfTest ===='
  $fail = @()
  if ((Resolve-GspwLocaleCode '2') -ne 'en') { $fail += 'alias 2' }
  if ((Resolve-GspwLocaleCode '한국어') -ne 'ko') { $fail += 'ko label' }
  if ((Resolve-GspwLocaleCode '日本語') -ne 'ja') { $fail += 'ja label' }
  if ((Resolve-GspwLocaleCode 'Русский') -ne 'ru') { $fail += 'ru label' }
  if ((Test-GspwYesNo '确认') -ne $true) { $fail += 'yes' }
  if ((Test-GspwYesNo '重新选择') -ne $false) { $fail += 'no' }
  try {
    $ui = Get-GspwUiStrings -Code 'en'
    if (-not $ui.languageSelect.title) { $fail += 'en strings' }
    $uiKo = Get-GspwUiStrings -Code 'ko'
    if (-not $uiKo.languageSelect.title) { $fail += 'ko strings' }
  } catch {
    $fail += ('load strings: ' + $_.Exception.Message)
  }
  if ($fail.Count -gt 0) {
    Write-Host 'SELFTEST FAIL:'
    foreach ($f in $fail) { Write-Host (' - ' + $f) }
    return $false
  }
  Write-Host 'Locale SELFTEST PASS（no network request was made）'
  return $true
}

# 仅在以 -File 直接运行并带 -SelfTest 时自检；被点源时不执行。
if ($MyInvocation.InvocationName -ne '.' -and $args -contains '-SelfTest') {
  if (Invoke-LocaleSelfTest) { exit 0 } else { exit 1 }
}
