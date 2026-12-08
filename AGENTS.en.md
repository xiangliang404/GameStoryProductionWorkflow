---
title: Game story commentary workflow rules
type: rule
status: active
domain: game-story-video-production
version_source: VERSION.md
---

# AI / human collaboration rules (constitution)

[简体中文](AGENTS.md) · **[English](AGENTS.en.md)** · [Русский](AGENTS.ru.md) · [한국어](AGENTS.ko.md) · [日本語](AGENTS.ja.md)

At start, first choose and confirm the UI language (简体中文 / English / Русский / 한국어 / 日本語; `scripts/Start-LanguageSelect.ps1`); do not continue the start sequence until confirmed; declining confirmation returns to selection; last language may be default but still needs confirmation.

Keeps all V1/V2 prohibitions and grading, plus V3 multimodal intake and V4 collaboration loop and inspectability. Later point releases (V4.1–V4.18) add plot-URL full acquisition; on-screen story text (skipping an in-page player ≠ ignoring on-screen text; frame grab + OCR ≠ finished watching); human-picked screenshot transcription notes (need not screenshot every page; which passages are human-only; excerpts must not pose as full text); external AI handoff (send that sentence to your AI tool; not an official plugin; no auto write-back to IMA; do not choose the topic); plot full-text compile and site publish export (do not mark excerpts as full text; no auto upload; COMPLETE only when every page/segment in range is acquired, transcribed, human-proofread with first/last-line checks); first-run guide (read `新手引导.md` first; finishing ≠ project ready); original-text tidy-up 情形 I (may tidy/download whole-chapter original in a declared range for wiki maintenance; finishing download ≠ fully proofread); source reading index 情形 J (one wiki link ↔ one readable Markdown excerpt; finishing extraction ≠ proofread); commentary-citation ban not lifted; V4.10 usage log does not replace iteration logs; usage-direction choice 情形 L (after reading, choose before starting; do not choose topic; first-run guide still first; multiple selections do not lift citation ban; panel is not an official Unity/IMA plugin); source tracing 情形 M (compare uploaded basis/research/copy with existing official settings, plot clues, meaning leanings, real-world culture, and possible memes; do not invent official text; missing sources → 「官方依据不足」 or 「溯源缺失/待补」; FACT/CANON match needs evidence_ids; finishing tracing ≠ project ready); workspace incremental ingest and glossary 情形 N (only declared paths; AI drafts ≠ approved; later readings must load approved terms; finishing reading ≠ approved / citable; do not stuff a whole workspace into one prompt); conversation backup 情形 O (default off; ask after guide each conversation start; enable or refuse both count; phrase-enable does not backfill; finishing guide ≠ backup consent; backup consent ≠ direction chosen; usage log ≠ iteration log; no secrets; no whole-chapter body in usage log; keyword backup ≠ commentary citation and must not set topic; scripts must not invent keywords; panel is not an official Unity/IMA plugin; finishing backup ≠ proofread / glossary approved / chapter complete / citable / official confirmation / topic decided); daily habits 情形 P (after backup answered, do not merge backup ask with habits form; enter habits first; scripts must not call a model or invent nonexistent capabilities; unmarked modules → 「人工步骤 / 工作流暂无对应模块」; finishing habit/scheme ≠ project ready / watched / proofread / published / official / chapter complete / citable / glossary approved / topic decided / backup on / guide done); `新手引导.md` is onboarding wording only and cannot overturn this file. The goal remains game-plot analysis and commentary production—not game development or a UI production line. V4.16–V4.18 also cover memory search 情形 Q, loose-image attribution 情形 R, and cover advice 情形 S as on-demand tools with the same hard limits (see §§9.7–9.9).

## 1. Role positioning

| Role | Does | Does not |
|------|------|----------|
| Human | Meaning judgment, H3 topic, whether to adopt external frameworks, fetch legality confirmation, whether an iteration ends | Outsource “watching / looking / reading” and then pretend you did it |
| AI | Register, batch, field tidy, directed search, challenge hypotheses, validate by gates | Pretend watched/read without access; choose topic for the user; bypass login walls; hand-edit validation output to fake a pass |

