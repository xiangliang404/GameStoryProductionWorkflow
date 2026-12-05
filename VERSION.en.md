# Version

[简体中文](VERSION.md) · **[English](VERSION.en.md)** · [Русский](VERSION.ru.md) · [한국어](VERSION.ko.md) · [日本語](VERSION.ja.md)

- **Current version**: V4.19 (**pending user confirmation**: at start, first choose and confirm UI language — 简体中文 / English / Русский / 한국어 / 日本語; unconfirmed choice must not continue; five-language docs and `locales/` resources; one script codebase loads five UI string packs. Does not change commentary goals or existing gates)
- **Previous version**: V4.18 (copy reverse-lookup and cover advice) / V4.17 (loose-image attribution) / V4.16 (memory search) / V4.15 (habits & process) / V4.14 (backup & logging, opt-in) / … see Chinese `VERSION.md` for the full chain through V1.
- **Relation**: Keeps the game-story commentary goal. `启动工作流.md` remains the daily entry; `新手引导.md` is the first-import door and cannot override `AGENTS.md`. Language selection is inserted **before** first-run → backup (情形 O) → habits (情形 P) → direction (情形 L). Finishing language confirm ≠ guide done ≠ backup consented ≠ habits registered ≠ direction chosen ≠ topic decided.
- **How to verify**: `scripts/Start-LanguageSelect.ps1 -SelfTest`; declining confirm must not write state; after confirm, `Docs/Current/ui-language.json` exists.
