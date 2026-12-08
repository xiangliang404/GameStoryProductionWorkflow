# scripts

当前版本以 [`../VERSION.md`](../VERSION.md) 为准。本文件不另写版本号。

**[简体中文](README.md)** · [English](README.en.md) · [Русский](README.ru.md) · [한국어](README.ko.md) · [日本語](README.ja.md)


- `Start-LanguageSelect.ps1` — **启动第一步**：选择并确认界面语言（简体中文 / English / Русский / 한국어 / 日本語）。未确认不得进入新手引导、备份、习惯或方向选择。可用 `-Interactive`，或 `-Select <1-5|code> -Confirm Y`，或 `-UseLast -Confirm Y`。面板：`packs/language-select/panel.html`。资源：`locales/ui.*.json`。写出 UTF-8 BOM。不调用模型。不能自动上传。本面板不是 Unity/IMA 官方插件。
- `Locale.ps1` — 语言资源加载与确认辅助（供其他脚本点源）。

- `Validate-Workflow.ps1` — 仓库/样例/骨架校验。参数是 `-ProjectRoot` 与 `-Mode auto|repo|project|sample`，以及可选 `-LogFile`（写出 UTF-8 BOM）。不要用无编码的 > 截取校验输出。脚本为 UTF-8 BOM。控制台会设 UTF-8 输出编码。
- `EncodingUtils.ps1` — 共用编码辅助：按原始字节解码 HTTP 响应，写出 UTF-8 BOM，读取兼容带/不带 BOM 的 UTF-8。可被其他脚本点源，也可 `-SelfTest`。不访问真实站点。
- `Register-LocalMaterials.ps1` — 扫描 `intake/raw` 生成材料清单草稿；可选简单 URL 试探。参数含 `-ProjectRoot`、`-Scan`、`-AttemptFetch`。这不是维基或动态页的完整获取，不能代替 `intake-url-fulltext`，也不能代替 `intake-video-onscreen-text` 或 `intake-screenshot-excerpt`。 试探下载按原始字节解码，不要再信任未校对的 Content 字符串。写出 UTF-8 BOM。可用 `-SelfTest` 做本地编码圈证。
- `Get-WikiPageText.ps1` — 对公开 MediaWiki / BWiki 页尝试 raw、API、printable 或 render，并写出完整性字段。参数：`-Url`、`-Title`、`-WikiRoot`、`-OutFile`、`-ProjectRoot`、`-UrlId`、`-Method raw|api|printable|render`、`-MaxRetries`（默认 2，表示最多再试 2 次）、`-RetryDelaySec`、`-RequestIntervalSec`、`-TimeoutSec`、`-WhatIf`、`-SelfTest`。只针对公开页；失败如实记录；不承诺所有站点。不要对需登录页或未授权内容使用。先用 `-SelfTest` 或 `-WhatIf` 检查请求计划。 正文按原始字节解码（RawContentStream），不要再信任未校对的 Content 字符串。
- `Extract-VideoOnscreenText.ps1` — 辅助画面剧情文字提取。检测 PATH 与常见位置中的 ffmpeg/ffprobe（找不到则失败并说明人工导帧回退）；探测字幕轨；按 `-Fps`（默认 8）或 `-AllFrames` 抽帧到 `intake/derived/onscreen-text/<media_id>/`（可用 `-OutDir` 覆盖），不覆盖 `intake/raw` 原视频；写出探测记录、带时间码的帧清单，以及待填或 OCR「待校对」核验表。参数：`-ProjectRoot`、`-MediaId`、`-InputVideo`、`-OutDir`、`-Fps`、`-AllFrames`、`-WhatIf`、`-SelfTest`、`-SkipOcr`、`-TimeoutSec`（默认 120）。有 Tesseract 或已安装的 Python OCR（pytesseract/easyocr）才出自动草稿，且一律标待校对；不要依赖 Microsoft Store 的 WindowsApps python 占位。`-SelfTest` 只在本地生成极短虚构测试片，不会下载真实剧情视频。本脚本不能自动看懂视频，也不能把输出直接标为 COMPLETE。
- `Register-ScreenshotExcerpt.ps1` — 辅助选段截图登记。把人点选的截图复制到 `intake/raw/images`（目标已存在则失败，不覆盖），并在 `intake/derived/excerpts/<excerpt_id>/` 生成登记卡、转写校对卡和写入笔记记录草稿。参数：`-ProjectRoot`、`-ImagePath`、`-ImageId`、`-ExcerptId`、`-Source`、`-SectionId`、`-Reason`、`-OutDir`、`-WhatIf`、`-SelfTest`、`-SkipCopy`。不依赖必须安装的 OCR；未打开图片时转写状态保持「未打开」。`-SelfTest` 只用虚构占位，不访问真实游戏画面。本脚本不能自动写回 IMA，也不能把选段标成某章已完整获取。

