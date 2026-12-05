# SKILL: intake-video-onscreen-text

[简体中文](SKILL.md) · **[English](SKILL.en.md)** · [Русский](SKILL.ru.md) · [한국어](SKILL.ko.md) · [日本語](SKILL.ja.md)

From the video of the drama or from the page player, extract and check the text of the scene as visible on the screen** by the axle of time** (white subtitles, byword, title card, film subtitles, etc.). This track is a visual observation (OBS), not an interpretation of the story, or a "visited video".

This skill is cited by @@0@, @1@ (when shown on the page) and PV Operator Card/ Mirror-by-Scene process.

# Separate with the web page, but the player must open two lines simultaneously

- ** The main text of the page** still press @0@ (@1@): Skip the player and continue with the text above and below; the player shall not be used as the main text end of the web page.
- ** This track must be activated in the event that there is a player on the page, or that the user has provided a feature video / PV local file.** It is forbidden to interpret the word "jumping player" as "non-manipulation" in the video.
- Two lines of independent accounting: the main text of the page can be @ @0@, while the text of the image can still be @1@ / @2@@ / @3@, and vice versa. The completion of one of these articles shall not be used to impersonate the other.

# Legally get an analytical video carrier first

Priority:

Local files provided by users (written @0@, read-only, not covered).
2. Media addresses or subtitle tracks available on public pages,** without bypassing the login wall / pay wall / DRM**.
3. If this is not possible, this track is @@0@ or @1@, and is requested to download or export and continue. It is prohibited to decipher DRMs, to circumvent protection by using a login form such as Cookie / SESDATA, and to write unavailable streams as extracted.

No frame shall be drawn or filled out when there is no analyseable carrier.

# The source of the text has to be clear and not mixed

Recording of sources on a priority basis, prohibiting synonyms:

1. **Independent subtitle files or media subtitle tracks** (SRT / VTT / embedded subtitles). First detect with @0@ (or equivalent tool); first export and record source (outside file path or stream number) if available. It's a subtitle track text, not a burning image text.
2. **Booked on video / Subtitle / Narrative / Title card, etc.** This is the "text of every frame (or time frame)" requested by the user,** which must be extracted and checked by time**. Even if you have a subtitle track, you have to check if there are off-track burnings (title cards, special effects, bilingual superscripts).
3. **Only on track and without word on image / lines**: This is an audio transliteration (ASR or handwritten), a walk PV auditory watch, which can be cross-referenced to this track, but** it is forbidden to pretend that ASR is "word taken from the image"**.

This track product records only the text visible on the image (OBS). Do not write a narrative reading, a theme or a symbol in a list.

The project material area (@0@, @1@) should retain the verified image text, time code, source and method of acquisition to be used. The warehouse template and the example of the "fiction echo" take place only with a fictional short sentence, and do not write down real works for white or real videos. The "avoidance of copying whites" in the old audio table template is intended to prevent the obfuscation of the original text in the description document or in the oral text, and does not conflict with "the need to leave a verified image text in the project Raw/dived".

# An enforceable definition of "one check each frame"

Target: Every story that appears on the video time axis must not be missed, and each one must be able to reciprocate.

Rules of practice (subject to compliance):

- ** Merges word slots rather than mechanizes each frame. ** The same continuous text, identical in content, is merged into a single field (@0@@1@). Do not put 30fps under exactly the same 60 frames 60 times.
- ** Before the merger, the sampling density must be sufficient to capture each text and every word exchange. **
- Short films (e.g., within dozens of seconds, or subtitling quickly): draw each frame or approach each frame (script @0@, or set @1@ as a frame rate).
- Longer video: high frame rates (recommended to be at least 4-8 frames per second, with faster subtitles) or visual change detection of subtitle areas;** density and methods used must be documented in the verification records.**
- ** Not allowed ** to draw only the head, cover, key posters, or one every many seconds.
- ** The starting and ending frames of the time period are checked for each entry period (and draw the middle frame if the word is fast, incomprehensible or superstitious) to confirm the text ' s correct content and duration.
- Ignorance, special effects blocking, motion blurring frames must be marked "unidentifiable/to be seen". **Leading is prohibited and complete. **
- Only the first few seconds, stop at the player, or the latter is marked as "unchecked", but only @0@, not @1@.

