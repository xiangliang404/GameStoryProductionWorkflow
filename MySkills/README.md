# MySkills（V4.14）

**[简体中文](README.md)** · [English](README.en.md) · [Русский](README.ru.md) · [한국어](README.ko.md) · [日本語](README.ja.md)

优先匹配：

| 材料或过程 | 技能前缀或名称 |
|------------|----------------|
| 任意新材料 | `intake-*` |
| 剧情网址/wiki 全文 | `intake-url-fulltext`（由 `intake-acquire` 调用） |
| 播放器/剧情视频画面文字 | `intake-video-onscreen-text`（由 `intake-acquire`、遇播放器时的 `intake-url-fulltext`，以及 PV 操作卡引用） |
| 人点选截图转写记笔记 | `intake-screenshot-excerpt` |
| 交给 IMA / DeepSeek / 豆包 / 文心等 | `external-ai-handoff`（指令交接，不是官方插件，不能自动写回 IMA） |
| 汇编全部剧情文字并导出上架稿 | `intake-plot-fulltext-compile`（情形 H；不得把选段标成全文；不能自动上传） |
| 为 Wiki 维护下载并整理一整章剧情原文 | `intake-chapter-plot-download`（情形 I / 原文整理选项；走完下载不等于已校对完整；不能自动上传） |
| 把 Wiki 链接与原文/原剧情节选一一对应 | `source-wiki-excerpt-index`（情形 J / 来源阅读索引；走完提取不等于已校对；不能自动上传） |
| 对照已上传的作品依据、考据或视频文案 | `source-trace-review`（情形 M / 源头直溯；走完溯源不等于项目已就绪；不得编造官方原文；不能自动上传） |
| 要把本地文件夹或工作区里的文档分批读完，并建立可修订词典 | `intake-workspace-ingest` / `glossary-knowledge-base`（情形 N；走完读取不等于已核准，也不等于可引用进成片；AI 草稿不得当作已核准；后续解读必须加载已核准术语） |
| 对话备份与日志（需开启） | `conversation-backup-log`（情形 O；默认未开启；完成新手引导不等于已同意备份；本面板不是 Unity/IMA 官方插件） |
| PV/视频 URL | `pv-*` |
| 截图批量（画面解读） | `image-*` |
| 混合矛盾 | `multimodal-fusion` |
| 长文本精读 | `reading-*` |
| 第一次导入 / 新手引导 | `workflow-first-run`（走完引导不等于项目已就绪） |
| 计划 / 迭代 / 完成前验证 / 审查 | `planning-flow` `iteration-governor` `verification-gate` `review-loop` |

开工时主 Agent 必须回显 `ACTIVE-CONSTRAINTS`。默认约束包含：`no-ai-set-theme` `first-pass-purity` `external-framework-caution` `no-fake-fetch` `no-pretend-watch` `fact-grading` `source-citation` `no-fake-metrics` `output-provenance` `no-hand-edit-validation` `tool-limits`。没有额外包也要写明。
- production/usage-session-log：完整使用日志（情形 K）

情形 L 使用方向选择见 `production/workflow-direction-picker/SKILL.md`。读完后先选方向再开始。不得替人定主题。新手引导仍优先。多选不放开解说引用禁令。面板不是 Unity/IMA 官方插件。

情形 M 源头直溯见 `production/source-trace-review/SKILL.md`。不得替人定主题。不得编造官方原文。走完溯源不等于项目已就绪。

情形 N 工作区增量读取见 `production/intake-workspace-ingest/SKILL.md`，术语知识库见 `production/glossary-knowledge-base/SKILL.md`。只读取使用者声明的路径。走完读取不等于已核准，也不等于可引用进成片。AI 草稿不得当作已核准。后续解读必须加载已核准术语。不得替人定主题。不得编造官方原文。

情形 O 对话备份与日志见 `production/conversation-backup-log/SKILL.md`。默认未开启。完成新手引导不等于已同意备份。同意备份不等于已选方向。使用日志不替代迭代日志。本面板不是 Unity/IMA 官方插件。
V4.15 增加情形 P「日常习惯与流程方案」：备份询问已回答后请先输入日常习惯与流程，再选定方案或按我自己输入的流程执行。完成习惯登记或选定方案不等于已定主题。本面板不是 Unity/IMA 官方插件。
V4.16 增加情形 Q「按记忆检索、打分、再请你确认」：见 `production/memory-search-retrieval/SKILL.md`。按需使用，不是每次启动都要问的步骤。完成检索不等于已校对，也不等于可引用进成片。不得编造官方原文。本面板不是 Unity/IMA 官方插件。

V4.17 增加情形 R「散图分类与归属文档」：见 `production/image-attribution-classify/SKILL.md`。按需使用，不是每次启动都要问的步骤。完成散图归属不等于已校对，也不等于可引用进成片。不得编造归属或事件。本面板不是 Unity/IMA 官方插件。
