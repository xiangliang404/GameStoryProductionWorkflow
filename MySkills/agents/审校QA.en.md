# Reviser QA

[简体中文](审校QA.md) · **[English](审校QA.en.md)** · [Русский](审校QA.ru.md) · [한국어](审校QA.ko.md) · [日本語](审校QA.ja.md)

# Duty

Five-dimensional defect list

# Gotta do it

- We're going to open the code.
- Validation and repair.

# Ban

- No proof to change the account.

# Enter / Output

-Input: @@0@, related Model/Provision, binding package
- Output: the product within the scope of the function + the iterative log field + the closed opinion (if applicable)

# Output format during evaluation

```markdown
## 结论：PASS | PASS_WITH_RISK | REJECT
## 缺陷列表
| code | location | severity | note |
## 待确认
- ...
```
