import SwiftUI

// MARK: - 리워드 광고 추상화
// 수익화 = 리워드 광고 "낱장 교환권" 모델. 확장 노트 속지를 다이어리당 무료 쿼터까지 준 뒤,
// 이후 추가 1건당 짧은 리워드 광고 1편으로 언락한다. 배너는 쓰지 않는다(종이 감성·프라이버시 보호).
//
// 광고 SDK(Google Mobile Ads)는 서드파티라 별도 도입이 필요하다. 그동안에도 앱이 빌드·동작하도록
// 광고 슬롯을 프로토콜로 분리하고, 기본값은 무광고 스텁을 쓴다. SDK를 붙이면 AdRewardProvider가
// 자동 활성(`#if canImport(GoogleMobileAds)`)된다. 방향을 바꿔도 이 프로토콜만 갈아끼우면 된다.

// 리워드 요청 결과.
enum RewardOutcome {
    case earned       // 리워드 획득 → 언락
    case unavailable  // 광고 미충전/오프라인/미로드 → fail-open 정책상 언락
    case dismissed    // 사용자가 광고를 중간에 닫음 → 언락하지 않음
}

// 광고 슬롯 제공자. 실제 표시는 제공자 내부에서 메인 액터로 처리한다.
protocol RewardSlotProvider {
    func requestReward() async -> RewardOutcome
}

// 무광고 스텁: 항상 즉시 획득. SDK 미도입 기본값 + DEBUG/시뮬레이터/스크린샷용.
final class StubRewardProvider: RewardSlotProvider {
    func requestReward() async -> RewardOutcome { .earned }
}

// MARK: - 게이트 설정 & 팩토리
enum RewardGate {
    // 한 다이어리에서 광고 없이 쓸 수 있는 "기본 무료" 속지 수(평생). (열린 노브)
    static let freeBaseQuota = 5
    // 기본 쿼터를 다 쓴 뒤, 하루에 무료로 더 끼울 수 있는 속지 수.
    static let freeDailyQuota = 1

    // 다음 속지 1장을 추가할 때 광고가 필요한지 판정.
    // 규칙: ①기본 무료 5장 → ②이후 하루 1장 무료 → ③그 다음부터는 1장당 광고 1편.
    // existingNoteCount = 현재 이 다이어리의 속지 수, addedTodayCount = 오늘 끼운 속지 수.
    static func needsReward(existingNoteCount: Int, addedTodayCount: Int) -> Bool {
        if existingNoteCount < freeBaseQuota { return false }   // ① 기본 무료 구간
        return addedTodayCount >= freeDailyQuota                // ② 오늘 무료분 소진 → ③ 광고
    }

    // fail-open: 리워드를 얻었거나(earned) 광고가 없을 때(unavailable) 언락. 사용자 취소만 막는다.
    static func grants(_ outcome: RewardOutcome) -> Bool {
        switch outcome {
        case .earned, .unavailable: return true
        case .dismissed: return false
        }
    }

    @MainActor
    static func makeProvider() -> RewardSlotProvider {
        #if canImport(GoogleMobileAds)
        return AdRewardProvider()
        #else
        return StubRewardProvider()
        #endif
    }

    // 앱 시작 시 1회 호출(있을 때만 SDK 초기화).
    @MainActor
    static func startAdsIfAvailable() {
        #if canImport(GoogleMobileAds)
        AdRewardProvider.start()
        #endif
    }
}

// MARK: - Environment 주입
private struct RewardProviderKey: EnvironmentKey {
    static let defaultValue: RewardSlotProvider = StubRewardProvider()
}

extension EnvironmentValues {
    var rewardProvider: RewardSlotProvider {
        get { self[RewardProviderKey.self] }
        set { self[RewardProviderKey.self] = newValue }
    }
}

// MARK: - 실제 AdMob 제공자 (Google Mobile Ads SDK 도입 시 자동 활성)
// Info.plist(빌드 설정)에 GADApplicationIdentifier 필요 — 현재 앱 ID로 설정됨.
// 지금은 구글 테스트 유닛을 써서 "테스트 광고"만 뜬다(본인 실제 광고 클릭 = 계정 정지). 출시 시 실제 유닛으로 교체.
// API는 SDK 11.x의 GAD 접두 API(Prospero_app과 동일)로 맞춤.
#if canImport(GoogleMobileAds)
import GoogleMobileAds

@MainActor
final class AdRewardProvider: NSObject, RewardSlotProvider, GADFullScreenContentDelegate {
    // 구글 공식 리워드 "테스트" 유닛 — 항상 테스트 광고. 출시 시 실제 유닛으로 교체:
    //   운영 예) "ca-app-pub-4332007596408909/2471272740"
    private static let rewardedUnitID = "ca-app-pub-3940256099942544/1712485313"
    private var rewarded: GADRewardedAd?
    private var continuation: CheckedContinuation<RewardOutcome, Never>?
    private var didEarn = false

    static func start() {
        GADMobileAds.sharedInstance().start(completionHandler: nil)
    }

    private func load() async -> GADRewardedAd? {
        let request = GADRequest()
        // 비개인화 광고 강제(ATT/IDFA 미사용). "추적 안 함" 유지.
        let extras = GADExtras()
        extras.additionalParameters = ["npa": "1"]
        request.register(extras)
        return try? await GADRewardedAd.load(withAdUnitID: Self.rewardedUnitID, request: request)
    }

    func requestReward() async -> RewardOutcome {
        var loaded = rewarded
        if loaded == nil { loaded = await load() }
        guard let ad = loaded else { return .unavailable }
        rewarded = nil
        guard let root = Self.topViewController() else { return .unavailable }
        didEarn = false
        ad.fullScreenContentDelegate = self
        // 광고를 띄우고, 닫힐 때(델리게이트)까지 리워드 획득 여부를 기다린다.
        let outcome = await withCheckedContinuation { (cont: CheckedContinuation<RewardOutcome, Never>) in
            self.continuation = cont
            ad.present(fromRootViewController: root) { [weak self] in self?.didEarn = true }
        }
        Task { self.rewarded = await self.load() }  // 다음 요청용 미리 로드
        return outcome
    }

    // 광고가 닫히면 리워드 획득 여부로 결과 확정.
    nonisolated func adDidDismissFullScreenContent(_ ad: GADFullScreenPresentingAd) {
        Task { @MainActor in
            self.continuation?.resume(returning: self.didEarn ? .earned : .dismissed)
            self.continuation = nil
        }
    }

    nonisolated func ad(_ ad: GADFullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        Task { @MainActor in
            self.continuation?.resume(returning: .unavailable)
            self.continuation = nil
        }
    }

    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var top = scene?.windows.first { $0.isKeyWindow }?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}
#endif
