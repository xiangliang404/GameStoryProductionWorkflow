# 术语知识库（情形 N）

**[简体中文](SKILL.md)** · [English](SKILL.en.md) · [Русский](SKILL.ru.md) · [한국어](SKILL.ko.md) · [日本語](SKILL.ja.md)

当需要为专有名词建立可修订词典，并在后续解读中加载当前对话里没有的已存知识时，使用本技能。可与 `intake-workspace-ingest` 衔接：先增量读取，再抽出候选词条，由人改正后核准。

## 必须遵守

- 词条 Markdown 是人可改正的源头；`index.json` 是可查询索引，不要求 SQLite 或固定 Python 路径
- AI 草稿不得当作已核准。只有人改正或确认后才能改为已核准
- 后续解读必须加载已核准术语。未核准草稿须标明不得当作已定论
- 不得编造官方原文。缺来源标「来源缺失/待补」
- 不得替人定主题。不能把整个工作区一次性塞进提示
- 定义保持简短，用定位回指来源，不得把整段对白贴进词条
- 不能自动上传；不覆盖 intake/raw；不调用模型；写出 UTF-8 BOM
- 多选不放开解说引用禁令

## 协议（AI 起草、人改正）

1. 脚本或对话可按标题、名词清单、人物关系表抽出候选，写成「AI 草稿 / 待填」，不得编造定义
2. 也可经情形 G 外部 AI 交接，把短定义填进标记为 AI 草稿的词条；人再改正
3. 人把状态改为已核准后，运行 `Update-Glossary.ps1 -RebuildIndex`
4. 后续分析、解说、意义发现、源头直溯必须加载已核准术语；若带上草稿，必须标明未核准

## 步骤

1. 先运行 `scripts/Update-Glossary.ps1 -SelfTest` 或 `-WhatIf`
2. 重建索引：`-RebuildIndex`
3. 从工作区候选抽草稿：`-HarvestCandidates -WorkspaceId WS-001`
4. 导出加载包：`-ExportLoadPack -LoadPackId LP-001`（需要草稿时再加 `-IncludeDrafts`）
5. 对照 `Docs/Templates/多模态接入/门禁-术语知识库.md`

人是最终判断者。脚本不得自动把草稿改成已核准。
