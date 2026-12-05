# 근거 기반 게임 스토리 해설 워크플로

[简体中文](README.md) · [English](README.en.md) · [Русский](README.ru.md) · **[한국어](README.ko.md)** · [日本語](README.ja.md)

**표시 이름:** 근거 기반 게임 스토리 해설 워크플로 ｜ **기술/저장소 이름:** GameStoryProductionWorkflow (GSPW)

게임 플롯, PV, 웹페이지, 스크린샷을 고증이 탄탄한 **스토리 해설**과 문안으로 만듭니다. 의미를 발견하고 최종 판단하는 것은 사람입니다. AI는 합의 범위 안에서 자료를 등록·검색·초안·대조하며, 근거가 부족하면 멈추고 묻습니다. 게임 스토리 생성기가 아니며, 완성본을 자동 업로드하지도 않습니다.

用游戏剧情、PV、网页和截图，做出考据严谨的剧情解说与文案。

Turn game plots, PVs, web pages, and screenshots into carefully sourced story commentary and scripts.

현재 버전: **V4.21**（사용자 확인 대기: 콘텐츠 정책·무결성）. 이전 V4.20 표시명/흐름도 확인됨(V4–V4.19 아님).（사용자 확인됨: 2026-12-05 15:38 Asia/Shanghai（UTC+8）; 표시 이름과 흐름도. V4–V4.19 확인 아님）.

## 한눈에 보는 흐름

먼저 시작 확인을 끝낸 뒤, 「재료 → AI 초안 → 본인 검토」 순환으로 진행합니다. 커버 제안·산발 이미지 귀속 등은 필요할 때만 쓰며, 매번 필수는 아닙니다.

```mermaid
flowchart TD
  subgraph S["시작 순서 (매 단계 본인 확인)"]
    A["1. UI 언어 선택·확인"] --> B["2. 초보 가이드<br/>건너뛰기 가능, 기록 필수"]
    B --> C["3. 백업·로그 켤까요?<br/>기본 꺼짐"]
    C --> D["4. 일상 습관·흐름 등록"]
    D --> E["5. 이번 사용 방향 선택"]
  end
  subgraph L["제작 주순환 (사람이 결정, AI 보조)"]
    F["재료·근거 등록<br/>URL / PV / 스크린샷"] --> G["AI가 합의 범위 안에서<br/>검색·초안·대조"]
    G --> H{"본인 검토"}
    H -->|"근거 부족"| I["멈추고 다시 묻기"]
    I --> G
    H -->|"이 구간 통과"| J["다음 구간 또는 다음 작업"]
    J --> F
  end
  subgraph O["필요 시 (매번 필수는 아님)"]
    K["커버 제안 / 산발 이미지 귀속<br/>기억 검색 / 출처 직소"]
  end
  S --> L
  L --> O
  O --> M["본인이 최종 확정·게시<br/>워크플로는 자동 업로드하지 않음"]
```

- **사람:** 언어 선택, 방향 결정, 근거 심사, 최종 확정과 게시.
- **AI:** 합의 범위 안에서 등록·검색·초안·대조; 근거가 부족하면 멈추고 다시 묻습니다.
- **자동으로 하지 않음:** 주제 결정, 영상 시청 대행, 미검증 원문 날조, 완성본 자동 업로드.

이것은 검사 가능한 단계별 AI 워크플로입니다. 게임 엔진도 영상 편집기도 아닙니다. 회차 주제를 대신 정하지 않으며, 검증되지 않은 문구를 공식 원문처럼 제시하지 않습니다.

**시작 시 반드시** 먼저 언어를 고르고 확인하세요: 简体中文 / English / Русский / 한국어 / 日本語. 확인 전에는 초보 가이드·백업·습관·방향 선택으로 넘어가지 않습니다. 스크립트: `scripts/Start-LanguageSelect.ps1`. 패널: `packs/language-select/panel.html`. 문자열: `locales/`. 프로그램은 한 벌이며 五语 리소스만 바꿉니다.

라이선스는 MIT입니다. [`LICENSE`](LICENSE)와 [`NOTICE-来源说明.md`](NOTICE-来源说明.md)를 보세요. 사고방식은 MiniAiWorkflow 협업 프레임과 Unity 아키텍처 강의의 계층 아이디어에서 왔으며, 게임 스토리 해설·고증에 맞게 다시 썼습니다. 원본 두 트리는 포함하지 않습니다.

루트 README와 주요 운영 가이드는 中/英/俄/韩/日 다섯 언어로 제공됩니다. 한국어 소개는 이 파일입니다. 더 자세한 설명은 중국어·영어 README와 아래 가이드를 참고하세요.

자세한 가이드:
- [`使用指南.md`](使用指南.md) · [EN](使用指南.en.md) · [RU](使用指南.ru.md) · [KO](使用指南.ko.md) · [JA](使用指南.ja.md)
- [`新手引导.md`](新手引导.md) · [EN](新手引导.en.md) · [RU](新手引导.ru.md) · [KO](新手引导.ko.md) · [JA](新手引导.ja.md)
- [`启动工作流.md`](启动工作流.md) · [EN](启动工作流.en.md) · [RU](启动工作流.ru.md) · [KO](启动工作流.ko.md) · [JA](启动工作流.ja.md)

클론:

```bash
git clone https://github.com/xiangliang404/GameStoryProductionWorkflow.git
```

개인 사용 로그와 본기 검증 기록은 업로드하지 않았습니다.

> V4.21 pending: `scripts/Start-ContentPolicy.ps1` / `scripts/Start-IntegrityCheck.ps1` (content policy + integrity; not DRM).
