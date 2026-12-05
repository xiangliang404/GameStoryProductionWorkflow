# 导出档案：generic（默认）

**[简体中文](generic.md)** · [English](generic.en.md) · [Русский](generic.ru.md) · [한국어](generic.ko.md) · [日本語](generic.ja.md)

不能自动上传。本档案把已校对的剧情正文写成三种本地文件，便于粘贴到任意站点或文档。

## 字段

- `job_id`、`scope`、`section_id`
- `lines[]`：`order`、`section_id`、`speaker`（旁白可空）、`text`、`source`（url/paste/video/screenshots）、`proof_status`

## 输出

- `export/plot.md`：按章/节排列的 Markdown
- `export/plot.txt`：纯文本
- `export/plot.json`：上述字段的 JSON

未校对或缺失的行须保留状态，不得写成已校对完整。不得把选段标成全文。
