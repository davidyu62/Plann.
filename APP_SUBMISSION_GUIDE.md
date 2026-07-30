# Plann. 앱 스토어 제출 가이드

이 문서는 Plann.을 TestFlight → App Store에 올릴 때 필요한 준비/검토 항목을 정리한 체크리스트입니다.
작성 기준 버전: `MARKETING_VERSION 0.1` / `CURRENT_PROJECT_VERSION 1` / 번들 ID `com.ygygood.Plann`.

---

## 0. 제출 전 한눈에 보는 체크리스트

- [ ] **실제 광고 유닛 ID로 교체** (지금은 테스트 광고) — §1
- [ ] **버전/빌드 번호 상향** (0.1 / 1 → 예: 1.0 / 1) — §2
- [ ] **SKAdNetworkItems 추가** (광고 성과 측정, 권장) — §1
- [ ] **app-ads.txt** 게시 (AdMob 권장) — §1
- [ ] **앱 개인정보(App Privacy) 라벨** 작성 — 광고 SDK가 데이터를 수집하므로 "수집 안 함" 아님! — §4
- [ ] **수출 규정(암호화)** 응답 설정 — §5
- [ ] **스크린샷** 아이폰 6.7" + 아이패드 13" 준비 — §3
- [ ] **App Store Connect 앱 레코드** 생성 및 메타데이터 입력 — §6
- [ ] **심사 노트**에 리워드 광고 동작/로그인 설명 — §6
- [ ] **아이패드 실기기/시뮬레이터에서 레이아웃 확인** — §7

---

## 1. 광고: 테스트 → 실제 전환 (필수)

### 현재 상태
- Google Mobile Ads SDK: **통합됨** (SPM).
- `Info.plist > GADApplicationIdentifier`: `ca-app-pub-4332007596408909~3157668452` (실제 앱 ID로 보임).
- `Plann/RewardAds.swift`의 리워드 **유닛 ID**: `ca-app-pub-3940256099942544/1712485313`
  → **구글 공식 테스트 유닛. 항상 테스트 광고만 표시됨.**

### 해야 할 일
1. **AdMob 콘솔**에서 이 앱의 **리워드형(rewarded) 광고 단위**를 생성하고 유닛 ID를 확보.
2. `Plann/RewardAds.swift`의 `rewardedUnitID`를 그 실제 유닛 ID로 교체.
   - ⚠️ 실제 유닛으로 바꾼 뒤 **본인이 직접 광고를 클릭하면 AdMob 계정이 정지**될 수 있음. 실기기 최종 확인은 최소화.
3. **SKAdNetworkItems**를 `Info.plist`에 추가 (구글이 제공하는 최신 SKAdNetwork ID 목록).
   - 없어도 심사는 통과하나, iOS 14+ 광고 기여도 측정을 위해 권장.
4. (권장) **app-ads.txt**를 개발자 웹사이트 루트에 게시해 AdMob에 인증.
5. ATT(앱 추적 투명성): 현재 코드는 `npa=1`(비개인화 광고, IDFA 미사용)이라 **ATT 팝업/`NSUserTrackingUsageDescription` 불필요**. 이 정책을 유지하면 추적 관련 심사 리스크가 낮음.

> 참고: 리워드 광고는 "확장 노트 속지 언락"에만 쓰이고 배너는 없음. fail-open 정책(광고 미충전/오프라인이면 그냥 언락).

---

## 2. 버전 / 빌드 번호

- 현재: `MARKETING_VERSION = 0.1`, `CURRENT_PROJECT_VERSION = 1`.
- App Store 정식 출시라면 마케팅 버전을 **1.0**으로 올리는 것을 권장.
- TestFlight에 올릴 때마다 **빌드 번호(CURRENT_PROJECT_VERSION)는 매번 증가**해야 함 (같은 번호 재업로드 불가).
- Xcode: 타깃 > General > Identity, 또는 `Plann.xcodeproj` 빌드 설정에서 변경.

---

## 3. 스크린샷 요구 사양

App Store Connect는 아래 크기만 있으면 나머지 크기는 자동 스케일 허용:

| 기기 | 권장 사이즈(px) | 대응 시뮬레이터 |
|---|---|---|
| iPhone 6.9"/6.7" | **1290 × 2796** (세로) | iPhone 16 Pro Max / 15 Pro Max |
| iPad 13" | **2048 × 2732** (세로) | iPad Pro 13-inch (M4) |

