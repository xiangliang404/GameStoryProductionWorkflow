# 约束包：fact-grading

**[简体中文](fact-grading.md)** · [English](fact-grading.en.md) · [Русский](fact-grading.ru.md) · [한국어](fact-grading.ko.md) · [日本語](fact-grading.ja.md)

- 每条剧情断言必须有 `grade` ∈ {FACT, CANON, INFER, OPINION}
- FACT/CANON 必须有 `evidence_ids`
- INFER/OPINION 口播必须使用提示词白名单（见文案模板）
- 禁止升级分级而不改证据