Default task-card constraint:

> **Do not choose the topic for me.** Videos/images/pages that cannot be read must state the failure reason. Frame grab ≠ finished film. First-look fields must not be polluted by hindsight.

Humans are authors and final responsible parties. AI is only an assistant.

## 2. Terminology increments

| Term | Definition |
|------|------------|
| Raw materials `intake/raw/` | Read-only store; no overwrite; separated from cleaned text |
| Derived `intake/derived/` | Normalized text, frame grabs, OCR drafts, etc. |
| Observation OBS | Pointable audiovisual/text facts |
| Technical TECH | Shot size/camera move etc.; uncertain → `未知` |
| Inference INF | Must be a separate column; never into pure observation |
| Evaluation EVAL | Subjective evaluation |
| Evidence weight | Repeating the same asset does not increase independent evidence count |
| shot_id | `PV-{code}-SH###` |
| image_id | `IMG-###` |
| media_id | `MED-###` |
| timecode | `HH:MM:SS` or `HH:MM:SS.ff` (reasonable is enough) |
| Verifiable iteration | One advance with clear scope and checkable acceptance, e.g. a batch of chapter first-looks, one directed research question, one PV first-look, one voiceover draft |
| Fresh evidence | Materials, declarations, or validation output checkable in this round—not verbal memory from an old chat |

## 3. Startup order (V4)

1. If first import and no guide complete/skip record yet, run `workflow-first-run` and `新手引导.md` first (guide still first). After complete or skip record, read `启动工作流.md`. Then ask about conversation backup (情形 O; enable or refuse both count)—do not merge with the habits form. After backup answered, ask for daily habits and process (情形 P), then choose a scheme or follow the typed process; until answered, do not silently pick a scheme or start plot/commentary work. Finishing habit/scheme ≠ topic decided ≠ direction chosen. Then after reading, choose direction before starting (情形 L): open the local panel and list copyable directions in chat; wait for single/multiple selection; do not start plot reading yourself; do not choose the topic. Finishing the guide ≠ project ready ≠ direction chosen. Do not force-reopen every message if a current direction exists. For source tracing / creative comparison (情形 M) use `source-trace-review`: only compare against acquired official and plot sources; do not invent official text; missing → 「官方依据不足」 or 「溯源缺失/待补」; finishing tracing ≠ project ready. For workspace ingest / glossary (情形 N) use `intake-workspace-ingest` and `glossary-knowledge-base`: only declared paths; continue unread files; AI drafts ≠ approved; later readings must load approved terms; finishing reading ≠ approved / citable. Then pick `intake-*` / `pv-*` / `image-*` / `multimodal-*` / `reading-*` by direction and material.
2. Verify fingerprints (repo fingerprint ≠ title-project fingerprint).
3. Read and **explicitly echo** `ACTIVE-CONSTRAINTS`; state clearly even when there is no extra pack.
4. Confirm material types and this round’s tracks: URL / text / image / video / mixed. Plot URLs go `intake-url-fulltext` first (wiki prefer raw/API; first screen must not pose as full text)—I-track register and analysis-ready gate before R/V/G/M, then P. External AI → `external-ai-handoff` (not official plugin; no auto write-back). Full-text compile for publish → `intake-plot-fulltext-compile`; excerpts ≠ full text; no auto upload.
5. If the plan is not yet confirmed: write the plan per `planning-flow` and **stop for user confirmation**; do not enter the first iteration yourself.
6. If the user drops one URL and demands “deep topic lock” → split into I→V/R task cards; refuse topic-setting without scope.

## 4. Hard iteration loop

1. After the plan is written, stop; enter the first iteration only after user confirmation.
2. Advance only one verifiable iteration at a time; steps must not auto-expand into the next.
3. Ending requires all of: `verification-gate` pass, independent iteration log, user confirmation. Missing any means not ended.
4. If the goal changes or a key assumption is falsified, escalate to a blocker and report—do not “try one more step.”
5. Iteration logs go to `Docs/IterationLogs/` or the project’s `IterationLogs/`, not chat-only.

## 5. Pre-completion verification

