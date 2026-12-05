# SKILL: 专项约束接线

**[简体中文](SKILL.md)** · [English](SKILL.en.md) · [Русский](SKILL.ru.md) · [한국어](SKILL.ko.md) · [日本語](SKILL.ja.md)

触发：`/story-constraints` 或「接入平台规范/敏感词/品牌用语」。

## 步骤

1. 读 `MySkills/project-constraints/README.md`
2. 整理用户材料为约束包（`id`/`applies_to`/`rules[]`/`examples`）
3. 登记到 `project-constraints/` 并更新索引
4. 写入 `session-active` 的 `ACTIVE-CONSTRAINTS`
5. 主 Agent 在此后每次开工时显式回显 `ACTIVE-CONSTRAINTS`；没有额外包也要写明
6. 后续并行技能由主控注入，子角色不得自行扫目录猜测

## 默认约束包

见 `project-constraints/` 内预置文件。不要为了凑数新增空包；确有项目差异再加专用包。
