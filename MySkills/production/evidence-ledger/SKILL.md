# SKILL: evidence-ledger

**[简体中文](SKILL.md)** · [English](SKILL.en.md) · [Русский](SKILL.ru.md) · [한국어](SKILL.ko.md) · [日本語](SKILL.ja.md)

## Command

`UpsertEvidenceCommand` → 可能触发 `EvidenceChanged`

证据字段：`evidence_id, source_id, locator, quote_or_desc, game_version, claim_candidates, confidence`

矛盾处理：并排记录，不静默覆盖；在时间线标注 `conflict`。
