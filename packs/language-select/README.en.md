# Language selection panel

[简体中文](README.md) · **[English](README.en.md)** · [Русский](README.ru.md) · [한국어](README.ko.md) · [日本語](README.ja.md)

Required first start step: choose a UI language and confirm. Do not enter post-guide start steps until confirmed.

- Script: `scripts/Start-LanguageSelect.ps1`
- Strings: `locales/ui.*.json`
- Panel: `panel.html` (not an official Unity/IMA plugin)
- State file: project or repo `Docs/Current/ui-language.json`

Last language may be the default, but confirmation (or explicit “use last language”) is still required. Declining confirmation returns to selection.
