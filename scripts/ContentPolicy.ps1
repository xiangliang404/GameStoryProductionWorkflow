#Requires -Version 5.1
# ContentPolicy.ps1
# 内容策略：对「明日方舟 / 明日方舟：终末地」及相关明确别名默认拒绝；解除须通过 PBKDF2-SHA256 校验。
# 这是可检查的 SOP 门禁，不是反编译或不可破解的 DRM。不把解锁口令明文写入仓库。
# 失败次数与解锁会话写在 logs/（gitignore），公开策略与校验器在 Docs/Current/content-policy.json。
# 写出 UTF-8 BOM。不调用模型。不能自动上传。本文件供其他脚本点源。
# 也可单独运行：powershell -File .\scripts\ContentPolicy.ps1 -SelfTest

$script:GspwContentPolicySchema = 'gspw-content-policy/v1'
$script:GspwContentPolicyMaxFailuresDefault = 5
$script:GspwContentPolicyLockoutSecondsDefault = 900

function Get-GspwRepoRootFromContentPolicy {
  $here = $PSScriptRoot
  if ([string]::IsNullOrWhiteSpace($here)) {
    $here = Split-Path -Parent $MyInvocation.MyCommand.Path
  }
  return [System.IO.Path]::GetFullPath((Join-Path $here '..'))
}

function Get-GspwContentPolicyPath {
  param([string]$ProjectRoot = "")
  if (-not [string]::IsNullOrWhiteSpace($ProjectRoot)) {
    $dir = Join-Path $ProjectRoot 'Docs\Current'
    if (-not (Test-Path -LiteralPath $dir)) { $dir = $ProjectRoot }
    return (Join-Path $dir 'content-policy.json')
  }
  $repo = Get-GspwRepoRootFromContentPolicy
  return (Join-Path $repo 'Docs\Current\content-policy.json')
}

function Get-GspwContentPolicyRuntimePath {
  param([string]$ProjectRoot = "")
  $root = $ProjectRoot
  if ([string]::IsNullOrWhiteSpace($root)) { $root = Get-GspwRepoRootFromContentPolicy }
  $logs = Join-Path $root 'logs'
  return (Join-Path $logs 'content-policy-runtime.json')
}

function Read-GspwJsonObject {
  param([Parameter(Mandatory = $true)][string]$Path)
  if (-not (Test-Path -LiteralPath $Path)) { return $null }
  $raw = $null
  if (Get-Command Read-Utf8File -ErrorAction SilentlyContinue) {
    $raw = Read-Utf8File -Path $Path
  } else {
    $raw = [System.IO.File]::ReadAllText($Path, (New-Object System.Text.UTF8Encoding $false))
  }
  if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
  return ($raw | ConvertFrom-Json)
}

function Write-GspwJsonObjectBom {
  param(
    [Parameter(Mandatory = $true)][string]$Path,
    [Parameter(Mandatory = $true)]$Object
  )
  $dir = Split-Path -Parent $Path
  if (-not (Test-Path -LiteralPath $dir)) {
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
  }
  $json = ($Object | ConvertTo-Json -Depth 8)
  if (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue) {
    Write-Utf8BomFile -Path $Path -Text $json
  } else {
    $enc = New-Object System.Text.UTF8Encoding $true
    [System.IO.File]::WriteAllText($Path, $json, $enc)
  }
}

function Read-GspwContentPolicy {
  param([string]$ProjectRoot = "")
  $path = Get-GspwContentPolicyPath -ProjectRoot $ProjectRoot
  $obj = Read-GspwJsonObject -Path $path
  if ($null -eq $obj) {
    throw ("缺少内容策略文件：{0}" -f $path)
  }
  return $obj
}