# Tool policy (used after testing, without binding a computer)

Supported script: @0@ (UTF-8 BOM). Parameters can be found in the script with @1@ and must be consistent with the document.

Scripts and implementers are required to ** self-detect** tools to search for PATH and a number of commonly installed locations; to fail if they are not found and to retreat manually, do not write "only the absolute path of a computer can be used".

- **ffmpeg / ffprobe**: Find detectable streams, export subtitle tracks, frame based on set density. If you do not find the frame, you cannot draw automatically, and the status should not be @0@, instead you are asked to guide the frame with the time code and then fill out the form with this template.
- **OCR (optional): **: If Tesseract is detected, or available Python OCR (assembly installed, e.g. pytesteract/easyocr). Automatic drafts can be produced when there is OCR, but it is always marked "to be corrected"** and cannot be considered as approved directly. When OCR is not detected, only frames with time code and blanks / to be filled in to allow or ** not to pretend to watch ** AI transcribed by frame.
- Do not install large OCR models without permission, do not change other user directories, do not rely on Microsoft Store's @0@ placeholder.
- The frame output to @0@, ** the original video in ** @1@.

Let's start with @0@ or @1@check tools and plans. @2@ Only short test material from warehouse location or locally generated can not be downloaded.

Step

1. Registered media: @0@, source (local path / public address / page player), complete file, authorization and limitation. Could not get the carrier to fill @1@ / @2@ and stop the automatic steps on this track.
2. Recording of length, frame rate, subtitle tracks with ffprobe (or equivalent); if there is a subtitle track, first exported and source indicated.
3. Framed to dedived according to the density rule above, a frame list (time code + file path per frame).
4. View frames or use OCR drafts to identify image text; mark " unidentifiable / open to view" for failure to see.
5. Combining the continuous same word into a field-outtime to the initial frame of each article with the closing frame (intermediate frame, if necessary).
6. End-of-time axis: from head to end. The blanks must be marked as "recognizing empty" or "unchecked". Not if a field does not exist
7. Filling in extract cards, field verification forms, integrity doors. When a frame or word is added, a catch-up record is written and the original frame or video is not covered.
8. Point the mirror text of the mirror to the entry ID of this track or to the verification form, and do not create a separate contradictory table.
9. Clarity: This track is complete ≠ full video ≠ PV audio-visual interpretation has been completed (species, mirrors, etc. are still off V track and still comply @0@@).

# Complete Door Ban

Each video must be verified, including at least:

- Media sources, complete files, duration, frame density/ method, subtitle tracks
- List of entries: Time code, image text, frame matching file, check status (nuclei/ pending/ unidentifiable)
- Time-axis coverage: from head to end; blanks indicating "Recognition Unchecked" or "Unchecked"
- Words from the first and last article (in the absence of a single text, a visible statement is required and no image text is available)
- Status: @0@ / @1@ / @2@
- Not finished, missing tools, DRMs, parts that can't be seen.

Contrast template: @ @0@.

Clear

- Every drama video/page that you want to use is broadcast on the inside, and the text status is @0@, or it is clearly accepted @1@ and writes about risks.
- It is prohibited to use the front pages, cover pages, or ASR drafts as "the text of the plot is taken".
- The frame + cannot be written as finished or the PV interpretation may not be ticked.

# Manually back

- No ffmpeg: People are asked to export frames with time code (or intercept them by word change) by the check-up, drop them in deved, and then rewrite them.
- No OCR: a person (or a person who looks at the frame and does not pretend to have seen the film) completes the verification against the frame.
- Protected streams, log-in walls, DRMs: no automatic acquisition is allowed and a person is invited to download or export within his/her legal authority and then deliver to this track.
- Incomprehensible words: keep "unidentifiable / visible" and wait for people to read or frame.
