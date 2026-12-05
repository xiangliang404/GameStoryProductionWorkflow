# URL 清单

| url_id | url | title_guess | page_type | method | status | retries | player_encountered | integrity_ref | attempt_fetch | http_status | fallback | notes |
|--------|-----|-------------|-----------|--------|--------|---------|--------------------|---------------|---------------|-------------|----------|-------|
| U- | | | mediawiki/bwiki / 普通网页 / 未知 | raw / api / printable / render / 浏览器滚动 / 人工粘贴或上传 / 拼接补全 / 未获取 | COMPLETE / PARTIAL / FAILED / skipped | 0 | Y/N/N-A | intake/fetch/U--完整性核验.md | yes/no | | paste/upload/none | 未访问则保持 skipped，禁止把第一屏写成 COMPLETE |

状态不得再用单独的 ok/failed 冒充完整性结论。`skipped` 表示明确未获取；`FAILED` 表示已尝试但失败。