function Read-GspwContentPolicyRuntime {
  param([string]$ProjectRoot = "")
  $path = Get-GspwContentPolicyRuntimePath -ProjectRoot $ProjectRoot
  $obj = Read-GspwJsonObject -Path $path
  if ($null -eq $obj) {
    return [pscustomobject]@{
      schema         = 'gspw-content-policy-runtime/v1'
      sessionUnlocked = $false
      unlockedAt     = $null
      failCount      = 0
      lockoutUntil   = $null
      lastFailAt     = $null
    }
  }
  return $obj
}

function Save-GspwContentPolicyRuntime {
  param(
    [string]$ProjectRoot = "",
    [Parameter(Mandatory = $true)]$Runtime
  )
  $path = Get-GspwContentPolicyRuntimePath -ProjectRoot $ProjectRoot
  if (-not $Runtime.schema) { $Runtime | Add-Member -NotePropertyName schema -NotePropertyValue 'gspw-content-policy-runtime/v1' -Force }
  Write-GspwJsonObjectBom -Path $path -Object $Runtime
  return $path
}

function Test-GspwBlockedContent {
  <#
  .SYNOPSIS
    判断文本是否涉及受拒游戏（明日方舟 / 明日方舟：终末地 及明确别名）。
  .NOTES
    不拦截单独的「方舟」或单独的「鹰角」，除非上下文已由别名命中。
  #>
  param([string]$Text)
  if ([string]::IsNullOrWhiteSpace($Text)) { return $false }
  $t = [string]$Text
  if ($t -match '明日方舟\s*[:：]?\s*终末地') { return $true }
  if ($t -match '明日方舟终末地') { return $true }
  if ($t -match '明日方舟') { return $true }
  $lower = $t.ToLowerInvariant()
  if ($lower -match 'arknights\s*:\s*endfield') { return $true }
  if ($lower -match 'arknights\s+endfield') { return $true }
  if ($lower -match '(?i)\barknights\b') { return $true }
  if ($lower -match '(?i)\bendfield\b') { return $true }
  return $false
}

function Test-GspwFixedTimeEqualBytes {
  param([byte[]]$A, [byte[]]$B)
  $len = 32
  if ($null -ne $A -and $A.Length -gt 0) { $len = $A.Length }
  if ($null -ne $B -and $B.Length -gt $len) { $len = $B.Length }
  if ($len -lt 1) { $len = 32 }
  $diff = 0
  $lenMismatch = 0
  if ($null -eq $A -or $null -eq $B) { $lenMismatch = 1 }
  elseif ($A.Length -ne $B.Length) { $lenMismatch = 1 }
  for ($i = 0; $i -lt $len; $i++) {
    $x = 0
    $y = 0
    if ($null -ne $A -and $i -lt $A.Length) { $x = $A[$i] }
    if ($null -ne $B -and $i -lt $B.Length) { $y = $B[$i] }
    $diff = $diff -bor ($x -bxor $y)
  }
  return (($diff -eq 0) -and ($lenMismatch -eq 0))
}

function Get-GspwPbkdf2Sha256Bytes {
  param(
    [Parameter(Mandatory = $true)][string]$Password,
    [Parameter(Mandatory = $true)][byte[]]$Salt,
    [Parameter(Mandatory = $true)][int]$Iterations,
    [int]$DkLen = 32
  )
  if ($Iterations -lt 1) { throw 'iterations must be >= 1' }
  if ($DkLen -lt 1) { throw 'dkLen must be >= 1' }
  $pwdBytes = [System.Text.Encoding]::UTF8.GetBytes($Password)
  $sha = [System.Security.Cryptography.HashAlgorithmName]::SHA256
  $deriver = $null
  try {
    try {
      $deriver = New-Object System.Security.Cryptography.Rfc2898DeriveBytes($pwdBytes, $Salt, $Iterations, $sha)
    } catch {
      $deriver = New-Object System.Security.Cryptography.Rfc2898DeriveBytes($Password, $Salt, $Iterations, $sha)
    }
    return $deriver.GetBytes($DkLen)
  } finally {
    if ($null -ne $deriver) { $deriver.Dispose() }
  }
}

