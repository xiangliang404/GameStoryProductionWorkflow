# 约束：no-fake-fetch

**[简体中文](no-fake-fetch.md)** · [English](no-fake-fetch.en.md) · [Русский](no-fake-fetch.ru.md) · [한국어](no-fake-fetch.ko.md) · [日本語](no-fake-fetch.ja.md)

- 抓取失败、只拿到第一屏、或被播放器打断，都不得勾选或写成已获取全文（`COMPLETE`）
- 禁止绕过登录/付费墙/DRM；禁止用 Cookie、SESSDATA 等未授权方式访问
- 可选的简单公开页探测（如 `Register-LocalMaterials.ps1 -AttemptFetch`）失败必须写原因，且不能冒充维基全文已完整获取
- 没有完整性核验记录，不得在 URL 清单或材料清单上标为已获取
- 批量时不得把「部分成功」说成全部完成
