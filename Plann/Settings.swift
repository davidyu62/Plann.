import SwiftUI
import SwiftData
import UserNotifications

// 가벼운 언어 헬퍼 — appLanguage: 0 시스템/1 한국어/2 English
// (신규 화면은 L()로 한/영 모두 제공. 기존 화면 전면 번역은 순차 적용 예정)
func L(_ ko: String, _ en: String) -> String {
    let lang = UserDefaults.standard.integer(forKey: "appLanguage")
    if lang == 2 { return en }
    if lang == 1 { return ko }
    // 시스템: 기기 언어가 영어 계열이면 영어
    let code = Locale.current.language.languageCode?.identifier ?? "ko"
    return code == "en" ? en : ko
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var ctx
    @State private var showDeleteConfirm = false
    @AppStorage("weekStartDay") private var weekStartDay = 2
    @AppStorage("autoRollover") private var autoRollover = false
    @AppStorage("resumeLastPage") private var resumeLastPage = true
    @AppStorage("themeMode") private var themeMode = 0
    @AppStorage("appLanguage") private var appLanguage = 0

    var body: some View {
        NavigationStack {
            Form {
                Section(L("일반", "General")) {
                    Picker(L("언어", "Language"), selection: $appLanguage) {
                        Text(L("시스템", "System")).tag(0)
                        Text("한국어").tag(1)
                        Text("English").tag(2)
                    }
                    Picker(L("테마", "Theme"), selection: $themeMode) {
                        Text(L("시스템", "System")).tag(0)
                        Text("White").tag(1)
                        Text("Black").tag(2)
                    }
                }

                Section(L("계획", "Planning")) {
                    Picker(L("주 시작 요일", "Week starts on"), selection: $weekStartDay) {
                        Text(L("일요일", "Sunday")).tag(1)
                        Text(L("월요일", "Monday")).tag(2)
                    }
                    Toggle(L("지난 미완 할 일 자동 이월", "Roll over unfinished tasks"), isOn: $autoRollover)
                    Toggle(L("마지막 페이지에서 이어보기", "Resume on last page"), isOn: $resumeLastPage)
                }

                Section {
                    Label(L("데이터는 기기와 iCloud에만 저장됩니다.", "Your data stays on this device and iCloud."),
                          systemImage: "lock.fill")
                        .font(.footnote)
                        .foregroundStyle(Paper.ink2)
                } header: {
                    Text(L("저장 · 동기화", "Storage · Sync"))
                }

                Section {
                    Button(L("로그아웃", "Sign out"), role: .destructive) {
                        UserDefaults.standard.set(false, forKey: "isLoggedIn")
                        dismiss()
                    }
                }

                Section {
                    Button(L("탈퇴 (계정·데이터 삭제)", "Delete account & data"),
                           role: .destructive) {
                        showDeleteConfirm = true
                    }
                } footer: {
                    Text(L("모든 다이어리·할 일·메모가 이 기기와 iCloud에서 영구 삭제되며 되돌릴 수 없습니다.",
                           "All diaries, tasks, and notes are permanently deleted from this device and iCloud. This cannot be undone."))
                }
            }
            .scrollContentBackground(.hidden)
            .background(Paper.bg.ignoresSafeArea())
            .navigationTitle(L("설정", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("완료", "Done")) { dismiss() }
                }
            }
            .confirmationDialog(
                L("정말 탈퇴하시겠어요?", "Delete your account?"),
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button(L("탈퇴 · 전체 삭제", "Delete everything"), role: .destructive) {
                    deleteAccount()
                }
                Button(L("취소", "Cancel"), role: .cancel) {}
            } message: {
                Text(L("모든 데이터가 영구 삭제되고 로그아웃됩니다. 이 작업은 되돌릴 수 없습니다.",
                       "All data will be permanently deleted and you will be signed out. This cannot be undone."))
            }
        }
    }

    // 탈퇴: 로컬/iCloud 데이터 전체 삭제 + 알림 취소 + 로그인 해제.
    // 서버가 없어 계정 실체는 로컬 데이터이며, 삭제 후 로그인 화면으로 복귀한다.
    private func deleteAccount() {
        // 예약·전달된 로컬 알림 모두 취소
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()

        // SwiftData 전 모델 삭제(배치 삭제 후 저장). 관계는 cascade로 함께 정리됨.
        try? ctx.delete(model: Diary.self)
        try? ctx.delete(model: Category.self)
        try? ctx.delete(model: PlanTask.self)
        try? ctx.delete(model: PlanEvent.self)
        try? ctx.delete(model: YearlyGoal.self)
        try? ctx.delete(model: MonthlyGoal.self)
        try? ctx.delete(model: WeeklyGoal.self)
        try? ctx.delete(model: TaskTemplate.self)
        try? ctx.delete(model: DailyLog.self)
        try? ctx.delete(model: NotePage.self)
        try? ctx.delete(model: NoteItem.self)
        try? ctx.save()

        UserDefaults.standard.set(false, forKey: "isLoggedIn")
        dismiss()
    }
}

// 지난 미완 할 일 자동 이월
enum Rollover {
    static func run(for diary: Diary) {
        guard UserDefaults.standard.bool(forKey: "autoRollover") else { return }
        let today = PlannCalendar.startOfDay(Date())
        for t in (diary.tasks ?? []) where !t.isDone {
            if PlannCalendar.startOfDay(t.date) < today {
                t.date = today
            }
        }
    }
}
