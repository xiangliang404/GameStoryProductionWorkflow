# Content policy protocol (case T / V4.21)

**Status**: pending user confirmation (V4.21)

## Purpose

By default, refuse questions, commands, job topics, or materials clearly about Arknights / Arknights: Endfield (and 明日方舟 / 明日方舟：终末地). On a hit, **stop immediately**—no further research, drafting, or analysis.

Do not auto-block bare 「方舟」 or the company name 鹰角 alone unless aliases already show these two games.

## Unlock / relock

- Unlock: `scripts/Start-ContentPolicy.ps1 -Unlock -Password <secret> -Confirm Y`
- The unlock secret is not stored in plaintext; the repo ships only PBKDF2-SHA256 verifier fields.
- Wrong attempts increment a failure counter and may temporarily lock out unlock (UX only; **not** “uncrackable”).
- Relock: `scripts/Start-ContentPolicy.ps1 -Relock` (no password).
- Session unlock state lives in `logs/content-policy-runtime.json` (gitignored).

## Integrity

- Manifest: `Docs/Current/integrity-manifest.json`
- Check: `scripts/Start-IntegrityCheck.ps1`
- After legitimate edits: `scripts/Update-IntegrityManifest.ps1`
- This detects accidental edits; it is **not** anti-decompile DRM.

## Honest limits

A public, inspectable workflow cannot be undecompilable, unchangeable by editors, or immune to offline guessing of a short numeric PIN. Do not describe this gate as unbreakable DRM.
