# 工作流地图 V4

**[简体中文](workflow-map.md)** · [English](workflow-map.en.md) · [Русский](workflow-map.ru.md) · [한국어](workflow-map.ko.md) · [日本語](workflow-map.ja.md)

入口：`启动工作流.md` → 验指纹 → 回显约束 → 确认计划（如需）→ 一个可验证迭代。

材料轨：I0–I5 →（可顺序或并行）R0–R6 / V0–V8 / G0–G5 → M0–M2 → P4–P10

过程轨：`planning-flow` → `iteration-governor` → `verification-gate` → `review-loop`

回边：FetchFailed→人工回退；WatchIncomplete→禁止定题与勾完成；跨模态 conflict→回原文/回片；目标变化或假设被证伪→阻塞并等用户。

权威顺序：AGENTS → Architecture → Current → Plans → IterationLogs → README。
