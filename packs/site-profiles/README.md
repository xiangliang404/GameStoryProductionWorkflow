# 站点导出档案

**[简体中文](README.md)** · [English](README.en.md) · [Русский](README.ru.md) · [한국어](README.ko.md) · [日本語](README.ja.md)

这里是情形 H 导出上架稿时使用的格式档案，不是任何网站的官方插件或已接通的接口。不能自动上传。

| 档案 | 用途 |
|------|------|
| [generic.md](generic.md) | 默认。导出 Markdown、纯文本和 JSON 结构化正文 |
| [viki.md](viki.md) | 空白填写档。供你按自己工作的游戏网站（你称为 Viki）补上页面字段与手工上架入口。未验证存在一个产品就叫「Viki」的公开 API，因此这里不发明登录、接口或自动发布 |
| [mediawiki-bwiki-plot.md](mediawiki-bwiki-plot.md) | 可选。仅提供公开常见的剧情模板外形作格式参考，不含真实作品正文，也不是对某站方针全文的转载 |

使用：在 `Compile-PlotFulltext.ps1` 中选 `-Profile generic|viki|mediawiki-bwiki-plot`，生成导出草稿后由你手工复制或上传，并填写人工上架记录。
