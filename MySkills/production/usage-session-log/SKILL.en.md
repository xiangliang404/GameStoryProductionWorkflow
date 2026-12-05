# SKILL: usage-session-log (@0@ / full log)

[简体中文](SKILL.md) · **[English](SKILL.en.md)** · [Русский](SKILL.ru.md) · [한국어](SKILL.ko.md) · [日本語](SKILL.ja.md)

Keeps a log in the film item: every question, every choice, and the AI reflection and script action that can be retained.

** The use of the log does not replace the iterative log. ** The diaries must still be written independently by @0@ and may not be replaced by a record of the conversation or a log.

What do you remember automatically?

- This script is added to the current session each time it is run (summary of parameters/options, whatif real, start and end time, exit codes and results). If there are no sessions and the root directory of the project is available, it will be automatically opened and will be marked as "automated". If you have a sample and a skeleton with @0@, the self-checking or validation will not rewrite the presentation data.
- To register questions, choices, reflections, conclusions with @0@.
- Automatic recording of an external AI hand-over; a return (including a reflection process) when entering the library.

# Can't automatically remember anything

** Can't automatically capture thought from IMA** or hidden chain thinking from the DeepSeek/ Bean Pack/ Manning Window. If the user does not return the model and does not call directly on the machine, it must mark "the reflection process is not retained". ** I can't think back. **

# Ban on writing

- Do not remember keys (Cookie / SESDATA / API key/ password)
- The whole play is not to be caught in the log (action metadata only, short summary, positioning)
- Not automatically uploaded; use of logs is not a quote, nor can they be used to claim that the chapter is complete or read Snippets
- Write UTF-8 BOM

Step

1. Run @ @0@ Open Session (may start with @1@@ / @2@).
When asked, chosen or thought is required, run @ @0@, @1@.
3. External AI Backup: Enter the "This Question, User Selection, Thinking Process and Conclusions" in @0@. "The thought process is not left behind."
4. Log in @@0@ (session summary + @1@@). Check the doorbar@@2@.

Scripts do not call models and cannot be automatically uploaded.

@0@: Script automatically opens the log while respecting the dialogue backup consent sign. Default open. Do not start or write backups and logs without consent. Use a log instead of an iterative log. This panel is not an official Unity/IMA plugin.
