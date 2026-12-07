# scripts

現在の版は [`../VERSION.md`](../VERSION.md) だけが定義します。

[简体中文](README.md) · [English](README.en.md) · [Русский](README.ru.md) · [한국어](README.ko.md) · **[日本語](README.ja.md)**

GameStoryProductionWorkflow 用の PowerShell 5.1 ヘルパーです。UTF-8 BOM で書き出します。モデルは呼び出しません。自動アップロード不可。パネルは Unity/IMA 公式プラグインではありません。

## 起動順（先に言語）

- `Start-LanguageSelect.ps1` — **必須の第一歩**: 言語（简体中文 / English / Русский / 한국어 / 日本語）を尋ね、選択を再表示して確認を求めます。確認するまで初心者ガイド・バックアップ・習慣・方向選択へ進みません。確認拒否なら選び直し。前回言語は既定候補でも確認が必要（`-UseLast -Confirm Y`）。文字列: `locales/ui.*.json`。パネル: `packs/language-select/panel.html`。
- `Locale.ps1` — UI 文字列の読込、別名、`Docs/Current/ui-language.json` の保存、確認アサート。
- 続いて: `Start-FirstRunGuide.ps1`、`Start-BackupConsent.ps1`（情形 O）、`Start-HabitProcess.ps1`（情形 P）、`Start-DirectionPicker.ps1`（情形 L）、使用ログ（同意時）。

他の Start-* は `-SkipLanguageCheck` または `-SelfTest` 以外では、言語未確認のまま進みません。

## 検証とエンコーディング

- `Validate-Workflow.ps1` — リポジトリ/サンプル/スケルトン検証。
- `EncodingUtils.ps1` — UTF-8 BOM と HTTP バイト復号。

スクリプト一覧の全文は中国語 `README.md` を参照。ハードリミットは不変: 公式原文の捏造禁止、テーマ代決禁止、解説引用は短い抜粋+位置のみ。

## セルフテスト

```powershell
powershell -File .\scripts\Start-LanguageSelect.ps1 -SelfTest
powershell -File .\scripts\Locale.ps1 -SelfTest
```

- `Start-ContentPolicy.ps1` / `Integrity.ps1` — V4.21 content policy + integrity (pending).