`New-ExternalAiHandoff.ps1` — 生成交给 IMA / DeepSeek / 豆包 / 文心等外部 AI 的交接指令、指令卡、回贴记录草稿和本地面板。参数：`-ProjectRoot`、`-Task`、`-Tool ima|deepseek|doubao|wenxin|generic`、`-SectionId`、`-SkillPackPath`、`-OutDir` 或 `-OutFile`、`-HandoffId`、`-NextStep`、`-Copy`、`-ShowPanel`、`-WhatIf`、`-SelfTest`。只生成指令和卡片，不调用任何外部模型。这不是官方插件，不能自动写回 IMA，不得替用户定主题。`-SelfTest` 只用虚构占位。`file://` 下本地面板的剪贴板若不可用，可用 `-Copy`（Set-Clipboard）或全选手动复制。

`Compile-PlotFulltext.ps1` — 情形 H：建立剧情全文汇编作业，可按批登记成套截图（不覆盖 raw），并写出覆盖台账、拼合记录、导出草稿和人工上架记录。参数：`-ProjectRoot`、`-JobId`、`-Scope`、`-SectionId`、`-Source url|paste|video|screenshots`、`-ImageDir`、`-InputPath`、`-Profile generic|viki|mediawiki-bwiki-plot`、`-OutDir`、`-Export`、`-WhatIf`、`-SelfTest`、`-SkipCopy`。不调用外部模型，不能自动上传，不得把选段标成全文。未经人校对不得标已校对完整。未检测到 OCR 时出空白待校对卡；有 OCR 也一律待校对。`-SelfTest` 只用虚构占位，不读取真实游戏截图。

`Start-FirstRunGuide.ps1` — 第一次导入新手引导。打开 `新手引导.md`（可选本地面板），为仓库或片子项目生成进度卡，并用 `-MarkComplete` 或 `-Skip` 写入记录。参数：`-ProjectRoot`、`-OutDir`、`-ShowGuide`、`-MarkComplete`、`-Skip`、`-WhatIf`、`-SelfTest`。不调用外部模型，不能自动上传，不覆盖 `intake/raw`。走完引导不等于项目已就绪。`-SelfTest` 只用虚构占位。

`Get-ChapterPlotText.ps1` — 情形 I / 原文整理选项：按声明范围从公开网站下载一整章剧情原文，并可在 `-Maintain` 下对照上次本地稿（哈希、行数、首末行是否变化）。参数：`-ProjectRoot`、`-ChapterId`、`-Scope`（默认一章）、`-SectionId`、`-JobId`、`-Url` 或 `-WikiRoot`/`-Title`、`-UrlList` 或 `-TitleList` 或 `-ListFile`、可选 `-TocUrl`、`-Method raw|api|printable|render`、`-Maintain`、`-OutDir`、`-MaxRetries`（0–2）、`-WhatIf`、`-SelfTest`。复用 `Get-WikiPageText.ps1`，不使用 Cookie / SESSDATA，不覆盖 `intake/raw` 原文件，不能自动上传，不调用模型。走完下载不等于已校对完整。SelfTest 只用虚构 example.invalid / 虚境回响，不访问真实站点。

