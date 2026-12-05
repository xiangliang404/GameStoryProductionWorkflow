# 约束包：fact-grading

- 每条剧情断言必须有 `grade` ∈ {FACT, CANON, INFER, OPINION}
- FACT/CANON 必须有 `evidence_ids`
- INFER/OPINION 口播必须使用提示词白名单（见文案模板）
- 禁止升级分级而不改证据