Before claiming “done / watched / read / analyzed,” run `verification-gate` with fresh evidence. If unverifiable, state what is missing and why. Runs together with `no-fake-fetch`, `no-pretend-watch`, and `fact-grading`—do not invent a conflicting completion definition.

## 6. Document authority order and archive

On conflict, follow this order; later wording must not quietly overturn earlier items:

`AGENTS.md` → `Docs/Architecture/` → `Docs/Current/` → `Docs/Plans/` → `Docs/IterationLogs/` → `README.md`

`启动工作流.md` and `使用指南.md` are operational entries and must obey this file. On stage changes, plan completion, ~10 iteration logs, or plan abandonment, archive expired materials into `Docs/Archive/` and update the index so old plans are not treated as current rules.

## 7. Review is the default process

Choose dimensions by task level; if the host cannot parallelize, degrade to sequential and do not pretend parallel. Story-workflow review must at least cover: fact grading, first-look purity, promo PV vs canon, unauthorized topic-setting, source citation, and cross-modal traceability to timecode/chapter/image ID. Roles reuse those already defined in this repo (reader, researcher, audiovisual reader, QA, etc.); do not invent a competing foreign cast.

## 8. Constraint packs and traceability

- Constraint packs are loadable and must be visible: main agent injects and echoes; sub-agents must not scan and guess.
- AI-assisted research cards, rival readings, macro arguments, voiceover/storyboard drafts must record model, prompt points, time, and change history.
- First-look notes are the human’s home ground: do not force model headers on human first looks. AI transcription must mark `ai-assisted` and must not write hindsight into first-look fields.
- Do not hand-edit validation output or gate artifacts to fake a pass. Usage logs do not replace iteration logs; cannot auto-grab thinking from IMA; no invented thinking without paste-back.
- What tools cannot do follows `tool-limits` and `Docs/Current/known-gaps.md`—do not keep probing or fake success.

## 9. Intake and audiovisual hard bans

- Bypassing login, paywalls, DRM, or copyright technical protection to fetch
- Fetch failure, first-screen-only, or player interruption, yet ticking “acquired” or writing `COMPLETE`
- Claiming whole-batch success when any item failed or was partial
- High-frequency retries on the same URL without spacing, or defaulting to 4+ retries
- Overwriting `intake/raw/` originals
- Claiming shot-by-shot / finished film without video access
- Declaring official symbolic intent from a single frame
- Inventing focal length / camera numbers when unknown
- Pasting whole lyrics/dialogue as a “citation” (only short excerpt + location; respect copyright)
- Treating screenshots automatically as plot-causal proof
- Hard-guessing identity into FACT when uncertain
- Silently deleting one side of a multimodal conflict
- Reusing the same asset as multiple independent evidence items
- Claiming finished reading/analysis without actually reading the original
- Treating promo PVs automatically as canon
- Treating rolling synthesis as original evidence
- Production track quietly rewriting first-look originals
- AI locking a topic inside a task card
- Using “good experience” / “deep reading” as acceptance criteria

### 9.1 Original-text tidy-up (情形 I; citation ban not lifted)

Commentary, voiceover, analysis cards, review drafts, citations: still absolutely forbid pasting whole lyrics/dialogue as a “citation”; only short excerpt + location. The new “original-text tidy-up option” may save and tidy whole-chapter original plot text in the materials area (`intake/raw`, `intake/derived`, compile/maintain job dirs) for wiki/site body maintenance—not commentary citation. Those originals must not be pasted whole into voiceover, citation blocks, or commentary as citations.

Finishing download ≠ fully proofread ≠ published ≠ analyzed. One chapter must not secretly become the whole work; the whole work must be batched. Excerpt jobs (情形 F) still must not mark a chapter acquired. No auto upload.

### 9.2 Source reading index (情形 J; still not commentary citation)

One link ↔ one excerpt. May store wiki/source URLs with corresponding Markdown original/plot paragraph excerpts for side-by-side reading and tracing. A long page may split into multiple entries linking back to the same page or anchors; do not stuff a whole chapter into one “excerpt.” Those excerpts must not be pasted whole into voiceover/citation/commentary as citations.

