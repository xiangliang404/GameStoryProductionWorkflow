# SKILL: team-parallel-implement

**[简体中文](SKILL.md)** · [English](SKILL.en.md) · [Русский](SKILL.ru.md) · [한국어](SKILL.ko.md) · [日本語](SKILL.ja.md)

仅当：≥3 个互不依赖模块，且接口契约（字段/ID 规则）已定义。

示例并行写：

- 证据 JSON 条目集 A  
- 人物表条目集 B  
- 分镜表中不依赖未完成文案的已冻结段落  

规则：白名单写入；BLOCKED 立即停止上报；主控集成与校验脚本。
