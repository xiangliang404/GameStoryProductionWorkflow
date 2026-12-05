# Dialogue backup and log: portable dialogue protocols (@0@)

[简体中文](protocol.md) · **[English](protocol.en.md)** · [Русский](protocol.ru.md) · [한국어](protocol.ko.md) · [日本語](protocol.ja.md)

Stabilization name: Backup to dialogue and log (to be opened). Version: @0@.

This agreement is followed by IMA, DeepSeek, Bean bag, Manshin, Claude, Grok Bot after reading the work stream. This is not an official plugin and cannot be installed as an official bullet window for IMA, Unity or Grok Bot. This panel is in @0@. Browser cannot normally write directly into the project directory in local file mode. Please copy or download the selection and import it, or use the user to return the stable meaning in the dialogue. Grok Bot is allowed if the question control is "open or not" available, but this workflow cannot rely solely on it.

Order

1. First-hand orientation remains a priority. Do not pop up this query or open a backup or log before you have finished or skipped and left a record.
2. Completion of the new hands guide does not amount to consent to backup. Agreeing to backup is not the same as choosing direction.
3. After new hands lead, each new conversation (new chat window, new user log session, or a user explicitly starts new conversation) must be asked whether the dialogue backup and log system is on.
4. "Every dialogue " refers to a session, not every message. After this dialogue has made a choice, do not ask every word again.
5. Backup queries were answered (both on or off) and entered into routine habits and process scenarios (@0@): Please enter daily habits and processes, then select a candidate or follow the process I myself entered and write down this target. Do not synthesize back-up queries and customary forms once. The option shall not be selected silently without reply.
6. Then we go to the already established orientation selection (@0@). If the program has been named in the relevant direction, the orientation selection should be pre-selected, filtered or allowed to skip unlisted entries without having to follow the full twelve. Do not repeat every sentence to choose the direction.
7. Default not open. If you do not answer, you may not start recording silently, or use @0@ as permission to start the log.

# Question terms (must be presented)

Is the dialogue backup and log system on?

- Start: Backup the user input for this dialogue, read the file path and filename, and answer the key words and start the log system. The record is written in the project directory and does not disappear with the chat window closing.
- Do not start: don't back up, don't start the log system.

# Matching in conversation (does not have to read exactly the same word)

Start (start at that point and do not return to previously unrecorded rounds): start backup, start log system, start backup, open log, open backup, open log, start backup, start log, start log, start log, start log, help me start backup and start log system, as well as other things that clearly indicate " Start backup/start log system now " .

Close (stop writing at this time): Close backup, close log systems, close logs, stop backups, stop logs, close logs, stop backups, stop backups, and other things that clearly indicate "no more backups or close logs now".

"Do not turn on the backup first" "do not open" should be regarded as rejected or closed and not as open.

Fields to be registered for each round after opening

- Time (Asia/Shanghai)
- User input (key must be masked; not to write to the whole script, only short excerpts + location if necessary)
- Read files: path and file name. If you do not write "This is not registered to read / to be completed", you cannot make it up. Only the path and filename are registered, and the whole text of the document is not written in the backup.
- Answer keyword: Fill in the field by the AI that is the subject of this dialogue or the external interface when writing conclusions/results. There are no "undrawn/to be completed" words, which cannot be made up or automatically written as approved. Backup to answer keywords is not a narrative quote, nor can they be used as a theme.
- Existing @@0@ type: Ask / select / think / action / result / return post, as used.

Can't automatically think from IMA. I can't think back. Use a log instead of an iterative log. Full copies are not the same as proofreading, or the approval of terms, complete chapters, recitations, official confirmations or themes. No subject may be identified.

Script entrance

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Start-BackupConsent.ps1 -SelfTest
powershell -ExecutionPolicy Bypass -File .\scripts\Start-BackupConsent.ps1 -WhatIf -ProjectRoot "<你的片子目录>" -Ask -OpenPanel
powershell -ExecutionPolicy Bypass -File .\scripts\Start-BackupConsent.ps1 -ProjectRoot "<你的片子目录>" -Enable
powershell -ExecutionPolicy Bypass -File .\scripts\Set-UsageBackup.ps1 -ProjectRoot "<你的片子目录>" -Phrase "启动备份"
powershell -ExecutionPolicy Bypass -File .\scripts\Add-ConversationBackup.ps1 -ProjectRoot "<你的片子目录>" -Type Question -UserInput "<输入摘要>" -FilesRead "<路径与文件名>" -Keywords "<解答重点关键词或留空>"
```