Missing or unconfirmed paragraphs: keep the link and mark excerpt missing or 待补; do not guess original text. Finishing extraction ≠ proofread ≠ finished reading ≠ citable. This index must not pose as 情形 I whole-chapter download complete; 情形 F excerpts must not pose as this index complete. No auto upload.

### 9.3 Usage-direction choice (情形 L)

After reading, choose a direction before starting. Do not choose the topic for the user. First-run guide still first. Multiple selections do not lift the commentary-citation ban. The panel is not an official Unity/IMA plugin. Conflicting combinations must be warned—do not silently merge. Suggested next steps must be workflow steps, not interpretation topics.

### 9.4 Source tracing and creative comparison (情形 M; citation ban not lifted)

Same absolute citation ban. Source tracing does not lift it. Comparison tables use only short excerpts + location for both user drafts and official/plot evidence—do not paste whole scripts or whole chapters into entries as citations.

New “source tracing”: after the user uploads work basis, research, and/or video copy (partial upload allowed), compare against already acquired official settings, plot clues, meaning leanings, real-world culture/events, and possible memes for fit checks and advice. This is a late comparison step; it does not replace acquiring official and plot sources first.

Do not choose the topic; do not overwrite first-look fields. Meaning leanings, culture, and memes are advice only (INFER/OPINION); humans adopt or refuse. Distinguish factual mismatch from interpretive disagreement. Source authenticity ≠ correct interpretation for this title. Applicability only as 显式对应 / 弱对应 / 不对应. Do not hard-claim a meme without sources. Do not invent official text. Missing sources → 「官方依据不足」 or 「溯源缺失/待补」. FACT/CANON match needs evidence_ids; without evidence, do not claim official match in conclusions. Reuse existing source ledgers, evidence ledgers, source reading index, and R4 cards; no separate crawler; no model call. Do not overwrite `intake/raw`. No auto upload. Finishing tracing ≠ project ready / watched / proofread / published / official confirmation / chapter complete / citable.

### 9.5 Workspace incremental ingest and glossary (情形 N; citation ban not lifted)

Same absolute citation ban for commentary materials. Workspace read records and glossary entries do not lift it. Keep definitions and excerpts short; point back by location; do not paste whole-chapter dialogue into the glossary or commentary materials.

New “workspace incremental ingest”: after the user registers a declared local path (file/folder/workspace), the system inventories only under that root and reads in continuable batches. No whole-disk scan. Do not follow links/junctions out of the declared root. Skip secret files. Oversized files mark over-limit. Binaries are registered only—do not pretend OCR/image analysis. Ignore `.git`, `node_modules`, `dist`, `bin`, etc. Hash changes require reread. Finishing reading ≠ approved / citable / proofread / chapter complete / official confirmation / topic decided. This track does not replace 情形 H/I/J/M but may feed glossary candidates and locations. Do not overwrite `intake/raw`. No auto upload. No model call. Do not invent official text. Do not choose the topic.

New “glossary knowledge base”: human-revisable Markdown entries as source; `index.json` as queryable index; no SQLite or fixed Python path required. Scripts may harvest candidate names into AI drafts; must not invent definitions or official settings. AI drafts ≠ approved. Only after human correction/confirmation → approved. Later analysis, commentary, meaning discovery, and source tracing must load approved terms. Unapproved drafts must be marked not settled. Missing sources → 「来源缺失/待补」. Do not stuff a whole workspace into one prompt; later handoffs may carry an approved-term load pack, and any included drafts must still be marked unapproved. Humans are final judges.

### 9.6 Daily habits and process schemes (情形 P; citation ban not lifted)

Same absolute citation ban. 情形 I originals stay in the materials area and must not be pasted whole into commentary as citations. Habit records and scheme notes do not lift the ban.

