# CLAUDE.md — Plann.

이 파일은 Claude Code가 이 저장소에서 작업할 때 따르는 지침입니다.

## 프로젝트 한 줄 정의
연·월·주·일 계획을 세우고 매일 실행 여부를 체크하는 **로컬 우선(local-first) iOS 플래너 앱**. 서버 없음, iCloud로 기기 간 동기화.

## 현재 상태
- **단계: 개발 진행 중.** UI 방향 = **Option B(다이어리 스타일) 확정**, **여러 다이어리(책장)** 지원.
- Xcode 프로젝트: `Plann.xcodeproj` + 소스 `Plann/`. 타깃 iOS 17, SwiftUI + SwiftData.
- 시안: `design/sample-ui-diary.html`(확정 방향), `design/sample-ui.html`(Option A 참고 보관).
- 설계문서: `DESIGN.md` (v0.4).
- **write 권한(사전 확인 불필요):** 이 저장소의 **모든 파일**(`.md`·`.html`·`.swift`·`.pbxproj` 및 프로젝트 전체)을 자유롭게 생성·수정·삭제한다(묻지 않음). 시안(.html) 변경 시 `DESIGN.md`도 함께 맞춘다. **단, 사소한 변경이 아니면 아래 '작업 워크플로우'에 따라 설계·승인을 먼저 거친다**(권한은 그대로, 순서만 규정).
- Swift/프로젝트 코드는 사용자가 개발 진행을 승인함. 큰 방향 전환이 아닌 한, **설계·승인 절차를 거친 뒤** 계속 진행한다.

## 작업 워크플로우 (설계 → 승인 → 개발)
사용자가 명령해도 **곧바로 파일을 수정하지 않는다.** 다음 순서를 따른다.
1. **설계 (Fable):** `Agent` 툴로 **`model: fable`** 서브에이전트(`Plan`/`Explore` 등 읽기전용 타입)를 띄워 설계안을 작성한다. 설계안은 변경 목적·대상 파일·구현 접근·검증 방법을 포함한다.
2. **승인:** 설계안을 사용자에게 제시하고 **승인을 받는다.** 승인 전에는 구현하지 않는다.
3. **개발 (Opus):** 승인 후 `Agent` 툴로 **`model: opus`** 서브에이전트(`general-purpose`/`claude` 등 구현 가능한 타입)를 띄워 실제 코드·파일을 수정한다.
- **적용 범위:** 오타·단순 문구 교정 등 **명백히 사소한 변경을 제외한 모든 실질적 변경**에 적용한다. 사소한 수정은 이 절차 없이 바로 진행한다.
- **모델 지정:** 설계는 항상 Fable, 구현은 항상 Opus 서브에이전트로 위임한다.

## 빌드 / 검증
- 컴파일 검증: `xcodebuild -project Plann.xcodeproj -scheme Plann -destination 'generic/platform=iOS Simulator' -sdk iphonesimulator CODE_SIGNING_ALLOWED=NO build`
- SwiftData 모델명에 **`Task` 금지**(Swift 동시성 `Task`와 충돌) → `PlanTask` 사용.
- CloudKit 동기화는 Xcode에서 iCloud capability + 컨테이너 추가가 필요. 현재는 **로컬 SwiftData 스토어**로 동작하도록 구성(추후 capability 추가 시 활성). CloudKit 제약(옵셔널 관계·기본값·unique 금지)을 미리 준수.
- **스크린샷/수동 테스트용 DEBUG 시드**(`DebugSeed.swift`, DEBUG 전용). 런치 환경변수로 제어:
  `PLANN_SEED=1`(샘플 다이어리 시드), `PLANN_NAV=1`(첫 다이어리 열기), `PLANN_OPEN=1`(표지 건너뛰고 페이지), `PLANN_SECTION=year|month|week|day`.
  예: `SIMCTL_CHILD_PLANN_SEED=1 SIMCTL_CHILD_PLANN_NAV=1 SIMCTL_CHILD_PLANN_OPEN=1 SIMCTL_CHILD_PLANN_SECTION=week xcrun simctl launch <dev> com.ygygood.Plann`
- 소스는 파일시스템 동기화 그룹(`Plann/`)이라 파일 추가 시 pbxproj 수정 불필요.

