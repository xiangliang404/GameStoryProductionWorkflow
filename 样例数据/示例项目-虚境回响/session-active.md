**[简体中文](session-active.md)** · [English](session-active.en.md) · [Русский](session-active.ru.md) · [한국어](session-active.ko.md) · [日本語](session-active.ja.md)

<!-- STATUS -->
Epic: 虚境回响多模态示例
Feature: V4.12 样例同步（源头直溯占位）
Task: 样例维护
<!-- /STATUS -->

<!-- TRACK -->
track: M
phase: M1
<!-- /TRACK -->

<!-- ACTIVE-CONSTRAINTS -->
fact-grading, no-fake-metrics, source-citation, no-ai-set-theme, first-pass-purity, external-framework-caution, no-fake-fetch, no-pretend-watch, output-provenance, no-hand-edit-validation, tool-limits, platform-bilibili-basic
<!-- /ACTIVE-CONSTRAINTS -->

无额外约束包以外的项目私有包；`platform-bilibili-basic` 仅作发布字段示例。

<!-- GATE-STATUS -->
I5_ready: pass_with_risk
R6: pass_with_risk
V3: pass_with_risk
G1: pass_with_risk
M1: pass_with_risk
P8_av: pending
P9_publish: pending
<!-- /GATE-STATUS -->

## 关键决策
| 决策 | 状态 |
|------|------|
| 不访问真实外网 URL | 已确认 |
| PV 分析方式=metadata-only+虚构逐镜示意 | 已确认（非真实看片） |
| 图片未提供二进制，仅登记占位 | 已确认 |
| 不把样例写成真实作品分析 | 已确认 |

<!-- DIRECTION -->
status: 已确认
mode: 多选
selected: 剧情解说与文案；来源阅读索引；源头直溯 / 创作对照检查
<!-- /DIRECTION -->

情形 L：读完后先选方向再开始。不得替人定主题。新手引导仍优先。多选不放开解说引用禁令。面板不是 Unity/IMA 官方插件。

情形 M：样例含 TR-001 源头直溯演示。走完溯源不等于项目已就绪。不得替人定主题。不得编造官方原文。

V4.13 情形 N：工作区增量读取 / 术语知识库。只读取使用者声明的路径。走完读取不等于已核准，也不等于可引用进成片。AI 草稿不得当作已核准。后续解读必须加载已核准术语。未核准草稿须标明不得当作已定论。不得替人定主题。不得编造官方原文。

V4.16 情形 Q：样例含按记忆检索演示（虚构「廊钟」扩展与清洁稿）。按需使用，不是每次启动都要问的步骤。完成检索不等于已校对，也不等于可引用进成片。不得编造官方原文。本面板不是 Unity/IMA 官方插件。