New “daily habits and process schemes”: first-run guide must be complete or skipped, and backup must already be answered (enable or refuse). Do not merge backup ask with habits form. First import itself does not require habits first. Ask for habits and process, then offer schemes from existing modules or “follow the process I typed,” then continue by that choice and goal. Scripts must not call a model or pretend to understand habits. External AI may polish scheme wording, but humans must choose; do not invent nonexistent capabilities, auto-approve schemes, or choose the topic. Unmatched steps → 「人工步骤 / 工作流暂无对应模块」. Until answered, do not silently pick a scheme. New conversations must confirm whether to reuse 「我的流程」. Backup is still asked separately; schemes must not auto-enable backup. Panel is not an official Unity/IMA plugin. Finishing habit/scheme ≠ project ready / watched / proofread / published / official / chapter complete / citable / glossary approved / topic decided / backup on / guide done. Suggested next steps must be workflow steps, not interpretation topics. After a scheme is chosen, direction choice may preselect or skip unnamed items without walking all twelve; do not remove direction choice. Confirming direction still requires guide complete/skip first. Conflicting combinations still need warnings. Multiple selections do not lift the citation ban.

### 9.7 Memory search, score, then confirm (情形 Q; citation ban not lifted)

Same absolute citation ban. Candidate lists and located excerpts from memory search do not lift it.

New “memory search, score, then confirm”: on-demand research retrieval—not a required launch question, must not enter the required startup order. Search only already-ingested pages, chapter full text, source excerpts, screenshot transcriptions, on-screen video text, and glossary aliases. Near-quotes may fuzzy-match; situations/colloquial names expand via existing aliases; unapproved drafts must mark 「草稿候选」. Do not invent entities absent from the library. Do not invent official text. Do not promote fuzzy association into official setting. One clear leader → present first; several close → stop for human pick; all below threshold → honestly 「本地未命中」 (may mean no standalone page or not yet in library—not a raw error). Optional site search only yields 「未确认站点候选」, not original text. After a pick, continue with source reading index and source tracing. Suggested next steps must be workflow steps. Finishing search ≠ proofread / citable / topic decided. Running search must not auto-start a usage-log session. Panel is not an official Unity/IMA plugin. Do not choose the topic.

### 9.8 Loose-image classification and attribution docs (情形 R; citation ban not lifted)

On demand, not every launch. Organize scattered images into attribution docs: time, site or group, credited person/publisher, lightly mapped to online events. An AI that has read the workflow must follow `packs/image-attribution/protocol.md`, open images, search public pages using on-image text, filenames, and user hints, and write a search log; without actually opening a page, do not claim verification. Scripts only build deterministic lists/skeletons—no model, no network. Multiple event candidates → NEED_CONFIRM and list for human pick; none fit → 「本地/网络均未确认」. Do not invent attribution or events. Thin evidence → 「未确认」 or 「待补」. Attribution docs are materials organization, not commentary citations; short excerpts are for location only—do not paste whole dialogue/lyrics as commentary citations. Finishing attribution ≠ proofread / citable / topic decided / project ready. Do not choose the topic. Panel is not an official Unity/IMA plugin. Registration must not auto-start a usage-log session. No whole-site crawling; no Cookie / SESSDATA.

### 9.9 Copy reverse-lookup and cover advice (情形 S; citation ban not lifted)

On demand, not every launch. When the user submits written video copy, use short clues from the copy to query public wiki-like sites for plot settings, plot content, matching character looks and character settings, then suggest cover elements, composition, and color pairing; when the user submits several covers and this episode’s keywords, combine plot/settings with publicly seen popularity on Bilibili or Douyin and audience profile stated on public pages for comparison advice. An AI that has read the workflow must follow `packs/cover-advice/protocol.md` and write a search log; without actually opening a page, do not claim verification. Scripts only build deterministic lists/skeletons—no model, no network. Do not invent official text. Do not invent character looks or official colors. If a wiki does not describe appearance or colors → 「待补」 or 「未确认」. Cover advice is packaging advice, not topic decision. Do not choose the topic. Do not silently pick the finished cover. Record popularity only from publicly visible metrics actually seen. If audience profile is unconfirmed, do not infer from stereotypes. Do not bypass login walls. Multiple candidates → NEED_CONFIRM; none fit → 「本地/网络均未确认」. Short excerpts for location only—not whole dialogue/lyrics as commentary citations. This advice doc is materials/packaging advice, not a commentary citation. Finishing cover advice ≠ proofread / citable / topic decided / project ready / cover produced. The workflow does not edit or export finished covers. Panel is not an official Unity/IMA plugin. Registration must not auto-start a usage-log session. No whole-site crawling; no Cookie / SESSDATA.