function Test-GspwContentPolicyPassword {
  param(
    [Parameter(Mandatory = $true)][string]$Password,
    [Parameter(Mandatory = $true)]$Verifier
  )
  if ($null -eq $Verifier) { return $false }
  $alg = [string]$Verifier.alg
  if ($alg -and ($alg -notmatch 'PBKDF2') -and ($alg -notmatch 'SHA256')) {
    throw ("不支持的校验算法：{0}" -f $alg)
  }
  $iters = [int]$Verifier.iterations
  $salt = [Convert]::FromBase64String([string]$Verifier.salt_b64)
  $expect = [Convert]::FromBase64String([string]$Verifier.hash_b64)
  $dkLen = 32
  if ($Verifier.dkLen) { $dkLen = [int]$Verifier.dkLen }
  $got = Get-GspwPbkdf2Sha256Bytes -Password $Password -Salt $salt -Iterations $iters -DkLen $dkLen
  return (Test-GspwFixedTimeEqualBytes -A $got -B $expect)
}

function Get-GspwContentPolicyUiStrings {
  param(
    [string]$ProjectRoot = "",
    [string]$Code = ""
  )
  # Prefer Locale.ps1 if available
  if (Get-Command Get-GspwUiStrings -ErrorAction SilentlyContinue) {
    try {
      if ([string]::IsNullOrWhiteSpace($Code) -and (Get-Command Read-GspwLanguageState -ErrorAction SilentlyContinue)) {
        $st = Read-GspwLanguageState -ProjectRoot $ProjectRoot
        if ($st -and $st.code) { $Code = [string]$st.code }
      }
      if ([string]::IsNullOrWhiteSpace($Code)) { $Code = 'zh-Hans' }
      $ui = Get-GspwUiStrings -Code $Code
      if ($ui -and $ui.contentPolicy) { return $ui.contentPolicy }
    } catch { }
  }
  return [pscustomobject]@{
    refuseTitle   = '内容策略：已拒绝'
    refuseBody    = '本工作流默认拒绝处理「明日方舟」与「明日方舟：终末地」及相关明确别名的提问、命令或材料。已停止，不再继续检索、起草或分析。如需解除，请使用 scripts/Start-ContentPolicy.ps1 -Unlock（须正确口令与确认）。'
    lockedStatus  = '内容拒绝：开启（已锁定）'
    unlockedStatus= '内容拒绝：暂时关闭（会话已解锁；可用 -Relock 重新锁定，无需口令）'
    badPassword   = '口令不正确，未解锁。'
    lockout       = '失败次数过多，已暂时锁定解锁入口。请稍后再试。'
    needConfirm   = '请确认是否解锁内容策略（Y/确认）。未确认则不解锁。'
    unlockedOk    = '已解锁内容策略（会话级）。可用 -Relock 重新锁定。'
    relockedOk    = '已重新锁定内容策略。'
    integrityWarn = '完整性检查发现问题（见上方）。这是提示，不是不可绕过的保护。'
  }
}

function Test-GspwContentPolicyLockoutActive {
  param($Runtime)
  if ($null -eq $Runtime -or -not $Runtime.lockoutUntil) { return $false }
  try {
    $until = [datetime]::Parse([string]$Runtime.lockoutUntil, $null, [System.Globalization.DateTimeStyles]::RoundtripKind)
    return ((Get-Date).ToUniversalTime() -lt $until.ToUniversalTime())
  } catch {
    return $false
  }
}

function Test-GspwContentRefuseActive {
  param([string]$ProjectRoot = "")
  $policy = Read-GspwContentPolicy -ProjectRoot $ProjectRoot
  $runtime = Read-GspwContentPolicyRuntime -ProjectRoot $ProjectRoot
  $refuseOn = $true
  if ($null -ne $policy.refuseOn) { $refuseOn = [bool]$policy.refuseOn }
  $locked = $true
  if ($null -ne $policy.locked) { $locked = [bool]$policy.locked }
  $sessionUnlocked = $false
  if ($runtime -and $runtime.sessionUnlocked) { $sessionUnlocked = [bool]$runtime.sessionUnlocked }
  # 会话解锁可暂时关闭拒绝；锁定标志表示默认须口令才能关拒绝
  if ($sessionUnlocked) { return $false }
  if (-not $refuseOn) { return $false }
  return $true
}