`Build-WikiExcerptIndex.ps1` — 情形 J / 来源阅读索引：把公开 Wiki 页或已有本地文本切成「一条链接对应一段 Markdown 节选」的对照阅读索引。参数：`-ProjectRoot`、`-SourceId`、`-IndexId`、`-Url` 或 `-WikiRoot`/`-Title`、可选 `-UrlList`/`-ListFile`、`-HeadingFilter`、`-Method raw|api|printable|render`、`-PasteFile`（人工粘贴回退）、`-EvidenceId`、`-UrlId`、`-OutDir`、`-MaxRetries`（0–2）、`-WhatIf`、`-SelfTest`。优先复用本地 raw 或整章下载文本，否则复用 `Get-WikiPageText.ps1`。不使用 Cookie / SESSDATA，不覆盖 `intake/raw` 原文件，不能自动上传，不调用模型。走完提取不等于已校对。SelfTest 只用虚构 example.invalid / 虚境回响，不访问真实站点。

- `UsageLog.ps1` — 共用使用日志函数，供其他脚本点源。使用日志不替代迭代日志。不能自动从 IMA 抓取思考。未回贴不得虚构思考。不得记密钥。不得把整章剧情正文抓进使用日志。写出 UTF-8 BOM。
- `Start-UsageSession.ps1` — 情形 K：开启使用日志会话。参数：`-ProjectRoot`、`-SessionId`、`-WhatIf`、`-SelfTest`。不能自动上传。
- `Add-UsageLog.ps1` — 追加提问 / 选择 / 思考 / 动作 / 结果 / 回贴。参数：`-ProjectRoot`、`-SessionId`、`-Type Question|Choice|Thought|Action|Result|PasteBack`、`-Text`、`-Source local-script|pasted-back|manual|handoff`、可选 `-PasteFile`、`-WhatIf`、`-SelfTest`。

不依赖必须安装 Python。校验输出必须原样保存，禁止手改冒充已通过。不要用无编码的 > 截取校验输出，请用 `-LogFile` 写出 UTF-8 BOM。新生成的作业产出写出 UTF-8 BOM。使用日志不替代迭代日志。

错误码与责任方会打印在校验结果中。主要责任方：仓库维护 / 项目填写 / 需要人工获取或判断 / 不得由 AI 伪称完成。

- `Start-DirectionPicker.ps1` — 情形 L：使用方向选择。读完后先选方向再开始。不得替人定主题。新手引导仍优先。多选不放开解说引用禁令。面板不是 Unity/IMA 官方插件。参数：`-ProjectRoot`、`-Select`、`-ImportFile` / `-PasteFile`、`-SelectionMode Single|Multi`、`-OpenPanel`、`-List`、`-Change`、`-WhatIf`、`-SelfTest`。确认后写出 UTF-8 BOM 的 `方向选择记录.md`，并更新 `session-active.md`；若已接使用日志则追加 Choice。SelfTest 只用虚构数据，不访问真实站点。

- `Invoke-SourceTrace.ps1` — 情形 M：源头直溯。登记本地上传的作品依据、考据与视频文案，按标题或段落切成 ST-### 条目，对照已有来源台账、证据台账、来源阅读索引与 R4 卡片写出总表、结论与门禁清单。参数：`-ProjectRoot`、`-TraceId`、`-BasisFile`、`-ResearchFile`、`-ScriptFile`、`-ImportDir`、`-OutDir`、`-Change`、`-WhatIf`、`-SelfTest`。不另写爬虫，不调用模型，不调用 Viki API，不覆盖 `intake/raw` 原文件，不能自动上传。不得替人定主题。不得编造官方原文。缺来源标「官方依据不足」或「溯源缺失/待补」。FACT/CANON 符合必须有 evidence_ids。走完溯源不等于项目已就绪。写出 UTF-8 BOM。SelfTest 只用虚构数据，覆盖中文回读、UTF-8 BOM、缺失来源标记，以及没有证据不得声称官方符合。

