# SKILL: intake-url-fulltext

[简体中文](SKILL.md) · **[English](SKILL.en.md)** · [Русский](SKILL.ru.md) · [한국어](SKILL.ko.md) · [日本語](SKILL.ja.md)

Called at I2–I3. The goal is to get the full text of the story site** to the local level in a complete and searchable manner, instead of opening the first screen and coming back. This skill does not change the interpretation objectives, nor does it authorize access to pages that require login or protection.

Default output (by @0@written project):

- @ @0@ (line by status)
- @0@
- @0@
- Batch files`intake/fetch/<batch_id>-状态.md`
- text entry @@0@ or manual entry @1@@ (restricted already raw)

The article cannot be marked on the list as acquired without a complete verification record.

#0. Hardly forbidden

- Just watch the first screen / just get the page and say @0@
- H5, video or player stop and write the interruption as success.
- Because you've jumped the player, you've got the whole page, you don't take the script from the player.
- There's one in the batch @@0@ or unaccepted @1@, but the batch is finished
- Default series of four or more times; uninterrupted HF retests
- Cookie, SESDATA or otherwise bypass the login wall, the pay wall or the DRM
- Overwrite @0@saved original
- Simple detection of @ @0@ as having fully captured Wiki or dynamics Page

# 1. Choose the type of page before choosing the path

Open the page to fill out the "page type" and "formulation" of the operation on Kari. ** It is prohibited to treat any site as a regular page with only the first screen. **

##1.1 MediaWiki / BWiki (e. g. @@0@)

This is more complete than "open the page and scroll" and avoid the "cut on H5" problem.

Try in the following order (with full source code or text to stop upgrading to browser path):

1. ** Raw Source**: @@0@, or @1@. This is a standard operation to display the page source code and usually does not execute the page player.
2. **API**: @0, or @1@. BWiki is @@2@.
3. **Alternative**: @@0@ or @1@ (just text, do not block the frame). The text is often in @2@.

Requests:

- The Chinese title must be the correct URL code; both the operating card and the verification form are recorded** the final request for URL**.
- Open-readable pages only. When login or walling is required: Status@@0@, reason is clear, walk back. It is prohibited to bypass login.
- A courtesy visit: a public statement at the station. In the absence of an explanation, the request should be kept at a conservative interval, pending failure and a ban on high frequency (HF)-related beatings. Individual communities wiki have publicly written WAF-Spacing recommendations, which is a reminder that ** should not be written as an official limit for all sites.**
- Repository scripts @0@ can assist in trying the open MediaWiki page raw/API and writing integrity fields. It decodes the UTF-8 BOM by original bytes page (do not trust uncorrected Content strings). It is not committed to dealing with all sites, nor is it a substitute for the integrity door. This is a job that you can't use to capture the reality pages.

#1.2 Non-Wiki Pages to Render

Only when Raw/API/printable/render is not applicable or explicitly fails is section 2 of the browser rolling path followed.

Browser render path (unfinished full text obtained)

1. Opened** pending loading**. When the user or list indicates that "a few dozen seconds to wait", it must wait and do not run away.
2. Positioning** body packagings**. Navigation, comment, recommendation, player control is not a text ending sign.
3. H5 / Video / Player: In operating card records "Face player", ** Skips the player area and continues to retrieve text above and below.** Bans player as page endpoint. If the player causes the extraction to be interrupted, the state can only be @@0@ and complete immediately, not written @1@.
" Skipping the player to continue fetching the main text of the page" only addresses the main text of the web page and does not mean that the words in the video are left unmanageable. Once there's ** a player on the show**, ** must start ** ** @0@, extracting and checking the text of the scene by time. Two lines are recorded independently. If you cannot get an analytical video carrier (local file priority; or an open and secure media address/ subtitle track), the video track is in @1@ or @2@ and is downloaded or exported, and is prohibited from breaking DRM or entering the wall.
4. Scroll down to the bottom of the page; wait for lazy loads after each paragraph. It's two successive stables ** at scroll height or text length, instead of looking at the first screen.
5. The full text is then extracted and complete verification is carried out.

#3. Retry and batch

- ** instant failure** (overtime, blank, unopenable for the first time, possibly open for the second time): The same URL** automatically retrys 1-2 times** and must wait between. The failure is stopped and reported as such. Do not ask the user to try again by default or try again four times by default.
- **PARTIAL** is not "open pages again". should read longer wait, continue rolling, change raw/API, or request completion.
-** Batch**: processing only one at a time; each is in an independent state; complete batch is conditioned to complete @ @0@, or explicitly accepted @1@ and write risk. There is one failure or part of it that cannot be said to be complete success.

#4. Integrity doorbar (default check, not every first request)

Each URL must have a complete verification record before it can be marked as acquired on the list of materials / URLs. See @0@ fields, at least:

- Methods used (raw / api / printable / render / browser scroll / manually paste or upload / spell completion)
- Final URL, time of visit (Asia/Shanghai), number of retests and reasons
- H5/player encountered, bypassed and continued
- Waiting for the load to stabilize, or scroll to the end (raw/API writeable N/A and specify)
- First or first title, last title or last line of text, list of headings/sub-sections (to compare if available from TOC or wikitext)
- Number of characters or lines
- Status: @0@ / @1@ / @2@
- @0@ / @1@: What is missing, next back

The first line + the last line is provided, and is replaced by: ** Enhanced verification / random checking when browser path or status is PARTIAL**, not a prerequisite for every acquisition. Raw/API completes the source code and the structure check is passed without having to bother the first line.

The first screenshot shall not be considered as having been obtained in full.

#5. Manual Completion and Collapse

When a person uploads or pastes missing paragraphs:

1. Add @@0@ with no original raw overwrite.
2. Fill in @0@: The last end and the beginning of the supplement must be matchable and the source and time written.
3. Text after spelling is written to @0@ (or a new raw/past combination, which still does not cover original raw).
4. ** Rerun completeness check** before adoption becomes @0@.

标准失败包见中文协议末尾（断言、定向重试、降级缺失清单）。人工终审仍保留。本页不另写运行时。
