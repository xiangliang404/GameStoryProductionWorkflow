# Docs documentation system

[简体中文](README.md) · **[English](README.en.md)** · [Русский](README.ru.md) · [한국어](README.ko.md) · [日本語](README.ja.md)

| Folder | Purpose |
|--------|---------|
| `Architecture/` | Architecture and layering (including write permissions and evidence boundaries) |
| `Current/` | Repo-level session-active, fingerprint, known gaps |
| `Templates/` | Copyable templates (one authority for field definitions; subordinate to AGENTS and Architecture) |
| `Plans/` | Plans (`YYYY-MM-DD-` prefix); stop and wait for confirmation after writing |
| `IterationLogs/` | Iteration logs; one file per completed iteration |
| `Archive/` | Archive and index of expired plans and logs |

Episode/project instance docs belong in each project directory; templates here are the authoritative field source.

## Authority order on conflict

1. `AGENTS.md`
2. `Docs/Architecture/`
3. `Docs/Current/`
4. `Docs/Plans/` (current, unarchived plans only)
5. `Docs/IterationLogs/` (unarchived logs only)
6. `README.md`

`启动工作流.md` and `使用指南.md` are operational entry points and must obey the order above; usage text must not quietly overturn the constitution or architecture. Archived files are historical only; check `Archive/INDEX.md` before consulting them.
V4.15 adds 情形 P “daily habits and process schemes”: after the backup question is answered, ask for daily habits and process first, then choose a scheme or follow the process the user typed. Finishing habit registration or choosing a scheme does **not** mean the topic is decided. This panel is not an official Unity/IMA plugin.
