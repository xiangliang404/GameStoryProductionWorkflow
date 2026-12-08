#Requires -Version 5.1
# 新情形准入与标准失败包检查。由 Validate-Workflow.ps1 点源。
# 缺成功定义、门禁模板、Validate 码或 known-gaps 则不准升版。
# 不调用模型。不能自动上传。不写死版本号。

function Test-GspwAdmissionLineHitsCode {
  param([string]$Source, [string]$Code)
  if ([string]::IsNullOrWhiteSpace($Code)) { return $false }
  foreach ($line in ($Source -split "`n")) {
    if ($line.Contains($Code) -and (($line -match 'Test-TextHas') -or ($line -match 'Test-FileExists') -or ($line -match 'Write-Check') -or ($line -match "^\s*'"))) {
      return $true
    }
  }
  return $false
}

function Test-GspwCaseAdmission {
  $regPath = Join-Path $ProjectRoot 'Docs/Current/情形准入登记.json'
  if (-not (Test-Path -LiteralPath $regPath)) {
    Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' '缺少情形准入登记，不准升版'
    return
  }
  $tpl = Get-Utf8 (Join-Path $ProjectRoot 'Docs/Plans/模板-新情形准入.md')
  if ($null -eq $tpl) {
    Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' '缺少新情形准入模板，不准升版'
  } else {
    foreach ($need in @('成功定义','门禁模板','Validate','known-gaps','不准升版','人工终审')) {
      if ($tpl -notmatch [regex]::Escape($need)) {
        Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' ('准入模板缺少字段，不准升版：' + $need)
      }
    }
  }
  $reg = $null
  try {
    $reg = (Get-Utf8 $regPath) | ConvertFrom-Json
  } catch {
    Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' '情形准入登记无法解析，不准升版'
    return
  }
  $cases = @($reg.cases)
  if ($cases.Count -lt 19) {
    Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' '情形准入登记未覆盖 A–S，不准升版'
  }
  $success = Get-Utf8 (Join-Path $ProjectRoot 'Docs/Current/情形成功定义.md')
  $gaps = Get-Utf8 (Join-Path $ProjectRoot 'Docs/Current/known-gaps.md')
  $validator = Get-Utf8 (Join-Path $ProjectRoot 'scripts/Validate-Workflow.ps1')
  $ids = @{}
  foreach ($c in $cases) {
    $id = [string]$c.id
    if ([string]$c.human_final_review -ne 'pending') {
      Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' ('人工终审未保留：' + $id)
    }
    $ids[$id] = $true
    $sp = [string]$c.success_phrase
    if (($null -eq $success) -or ($success -notmatch [regex]::Escape($sp))) {
      Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' ('成功定义缺失，不准升版：' + $id)
    }
    $gate = Join-Path $ProjectRoot ([string]$c.gate)
    if (-not (Test-Path -LiteralPath $gate)) {
      Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' ('门禁模板缺失，不准升版：' + $id)
    }
    if (-not (Test-GspwAdmissionLineHitsCode -Source $validator -Code ([string]$c.validate_code))) {
      Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' ('Validate 码未接到检查，不准升版：' + $id)
    }
    $gp = [string]$c.known_gaps_phrase
    if (($null -eq $gaps) -or ($gaps -notmatch [regex]::Escape($gp))) {
      Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' ('known-gaps 缺失，不准升版：' + $id)
    } else {
      Write-Check PASS 'WF-CASE-ADMISSION' '仓库维护' ('admission-ok:' + $id)
    }
  }
  foreach ($letter in @('A','B','C','D','E','F','G','H','I','J','K','L','M','N','O','P','Q','R','S')) {
    if (-not $ids.ContainsKey($letter)) {
      Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' ('登记缺少情形 ' + $letter + '，不准升版')
    }
  }
  $found = @{}
  foreach ($rel in @('AGENTS.md','使用指南.md','VERSION.md','Docs/Current/情形成功定义.md')) {
    $txt = Get-Utf8 (Join-Path $ProjectRoot $rel)
    if ($null -eq $txt) { continue }
    foreach ($m in [regex]::Matches($txt, '情形\s*([A-Z])')) {
      $found[$m.Groups[1].Value] = $true
    }
  }
  foreach ($k in @($found.Keys)) {
    $key = [string]$k
    if ($key -eq 'T') { continue }
    if (-not $ids.ContainsKey($key)) {
      Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' ('不准升版：情形 ' + $key + ' 未完成成功定义、门禁模板、Validate 码与 known-gaps')
    }
  }
  $policy = Get-Utf8 (Join-Path $ProjectRoot 'packs/content-policy/protocol.md')
  if (($null -eq $policy) -or ($policy -notmatch '立即停止')) {
    Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' '内容策略立即停止语句缺失'
  } else {
    Write-Check PASS 'WF-CASE-ADMISSION' '仓库维护' 'content-policy-still-stops'
  }
  $packs = @(
    'Docs/Templates/多模态接入/门禁-文本获取完整.md',
    'Docs/Templates/多模态接入/门禁-源头直溯.md',
    'Docs/Templates/多模态接入/门禁-术语知识库.md',
    'Docs/Templates/多模态接入/门禁-文案反查与封面建议.md',
    'MySkills/production/intake-url-fulltext/SKILL.md',
    'MySkills/production/source-trace-review/SKILL.md',
    'MySkills/production/glossary-knowledge-base/SKILL.md',
    'packs/cover-advice/protocol.md'
  )
  foreach ($rel in $packs) {
    $body = Get-Utf8 (Join-Path $ProjectRoot $rel)
    $ok = $true
    foreach ($need in @('标准失败包','断言','定向重试','降级缺失清单','人工终审')) {
      if (($null -eq $body) -or ($body -notmatch [regex]::Escape($need))) { $ok = $false }
    }
    if ($ok) {
      Write-Check PASS 'WF-CASE-ADMISSION' '仓库维护' ('failure-pack:' + $rel)
    } else {
      Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' ('标准失败包不完整：' + $rel)
    }
  }
  $show = Get-Utf8 (Join-Path $ProjectRoot 'Docs/Current/案例秀.md')
  if (($null -ne $show) -and ($show -match '虚境回响') -and ($show -match '不得替人定主题') -and ($show -match '第一屏')) {
    Write-Check PASS 'WF-CASE-ADMISSION' '仓库维护' 'case-gallery-fictional'
  } else {
    Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' '案例秀未保持虚构样例与人工终审'
  }
  $integ = Get-Utf8 (Join-Path $ProjectRoot 'Docs/Current/集成说明.md')
  if (($null -ne $integ) -and ($integ -match 'SKILL.md') -and ($integ -match 'AGENTS.md') -and ($integ -match '人工粘贴') -and ($integ -match '不是官方插件')) {
    Write-Check PASS 'WF-CASE-ADMISSION' '仓库维护' 'integration-page-manual-paste'
  } else {
    Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' '集成说明未写先读技能与人工粘贴'
  }
  $hand = Get-Utf8 (Join-Path $ProjectRoot 'Docs/Templates/README.md')
  if (($null -ne $hand) -and ($hand -match '我手头有什么')) {
    Write-Check PASS 'WF-CASE-ADMISSION' '仓库维护' 'template-index-by-materials'
  } else {
    Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' '模板目录未按手头材料编排'
  }
  $readme = Get-Utf8 (Join-Path $ProjectRoot 'README.md')
  if (($null -ne $readme) -and ($readme -match 'Windows PowerShell 5.1') -and ($readme -match '只读')) {
    Write-Check PASS 'WF-CASE-ADMISSION' '仓库维护' 'readme-non-windows-boundary'
  } else {
    Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' 'README 未写 Windows PowerShell 5.1 边界'
  }
  if (($null -ne $gaps) -and ($gaps -match '脚本面向 Windows PowerShell 5.1')) {
    Write-Check PASS 'WF-CASE-ADMISSION' '仓库维护' 'known-gaps-non-windows-boundary'
  } else {
    Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' 'known-gaps 未写 Windows PowerShell 5.1 边界'
  }
  $logs = @(Get-ChildItem -LiteralPath (Join-Path $ProjectRoot 'Docs/IterationLogs') -Filter '*失败包与情形准入.md' -File -ErrorAction SilentlyContinue)
  if ($logs.Count -ge 1) {
    $logText = Get-Utf8 $logs[0].FullName
    if (($null -ne $logText) -and ($logText -match '已确认') -and ($logText -match '2026-12-08 Asia/Shanghai')) {
      Write-Check PASS 'WF-CASE-ADMISSION' '仓库维护' 'v425-log-user-confirmed'
    } else {
      Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' 'V4.25 迭代日志未标用户确认'
    }
  } else {
    Write-Check FAIL 'WF-CASE-ADMISSION' '仓库维护' '缺少 V4.25 迭代日志'
  }
}
