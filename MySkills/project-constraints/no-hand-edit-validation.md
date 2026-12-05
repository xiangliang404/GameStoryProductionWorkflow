# 约束包：no-hand-edit-validation

**[简体中文](no-hand-edit-validation.md)** · [English](no-hand-edit-validation.en.md) · [Русский](no-hand-edit-validation.ru.md) · [한국어](no-hand-edit-validation.ko.md) · [日本語](no-hand-edit-validation.ja.md)

- 禁止手改 `Validate-Workflow.ps1` 的输出、验证记录或门禁生成物，来冒充已经通过。
- 校验失败时，修复的是源文档、声明或脚本本身，然后重新运行脚本。
- 生成的清单草稿可以人工补全缺失字段，但不得把失败改写成成功、把未获取改写成已获取、把未看完改写成已看完。
- 责任方属于「不得由 AI 伪称完成」的项，不能靠改记录消除。
