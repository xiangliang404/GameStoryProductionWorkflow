# scripts

Текущая версия задаётся только в [`../VERSION.md`](../VERSION.md).

[简体中文](README.md) · [English](README.en.md) · **[Русский](README.ru.md)** · [한국어](README.ko.md) · [日本語](README.ja.md)

Вспомогательные скрипты PowerShell 5.1 для GameStoryProductionWorkflow. Пишут UTF-8 BOM. Модель не вызывают. Автозагрузка невозможна. Панели не являются официальными плагинами Unity/IMA.

## Порядок запуска (сначала язык)

- `Start-LanguageSelect.ps1` — **обязательный первый шаг**: спросить язык (简体中文 / English / Русский / 한국어 / 日本語), показать выбор и потребовать подтверждение. Без подтверждения нельзя переходить к гайду новичка, бэкапу, привычкам или выбору направления. Отказ возвращает к выбору языка. Прежний язык можно предложить по умолчанию, но подтверждение всё равно нужно (`-UseLast -Confirm Y`). Строки: `locales/ui.*.json`. Панель: `packs/language-select/panel.html`.
- `Locale.ps1` — загрузка строк, алиасы, запись `Docs/Current/ui-language.json`, проверка подтверждения.
- Далее: `Start-FirstRunGuide.ps1`, `Start-BackupConsent.ps1` (情形 O), `Start-HabitProcess.ps1` (情形 P), `Start-DirectionPicker.ps1` (情形 L), журналы использования (по согласию).

Другие Start-* не продолжают без подтверждённого языка, кроме `-SkipLanguageCheck` или `-SelfTest`.

## Проверка и кодировка

- `Validate-Workflow.ps1` — проверка склада/образца/скелета.
- `EncodingUtils.ps1` — UTF-8 BOM и декодирование HTTP по байтам.

Полный список скриптов — в китайском `README.md`. Жёсткие запреты не меняются: не выдумывать официальный текст, не выбирать тему за пользователя, цитаты в комментарии — только короткие выдержки с локатором.

## Самопроверка

```powershell
powershell -File .\scripts\Start-LanguageSelect.ps1 -SelfTest
powershell -File .\scripts\Locale.ps1 -SelfTest
```

- `Start-ContentPolicy.ps1` / `Integrity.ps1` — V4.21 content policy + integrity (pending).
