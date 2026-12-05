# SKILL: reading-batch-notes（R1）

**[简体中文](SKILL.md)** · [English](SKILL.en.md) · [Русский](SKILL.ru.md) · [한국어](SKILL.ko.md) · [日本語](SKILL.ja.md)

## 目的
在明确批次范围内，协助逐节初看笔记（代录或整理），不越权定主题。

## 步骤
1. 要求或读取 `模板-AI单次交互任务卡`（无则先建）。
2. `OpenBatchCommand`：写入 batch_id、节列表。
3. 对每节按 `模板-逐节初看笔记` 填字段；AI 代录须标 `ai-assisted`。
4. 拒绝把后见之明写入初看栏。
5. 更新覆盖度表 status=noted。
6. 人确认后 `CommitSectionNoteCommand`。

## 准出
必填字段齐；分层正确；范围未越界。
