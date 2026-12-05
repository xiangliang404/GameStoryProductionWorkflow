# 使用方向选择面板（情形 L）

**[简体中文](README.md)** · [English](README.en.md) · [Русский](README.ru.md) · [한국어](README.ko.md) · [日本語](README.ja.md)

本地面板，用于在 AI 读完工作流之后，先选择本次使用方向，再开始工作。交互上借鉴「左侧分类 + 搜索 + 可点选列表 + 确认后再开始」的逻辑，但**面板不是 Unity/IMA 官方插件**，也不使用任何第三方商标或图标。

- 读完后先选方向再开始
- 不得替人定主题
- 新手引导仍优先。完成新手引导不等于项目已就绪，也不等于已选方向
- 支持单选与多选。多选不放开解说引用禁令
- 目录含「源头直溯 / 创作对照检查」（情形 M）与「工作区增量读取 / 术语知识库」（情形 N）。多选仍不放开解说引用禁令
- 浏览器在 `file://` 下通常不能直接写进项目目录：请用「复制选择 / 下载选择」，再运行 `scripts/Start-DirectionPicker.ps1 -ImportFile`，或直接在对话里回复方向名

打开面板：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Start-DirectionPicker.ps1 -ProjectRoot "你的项目目录" -OpenPanel
```
V4.15 增加情形 P「日常习惯与流程方案」：备份询问已回答后请先输入日常习惯与流程，再选定方案或按我自己输入的流程执行。完成习惯登记或选定方案不等于已定主题。本面板不是 Unity/IMA 官方插件。
