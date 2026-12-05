# SKILL: project-bootstrap

**[简体中文](SKILL.md)** · [English](SKILL.en.md) · [Русский](SKILL.ru.md) · [한국어](SKILL.ko.md) · [日本語](SKILL.ja.md)

## Command

`BootstrapProjectCommand`

## 步骤

1. 复制 `项目模板/新片项目骨架`（其中已含「尚未完成」的新手引导进度卡，请保留）  
2. 若是第一次导入且尚无完成或跳过记录，先请用户阅读工作流仓库根目录的 `新手引导.md`（可用 `scripts/Start-FirstRunGuide.ps1 -ShowGuide`）。走完引导不等于项目已就绪。  
3. 写指纹（名称、绝对路径、游戏、时区 Asia/Shanghai）  
4. 写简报必填字段  
5. 初始化 session-active：阶段 P0  
6. 跑校验脚本（骨架模式）  
7. ⏸ 等待人工确认非目标  

## 准出

指纹路径可解析；简报无「TBD」必填项（允许显式 `待定` 并列入风险）。