## 기술 스택
- **언어/프레임워크:** Swift 5.10+, SwiftUI (iOS 17+ 타깃)
- **로컬 저장:** SwiftData (`@Model`)
- **동기화:** CloudKit (SwiftData + `ModelConfiguration(cloudKitDatabase:)`의 private DB). 자체 서버 없이 사용자의 Apple ID로 동작.
- **로그인:** AuthenticationServices — Sign in with Apple. 첫 화면. 자체 서버·이메일 회원가입 없음.
- **다국어:** String Catalog(.xcstrings) — **한국어/영어**, 설정에서 전환.
- **테마:** White / Black + 시스템, 설정에서 전환.
- **아키텍처:** MV(뷰 + `@Observable` 모델), 화면 단위 폴더링. 과한 추상화 지양.
- **최소 의존성:** 서드파티 라이브러리 없이 표준 프레임워크만 사용하는 것을 기본으로 한다. 추가가 필요하면 먼저 제안하고 승인받는다.

## 핵심 도메인 개념
계획은 4계층으로 위→아래 분해되고, 실행 체크는 아래→위로 집계된다. **네 화면(오늘·주간·월간·연간)은 같은 엔티티를 공유**하므로 한 곳의 변경이 모든 화면·집계에 즉시 반영되어야 한다.
- **YearlyGoal** (연간) → **MonthlyGoal** (월간) → **WeeklyGoal** (주간) → **Task** (일별 할 일). 상위 링크는 모두 옵셔널.
- **Task**는 특정 날짜에 속하고 `isDone` 상태를 가진다. 완료율은 하위 요소로부터 **계산**한다(저장 금지).
- **TaskTemplate** (사전 정의 할 일): 요일(weekday)·주기(recurrence)·기간(start/end)을 지정해 저장. 주간 화면의 **불러오기**로 해당 주에 Task를 생성한다.
- **Category** (업무/생활/공부): 색 + 이름, 사용자 편집. 기본 3종 시드.
- **DailyLog**: 하루 자유 메모. ※ **컨디션/기분 입력은 범위에서 제외**.
- 자세한 스키마는 `DESIGN.md` §3을 단일 출처(source of truth)로 삼는다.

## 화면 구조
0. **로그인** — Sign in with Apple (미로그인 시 첫 화면)
1. **오늘(Today)** — 오늘 할 일 + 완료율 링 (로그인 후 진입)
2. **주간(Weekly)** — 주간 목표 + 일별 할 일 목록 + 템플릿 불러오기 (핵심 화면, 참고 이미지 위클리 속지 기준)
3. **월간(Monthly)** — 월 달력(무제한 이동 + "오늘" 버튼) + 월간 목표 체크
4. **연간(Yearly)** — 12개월 목표 개요 + 달성률
- 상세/관리: 데일리 노트(카테고리별 할 일 + 메모), 할 일 템플릿, 카테고리 관리, 설정(언어·테마·주 시작 요일·미완 이월·동기화).

## 작업 규칙
- **사용자와 한국어로 소통한다.** 코드 식별자는 영어, UI 노출 문자열은 `String Catalog`(.xcstrings)로 **한국어·영어 모두** 제공(설정에서 전환).
- 시안(UI) 변경 요청이 오면 **`design/sample-ui.html`과 `DESIGN.md`를 함께 갱신**한다. 둘이 어긋나지 않게 유지한다.
- 날짜/주차 계산은 사용자 캘린더/로케일과 **설정의 주 시작 요일**(월간·주간 공통, 기본 월요일)을 존중한다. 달력 이동은 **무제한**이며 "오늘" 버튼으로 복귀한다.
- 새 기능 제안 시 로컬 우선·오프라인 동작·프라이버시(데이터가 기기·iCloud를 벗어나지 않음) 원칙을 깨지 않는지 먼저 확인한다.
- 커밋/푸시는 사용자가 요청할 때만 한다. 이 저장소는 아직 git 초기화 전일 수 있으니 필요하면 먼저 확인한다.

## 문서 지도
- `DESIGN.md` — 제품·기능·데이터 모델·화면·동기화 설계 (상세 단일 출처)
- `design/sample-ui.html` — Option A(앱 스타일) 시안
- `design/sample-ui-diary.html` — Option B(다이어리 스타일) 시안
- `CLAUDE.md` — (이 파일) 작업 지침
