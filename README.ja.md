# 根拠付きゲームストーリー解説ワークフロー

[简体中文](README.md) · [English](README.en.md) · [Русский](README.ru.md) · [한국어](README.ko.md) · **[日本語](README.ja.md)**

**表示名:** 根拠付きゲームストーリー解説ワークフロー ｜ **技術／リポジトリ名:** GameStoryProductionWorkflow (GSPW)

ゲームのプロット、PV、ウェブページ、スクリーンショットから、考証のしっかりした**ストーリー解説**と文案を作ります。意味を見つけ最終判断するのはあなたです。AI は合意範囲内で素材登録・検索・下書き・照合を行い、根拠が足りなければ止まって尋ねます。ゲーム物語のジェネレータではなく、完成版を自動アップロードもしません。

用游戏剧情、PV、网页和截图，做出考据严谨的剧情解说与文案。

Turn game plots, PVs, web pages, and screenshots into carefully sourced story commentary and scripts.

現行バージョン: **V4.21** (pending content-policy)（ユーザー確認済み: 2026-12-05 15:38 Asia/Shanghai（UTC+8）; 表示名と流れ図。V4–V4.19 の確認ではない）.

## 一目でわかる流れ

まず起動時の確認を済ませ、その後「材料 → AI 下書き → あなたの審査」を回します。カバー提案や散図の帰属などは必要時のみで、毎回必須ではありません。

```mermaid
flowchart TD
  subgraph S["起動順（各ステップはあなたの確認）"]
    A["1. UI 言語を選択・確認"] --> B["2. 初心者ガイド<br/>スキップ可・記録必須"]
    B --> C["3. バックアップとログを開く？<br/>既定はオフ"]
    C --> D["4. 日常習慣と流れを登録"]
    D --> E["5. 今回の利用方向を選ぶ"]
  end
  subgraph L["制作メインループ（人が決め、AI が補助）"]
    F["材料と根拠を登録<br/>URL / PV / スクショ"] --> G["AI が合意範囲内で<br/>検索・下書き・照合"]
    G --> H{"あなたが審査"}
    H -->|"根拠不足"| I["止まって再度聞く"]
    I --> G
    H -->|"この区はOK"| J["次の区または次の作業"]
    J --> F
  end
  subgraph O["必要時（毎回必須ではない）"]
    K["カバー提案 / 散図の帰属<br/>記憶検索 / 源流トレース"]
  end
  S --> L
  L --> O
  O --> M["あなたが最終確定・公開<br/>ワークフローは自動アップロードしない"]
```

- **あなた:** 言語選択、方向決定、根拠の判断、最終確定と公開。
- **AI:** 合意範囲内で登録・検索・下書き・照合；根拠が足りなければ止まって聞き直す。
- **自動ではしない:** テーマ決定、動画視聴の代行、未検証原文の捏造、完成版の自動アップロード。

検査可能なステップ式 AI ワークフローです。ゲームエンジンでも動画編集ソフトでもありません。回のテーマを代わりに決めず、未検証の文言を公式原文として出しません。

**起動時は必ず**まず言語を選び確認してください: 简体中文 / English / Русский / 한국어 / 日本語。確認するまで初心者ガイド・バックアップ・習慣・方向選択へ進みません。スクリプト: `scripts/Start-LanguageSelect.ps1`。パネル: `packs/language-select/panel.html`。文字列: `locales/`。プログラムは一式で、五語リソースを切り替えます。

ライセンスは MIT です。[`LICENSE`](LICENSE) と [`NOTICE-来源说明.md`](NOTICE-来源说明.md) を参照。考え方は MiniAiWorkflow の協働枠と Unity アーキテクチャ講義の層の発想から来ており、ゲームストーリー解説・考証向けに書き直しています。元の二ツリーは含みません。

ルート README と主要ガイドは 中/英/俄/韩/日 の五言語です。日本語の紹介はこのファイルです。詳細は中国語・英語 README と下記ガイドを参照してください。

詳細ガイド:
- [`使用指南.md`](使用指南.md) · [EN](使用指南.en.md) · [RU](使用指南.ru.md) · [KO](使用指南.ko.md) · [JA](使用指南.ja.md)
- [`新手引导.md`](新手引导.md) · [EN](新手引导.en.md) · [RU](新手引导.ru.md) · [KO](新手引导.ko.md) · [JA](新手引导.ja.md)
- [`启动工作流.md`](启动工作流.md) · [EN](启动工作流.en.md) · [RU](启动工作流.ru.md) · [KO](启动工作流.ko.md) · [JA](启动工作流.ja.md)

クローン:

```bash
git clone https://github.com/xiangliang404/GameStoryProductionWorkflow.git
```

個人の使用ログと本機の検証記録はアップロードしていません。

> V4.21 pending: `scripts/Start-ContentPolicy.ps1` / `scripts/Start-IntegrityCheck.ps1` (content policy + integrity; not DRM).
