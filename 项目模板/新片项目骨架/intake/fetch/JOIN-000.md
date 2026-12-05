# 人工补全文接合记录（骨架）

**[简体中文](JOIN-000.md)** · [English](JOIN-000.en.md) · [Русский](JOIN-000.ru.md) · [한국어](JOIN-000.ko.md) · [日本語](JOIN-000.ja.md)

| 字段 | 值 |
|------|----|
| join_id | JOIN- |
| url_id | U- |
| 日期（Asia/Shanghai） | |
| 原件路径 | intake/raw/...（不得覆盖） |
| 补件路径 | intake/raw/paste/... |
| 补件来源 | 用户粘贴 / 用户上传 TXT / 其他（写明） |
| 上一份末尾（原文摘录） | |
| 补件开头（原文摘录） | |
| 两处能否对上 | 是 / 否（否则保持 PARTIAL） |
| 拼接后路径 | intake/derived/text/... |
| 拼接后完整性核验 | 路径 |
| 状态是否已改为 COMPLETE | 是（核验通过后） / 否 |

禁止在 raw 上覆盖原文。没有接合记录和重新核验，不得把 PARTIAL 改成 COMPLETE。
