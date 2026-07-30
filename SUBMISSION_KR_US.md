# Plann. 제출 답안지 (한국 · 미국 배포)

App Store Connect에 입력할 값과 절차를 모아둔 문서. 대상 지역: **대한민국, 미국**. (유럽 미배포 → GDPR/UMP 동의 흐름 불필요.)

관련 문서: `APP_SUBMISSION_GUIDE.md`(전체 가이드), `PRIVACY_POLICY.md`(처리방침 초안), `app-ads.txt`.

---

## 0. 코드/설정에서 이미 완료된 것 ✅
- [x] 실제 광고 앱 ID: `ca-app-pub-4332007596408909~5386892300` (Info.plist)
- [x] 실제 보상형 광고 유닛: `ca-app-pub-4332007596408909/1364032603` (RewardAds.swift)
- [x] `ITSAppUsesNonExemptEncryption = NO` (수출규정 자동 처리)
- [x] `SKAdNetworkItems` 50개 (Info.plist)
- [x] 버전 `1.0` / 빌드 `1`
- [x] 유니버설(아이폰+아이패드)
- [x] 스크린샷 6장 (`design/screenshots/`)

## 0-1. 사람이 직접 해야 하는 것 (앱 밖)
- [ ] **개인정보 처리방침을 웹에 게시** → URL 확보 (`PRIVACY_POLICY.md` 내용 사용. 예: GitHub Pages)
- [ ] **app-ads.txt를 개발자 사이트 루트에 게시** (마케팅 URL 도메인 기준) — AdMob 인증용(권장)
- [ ] App Store Connect에서 앱 레코드 생성 + 아래 메타데이터 입력
- [ ] Xcode Archive → Upload → 심사 제출
- [ ] AdMob에서 **테스트 기기 등록** 후에만 실기기 광고 확인 (본인 실광고 클릭 = 계정 정지)

---

## 1. 앱 개인정보(App Privacy) 라벨 — 입력값

앱 자체는 데이터를 수집하지 않지만 **Google AdMob SDK가 수집**하므로 "수집 안 함"은 불가.
아래는 비개인화(npa=1)·IDFA 미사용 기준 권장 답안. (구글 최신 "App privacy" 안내와 대조 권장.)

**Data Types → 수집으로 표시:**
| 데이터 | 목적 | 사용자 신원 연결 | 추적(Tracking) |
|---|---|---|---|
| Identifiers → Device ID | Third-Party Advertising | 아니오(Not linked) | **아니오** |
| Usage Data → Advertising Data / Product Interaction | Third-Party Advertising, Analytics | 아니오(Not linked) | **아니오** |
| Diagnostics → Crash/Performance (선택) | App Functionality | 아니오 | 아니오 |

- **"Used for Tracking"은 모두 아니오** → npa=1 + IDFA 미사용이므로 **ATT 팝업/`NSUserTrackingUsageDescription` 불필요.**
- 사용자 계획 데이터(할 일/일정/메모): iCloud(사용자 본인 계정) 저장 → 개발자 수집 아님 → 라벨에 표시하지 않음.

---

## 2. 수출 규정 / 연령 등급
- **수출규정:** `ITSAppUsesNonExemptEncryption=NO` 설정됨 → 업로드 시 질문 없음.
- **연령 등급:** 모든 문항 "없음/아니오" → **4+** 예상. ("Made for Kids" 는 **끄기**.)

---

## 3. 메타데이터 (한국어)

- **이름(App Name, 30자):** `Plann - 다이어리 플래너` *(App Store 이름은 전역 고유해야 함. 중복 시 조정)*
- **부제(Subtitle, 30자):** `연·월·주·일 계획과 매일 체크`
- **키워드(Keywords, 100자):**
  `플래너,다이어리,계획,투두,할일,캘린더,일정,스터디플래너,습관,루틴,체크리스트,메모,주간,먼슬리`
- **프로모션 텍스트(170자):**
  `연간 목표를 월·주·일로 나누고 매일 체크하세요. 서버 없는 로컬 우선 플래너로, 데이터는 내 기기와 iCloud에만 있습니다.`
- **설명(Description):**
```
Plann.은 연·월·주·일 계획을 한 권의 다이어리처럼 관리하고 매일 실행을 체크하는 플래너입니다.

• 4단계 계획: 연간 목표 → 월간 → 주간 → 오늘 할 일로 자연스럽게 분해
• 한 곳에서 모두 연결: 어느 화면에서 바꿔도 즉시 반영·집계
• 주간 속지: 요일별 할 일과 주간 목표, 템플릿 불러오기
• 월간 달력: 대한민국 공휴일·대체공휴일 반영, 무제한 이동 + "오늘"
• 오늘 화면: 완료율 링으로 하루 실행률 확인
• 일정 + 알림: 시작·종료 시간과 원하는 시각 알림
• 여러 다이어리(책장), 카테고리(업무·생활·공부) 색 관리
• 라이트/다크, 한국어/영어

로컬 우선(local-first): 자체 서버가 없습니다. 데이터는 내 기기와 iCloud(내 Apple ID)에만 저장·동기화됩니다.
```
- **지원 URL:** (필수, 준비 필요)
- **마케팅 URL:** (선택)
- **개인정보 처리방침 URL:** (필수 — `PRIVACY_POLICY.md` 게시 URL)

---

## 4. Metadata (English)

- **App Name (30):** `Plann - Diary Planner`
- **Subtitle (30):** `Plan year to day, check daily`
- **Keywords (100):**
  `planner,diary,todo,tasks,calendar,schedule,goals,habit,routine,checklist,notes,weekly,monthly,study`
- **Promotional Text (170):**
  `Break yearly goals into month, week, and day, then check them off daily. A local-first planner—your data stays on your device and iCloud.`
- **Description:**
```
Plann. is a planner that manages your year, month, week, and day like a single diary—and lets you check off what you actually do.

• Four levels: yearly goals → monthly → weekly → today's tasks
• Everything connected: edits reflect and roll up instantly across screens
• Weekly page: tasks by weekday, weekly goals, template import
• Monthly calendar: South Korea public holidays, unlimited navigation + "Today"
• Today view: a completion ring for your daily progress
• Events + reminders: start/end times and a reminder at any time you choose
• Multiple diaries (shelf), color-coded categories
• Light/Dark, Korean/English

Local-first: no servers of our own. Your data is stored and synced only on your device and your iCloud (your Apple ID).
```
- **Support URL / Privacy Policy URL:** required.

---

## 5. 심사 노트 (App Review Information)
```
- 로그인: Sign in with Apple만 사용합니다. 별도 테스트 계정이 필요 없습니다(로컬 인증).
- 광고: 보상형 광고(Google AdMob)는 "무료 한도 이후 추가 노트 페이지 잠금 해제"에서만,
  사용자가 버튼을 눌러 옵트인할 때만 노출됩니다. 필수 아님(기본 무료 한도 제공).
- 로컬 우선 앱으로 자체 서버가 없으며 사용자 데이터는 기기/iCloud에만 저장됩니다.
```

---

## 6. 업로드 절차 (요약)
1. Xcode에서 팀/서명 설정 후 `Product > Archive` (대상: Any iOS Device).
2. Organizer → `Distribute App` → App Store Connect → Upload.
3. App Store Connect에서 빌드 선택, 위 메타데이터·스크린샷·개인정보 라벨 입력.
4. TestFlight 내부 테스트로 실기기 확인(광고는 테스트 기기 등록 후).
5. 심사 제출 → 출시.

> 재업로드마다 빌드 번호(`CURRENT_PROJECT_VERSION`)를 1씩 올려야 합니다(현재 1).
