# 画面剧情文字（项目占位）

**[简体中文](README.md)** · [English](README.en.md) · [Русский](README.ru.md) · [한국어](README.ko.md) · [日本語](README.ja.md)

当本项目出现剧情视频、PV 本地文件，或页面里有在播剧情的播放器时，按仓库技能 `intake-video-onscreen-text` 为每个 `media_id` 建一个目录，保存提取卡、出字时段核验表和抽帧结果。

- 原视频放入 `intake/raw/videos/`，不要覆盖。
- 抽帧与核验表放入 `intake/derived/onscreen-text/<media_id>/`。
- 无此类材料时保持本占位即可，不要把状态写成已获取。