- `Invoke-WorkspaceIngest.ps1` — 情形 N：工作区增量读取。登记使用者声明的本地路径或工作区，做清单并分批、可继续读取。参数：`-ProjectRoot`、`-WorkspacePath`、`-WorkspaceId`、`-MaxFileBytes`、`-MaxChunkLines`、`-MaxFiles`、`-OutDir`、`-Continue`、`-Change`、`-WhatIf`、`-SelfTest`。只读取使用者声明的路径，不得跟随逃出声明根的链接或交接点，跳过密钥文件，不覆盖 `intake/raw`，不能自动上传，不调用模型。走完读取不等于已核准，也不等于可引用进成片。写出 UTF-8 BOM。SelfTest 覆盖中文回读、UTF-8 BOM、继续未读文件、跳过密钥文件与逃逸路径。
- `Update-Glossary.ps1` — 情形 N：术语知识库。重建 `knowledge/glossary/index.json` 与术语总表，可抽出候选草稿并导出加载包。参数：`-ProjectRoot`、`-WorkspaceId`、`-LoadPackId`、`-RebuildIndex`、`-HarvestCandidates`、`-ExportLoadPack`、`-IncludeDrafts`、`-Continue`、`-Change`、`-WhatIf`、`-SelfTest`。AI 草稿不得当作已核准。后续解读必须加载已核准术语。未核准草稿须标明不得当作已定论。不得编造官方原文。缺来源标「来源缺失/待补」。不能把整个工作区一次性塞进提示。不能自动上传。不覆盖 `intake/raw`。写出 UTF-8 BOM。SelfTest 覆盖中文回读、UTF-8 BOM、草稿不计为已核准、索引重建与加载包规则。
- `KnowledgeUtils.ps1` — 共用辅助：声明路径约束、密钥文件跳过、交接点逃逸检查、哈希与短摘录。可被其他脚本点源，也可 `-SelfTest`。只读取使用者声明的路径。
- `Start-BackupConsent.ps1` — 情形 O：过完新手引导后询问是否开启对话备份与日志。默认未开启。参数：`-ProjectRoot`、`-ConversationId`、`-ImportFile` / `-PasteFile`、`-OpenPanel`、`-Ask`、`-Enable`、`-Decline`、`-NewConversation`、`-WhatIf`、`-SelfTest`。新手引导仍优先。完成新手引导不等于已同意备份。同意备份不等于已选方向。本面板不是 Unity/IMA 官方插件。写出 UTF-8 BOM。不能自动上传。
- `Set-UsageBackup.ps1` — 情形 O：按选择或用语开启/关闭备份与日志。参数：`-ProjectRoot`、`-ConversationId`、`-Phrase`、`-Enable`、`-Decline`、`-Disable`、`-EnableByPhrase`、`-DisableByPhrase`、`-WhatIf`、`-SelfTest`。用语开启只从该时点开始，不得回填。写出 UTF-8 BOM。
- `Add-ConversationBackup.ps1` — 情形 O：在已开启的对话中登记一回合备份。参数：`-ProjectRoot`、`-SessionId`、`-Type`、`-Actor`、`-Source`、`-UserInput`、`-FilesRead`、`-Keywords`、以及既有提问/选择/思考/结果字段、`-WhatIf`、`-SelfTest`。未提供读取文件时记「本次未登记读取文件 / 待补」。未提供关键词时记「未提取/待补」。脚本不得编造关键词。解答重点关键词备份不是解说引用，也不能拿来定主题。使用日志不替代迭代日志。不得记密钥。不得把整章剧情正文抓进使用日志。写出 UTF-8 BOM。
- `UsageLog-Backup.ps1` — 情形 O 共用函数，由 `UsageLog.ps1` 点源。默认未开启。脚本自动开启使用日志必须同时尊重同意标志。
V4.15 增加情形 P「日常习惯与流程方案」：备份询问已回答后请先输入日常习惯与流程，再选定方案或按我自己输入的流程执行。完成习惯登记或选定方案不等于已定主题。本面板不是 Unity/IMA 官方插件。
V4.15 情形 P 脚本：Start-HabitProcess.ps1、Set-HabitProcess.ps1、HabitProcess.ps1。请先输入日常习惯与流程；可按我自己输入的流程执行。完成习惯登记或选定方案不等于已定主题。本面板不是 Unity/IMA 官方插件。
V4.16 增加情形 Q「按记忆检索、打分、再请你确认」：按需使用，不是每次启动都要问的步骤。脚本：WikiClean.ps1、Search-PlotText.ps1、Build-PlotTextIndex.ps1、Set-SearchPick.ps1、PlotTextSearch.ps1。完成检索不等于已校对，也不等于可引用进成片。不得编造官方原文。本面板不是 Unity/IMA 官方插件。

