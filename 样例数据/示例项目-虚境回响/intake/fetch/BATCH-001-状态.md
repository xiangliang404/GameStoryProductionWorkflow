# 获取批次状态（示例）

**[简体中文](BATCH-001-状态.md)** · [English](BATCH-001-状态.en.md) · [Русский](BATCH-001-状态.ru.md) · [한국어](BATCH-001-状态.ko.md) · [日本語](BATCH-001-状态.ja.md)

| 字段 | 值 |
|------|----|
| batch_id | BATCH-001 |
| 日期（Asia/Shanghai） | 2026-11-21 |
| 条目总数 | 3 |
| 处理规则 | 一次一条；每条独立状态 |

| url_id | 方法 | 状态 | 完整性核验 | 备注 |
|--------|------|------|------------|------|
| U-PV | 未获取 | skipped | 未做 | 明确不访问 |
| U-WIKI | raw（拟定，未执行） | skipped | 未做 | 明确不访问；方法仅作演示 |
| U-STORY | 拼接补全 | COMPLETE | intake/fetch/U-STORY-完整性核验.md | 本地摘录 + paste |

## 整批结论

- 全部 COMPLETE：否
- 经人明确接受的 PARTIAL（须写风险）：无
- 仍有 FAILED 或未接受的 PARTIAL：无（其余为明确 skipped，不是失败冒充成功）
- 能否声称整批成功：**否**。不能把「要使用的一条已补全、两条占位未访问」说成全部网址已获取。本轮只声明：实际使用的剧情文本 U-STORY 为 COMPLETE。
