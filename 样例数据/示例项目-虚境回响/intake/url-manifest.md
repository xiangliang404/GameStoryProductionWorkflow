# URL 清单（示例·占位，未抓取真实站点）

**[简体中文](url-manifest.md)** · [English](url-manifest.en.md) · [Русский](url-manifest.ru.md) · [한국어](url-manifest.ko.md) · [日本語](url-manifest.ja.md)

| url_id | url | title_guess | page_type | method | status | retries | player_encountered | integrity_ref | attempt_fetch | http_status | fallback | notes |
|--------|-----|-------------|-----------|--------|--------|---------|--------------------|---------------|---------------|-------------|----------|-------|
| U-PV | https://example.invalid/pv/echo-prologue | 虚境回响序章PV | 普通网页 | 未获取 | skipped | 0 | N-A | | no | | none | 明确不访问 |
| U-WIKI | https://example.invalid/wiki/虚境回响/序章 | 序章维基条目（虚构） | mediawiki/bwiki | raw | skipped | 0 | N-A | | no | | none | 明确不访问；演示应优先走 raw/API，而不是先打开带播放器的阅读页 |
| U-STORY | https://example.invalid/story/ch00 | 序章文本页 | 普通网页 | 拼接补全 | COMPLETE | 0 | N-A | intake/fetch/U-STORY-完整性核验.md | no | | paste | 未访问外网；以本地摘录 + paste 补全为要使用的文本 |

本批不声称「全部网址已在线获取」。本轮实际使用的剧情文本只有 U-STORY（本地补全后 COMPLETE）。