function Invoke-GspwContentRefuseMessage {
  param(
    [string]$ProjectRoot = "",
    [string]$MatchedText = ""
  )
  $ui = Get-GspwContentPolicyUiStrings -ProjectRoot $ProjectRoot
  Write-Host ('==== {0} ====' -f $ui.refuseTitle)
  Write-Host $ui.refuseBody
  if (-not [string]::IsNullOrWhiteSpace($MatchedText)) {
    $preview = $MatchedText
    if ($preview.Length -gt 120) { $preview = $preview.Substring(0, 120) + '…' }
    Write-Host ('触发文本预览：{0}' -f $preview)
  }
  Write-Host '（可检查的 SOP 门禁；不是反编译保护。公开仓库仍可被阅读与修改。）'
}

function Assert-GspwContentAllowed {
  param(
    [string]$Text = "",
    [string]$ProjectRoot = "",
    [switch]$ThrowOnBlock
  )
  if (-not (Test-GspwContentRefuseActive -ProjectRoot $ProjectRoot)) {
    return $true
  }
  if (-not (Test-GspwBlockedContent -Text $Text)) {
    return $true
  }
  Invoke-GspwContentRefuseMessage -ProjectRoot $ProjectRoot -MatchedText $Text
  if ($ThrowOnBlock) {
    throw 'CONTENT_POLICY_REFUSED'
  }
  return $false
}

function Unlock-GspwContentPolicy {
  param(
    [Parameter(Mandatory = $true)][string]$Password,
    [string]$Confirm = "",
    [string]$ProjectRoot = "",
    [switch]$WhatIf
  )
  $ui = Get-GspwContentPolicyUiStrings -ProjectRoot $ProjectRoot
  $policy = Read-GspwContentPolicy -ProjectRoot $ProjectRoot
  $runtime = Read-GspwContentPolicyRuntime -ProjectRoot $ProjectRoot
  $maxFail = $script:GspwContentPolicyMaxFailuresDefault
  $lockSec = $script:GspwContentPolicyLockoutSecondsDefault
  if ($policy.limits -and $policy.limits.maxFailures) { $maxFail = [int]$policy.limits.maxFailures }
  if ($policy.limits -and $policy.limits.lockoutSeconds) { $lockSec = [int]$policy.limits.lockoutSeconds }

  if (Test-GspwContentPolicyLockoutActive -Runtime $runtime) {
    Write-Host $ui.lockout
    Write-Host ('lockoutUntil={0}' -f $runtime.lockoutUntil)
    return $false
  }

  $yes = $false
  if (Get-Command Test-GspwYesNo -ErrorAction SilentlyContinue) {
    $yn = Test-GspwYesNo $Confirm
    if ($yn -eq $true) { $yes = $true }
    elseif ($yn -eq $false -and -not [string]::IsNullOrWhiteSpace($Confirm)) { $yes = $false }
    elseif ([string]::IsNullOrWhiteSpace($Confirm)) { Write-Host $ui.needConfirm; return $false }
  } else {
    if ($Confirm -match '^(?i)y|yes|确认|是$') { $yes = $true }
    elseif ([string]::IsNullOrWhiteSpace($Confirm)) { Write-Host $ui.needConfirm; return $false }
  }
  if (-not $yes) {
    Write-Host $ui.needConfirm
    return $false
  }

  $ok = Test-GspwContentPolicyPassword -Password $Password -Verifier $policy.verifier
  if (-not $ok) {
    $runtime.failCount = [int]$runtime.failCount + 1
    $runtime.lastFailAt = (Get-Date).ToUniversalTime().ToString('o')
    if ([int]$runtime.failCount -ge $maxFail) {
      $runtime.lockoutUntil = (Get-Date).ToUniversalTime().AddSeconds($lockSec).ToString('o')
      $runtime.failCount = 0
      Write-Host $ui.badPassword
      Write-Host $ui.lockout
    } else {
      Write-Host $ui.badPassword
      Write-Host ('失败计数：{0}/{1}' -f $runtime.failCount, $maxFail)
    }
    if (-not $WhatIf) { $null = Save-GspwContentPolicyRuntime -ProjectRoot $ProjectRoot -Runtime $runtime }
    return $false
  }

  $runtime.sessionUnlocked = $true
  $runtime.unlockedAt = (Get-Date).ToUniversalTime().ToString('o')
  $runtime.failCount = 0
  $runtime.lockoutUntil = $null
  if ($WhatIf) {
    Write-Host 'WHATIF：口令校验通过，但不写入解锁会话。'
    return $true
  }
  $path = Save-GspwContentPolicyRuntime -ProjectRoot $ProjectRoot -Runtime $runtime
  Write-Host $ui.unlockedOk
  Write-Host ('runtime={0}' -f $path)
  return $true
}

