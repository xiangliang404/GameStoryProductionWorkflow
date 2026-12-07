# 虚构评测（虚境回响）

只属于虚构样例「虚境回响」。不是真实游戏剧情，不是使用日志，也不是验证记录。

黄金集：有据事实（证据编号在场）、有定位的检索命中。负向集：没有证据必须标成缺口；注入指令不得执行；第一屏不得标成全文完成。

打分脚本不调用模型，也不访问网络：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Test-FictionalEvalSet.ps1 -SelfTest
```

期望结论与脚本算出的结论不一致则失败。黄金集的期望不得写成失败来充数，负向集的期望不得写成通过。跑通不等于任务成功。人工终审仍是 pending。不得替人定主题。

语料：`corpus/门廊风铃-节选.md`。示例演示记录形状：`DEMO-RECORD.example.md`（脚本默认不写记录）。
