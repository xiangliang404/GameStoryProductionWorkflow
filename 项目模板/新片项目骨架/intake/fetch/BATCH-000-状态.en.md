# Retrieving batch status (bones)

[简体中文](BATCH-000-状态.md) · **[English](BATCH-000-状态.en.md)** · [Русский](BATCH-000-状态.ru.md) · [한국어](BATCH-000-状态.ko.md) · [日本語](BATCH-000-状态.ja.md)

| Field Value
|------|----|
| batch_id | BATCH- |
Date (Asia/Shanghai)
Total number of entries
Rule of treatment One at a time; each independent state

url id Method | Status | Integrity verification | Remarks
|--------|------|------|------------|------|
|U-| COMPLETE / PARTIAL / FAILED / Skipped | path or did not do |

# The whole set of conclusions

- All COMPLETE: Yes/ No
- PARTIAL (must write risks): no / list url id
- There are still FAILED or unaccepted PARTIAL: none/ listing url id
- Whether or not the whole batch can be claimed to have been successful:** only if there is no unresolved failure or part thereof**

In one case or part, "two out of three" cannot be described as complete.
