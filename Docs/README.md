# Docs 文档系统

**[简体中文](README.md)** · [English](README.en.md) · [Русский](README.ru.md) · [한국어](README.ko.md) · [日本語](README.ja.md)

| 目录 | 用途 |
|------|------|
| `Architecture/` | 架构与分层说明（含写入权限与证据边界） |
| `Current/` | 仓库级 session-active、仓库指纹、已知缺口 |
| `Templates/` | 可复制模板（字段口径的权威来源之一，服从 AGENTS 与 Architecture） |
| `Plans/` | 计划（`YYYY-MM-DD-` 前缀）；写完必须等待确认 |
| `IterationLogs/` | 迭代日志；每个完成迭代一份独立文件 |
| `Archive/` | 过期计划与日志的归档及索引 |

片子实例文档优先放在各自项目目录；本处模板为权威字段源。

## 冲突时的权威顺序

1. `AGENTS.md`
2. `Docs/Architecture/`
3. `Docs/Current/`
4. `Docs/Plans/`（仅现行未归档计划）
5. `Docs/IterationLogs/`（仅未归档日志）
6. `README.md`

`启动工作流.md` 与 `使用指南.md` 是操作入口，必须服从上述顺序，不得用使用说明悄悄推翻宪法或架构。已归档文件不再作为现行规则，只作历史参考；查阅前先看 `Archive/INDEX.md`。
V4.15 增加情形 P「日常习惯与流程方案」：备份询问已回答后请先输入日常习惯与流程，再选定方案或按我自己输入的流程执行。完成习惯登记或选定方案不等于已定主题。本面板不是 Unity/IMA 官方插件。
