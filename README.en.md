# Evidence-Sourced Game Plot Commentary Workflow
[简体中文](README.md) · **[English](README.en.md)** · [Русский](README.ru.md) · [한국어](README.ko.md) · [日本語](README.ja.md)

At start, first choose and confirm the UI language (简体中文 / English / Русский / 한국어 / 日本語): `scripts/Start-LanguageSelect.ps1`. Do not continue the start sequence until confirmed. Docs are in five languages; scripts share one codebase with `locales/` resources.

**Display name:** Evidence-Sourced Game Plot Commentary Workflow ｜ **Technical / repo name:** GameStoryProductionWorkflow (GSPW)

## About

Turn game plots, PVs, web pages, and screenshots into evidence-sourced story commentary and scripts. Evidence-Sourced Game Plot Commentary Workflow helps you register materials and evidence, then retrieve, draft, and compare only inside an agreed scope—you discover meaning and give the final judgment, and the AI stops when evidence is thin. Startup confirms language first, then first-run guide, backup consent, habits, and direction; on demand: image attribution, cover suggestions, memory search, and source tracing. It does not pick your topic or auto-upload a finished video; copyright stays with the original game companies, and infringement is the user's responsibility.

> The GitHub sidebar About uses a shorter Chinese blurb (≤350 characters) with the same meaning.

Turn game plots, PVs, web pages, and screenshots into carefully sourced story commentary and scripts. You discover meaning and give the final judgment; the AI registers, retrieves, drafts, and challenges within scope, and stops when evidence is thin. It is not a game-story generator and does not auto-publish a finished video.

用游戏剧情、PV、网页和截图，做出考据严谨的剧情解说与文案。

Превращайте игровой сюжет, PV, веб-страницы и скриншоты в тщательно выверенные сюжетные комментарии и тексты.

The current version is defined only in [`VERSION.md`](VERSION.md). This file does not hardcode it. Success table: [`Docs/Current/情形成功定义.en.md`](Docs/Current/情形成功定义.en.md). Opt-in demo: [`Docs/Current/演示快速开始.en.md`](Docs/Current/演示快速开始.en.md).

This is an inspectable, step-by-step AI workflow. You discover meaning, make the choices, and give the final judgment. The AI registers materials, researches them in batches, retrieves original text, compares sources and suggestions, and stops to ask you when the evidence is not enough. It is not a game engine and not a video editor. It will not choose your episode topic for you, and it will not present unverified wording as official original text.

The project is licensed under MIT. See [`LICENSE`](LICENSE) and [`NOTICE-来源说明.md`](NOTICE-来源说明.md) ([EN](NOTICE-来源说明.en.md) · [RU](NOTICE-来源说明.ru.md)). The workflow thinking comes from the MiniAiWorkflow collaboration framework and from the layering ideas of a Unity architecture course, then adapted to game-story commentary and research. This repository does not include those two original source trees.

Root READMEs and the main operational guides are available in Chinese, English, Russian, Korean, and Japanese. This file is the English introduction. The Chinese guide is [`README.md`](README.md); the Russian guide is [`README.ru.md`](README.ru.md). Detailed guides: [`使用指南.md`](使用指南.md) / [`使用指南.en.md`](使用指南.en.md) / [`使用指南.ru.md`](使用指南.ru.md); first-run [`新手引导.md`](新手引导.md) / [`.en`](新手引导.en.md) / [`.ru`](新手引导.ru.md); start [`启动工作流.md`](启动工作流.md) / [`.en`](启动工作流.en.md) / [`.ru`](启动工作流.ru.md); rules [`AGENTS.md`](AGENTS.md) / [`.en`](AGENTS.en.md) / [`.ru`](AGENTS.ru.md); skill [`SKILL.md`](SKILL.md) / [`.en`](SKILL.en.md) / [`.ru`](SKILL.ru.md); notice [`NOTICE-来源说明.md`](NOTICE-来源说明.md) ([EN](NOTICE-来源说明.en.md) · [RU](NOTICE-来源说明.ru.md)) / [`.en`](NOTICE-来源说明.en.md) / [`.ru`](NOTICE-来源说明.ru.md). Many deep templates and iteration logs remain Chinese-only.


## Flow at a glance

A plain-language map: finish the startup confirms first, then loop through materials → AI draft → your review. Cover advice, loose-image attribution, and similar tools are on demand — not required every run.

