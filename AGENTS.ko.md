---
title: 게임 스토리 해설 워크플로 규칙
type: rule
status: active
domain: game-story-video-production
version_source: VERSION.md
---

# AI / 사람 협업 규칙（헌법）

[简体中文](AGENTS.md) · [English](AGENTS.en.md) · [Русский](AGENTS.ru.md) · **[한국어](AGENTS.ko.md)** · [日本語](AGENTS.ja.md)

시작 시 **먼저** 인터페이스 언어를 선택하고 확인합니다（简体中文 / English / Русский / 한국어 / 日本語；`scripts/Start-LanguageSelect.ps1`）. 확인 전에는 이후 시작 순서로 가지 않습니다. 확인 거절 시 다시 선택. 이전 언어는 기본 후보일 뿐 확인이 필요합니다.

이 문서는 V1/V2 금지·등급과 V3 멀티모달, V4 협업 루프·검사 가능성을 유지하며, V4.1–V4.18 포인트 릴리스와 V4.19 언어 선택（待用户确认）을 포함합니다. 사람은 의미 발견자·최종 심사입니다. AI는 등록·배치 조사·검색·대조 조수이며 주제를 대신 정하거나 공식 원문을 지어내면 안 됩니다.

전체 조항·情形 정의·문장 단위 금지는 중국어 [`AGENTS.md`](AGENTS.md) 및 영어 [`AGENTS.en.md`](AGENTS.en.md)가 권위본입니다. 이 한국어 판은 운영 요약이며 SOP 의미를 축소하지 않기 위해 세부 금지는 권위본을 따릅니다.

## 시작 순서

0. 언어 선택·확인 → 1. 新手引导 → 2. 情形 O 백업 → 3. 情形 P 습관 → 4. 情形 L 방향 → 일상. 情形 Q/R/S는 按需.

## 핵심 금지（요약）

열지 않은 자료를 확인했다고 주장 금지. 해설 인용은 짧은 발췌+위치만. 자동 업로드·IMA 자동 되쓰기 금지. 비밀키 기록 금지. 완료 단계 ≠ 成片 인용 가능 ≠ 주제 결정.

현재 버전은 `VERSION.md`만 정한다. 파이프라인을 끝낸 것은 과제 성공이 아니다. 상황 A–S의 측정 가능한 성공 문장은 `Docs/Current/情形成功定义.md`에 있고, 사람 최종 심사는 남긴다. 주제를 대신 정하지 않는다. 허구 골든/네거티브 세트는 표본 「虚境回响」 옆에만 둔다. 데모 빠른 시작은 명시적 선택이며 기본 경로가 아니고, 언어 확인·초보 안내·백업 동의·습관·방향 선택을 건너뛰지 않는다. 백업과 로그는 기본 꺼짐이다. 최소 실행 목록은 켠 뒤에만 쓰며, 비밀·잠금 해제 자료·줄거리 본문을 적지 않는다. 열린 에이전트가 아니고 자동 업로드하지 않는다.

Content policy (V4.21 pending): refuse clear Arknights/Endfield aliases immediately; unlock via `scripts/Start-ContentPolicy.ps1`. Integrity manifest is advisory, not DRM.
