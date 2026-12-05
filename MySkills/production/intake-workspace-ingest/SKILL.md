# 工作区增量读取（情形 N）

**[简体中文](SKILL.md)** · [English](SKILL.en.md) · [Русский](SKILL.ru.md) · [한국어](SKILL.ko.md) · [日本語](SKILL.ja.md)

当使用者提供计算机本地路径、文件夹，或已登记的项目工作区，且无法一次把全部内容塞进对话时，使用本技能。

## 必须遵守

- 只读取使用者声明的路径，不得整盘扫描
- 增量读取，可继续未读文件（`-Continue`）
- 不得跟随逃出声明根的链接或交接点
- 跳过密钥文件；过大文件标超限；二进制只登记，不假装已做 OCR 或图像分析
- 走完读取不等于已核准，也不等于可引用进成片，更不等于已校对、章节已完整、官方确认或已定主题
- 不覆盖 intake/raw；不能自动上传；不调用模型；不得替人定主题；不得编造官方原文
- 写出 UTF-8 BOM
- 本轨不替代情形 H/I/J/M，但可向术语知识库提供候选词与定位
- 解说引用禁令不放开：记录里只用短摘录+定位

## 步骤

1. 先运行 `scripts/Invoke-WorkspaceIngest.ps1 -SelfTest` 或 `-WhatIf`
2. 用 `-WorkspacePath` 登记声明路径，或沿用 `knowledge/workspaces/workspace-config.md`
3. 去掉 `-WhatIf` 后写入 `intake/derived/workspace/<WorkspaceId>/`
4. 后续用 `-Continue` 继续未读或哈希已变须重读的文件
5. 对照 `Docs/Templates/多模态接入/门禁-工作区增量读取.md`
6. 需要词典时转 `glossary-knowledge-base`

人是最终判断者。脚本只做清单、分块读取与进度，不调用模型。
