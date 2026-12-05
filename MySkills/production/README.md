# 制作域技能（V4.13）

**[简体中文](README.md)** · [English](README.en.md) · [Русский](README.ru.md) · [한국어](README.ko.md) · [日本語](README.ja.md)

第一次导入先走 `workflow-first-run`（见仓库根目录 `新手引导.md`）。走完引导不等于项目已就绪。完成前验证一律对接 `verification-gate`。门禁技能负责执行清单，不负责改校验输出冒充通过。

## 接入 I
`intake-register` `intake-acquire`（调用 `intake-url-fulltext`，遇剧情视频或页内在播剧情时同时调用 `intake-video-onscreen-text`） `intake-screenshot-excerpt` `intake-plot-fulltext-compile` `intake-chapter-plot-download` `source-wiki-excerpt-index` `source-trace-review` `intake-workspace-ingest` `glossary-knowledge-base` `intake-normalize` `intake-ready-gate`

剧情网址完整获取：`intake-url-fulltext`。MediaWiki/BWiki 优先 raw/API；渲染页须等待、滚动并绕过播放器；每条都要完整性核验。跳过播放器不等于忽略画面上的剧情文字。

画面剧情文字：`intake-video-onscreen-text`。按出字时段提取并核对烧录对白/字幕/旁白/标题卡；抽帧+取字≠看完。

选段截图转写记笔记：`intake-screenshot-excerpt`。由人点选可能重要的段落截图，转写图中文字并记入笔记；不必截每一页；选段不得冒充全文。

外部 AI 指令交接：`external-ai-handoff`。把这句话发给你的 AI 工具，剩下的交给它。这不是官方插件，不能自动写回 IMA，不得替用户定主题。

剧情全文汇编与上架导出：`intake-plot-fulltext-compile`。情形 H。不得把选段标成全文。不能自动上传。只有经人校对并记下首末行核验才能标已校对完整。

整章剧情原文下载与维护：`intake-chapter-plot-download`。情形 I / 原文整理选项。走完下载不等于已校对完整。不能自动上传。这些原文不得再整段贴进口播稿、引用段或解说文案当成引用。

来源阅读索引：`source-wiki-excerpt-index`。情形 J。一条链接对应一段节选。走完提取不等于已校对。不能自动上传。这些节选不得再整段贴进口播稿、引用段或解说文案当成引用。


源头直溯：`source-trace-review`。情形 M。走完溯源不等于项目已就绪。不得编造官方原文。不得替人定主题。

工作区增量读取：`intake-workspace-ingest`。情形 N。只读取使用者声明的路径。走完读取不等于已核准，也不等于可引用进成片。

术语知识库：`glossary-knowledge-base`。情形 N。AI 草稿不得当作已核准。后续解读必须加载已核准术语。未核准草稿须标明不得当作已定论。不得编造官方原文。

## PV V
`pv-ops-card`（须引用画面取字轨） `pv-first-impression` `pv-shot-log`（「镜内文字」指向出字核验表） `pv-audio-log` `pv-av-alignment` `pv-deep-reading`

## 图片 G
`image-batch-register` `image-card-reading` `image-coverage`（画面解读；人点选转写走 `intake-screenshot-excerpt`，不要混成一次视觉深读）

## 融合 M
`multimodal-fusion`

## 意义发现 R（V2）与交付 P（V1）
见既有 `reading-*` 与 bootstrap/gates/voiceover 等。交付门禁：`gate-fact` `gate-narrative` `gate-av` `gate-rights` `gate-publish`。
- `usage-session-log`：情形 K，完整使用日志。使用日志不替代迭代日志。不能自动从 IMA 抓取思考。未回贴不得虚构思考。

## 开工选择（情形 L）

- [workflow-direction-picker](workflow-direction-picker/SKILL.md)：读完后先选方向再开始。不得替人定主题。新手引导仍优先。多选不放开解说引用禁令。面板不是 Unity/IMA 官方插件。目录含「工作区增量读取 / 术语知识库」（情形 N）。
- [intake-workspace-ingest](intake-workspace-ingest/SKILL.md) 与 [glossary-knowledge-base](glossary-knowledge-base/SKILL.md)：情形 N。走完读取不等于已核准。AI 草稿不得当作已核准。后续解读必须加载已核准术语。

- [memory-search-retrieval](memory-search-retrieval/SKILL.md)：情形 Q 按记忆检索、打分、再请你确认（按需）。完成检索不等于已校对。
- [image-attribution-classify](image-attribution-classify/SKILL.md)：情形 R 散图分类与归属文档（按需）。完成散图归属不等于已校对。
- [cover-advice-suggest](cover-advice-suggest/SKILL.md)：情形 S 文案反查与封面建议（按需）。完成封面建议不等于已校对，也不等于已制作封面。不得编造官方原文。不得编造角色形象或官方配色。本面板不是 Unity/IMA 官方插件。