```mermaid
flowchart TD
  subgraph S["Startup (each step needs your confirm)"]
    A["1. Choose and confirm UI language"] --> B["2. First-run guide<br/>skip OK, must leave a record"]
    B --> C["3. Backup and logging?<br/>default OFF"]
    C --> D["4. Register habits and process"]
    D --> E["5. Pick this session direction"]
  end
  subgraph L["Main loop (you decide, AI assists)"]
    F["Register materials and evidence<br/>URLs / PV / screenshots"] --> G["AI retrieves, drafts, compares<br/>inside the agreed scope"]
    G --> H{"You review"}
    H -->|"Evidence weak"| I["Stop and ask you"]
    I --> G
    H -->|"Section OK"| J["Next section or task"]
    J --> F
  end
  subgraph O["On demand (not every run)"]
    K["Cover advice / image attribution<br/>memory search / source tracing"]
  end
  S --> L
  L --> O
  O --> M["You finalize and publish<br/>workflow never auto-uploads"]
```

- **You (human):** choose language, pick direction, judge evidence, finalize and publish.
- **AI:** register, retrieve, draft, and compare inside the agreed scope; stop and ask when evidence is weak.
- **Never automatic:** deciding your topic, pretending a video was watched, inventing unverified quotes, or uploading a finished video.

## Disclaimer

This workflow is only for conveniently looking up materials. Any copyright infringement is the user's own responsibility. Copyright of obtained information belongs to the original game companies. For opinions and usage feedback about this workflow, add the developer **向量** (Xiangliang)'s QQ: 1129338573. Thanks to Girls' Frontline and Punishing: Gray Raven players, UP creators, and other creators for their help and feedback in developing this workflow.

Full five-language text: [`声明.md`](声明.md) / [`声明.en.md`](声明.en.md) ([RU](声明.ru.md) · [KO](声明.ko.md) · [JA](声明.ja.md)). Provenance: [`NOTICE-来源说明.md`](NOTICE-来源说明.md).

## What it can do

- **First-run tutorial**: See what the workflow can and cannot do, and how to take the first step, before regular work begins.
- **Ingest many kinds of material**: Plot URLs, PVs / story videos, screenshots you choose, and on-screen text from videos can all be registered into a project.
- **Organize and read original text**: Build a reading index for wiki-style sources (one link to one excerpt you can actually read). When you maintain plot text on a site, you can also download a full chapter. This is a materials-organization option; it does not lift the ban on pasting entire stretches of dialogue as commentary citations.
- **Find original text from memory**: Even if you only remember the gist, or a few characters are different, the workflow can search already ingested materials. If one result is clearly ahead, it is offered first; if several are close, it stops and lets you choose. If nothing matches, it says so honestly and does not invent a quote.
- **Source tracing**: Take your creative references, research notes, and video script, and compare them with official settings, plot clues, meaning tendencies, real-world cultural background, and possible internet memes, then give conformity checks and suggestions.
- **Read a workspace gradually and build a glossary**: Read declared local paths in batches. The AI may draft glossary entries, but later interpretation may treat them as known knowledge only after you approve them.
- **Classify scattered images and write attribution**: For a pile of loose images, record time, website or group, the credited publisher, and the related event. Unverified items are marked unconfirmed or to-be-filled; sources are never invented.
- **Script reverse-lookup and cover advice**: From an already written video script, look up public wiki pages for settings and character appearances, then suggest cover elements, composition, and color. You can also compare several cover versions, this episode's keywords, and public heat or audience information actually seen on Bilibili or Douyin. These are packaging suggestions only: the workflow will not pick the finished-video cover for you, and it does not produce a finished cover.
- **Hand off to other AI tools**: Generate handoff notes for tools such as IMA, DeepSeek, Doubao, or Ernie. This is not an official plugin for those products, and it cannot write back into their notes automatically.
- **Content policy (ON by default)**: Clear Arknights / Endfield (明日方舟 / 明日方舟：终末地) topics are refused immediately. Unlock via `scripts/Start-ContentPolicy.ps1` (password + confirm); relock needs no password. Inspectable SOP—not anti-decompile DRM.
- **Integrity manifest**: Startup can verify `Docs/Current/integrity-manifest.json`. Regenerate after legitimate edits. Editing the checker bypasses it.
- **Validation and logs**: Scripts can check that the workflow documents and samples are complete. Conversation backup and usage logs are off by default and start only if you explicitly turn them on.

The full feature guide is [`使用指南.md`](使用指南.md) (Chinese). The current version notes are in [`VERSION.md`](VERSION.md).

## What it will not do

