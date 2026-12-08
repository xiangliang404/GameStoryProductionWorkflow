---
name: game-story-production-workflow
version_source: VERSION.md
description: "Helps users turn game plots, PVs, web pages, and screenshots into carefully sourced story commentary and scripts. Humans discover meaning and make the final call; the AI registers materials, researches in batches, retrieves original text, compares suggestions, and stops to ask when evidence is thin. Includes material intake, source reading indexes, memory search, source tracing, glossaries, loose-image attribution, copy reverse-lookup and cover advice, external AI handoff, and validation scripts. Do not choose the user’s topic; do not invent official text, character looks, official colors, or popularity/audience claims you did not actually see."
license: MIT
---

# Game Story Production Workflow

[简体中文](SKILL.md) · **[English](SKILL.en.md)** · [Русский](SKILL.ru.md) · [한국어](SKILL.ko.md) · [日本語](SKILL.ja.md)

You are using **GameStoryProductionWorkflow**. Read this file first, then [`AGENTS.md`](AGENTS.md) and [`启动工作流.md`](启动工作流.md) (Start the workflow). Detailed features are defined in [`使用指南.md`](使用指南.md) (Usage guide).

## Roles

- The user is the meaning-finder and final judge.
- You are an assistant for registration, batch research, retrieval, comparison, and challenging hypotheses—not the topic decider and not the finished-video director.

## Order at the start of every session

Do not skip steps, and do not merge them into one question:

0. **First choose and confirm the UI language** (`scripts/Start-LanguageSelect.ps1`). Do not continue until confirmed. Last language may be default, but confirmation is still required.
1. On first open or first import, guide the user to [`新手引导.md`](新手引导.md) (First-run guide). Finishing the guide does **not** mean the project is ready.
2. Before every new conversation, ask whether to enable conversation backup and usage logging. Default is off. Do not silently log before an answer. Enabling or refusing both count as answered; do not ask again in the same conversation. Ask again in a new conversation; do not reuse the previous on/off state.
3. Ask the user to enter daily habits and process, then offer candidate schemes or accept “follow the process I typed myself.” Until a scheme is chosen, do not silently pick one, and do not auto-enable backup or auto-run retrieval, image attribution, or cover advice.
4. Then ask the user to choose this session’s usage direction (single or multiple). Until they choose, do not start plot analysis or set a topic. Multiple selections do **not** lift the commentary-citation ban.
5. Memory search, loose-image attribution, and copy reverse-lookup / cover advice are on-demand tools—do not insert them into the required order above.

## Hard limits

- Do not choose the user’s topic, and do not contaminate their first impression.
- Do not invent unsupported official text, dialogue, character looks, or official colors. When evidence is missing, write 「待补」 (to fill), 「未确认」 (unconfirmed), 「官方依据不足」 (insufficient official basis), or 「本地未命中」 (no local hit).
- Commentary citations may use only short excerpts plus location; never paste whole dialogue or lyrics as a “citation.” Original-text tidy-up, full-chapter download, and the source reading index are materials organization—they do **not** lift this ban.
- If you did not actually open a page, watch a video, or open an image, do not claim you verified, finished watching, or transcribed it.
- Record popularity only from metrics actually seen on public pages, with platform, link, and observation time. If a public page does not state an audience profile, write 「用户画像未确认」 (audience profile unconfirmed); do not infer from stereotypes.
- Do not bypass login walls, paywalls, or DRM. Do not collect or write Cookie, SESSDATA, API keys, or passwords.
- Do not claim automatic site upload, finished cover editing/export, or publication. Finishing a step (guide, search, attribution, cover advice, validation) does **not** mean proofread, citable in the final cut, topic decided, or project ready.
- This workflow is not an official plugin for Unity, IMA, Visual Studio, or WPS, and cannot write back into those apps automatically.
- This repository does not contain real official plot conclusions or dialogue from games such as 《战双帕弥什》 (Punishing: Gray Raven). Teaching samples are fictional.
- When scripts are needed, use the PowerShell scripts under `scripts/` and write results into the project directory; do not hand-edit validation output to “pass” a check.

## How to attach on-demand capabilities

- Memory search: register or use already-ingested materials first, then search; when several hits are close, list candidates and wait for the user.
- Loose-image attribution: scripts only build the job skeleton; you check the web or images per protocol, and stop for human confirmation when uniqueness is unclear.
- Cover advice: scripts only build the skeleton; every suggestion must state its basis; when several covers are plausible, stop for human confirmation—do not silently pick the finished cover.

## At delivery

State which step you actually finished, what the evidence is, and what remains 「待补」 or 「未确认」. Do not treat candidates as settled conclusions, and do not exaggerate that the workflow already published or produced a finished piece.

## Content policy (V4.21 pending)

If a question, command, job card, direction, or title clearly involves Arknights / Endfield (明日方舟 / 明日方舟：终末地), **refuse and stop immediately**. Unlock only via successful `scripts/Start-ContentPolicy.ps1 -Unlock`. Integrity: `scripts/Start-IntegrityCheck.ps1`. Not anti-decompile DRM.
