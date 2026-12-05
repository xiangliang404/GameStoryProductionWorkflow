# SKILL: usage-session-log（情形 K / 完整使用日志）

**[简体中文](SKILL.md)** · [English](SKILL.en.md) · [Русский](SKILL.ru.md) · [한국어](SKILL.ko.md) · [日本語](SKILL.ja.md)

在片子项目内保存使用日志：每一次提问、每一次选择，以及能够留存的 AI 思考过程与脚本动作。

**使用日志不替代迭代日志。** 迭代日志仍须按 `Docs/IterationLogs/` 独立撰写，不得用对话记录或本使用日志代替。

## 能自动记什么

- 本机脚本每次运行（参数/选项摘要、WhatIf 还是真执行、开始与结束时间、退出码与结果摘要）会追加到当前会话。若尚无会话且提供了项目根目录，会自动开启并标明「自动开启」。样例和骨架若带有 `.no-auto-session`，自检或校验不会改写演示数据。
- 用 `Add-UsageLog.ps1` 登记的提问、选择、思考过程、结论。
- 生成外部 AI 交接指令时自动记一笔；把回贴（含思考过程）入库时再记一笔。

## 不能自动记什么

**不能自动从 IMA 抓取思考**，也不能从 DeepSeek / 豆包 / 文心窗口里自动抓取隐藏链式思考。若用户未回贴、也未在本机直接调用模型，必须标「思考过程未留存」。**未回贴不得虚构思考。**

## 禁止写入的内容

- 不得记密钥（Cookie / SESSDATA / API 密钥 / 密码）
- 不得把整章剧情正文抓进使用日志（只记动作元数据、短摘要、定位）
- 不能自动上传；使用日志不是解说引用，也不能拿来宣称章节已完整或已看片
- 写出 UTF-8 BOM

## 步骤

1. 运行 `scripts/Start-UsageSession.ps1 -ProjectRoot "<片子目录>"` 开启会话（可先 `-WhatIf` / `-SelfTest`）。
2. 需要记提问、选择或思考时，运行 `scripts/Add-UsageLog.ps1`，`-Type Question|Choice|Thought|Action|Result|PasteBack`。
3. 外部 AI 回贴：把对方按格式写回的「本次提问、用户选择、思考过程与结论」用 `-Type PasteBack -PasteFile` 入库。没有思考过程就标「思考过程未留存」。
4. 日志在 `logs/usage/<SessionId>/`（会话总表 + `entries/`）。对照门禁 `Docs/Templates/多模态接入/门禁-使用日志.md`。

脚本不调用模型，不能自动上传。

V4.14：脚本自动开启使用日志必须同时尊重对话备份同意标志。默认未开启。未同意不得启动或写入备份与日志。使用日志不替代迭代日志。本面板不是 Unity/IMA 官方插件。
