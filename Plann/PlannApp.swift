import SwiftUI
import SwiftData

@main
struct PlannApp: App {
    let container: ModelContainer

    init() {
        let schema = Schema([
            Diary.self, Category.self, PlanTask.self,
            YearlyGoal.self, MonthlyGoal.self, WeeklyGoal.self,
            TaskTemplate.self, DailyLog.self,
            NotePage.self, NoteItem.self, PlanEvent.self
        ])
        // 로컬 저장 위치를 명시(초기화 시 파일을 지울 수 있도록).
        let storeURL = URL.applicationSupportDirectory.appending(path: "Plann.store")

        #if DEBUG
        // 개발 중: 실행할 때마다 데이터 초기화(쌓인 테스트 다이어리 제거).
        // 데이터를 유지하고 싶으면 실행 환경변수 PLANN_KEEP=1 을 설정.
        if ProcessInfo.processInfo.environment["PLANN_KEEP"] != "1" {
            let fm = FileManager.default
            for url in [storeURL,
                        storeURL.deletingPathExtension().appendingPathExtension("store-shm"),
                        storeURL.deletingPathExtension().appendingPathExtension("store-wal")] {
                try? fm.removeItem(at: url)
            }
        }
        #endif

        do {
            // 현재는 로컬 저장. CloudKit 동기화는 Xcode에서 iCloud capability 추가 후
            // ModelConfiguration(cloudKitDatabase:)로 전환.
            let config = ModelConfiguration(schema: schema, url: storeURL)
            container = try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("ModelContainer 생성 실패: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}

struct RootView: View {
    @AppStorage("isLoggedIn") private var isLoggedIn = false
    @AppStorage("themeMode") private var themeMode = 0      // 0 시스템 · 1 White · 2 Black
    @AppStorage("appLanguage") private var appLanguage = 0  // 0 시스템 · 1 한국어 · 2 English

    // 리워드 광고 제공자(SDK 미도입 시 무광고 스텁). 속지 언락에 사용.
    @State private var rewardProvider: RewardSlotProvider = RewardGate.makeProvider()

    private var colorScheme: ColorScheme? {
        switch themeMode {
        case 1: return .light
        case 2: return .dark
        default: return nil
        }
    }

    private var locale: Locale? {
        switch appLanguage {
        case 1: return Locale(identifier: "ko")
        case 2: return Locale(identifier: "en")
        default: return nil
        }
    }

    var body: some View {
        Group {
            if isLoggedIn {
                BookshelfView()
            } else {
                LoginView()
            }
        }
        .preferredColorScheme(colorScheme)
        .environment(\.locale, locale ?? Locale.current)
        .environment(\.rewardProvider, rewardProvider)
        .task { RewardGate.startAdsIfAvailable() }
    }
}