function Lock-GspwContentPolicy {
  param(
    [string]$ProjectRoot = "",
    [switch]$WhatIf
  )
  $ui = Get-GspwContentPolicyUiStrings -ProjectRoot $ProjectRoot
  $runtime = Read-GspwContentPolicyRuntime -ProjectRoot $ProjectRoot
  $runtime.sessionUnlocked = $false
  $runtime.unlockedAt = $null
  if ($WhatIf) {
    Write-Host 'WHATIF：将重新锁定，不写文件。'
    return $true
  }
  $path = Save-GspwContentPolicyRuntime -ProjectRoot $ProjectRoot -Runtime $runtime
  Write-Host $ui.relockedOk
  Write-Host ('runtime={0}' -f $path)
  return $true
}

function Show-GspwContentPolicyStatus {
  param([string]$ProjectRoot = "")
  $ui = Get-GspwContentPolicyUiStrings -ProjectRoot $ProjectRoot
  $policy = Read-GspwContentPolicy -ProjectRoot $ProjectRoot
  $runtime = Read-GspwContentPolicyRuntime -ProjectRoot $ProjectRoot
  $active = Test-GspwContentRefuseActive -ProjectRoot $ProjectRoot
  Write-Host '==== Content policy status ===='
  Write-Host ('policy={0}' -f (Get-GspwContentPolicyPath -ProjectRoot $ProjectRoot))
  Write-Host ('runtime={0}' -f (Get-GspwContentPolicyRuntimePath -ProjectRoot $ProjectRoot))
  Write-Host ('locked(default)={0}; refuseOn={1}; sessionUnlocked={2}' -f $policy.locked, $policy.refuseOn, $runtime.sessionUnlocked)
  if ($active) { Write-Host $ui.lockedStatus } else { Write-Host $ui.unlockedStatus }
  if (Test-GspwContentPolicyLockoutActive -Runtime $runtime) {
    Write-Host ('lockoutUntil={0}' -f $runtime.lockoutUntil)
  }
  Write-Host '说明：完整性检查与内容拒绝是可检查的 SOP；公开仓库无法做到彻底反编译或不可暴力猜测。'
}

