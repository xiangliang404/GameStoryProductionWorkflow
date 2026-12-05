# GameStoryProductionWorkflow

[简体中文](README.md) · [English](README.en.md) · [Русский](README.ru.md) · [한국어](README.ko.md) · **[日本語](README.ja.md)**

ゲームのプロット、PV、ウェブページ、スクリーンショットから、考証のしっかりしたストーリー解説と文案を作ります。

用游戏剧情、PV、网页和截图，做出考据严谨的剧情解说与文案。

Turn game plots, PVs, web pages, and screenshots into carefully sourced story commentary and scripts.

Превращайте игровой сюжет, PV, веб-страницы и скриншоты в тщательно выверенные сюжетные комментарии и тексты.

現行バージョン: **V4.19**（待用户确认：起動時の言語選択・確認）.

検査可能なステップ式 AI ワークフローです。意味を見つけ、選択し、最終判断するのはあなたです。AI は素材登録、バッチ調査、原文検索・対照を行い、証拠が足りなければ止まって尋ねます。ゲームエンジンでも動画編集ソフトでもありません。回のテーマを代わりに決めず、未検証の文言を公式原文として出しません。

**起動時は必ず**まず言語を選び確認してください: 简体中文 / English / Русский / 한국어 / 日本語。確認するまで初心者ガイド・バックアップ・習慣・方向選択へ進みません。スクリプト: `scripts/Start-LanguageSelect.ps1`。パネル: `packs/language-select/panel.html`。文字列: `locales/`。プログラムは一式で、五語リソースを切り替えます。

ライセンスは MIT です。[`LICENSE`](LICENSE) と [`NOTICE-来源说明.md`](NOTICE-来源说明.md) を参照。考え方は MiniAiWorkflow の協働枠と Unity アーキテクチャ講義の層の発想から来ており、ゲームストーリー解説・考証向けに書き直しています。元の二ツリーは含みません。

ルート README と主要ガイドは 中/英/俄/韩/日 の五言語です。日本語の紹介はこのファイルです。

詳細ガイド:
- [`使用指南.md`](使用指南.md) · [EN](使用指南.en.md) · [RU](使用指南.ru.md) · [KO](使用指南.ko.md) · [JA](使用指南.ja.md)
- [`新手引导.md`](新手引导.md) · [EN](新手引导.en.md) · [RU](新手引导.ru.md) · [KO](新手引导.ko.md) · [JA](新手引导.ja.md)
- [`启动工作流.md`](启动工作流.md) · [EN](启动工作流.en.md) · [RU](启动工作流.ru.md) · [KO](启动工作流.ko.md) · [JA](启动工作流.ja.md)

クローン:

```bash
git clone https://github.com/xiangliang404/GameStoryProductionWorkflow.git
```

個人の使用ログと本機の検証記録はアップロードしていません。