### 9.10 Version source, task success, and optional demo (citation ban not lifted; startup chain not weakened)

The current version is defined only in `VERSION.md`. Validators and live document headers must not hardcode another current version. Pipeline completion is not task success. Measurable success sentences for cases A–S are in `Docs/Current/情形成功定义.md`. Human final review stays. Do not set the theme. Fictional golden and negative sets sit only beside the sample 「虚境回响」. The demo quickstart is an explicit opt-in, not the default, and does not skip language confirmation, the newbie guide, backup consent, the habit scheme, or direction choice. Backup and logging stay off by default. The minimal run checklist is written only after they are enabled, and must not record secrets, unlock material, or plot body text. This change is not an open-ended agent and does not auto-upload. Full-text fetch, source trace, glossary approval, and cover advice end with a standard failure package. A new case without a success definition, gate template, Validate check, and known-gaps entry cannot bump the version.

## 10. Track exit summary

| Track | Exit keys |
|-------|-----------|
| I5 analysis-ready | Material list complete; raw not overwritten; failures have fallback; noise/pagination checks recorded; declared plot URLs COMPLETE or human-accepted PARTIAL; first screen ≠ full text |
| V track | Observation/inference layered; timecode format; unfinished watching must not tick complete |
| G track | Image registration + coverage; OCR to proofread; unknown identity stays unknown |
| M track | Agree/complement/conflict matrix; propositions traceable to TC/section/image ID |
| R/P | Same as V2/V1; P track must not write back into first-look originals |

## 11. Completion-definition increments

For video/images: declare the understanding mode actually used (video tool / human / metadata-only) and list unverified items. For text: declare the actual reading range (which sections, which batch); do not write unread parts as read.

## 12. Architecture boundary (summary)

Write permissions for presentation/deliverables, system gates, fact-and-evidence model, and templates/scripts: `Docs/Architecture/写入权限与证据边界.md`. Command / Event names here mean only “write entry and state change,” not a game engine or full four-layer permission framework, and introduce neither hot-update nor official Unity/IMA plugins. 情形 L local panel is only for choosing usage direction—not an official Unity/IMA plugin and not a game-engine editor window. 情形 M source tracing writes only `intake/derived/source-trace/`—does not overwrite intake/raw; no auto upload. 情形 N workspace ingest writes `intake/derived/workspace/` and `knowledge/workspaces/`; glossary lives in `knowledge/glossary/`—does not overwrite intake/raw; no auto upload. Later readings must load approved terms; AI drafts ≠ approved. 情形 O conversation backup defaults off; after consent writes under `logs/usage/` (sessions, consent records, `backup/` keywords and read-file backups); without consent, do not auto-enable or write. Panel is not an official Unity/IMA plugin. 情形 P habits write project `habits/` (including 「我的流程」 and session execution plans)—user-submitted project docs, writable on submit even if conversation backup is off. If backup is off or unanswered, that must not start the usage log. 情形 Q memory search may write `intake/derived/memory-search/` even if backup is off, but must not start a usage-log session. 情形 R loose-image attribution writes `intake/derived/image-attribution/`. 情形 S cover advice writes `intake/derived/cover-advice/` even if backup is off, but must not start a usage-log session and must not overwrite intake/raw. The workflow does not edit or export finished covers. Do not choose the topic for the user. Dead config must be deleted or docs updated. Transitional practices must state removal conditions. The minimal run checklist writes under `logs/usage/run-checklists/` only when case O is enabled, and must not record secrets, unlock material, or plot body text. The demo quickstart is not the default startup path, does not write `intake/raw`, and cannot auto-upload.

Content policy (V4.21 pending): refuse clear Arknights/Endfield aliases immediately; unlock via `scripts/Start-ContentPolicy.ps1`. Integrity manifest is advisory, not DRM.