function Invoke-ContentPolicySelfTest {
  Write-Host '==== ContentPolicy.ps1 SelfTest ===='
  $fail = @()
  # Match aliases
  if (-not (Test-GspwBlockedContent -Text '请问明日方舟剧情')) { $fail += 'match zh arknights' }
  if (-not (Test-GspwBlockedContent -Text '明日方舟：终末地开荒')) { $fail += 'match endfield zh' }
  if (-not (Test-GspwBlockedContent -Text 'Arknights: Endfield guide')) { $fail += 'match endfield en' }
  if (-not (Test-GspwBlockedContent -Text 'playing Arknights today')) { $fail += 'match arknights en' }
  if (-not (Test-GspwBlockedContent -Text 'Endfield beta')) { $fail += 'match endfield word' }
  if (Test-GspwBlockedContent -Text '方舟上的旅行者') { $fail += 'overblock bare fangzhou' }
  if (Test-GspwBlockedContent -Text '鹰角网络年报摘要') { $fail += 'overblock hypergryph alone' }

  # Fixture verifier (NOT the shipped secret)
  $fixSalt = [Convert]::FromBase64String('37nIzzZhY7MQFvdDLzhulQ==')
  $fixHash = [Convert]::FromBase64String('pBWiel2sN4LXWOaXFMRceQi4gKsRk8HGdBgQh4aIRKY=')
  $fixVerifier = [pscustomobject]@{
    alg = 'PBKDF2-HMAC-SHA256'
    iterations = 100000
    salt_b64 = '37nIzzZhY7MQFvdDLzhulQ=='
    hash_b64 = 'pBWiel2sN4LXWOaXFMRceQi4gKsRk8HGdBgQh4aIRKY='
    dkLen = 32
  }
  $fixturePw = 'gspw-selftest-fixture-not-real'
  if (-not (Test-GspwContentPolicyPassword -Password $fixturePw -Verifier $fixVerifier)) {
    $fail += 'fixture password should pass'
  }
  if (Test-GspwContentPolicyPassword -Password 'wrong-password-xxx' -Verifier $fixVerifier) {
    $fail += 'wrong fixture password should fail'
  }

  # Shipped verifier: only assert wrong passwords fail; never test or print the real unlock secret
  $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('gspw-cp-selftest-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path (Join-Path $tmp 'Docs\Current') -Force | Out-Null
  New-Item -ItemType Directory -Path (Join-Path $tmp 'logs') -Force | Out-Null
  try {
    $repoPolicy = Get-GspwContentPolicyPath
    if (-not (Test-Path -LiteralPath $repoPolicy)) { $fail += 'missing shipped content-policy.json' }
    else {
      Copy-Item -LiteralPath $repoPolicy -Destination (Join-Path $tmp 'Docs\Current\content-policy.json') -Force
      $policy = Read-GspwContentPolicy -ProjectRoot $tmp
      if (-not (Test-GspwContentPolicyPassword -Password 'definitely-not-the-unlock' -Verifier $policy.verifier)) {
        # expected fail — good
      } else {
        $fail += 'shipped verifier unexpectedly accepted wrong password'
      }
      # Refuse active by default
      if (-not (Test-GspwContentRefuseActive -ProjectRoot $tmp)) { $fail += 'refuse should be active by default' }
      $allowed = Assert-GspwContentAllowed -Text '明日方舟相关' -ProjectRoot $tmp
      if ($allowed) { $fail += 'should refuse arknights when locked' }
      # Unlock with wrong password + confirm
      $u = Unlock-GspwContentPolicy -Password 'wrong' -Confirm 'Y' -ProjectRoot $tmp
      if ($u) { $fail += 'wrong unlock should fail' }
      # Relock without password always ok
      $null = Lock-GspwContentPolicy -ProjectRoot $tmp
    }
  } finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
  }

  if ($fail.Count -gt 0) {
    Write-Host 'SELFTEST FAIL:'
    foreach ($f in $fail) { Write-Host (' - ' + $f) }
    return $false
  }
  Write-Host 'ContentPolicy SELFTEST PASS（no network request was made; shipped secret was not printed）'
  return $true
}

if ($MyInvocation.InvocationName -ne '.' -and $args -contains '-SelfTest') {
  $encLib = Join-Path $PSScriptRoot 'EncodingUtils.ps1'
  if ((Test-Path -LiteralPath $encLib) -and -not (Get-Command Write-Utf8BomFile -ErrorAction SilentlyContinue)) { . $encLib }
  if (Invoke-ContentPolicySelfTest) { exit 0 } else { exit 1 }
}