- It will not decide this episode's topic for you.
- It will not invent official text, character appearances, official colors, view counts, or audience profiles that were not actually found or seen.
- It will not bypass login walls, paywalls, or DRM, and it will not store cookies, SESSDATA, or API keys.
- It will not automatically watch a whole video, upload to a website, edit footage, or export a finished cover.
- Finishing the tutorial, a search, an attribution pass, or cover advice does not mean the text has been proofread, may be cited in a finished video, that the project is ready, or that anything has been published.

## How to use it

### 1. Get the workflow

```bash
git clone https://github.com/xiangliang404/GameStoryProductionWorkflow.git
```

The repository is mainly used on Windows. The scripts target Windows PowerShell 5.1. Docs and skills can be read elsewhere; running scripts needs Windows or a compatible PowerShell. The scripts are not being rewritten for every operating system. After cloning, open this repository folder directly. Do not modify any neighboring original materials such as `MiniAiWorkflow-main` or the Unity architecture course notes, if they happen to sit beside it.

### 2. First time you open it

1. Read [`新手引导.md`](新手引导.md) first (the first-run guide) to see what the workflow can and cannot do.
2. Then start with [`启动工作流.md`](启动工作流.md) (how to start). Finishing the guide does not mean the project is ready.
3. At the beginning of every new conversation, you will be asked whether to turn on conversation backup and logs (off by default; either enabling or declining counts as an answer).
4. Then enter your usual habits and process, and either pick a proposed scheme or follow a process you write yourself. The workflow will not silently pick a scheme for you.
5. Next, choose this session's direction, such as story commentary, PV reading, research, full-text maintenance, memory search, image attribution, or cover advice. You may select one or several, but multiple selections still do not lift the citation ban.

Memory search, image attribution, and cover advice are on-demand tools. They are not required steps every time you start.

### 3. Start from the materials you already have

Open the opening-situation table in [`使用指南.md`](使用指南.md) and match it to what you have now: only a PV URL, a plot URL, screenshots, a full chapter to maintain, a half-remembered line to search, or covers that need advice. Each case points to the matching steps.

Common scripts are in `scripts/`. To check that this workflow is complete:

```powershell
.\scripts\Validate-Workflow.ps1 -Mode repo
```

To register a cover-advice batch (the script only writes a job skeleton; it does not go online or recognize images):

```powershell
.\scripts\Register-CoverAdviceBatch.ps1 -ProjectRoot <project-folder> -Mode CopyReverse -CopyFile <script-file>
```

When you start a new episode project, copy `项目模板/新片项目骨架/` (the new-project skeleton). Do not pile raw materials into the root of this workflow repository. The teaching sample at `样例数据/示例项目-虚境回响/` is fictional demonstration data, not real game plot.

### 4. Let GitHub Copilot or another AI follow this workflow

If you open this repository in GitHub, Cursor, or VS Code and enable GitHub Copilot or another coding assistant:

- Ask it to read [`SKILL.md`](SKILL.md) and [`AGENTS.md`](AGENTS.md) in the repository root first.
- GitHub Copilot will also read [`.github/copilot-instructions.md`](.github/copilot-instructions.md).
- Then have it follow the order in [`启动工作流.md`](启动工作流.md): first-run guide, then the backup question, then habits and direction. Do not skip confirmation, and do not let it set the topic for you.

You can also treat this repository as a skill or instruction pack for Claude, Codex, Cursor, or any other assistant that reads `SKILL.md`.

## Repository layout

| Path | Role |
|------|------|
| `新手引导.md` / `启动工作流.md` / `使用指南.md` | User-facing guide and start order (Chinese) |
| `AGENTS.md` / `SKILL.md` | Top-level rules and skill entry for AI assistants |
| `Docs/` | Finer contracts, templates, architecture, and iteration logs |
| `packs/` | Protocols, phrases, and panels for on-demand capabilities |
| `scripts/` | PowerShell scripts (registration, search, validation, and so on) |
| `MySkills/` | Specialized skills an assistant can load |
| `项目模板/` | New episode project skeleton |
| `样例数据/` | Fictional teaching sample |

## License and provenance

Usage responsibility and thanks: [`声明.en.md`](声明.en.md).

This project is released under the MIT License. Please keep [`LICENSE`](LICENSE) and [`NOTICE-来源说明.md`](NOTICE-来源说明.md) ([EN](NOTICE-来源说明.en.md) · [RU](NOTICE-来源说明.ru.md)). Do not describe this project as having originally invented the collaboration framework or architecture ideas named above, and do not invent unverified view counts or completion rates. “Commercial-grade” here means inspectable steps, fields, acceptance gates, and version tracking.
