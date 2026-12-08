# scripts

현재 버전은 [`../VERSION.md`](../VERSION.md)에만 있습니다.

[简体中文](README.md) · [English](README.en.md) · [Русский](README.ru.md) · **[한국어](README.ko.md)** · [日本語](README.ja.md)

GameStoryProductionWorkflow용 PowerShell 5.1 도우미입니다. UTF-8 BOM으로 기록합니다. 모델을 호출하지 않습니다. 자동 업로드 불가. 패널은 Unity/IMA 공식 플러그인이 아닙니다.

## 시작 순서（언어 먼저）

- `Start-LanguageSelect.ps1` — **필수 첫 단계**: 언어(简体中文 / English / Русский / 한국어 / 日本語)를 묻고, 선택을 보여 준 뒤 확인을 요구합니다. 확인 전에는 초보 가이드·백업·습관·방향 선택으로 가지 않습니다. 확인 거절 시 다시 선택. 이전 언어는 기본 후보일 뿐 확인 필요(`-UseLast -Confirm Y`). 문자열: `locales/ui.*.json`. 패널: `packs/language-select/panel.html`.
- `Locale.ps1` — UI 문자열 로드, 별칭, `Docs/Current/ui-language.json` 저장, 확인 여부 검사.
- 이어서: `Start-FirstRunGuide.ps1`, `Start-BackupConsent.ps1`(情形 O), `Start-HabitProcess.ps1`(情形 P), `Start-DirectionPicker.ps1`(情形 L), 사용 로그(동의 시).

다른 Start-*는 `-SkipLanguageCheck` 또는 `-SelfTest`가 아니면 언어 확인 없이 진행하지 않습니다.

## 검증·인코딩

- `Validate-Workflow.ps1` — 저장소/샘플/스켈레톤 검증.
- `EncodingUtils.ps1` — UTF-8 BOM 및 HTTP 바이트 디코딩.

전체 스크립트 목록은 중국어 `README.md`를 보세요. 하드 리밋은 그대로입니다: 공식 원문 날조 금지, 주제 대행 금지, 해설 인용은 짧은 발췌+위치만.

## 셀프테스트

```powershell
powershell -File .\scripts\Start-LanguageSelect.ps1 -SelfTest
powershell -File .\scripts\Locale.ps1 -SelfTest
```

- `Start-ContentPolicy.ps1` / `Integrity.ps1` — V4.21 content policy + integrity (pending).
