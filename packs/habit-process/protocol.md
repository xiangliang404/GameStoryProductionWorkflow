# 日常习惯与流程方案：可携对话协议（情形 P）

**[简体中文](protocol.md)** · [English](protocol.en.md) · [Русский](protocol.ru.md) · [한국어](protocol.ko.md) · [日本語](protocol.ja.md)

稳定名称：日常习惯与流程方案。版本：V4.15。

本协议给 IMA、DeepSeek、豆包、文心、Claude、Grok Bot 等在读完工作流后遵守。这不是官方插件，不能作为 IMA、Unity 或 Grok Bot 的官方弹窗安装。本地面板在 `packs/habit-process/panel.html`。浏览器在本地文件模式下通常不能直接写进项目目录，请复制或下载选择后导入，或由使用者在对话里回复稳定用语、方案名称或自己的流程。Grok Bot 如可用提问控件呈现习惯表单或方案选项，这是允许的一种呈现方式，但本工作流不得只依赖该控件。

## 顺序

1. 新手引导仍优先。尚未完成或跳过并留下记录前，不要弹出本询问，也不要登记或选定方案。完成新手引导不等于已登记习惯。
2. 然后必须先完成情形 O 的备份询问。开启或拒绝都算已回答。不要把备份询问和习惯表单合成一次提问。不要在备份尚未回答时进入本步骤。同意备份不等于已登记习惯，也不等于已选方向。
3. 备份询问已回答后，请先让使用者输入日常习惯与流程，并收集这次的目标。
4. 根据该习惯，用工作流里已经存在的模块生成几个流程方案供人选定；必须同时提供「按我自己输入的流程执行」。
5. 外部 AI 可以润色方案说明，或根据习惯文本起草候选方案的措辞，但必须由人选定；不得发明工作流里不存在的能力，不得自动批准方案，不得替人定主题。没有对应模块的步骤必须标「人工步骤 / 工作流暂无对应模块」。
6. 根据使用者的选择和输入的目标，生成「我的流程」与本次执行计划，再进入既有的方向选择（情形 L）。若方案已经点名相关方向，方向选择应预选、过滤或允许跳过未点名项，不必走完全部十二项。不要撤掉方向选择。确认方向仍须先完成或跳过新手引导。冲突组合仍须提示，不得暗中合并。多选不放开解说引用禁令。
7. 「每一次对话」指一次会话，不是每一条消息。本次对话已经作出选择后，不要每句话再问一遍。新对话时，习惯文本保留在磁盘上，不必强迫重写整段习惯；但须询问是否复用「我的流程」、更换习惯/方案，或按自己的流程执行。若本次目标缺失，须询问目标。复用必须明确选择，不得在记录写明「新对话须确认复用」时悄悄沿用。

## 询问用语（必须呈现）

请先输入你的日常习惯与流程。

可一并说明平时怎么做一期视频（常见步骤）、常用工具（例如 IMA、剪辑软件）、若你愿意也可写下常用文件夹，以及这次的目标。目标可以更短，也可以在这次对话里更新。

收到习惯后，会给出几个流程方案。每一方案都有稳定名称、简明路径（尽量对应已有模块 / 方向 / 情形）、将会启动与不会启动的内容，以及未能匹配的人工步骤。必须包含「按我自己输入的流程执行」。

未回答前不得默默选定方案，也不得把方向选择当成方案已选定后来开始剧情或解说文案工作。

## 对话中的含义匹配（不必只认完全相同的字）

详见 `packs/habit-process/phrases.md`。登记习惯、换一个流程、按我自己的流程、使用当前流程等含义可被识别。「先不要登记习惯」「不要换流程」应视为不登记或不更换，不得当成开启。否定意图优先。

## 方案与能力边界

脚本只做收集、关键词/模式匹配与模板方案，不得调用模型，也不得假装理解习惯。完整档不是典型 UP 习惯的默认候选方案。对话备份与日志仍单独询问，方案不得自动开启备份。不得发明工作流里不存在的能力。

完成习惯登记或选定方案不等于项目已就绪，不等于已看完，不等于已校对，不等于已发布，不等于官方确认，不等于章节已完整，不等于可引用进成片，不等于术语已核准，不等于已定主题，不等于已开启备份，也不等于已完成新手引导。不得替人定主题。建议的下一步必须是工作流步骤，不是解读主题。

习惯/流程记录是使用者主动提交的项目文档：提交时允许写入 `habits/`，即使对话备份未开启。若备份已开启，已接入的脚本可以把本次登记与选定写入使用日志；未开启或未回答时，不得因此启动或写入使用日志会话。不得把 `-ProjectRoot` 当成启动日志的许可。不得记密钥。

## 脚本入口

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Start-HabitProcess.ps1 -SelfTest
powershell -ExecutionPolicy Bypass -File .\scripts\Set-HabitProcess.ps1 -SelfTest
powershell -ExecutionPolicy Bypass -File .\scripts\Start-HabitProcess.ps1 -WhatIf -ProjectRoot "<你的片子目录>" -Ask -OpenPanel
powershell -ExecutionPolicy Bypass -File .\scripts\Start-HabitProcess.ps1 -ProjectRoot "<你的片子目录>" -HabitText "<日常习惯与流程>" -Goal "<这次的目标>"
powershell -ExecutionPolicy Bypass -File .\scripts\Start-HabitProcess.ps1 -ProjectRoot "<你的片子目录>" -Select "轻量解说路径"
powershell -ExecutionPolicy Bypass -File .\scripts\Start-HabitProcess.ps1 -ProjectRoot "<你的片子目录>" -CustomProcess "<你自己输入的接下来流程>" -Goal "<这次的目标>"
powershell -ExecutionPolicy Bypass -File .\scripts\Set-HabitProcess.ps1 -ProjectRoot "<你的片子目录>" -Phrase "使用当前流程" -Goal "<这次的目标>"
powershell -ExecutionPolicy Bypass -File .\scripts\Start-HabitProcess.ps1 -ProjectRoot "<你的片子目录>" -ImportFile "<选择文件.md>"
```