V4.17 增加情形 R「散图分类与归属文档」：按需使用，不是每次启动都要问的步骤。脚本：ImageAttribution.ps1、Register-ImageAttributionBatch.ps1（`-ImageDir` `-BatchId` `-HintText` `-WhatIf` `-SelfTest` `-OpenPanel`）、Set-ImageAttributionPick.ps1（确认这条事件 / 换一个事件查询）。脚本不调用模型，不访问网络；只出清单与归属骨架。完成散图归属不等于已校对，也不等于可引用进成片。不得编造归属或事件。证据不足标未确认或待补。运行登记不得自动启动使用日志会话。本面板不是 Unity/IMA 官方插件。

V4.18 增加情形 S「文案反查与封面建议」：按需使用，不是每次启动都要问的步骤。脚本：CoverAdvice.ps1、Register-CoverAdviceBatch.ps1（`-Mode CopyReverse|CoverCompare|Both|Auto` `-CopyFile` `-CopyText` `-CoverDir` `-Keywords` `-BatchId` `-HintText` `-WhatIf` `-SelfTest` `-OpenPanel`）、Set-CoverAdvicePick.ps1（确认这个封面 / 确认这条设定 / 换一个查询）。脚本不调用模型，不访问网络；只出清单与建议骨架。完成封面建议不等于已校对，不等于可引用进成片，也不等于已制作封面。不得编造官方原文。不得编造角色形象或官方配色。证据不足标未确认或待补。热度只记录实际看到的公开可见指标。工作流不剪辑、不导出成品封面。运行登记不得自动启动使用日志会话。本面板不是 Unity/IMA 官方插件。
- `Start-ContentPolicy.ps1` / `ContentPolicy.ps1` — 情形 T：内容策略。默认拒绝明日方舟/终末地及明确别名；`-ShowStatus` / `-CheckText` / `-Unlock` / `-Relock` / `-SelfTest`。口令不入库。会话状态在 `logs/`。
- `Start-IntegrityCheck.ps1` / `Integrity.ps1` / `Update-IntegrityManifest.ps1` — 关键文件 SHA256 清单核对与更新。不是 DRM。

- `WorkflowVersion.ps1` — 从 VERSION.md 读取当前版本。本脚本不写死版本号。可 `-SelfTest`。
- `Invoke-PublicCi.ps1` — 公开检查入口：`-Target repo|sample|eval|quickstart|checklist`。只覆盖仓库与虚构样例。不写验证记录。
- `Test-FictionalEvalSet.ps1` — 虚构黄金集与负向集。不调用模型，不访问网络。
- `Start-DemoQuickstart.ps1` — 显式演示。未加 `-ConfirmDemo Y` 不开始。不替代正式启动链。可 `-SelfTest`。
- `Add-RunChecklist.ps1` — 仅在备份与日志已开启时写最小运行清单。默认未开启。不得记密钥。不得把整章剧情正文写入。可 `-SelfTest`。
- `CaseAdmission.ps1` — 由 `Validate-Workflow.ps1` 点源。新情形缺成功定义、门禁模板、Validate 码或 known-gaps 则不准升版。不单独写版本号。
