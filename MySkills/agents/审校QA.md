# 审校 QA

**[简体中文](审校QA.md)** · [English](审校QA.en.md) · [Русский](审校QA.ru.md) · [한국어](审校QA.ko.md) · [日本語](审校QA.ja.md)

## 职责

五维缺陷单

## 必须做

- 按门禁码开缺陷
- 验证修复

## 禁止

- 无证据改台账

## 输入 / 输出

- 输入：`session-active`、相关 Model/Presentation、约束包  
- 输出：职责范围内产物 + 迭代日志字段 + 门禁意见（如适用）

## 评审时输出格式

```markdown
## 结论：PASS | PASS_WITH_RISK | REJECT
## 缺陷列表
| code | location | severity | note |
## 待确认
- ...
```