- 앱이 아이패드를 지원하므로 **아이패드 스크린샷은 필수**.
- 장수: 각 크기당 최소 1장, **최대 10장**. 3~5장 권장.
- 세로(Portrait) 기준. iPhone은 세로 전용, iPad는 세로 캡처 권장.
- 상태바(시간/배터리)는 깔끔하게. 시뮬레이터 `xcrun simctl status_bar`로 정리 가능.

### 시뮬레이터로 캡처하는 기본 절차
```bash
# 1) 시뮬레이터 부팅 & 앱 설치 후
# 2) 상태바 정리(선택)
xcrun simctl status_bar <UDID> override --time "9:41" --batteryState charged --batteryLevel 100
# 3) 캡처
xcrun simctl io <UDID> screenshot ~/Desktop/shot1.png
```

---

## 4. 앱 개인정보(App Privacy) 라벨 — 주의

Plann. 자체는 **로컬 우선(서버 없음, iCloud 동기화)** 이라 앱이 수집하는 데이터는 없지만,
**Google Mobile Ads SDK가 광고 목적으로 데이터를 수집**합니다. 따라서 App Store Connect의
앱 개인정보 설문에서 **"데이터를 수집하지 않음"으로 답하면 안 됩니다.**

- 최소한 다음이 해당될 수 있음(구글 문서 기준, 비개인화 광고라도):
  - **기기 식별자 / 사용 데이터 / 진단** → 목적: **제3자 광고 / 분석**
- 정확한 항목은 Google의 "App Privacy details" 안내를 따라 체크.
- 로그인(Sign in with Apple)은 앱 내부 인증용 — 이메일 등을 서버로 보내지 않으면 "수집" 아님(로컬 인증 상태만 저장).

---

## 5. 수출 규정 (암호화)

- 앱이 표준 HTTPS/시스템 암호화만 사용하고 자체 암호화를 구현하지 않으므로:
- `Info.plist`에 `ITSAppUsesNonExemptEncryption = NO` 추가하면 매 업로드 시 질문이 생략됨.

---

## 6. App Store Connect 절차

1. **App Store Connect > 앱 > 신규 앱**: 이름/기본 언어(한국어)/번들 ID(`com.ygygood.Plann`)/SKU 입력.
2. **Xcode > Archive**: `Product > Archive` (Release, 실기기/Any iOS Device 대상) → Organizer에서 **Distribute App > App Store Connect > Upload**.
3. TestFlight에서 내부 테스트로 먼저 확인.
4. App Store 제출용 메타데이터:
   - 이름/부제/설명/키워드/지원 URL/마케팅 URL
   - 카테고리: 생산성(Productivity)
   - 연령 등급 설문
   - **스크린샷**(§3)
   - **개인정보 처리방침 URL** (광고 SDK 사용 시 필수) — 개인정보 취급/광고 관련 내용 포함
5. **심사 노트(App Review Information)**에 적을 것:
   - 로그인: Sign in with Apple만 사용, 별도 테스트 계정 불필요(로컬 인증).
   - 리워드 광고: "확장 노트 속지" 추가 시에만 노출, 필수 아님(무료 쿼터 존재).
6. **수동/자동 출시** 선택 후 제출.

---

## 7. 아이패드 지원 확인

- 프로젝트 설정: `TARGETED_DEVICE_FAMILY = "1,2"` (아이폰+아이패드 유니버설). ✅
- 방향: iPad는 세로/가로 모두, iPhone은 세로 전용.
- 현재 iPad 전용 레이아웃(사이드바/스플릿뷰)은 없음 → 아이폰 UI가 확대되어 표시됨.
  심사엔 문제없으나, 큰 화면 최적화를 원하면 추후 개선 대상.
- 제출 전 iPad 시뮬레이터(예: iPad Pro 13-inch)에서 각 화면이 깨지지 않는지 육안 확인 권장.

---

## 8. 빌드 검증 명령 (참고)

```bash
xcodebuild -project Plann.xcodeproj -scheme Plann \
  -destination 'generic/platform=iOS Simulator' -sdk iphonesimulator \
  CODE_SIGNING_ALLOWED=NO build
```

아카이브(실제 업로드용)는 Xcode GUI의 Archive 사용을 권장(서명·프로비저닝 필요).
