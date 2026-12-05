# 内容策略协议（情形 T / V4.21）

**状态**：待用户确认（V4.21）

## 目的

默认拒绝处理「明日方舟」与「明日方舟：终末地」及相关**明确**别名（含 Arknights、Endfield、Arknights: Endfield 等）的提问、命令、作业主题或材料登记。命中后**立即停止**，不再继续检索、起草或分析。

单独的「方舟」或单独的「鹰角」不自动拦截，除非文本已由上述别名表明是这两款游戏。

## 解锁与重锁

- 解锁：`scripts/Start-ContentPolicy.ps1 -Unlock -Password <口令> -Confirm Y`
- 口令不以明文保存在仓库；仓库内只有 PBKDF2-SHA256 校验参数（salt / iterations / hash）。
- 错误口令会累加失败次数；达到上限后暂时锁定解锁入口（防呆，**不**声称不可暴力破解）。
- 重新锁定：`scripts/Start-ContentPolicy.ps1 -Relock`（**无需**口令）。
- 会话解锁状态写在 `logs/content-policy-runtime.json`（gitignore），不要提交。

## 完整性检查

- 清单：`Docs/Current/integrity-manifest.json`
- 核对：`scripts/Start-IntegrityCheck.ps1`
- 合法修改后更新：`scripts/Update-IntegrityManifest.ps1`
- 这是发现意外改动的提示，**不是**反编译保护；改掉检查器或清单即可跳过。

## 诚实边界

公开仓库与可检查脚本**做不到**彻底反编译、谁都不能改、或短数字口令不可被离线猜测。本门禁是 SOP 与 UX 保护，请勿在对外说明里写成不可破解 DRM。

## 相关入口

- `scripts/ContentPolicy.ps1`（点源库）
- `scripts/Start-ContentPolicy.ps1`
- `scripts/Integrity.ps1` / `Start-IntegrityCheck.ps1` / `Update-IntegrityManifest.ps1`
- `Docs/Current/content-policy.json`
