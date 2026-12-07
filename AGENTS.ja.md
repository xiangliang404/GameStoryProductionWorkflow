---
title: ゲームストーリー解説ワークフロー規則
type: rule
status: active
domain: game-story-video-production
version_source: VERSION.md
---

# AI / 人の協働規則（憲法）

[简体中文](AGENTS.md) · [English](AGENTS.en.md) · [Русский](AGENTS.ru.md) · [한국어](AGENTS.ko.md) · **[日本語](AGENTS.ja.md)**

起動時は**まず** UI 言語を選んで確認します（简体中文 / English / Русский / 한국어 / 日本語；`scripts/Start-LanguageSelect.ps1`）。確認するまで後続の起動順へ進みません。確認拒否なら選び直し。前回言語は既定候補でも確認が必要です。

本文書は V1/V2 の禁止・等級と V3 マルチモーダル、V4 協働ループ・検査可能性を保持し、V4.1–V4.18 のポイントリリースと V4.19 言語選択（待用户确认）を含みます。人は意味の発見者・最終審査。AI は登録・バッチ調査・検索・対照の助手であり、テーマ代決や公式原文の捏造は禁止です。

条項・情形定義・文単位の禁止の全文は中国語 [`AGENTS.md`](AGENTS.md) と英語 [`AGENTS.en.md`](AGENTS.en.md) が権威です。この日本語版は運用要約であり、SOP 意味を薄めないため詳細禁止は権威版に従います。

## 起動順

0. 言語選択・確認 → 1. 新手引导 → 2. 情形 O バックアップ → 3. 情形 P 習慣 → 4. 情形 L 方向 → 日常。情形 Q/R/S は按需。

## 核心禁止（要約）

開いていない資料を確認済みと言わない。解説引用は短い抜粋+位置のみ。自動アップロード・IMA 自動書き戻し禁止。秘密鍵記録禁止。手順完了 ≠ 完成版引用可 ≠ テーマ決定。

現行バージョンは `VERSION.md` だけが定義する。手順を走り切っても課題成功ではない。情形 A–S の測れる成功文は `Docs/Current/情形成功定义.md` にあり、人の最終審査は残す。テーマを代わりに決めない。架空のゴールデン／ネガティブ集は見本「虚境回响」の傍らだけに置く。デモのクイックスタートは明示的な選択であり、既定の経路ではなく、言語確認・初心者ガイド・バックアップ同意・習慣・方向選択を飛ばさない。バックアップとログは既定でオフ。最小実行チェックリストはオンのあとだけ書き、秘密・解除材料・劇情本文を記録しない。開放型エージェントではなく、自動アップロードもしない。

Content policy (V4.21 pending): refuse clear Arknights/Endfield aliases immediately; unlock via `scripts/Start-ContentPolicy.ps1`. Integrity manifest is advisory, not DRM.
