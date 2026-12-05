# 门禁：PV 解读

**[简体中文](门禁-PV解读.md)** · [English](门禁-PV解读.en.md) · [Русский](门禁-PV解读.ru.md) · [한국어](门禁-PV解读.ko.md) · [日本語](门禁-PV解读.ja.md)

- [ ] 操作卡分析方式已声明且与产物一致
- [ ] 未在 failed/metadata-only 时勾选逐镜完成
- [ ] OBS/TECH/INF 分层抽检
- [ ] 时间码格式合理
- [ ] 未知技术参数未编造
- [ ] 抽帧未宣称等于看完
- [ ] 抽帧 + 取字未宣称等于看完，也未宣称等于视听解读已完成
- [ ] 若本片有在播剧情或须取画面文字：已启动 `intake-video-onscreen-text`，且未把只处理前几秒 / `PARTIAL` 冒充 `COMPLETE`
- [ ] 逐镜「镜内文字」与出字时段核验表不互相矛盾
- [ ] 未把 ASR 冒充为画面取字
- [ ] 竞争解读未独断定题

结论：PASS / PASS_WITH_RISK / REJECT
