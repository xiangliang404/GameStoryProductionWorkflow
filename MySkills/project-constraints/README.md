# 约束包索引（V4）

**[简体中文](README.md)** · [English](README.en.md) · [Русский](README.ru.md) · [한국어](README.ko.md) · [日本語](README.ja.md)

| id | 文件 |
|----|------|
| fact-grading | fact-grading.md |
| no-fake-metrics | no-fake-metrics.md |
| source-citation | source-citation.md |
| platform-bilibili-basic | platform-bilibili-basic.md |
| no-ai-set-theme | no-ai-set-theme.md |
| first-pass-purity | first-pass-purity.md |
| external-framework-caution | external-framework-caution.md |
| no-fake-fetch | no-fake-fetch.md |
| no-pretend-watch | no-pretend-watch.md |
| output-provenance | output-provenance.md |
| no-hand-edit-validation | no-hand-edit-validation.md |
| tool-limits | tool-limits.md |

默认应写入 `ACTIVE-CONSTRAINTS` 的包：除 `platform-bilibili-basic` 仅在面向该平台发布时额外装载外，上表其余包均应可见。没有额外包时也要写明「无额外约束包，仅默认包」。主 Agent 负责注入与回显；子 Agent 不得自行扫描本目录猜测。
