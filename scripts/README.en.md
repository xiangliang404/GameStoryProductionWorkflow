# scripts

The current version is defined only in [`../VERSION.md`](../VERSION.md).

[简体中文](README.md) · **[English](README.en.md)** · [Русский](README.ru.md) · [한국어](README.ko.md) · [日本語](README.ja.md)

PowerShell 5.1 helpers for GameStoryProductionWorkflow. Write UTF-8 BOM. Do not call a model. Cannot auto-upload. Panels are not official Unity/IMA plugins.

## Start order (language first)

- `Start-LanguageSelect.ps1` — **Required first step**: ask which UI language is needed (简体中文 / English / Русский / 한국어 / 日本語), show the choice, and require confirmation. Do not enter first-run, backup consent, habit/process, or direction picker until confirmed. Declining confirmation returns to language selection. Last confirmed language may be offered as default but still needs confirm (or `-UseLast -Confirm Y`). Strings: `locales/ui.*.json`. Panel: `packs/language-select/panel.html`.
- `Locale.ps1` — Load UI strings, resolve aliases, save `Docs/Current/ui-language.json`, assert confirmation (dot-sourced by other Start-* scripts).
- `Start-FirstRunGuide.ps1` — First-run guide (after language confirm).
- `Start-BackupConsent.ps1` — 情形 O backup & logging consent.
- `Start-HabitProcess.ps1` / `Set-HabitProcess.ps1` / `HabitProcess.ps1` — 情形 P habits & process.
- `Start-DirectionPicker.ps1` — 情形 L direction picker.
- `Start-UsageSession.ps1` / `UsageLog.ps1` / `Add-UsageLog.ps1` / `Set-UsageBackup.ps1` / `UsageLog-Backup.ps1` / `Add-ConversationBackup.ps1` — usage logging (opt-in).

Other Start-* scripts refuse to proceed without a confirmed language unless `-SkipLanguageCheck` or `-SelfTest`.

## Validation & encoding

- `Validate-Workflow.ps1` — repo/sample/skeleton validation (`-ProjectRoot`, `-Mode auto|repo|project|sample`, optional `-LogFile` UTF-8 BOM).
- `EncodingUtils.ps1` — shared UTF-8 BOM write/read and HTTP byte decoding helpers.

## Intake / research / production helpers

See Chinese `README.md` for the full script list (wiki fetch, chapter plot text, video on-screen text, screenshot excerpts, full-text compile, memory search, source trace, workspace ingest, glossary, image attribution, cover advice, external AI handoff, etc.). Hard limits are unchanged: no inventing official text, no choosing the topic for the user, commentary citations stay short excerpts with locators only.

## Self-test

```powershell
powershell -File .\scripts\Start-LanguageSelect.ps1 -SelfTest
powershell -File .\scripts\Locale.ps1 -SelfTest
```

- `Start-ContentPolicy.ps1` / `Integrity.ps1` — V4.21 content policy + integrity (pending).
