# SKILL: team-review（审查）

**[简体中文](SKILL.md)** · [English](SKILL.en.md) · [Русский](SKILL.ru.md) · [한국어](SKILL.ko.md) · [日本語](SKILL.ja.md)

触发：`/story-review`；或一次可验证迭代在验证前后按任务级别执行。审查是默认流程。

## 前置

1. 读项目指纹（作品项目用项目指纹，维护仓库用仓库指纹）
2. 由主 Agent 注入 `ACTIVE-CONSTRAINTS`（无额外包也要写明）
3. 加载 `MySkills/agents/` 中的既有角色卡（禁止跳过，禁止改用外来角色名）

## 维度与角色

沿用本仓库已有角色。键名只为技能内部调用，对外说明使用中文角色名。

| 维度 | 角色 | 焦点 |
|------|------|------|
| fact | 考据员 + 审校QA | 事实分级、证据、版本、来源引用 |
| reading | 解读者 + 审校QA | 初看纯净、是否越权定主题、滚动综合是否被当证据 |
| audiovisual | 视听解读者 + 审校QA | 宣传片 vs canon、时间码、是否假装已看/已分析画面 |
| fusion | 考据员 + 视听解读者 + 审校QA | 跨模态是否能追溯到时间码 / 章节号 / 图片 ID |
| narrative | 叙事编剧 + 审校QA | 大纲/口播一致性、剧透策略 |
| av | 剪辑包装 + 审校QA | 音画/字幕可观察项 |
| rights | 素材管理员 + 审校QA | 来源授权、素材 |
| publish | 发布员 + 制片人 | 交付字段完整性；无数据不得编造 |

材料接入相关问题可请 材料管理员 提供清单与回退说明，但仍由审校QA 归并缺陷。

## 任务级别与范围

- S：只开与本轮产物直接相关的维度（例如一批初看以 reading + fact 为主；一轮 PV 初看以 audiovisual + reading 为主）
- M：默认加上 fact、reading，以及实际碰到的 audiovisual / fusion / narrative 等
- L：与本片已启动轨道相关的维度全开；交付阶段再加 av / rights / publish

## 模式

- **并行**：同时开多维
- **降级顺序**：fact → reading → audiovisual → fusion → narrative → av → rights → publish

宿主不能并行时必须走降级顺序，并写明「顺序审查」。不得假装已经并行。

## 输出

汇总为单一评审报告：总结论、缺陷表（码、位置、严重度、责任方）、是否阻止下游、待人工确认项。
