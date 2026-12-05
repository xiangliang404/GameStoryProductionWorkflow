# SKILL: intake-acquire（I2–I3）

**[简体中文](SKILL.md)** · [English](SKILL.en.md) · [Русский](SKILL.ru.md) · [한국어](SKILL.ko.md) · [日本語](SKILL.ja.md)

合法获取剧情文本、页面或其他材料，写入 `intake/raw/` 与材料清单（时间、哈希）。禁止绕过登录墙，禁止覆盖 raw。

## 步骤

1. 读输入登记与 URL 清单，确认本轮要获取的条目。批量则一次一条。
2. 先判断每条的页面类型，再选路径。剧情网址（含 wiki）调用 `intake-url-fulltext`，**不要一上来当普通网页只看第一屏**。
3. MediaWiki / BWiki 优先 `Get-WikiPageText.ps1` 或同等 raw/API 请求；非维基页才走等待、滚动、绕过播放器的浏览器路径。
4. 若条目是本地剧情视频 / PV，或网址获取时遇到在播剧情的播放器，**同时调用** `intake-video-onscreen-text`。页面正文仍按 `intake-url-fulltext` 跳过播放器、取其上下方文本；不得因为已经跳过播放器或页面正文已取全，就省略画面上的剧情文字。
5. 获取结果写入 raw（不覆盖）并更新：URL 清单状态、操作卡、完整性核验、批次状态、材料清单；视频则更新画面文字提取卡与出字核验表。
6. 瞬时失败按 `intake-url-fulltext` 自动再试 1–2 次（中间等待）；仍失败则停止并报告，走人工粘贴/上传回退。视频载体无法合法取得时，画面取字轨记 `FAILED` 或 `PENDING_HUMAN`，请人下载或导出，禁止破解 DRM。
7. 可选的 `Register-LocalMaterials.ps1 -AttemptFetch` 只是对简单公开 URL 的探测，**不能**当作维基全文或动态页已完整获取，也**不能**代替 `intake-video-onscreen-text`。

## 准出

- 每条要使用的剧情网址都有完整性核验，状态为 `COMPLETE`，或经人明确接受的 `PARTIAL` 并写风险。
- 第一屏快照、被播放器打断的半份文本，不得标成已获取全文。
- 每条要使用的剧情视频 / 页内在播剧情，画面文字状态为 `COMPLETE`，或经人明确接受的 `PARTIAL` 并写风险。
- 整批不得在仍有 `FAILED` / 未接受 `PARTIAL` 时宣称全部完成。
