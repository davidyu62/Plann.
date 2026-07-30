import Foundation
import SwiftData

#if DEBUG
// MARK: - App Store 스크린샷 하네스 (DEBUG 전용 · 릴리스 영향 없음)
//
// 실행 환경변수 PLANN_SHOT=week|month|day 가 있으면
//  (a) 로컬 스토어를 깨끗이 시드하고, (b) isLoggedIn=true 로 로그인 게이트를 우회하며,
//  (c) BookshelfView/DiaryContainerView/MonthlyView 의 DEBUG-gated 로직이
//      첫 다이어리를 자동으로 열고 해당 종류의 페이지를 자동 선택한다.
//
// 시드 기준일: 2026-07-30(목). 샘플 데이터는 이 날짜 근처(2026년 7월)로 앵커링한다.
enum ScreenshotHarness {
    // PLANN_SHOT 값(week/month/day). 없으면 nil → 하네스 비활성.
    static var shot: String? {
        let v = ProcessInfo.processInfo.environment["PLANN_SHOT"]?
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return (v?.isEmpty == false) ? v : nil
    }

    static var isActive: Bool { shot != nil }

    // 진입 시 선택할 페이지 종류.
    static var targetKind: PageKind {
        switch shot {
        case "month": return .monthly
        case "day":   return .daily
        default:      return .weekly
        }
    }

    // 시드 기준일: 2026-07-30
    static var anchor: Date {
        var c = DateComponents()
        c.year = 2026; c.month = 7; c.day = 30; c.hour = 9; c.minute = 0
        return PlannCalendar.cal().date(from: c) ?? Date()
    }

    // 특정 월/일/시각(2026년) Date 생성 헬퍼.
    private static func dt(_ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        var c = DateComponents()
        c.year = 2026; c.month = month; c.day = day; c.hour = hour; c.minute = minute
        return PlannCalendar.cal().date(from: c) ?? Date()
    }

    // PlannApp init 에서 호출. 환경변수가 있으면 로그인 켜고 깨끗이 시드한다.
    static func prepareIfNeeded(container: ModelContainer) {
        guard isActive else { return }
        // 스크린샷은 항상 한국어 UI로.
        UserDefaults.standard.set(1, forKey: "appLanguage")   // 1 = 한국어
        UserDefaults.standard.set(2, forKey: "weekStartDay")  // 월요일 시작
        UserDefaults.standard.set(true, forKey: "isLoggedIn")
        UserDefaults.standard.set(true, forKey: "resumeLastPage")

        // init(nonisolated)에서 호출되므로 main-actor 격리된 mainContext 대신 새 컨텍스트 사용.
        let ctx = ModelContext(container)
        // 기존 다이어리 제거(멱등).
        if let existing = try? ctx.fetch(FetchDescriptor<Diary>()) {
            for d in existing { ctx.delete(d) }
        }
        seed(in: ctx)
        try? ctx.save()
    }

    // MARK: - 시드 본체
    private static func seed(in ctx: ModelContext) {
        let diary = Diary(title: "2026 다이어리", coverColorHex: "2A4670", order: 0)
        ctx.insert(diary)
        Seed.defaultCategories(for: diary, in: ctx)

        // 카테고리 참조(order: 0 업무 · 1 생활 · 2 공부)
        let cats = (diary.categories ?? []).sorted { $0.order < $1.order }
        func cat(_ i: Int) -> Category? { cats.indices.contains(i) ? cats[i] : nil }
        let work = cat(0), life = cat(1), study = cat(2)

        // 색상(카테고리/이벤트 구분)
        let navy = "2A4670", green = "35553E", gold = "C29A3E"
        let red = "7A343E", teal = "2E5A5A"

        // MARK: 시간 페이지 4종 (연·월·주·일) — 모두 2026-07-30 앵커
        diary.insertPage(kind: .yearly,  anchor: anchor, in: ctx)
        diary.insertPage(kind: .monthly, anchor: anchor, in: ctx)
        diary.insertPage(kind: .weekly,  anchor: anchor, in: ctx)
        diary.insertPage(kind: .daily,   anchor: anchor, in: ctx)

        // MARK: 목표
        // 연간 목표
        for (i, t) in ["건강 체력 만들기", "책 24권 읽기", "사이드 프로젝트 출시"].enumerated() {
            let g = YearlyGoal(year: 2026, title: t)
            g.order = i; g.isDone = (i == 0); g.diary = diary
            ctx.insert(g)
        }
        // 월간 목표(7월)
        for (i, pair) in [("상반기 목표 점검", true),
                          ("여름 휴가 계획 세우기", false),
                          ("운동 루틴 정착시키기", false)].enumerated() {
            let g = MonthlyGoal(year: 2026, month: 7, title: pair.0)
            g.order = i; g.isDone = pair.1; g.diary = diary
            ctx.insert(g)
        }
        // 주간 목표(7/30이 속한 주)
        let week = PlannCalendar.weekOfYear(of: anchor)
        for (i, pair) in [("분기 보고서 완성하기", true),
                          ("매일 운동 30분", false),
                          ("주말에 책 한 권 읽기", false)].enumerated() {
            let g = WeeklyGoal(year: 2026, weekOfYear: week, title: pair.0)
            g.order = i; g.isDone = pair.1; g.diary = diary
            ctx.insert(g)
        }

        // MARK: 할 일 (월 7/27 ~ 일 8/2)
        // (월, 일, 제목, 카테고리, 완료)
        struct T { let m: Int; let d: Int; let title: String; let cat: Category?; let done: Bool }
        let tasks: [T] = [
            // 월 7/27
            T(m: 7, d: 27, title: "팀 주간회의 준비", cat: work,  done: true),
            T(m: 7, d: 27, title: "요가 클래스", cat: life,       done: true),
            T(m: 7, d: 27, title: "영어 단어 30개", cat: study,   done: false),
            // 화 7/28
            T(m: 7, d: 28, title: "기획안 초안 작성", cat: work,  done: true),
            T(m: 7, d: 28, title: "장보기", cat: life,            done: false),
            // 수 7/29
            T(m: 7, d: 29, title: "디자인 리뷰", cat: work,       done: true),
            T(m: 7, d: 29, title: "러닝 5km", cat: life,          done: true),
            T(m: 7, d: 29, title: "온라인 강의 1강", cat: study,  done: true),
            // 목 7/30 (오늘/데일리 — 풍성하게)
            T(m: 7, d: 30, title: "분기 보고서 마감", cat: work,  done: false),
            T(m: 7, d: 30, title: "거래처 미팅", cat: work,       done: true),
            T(m: 7, d: 30, title: "저녁 약속 준비", cat: life,    done: true),
            T(m: 7, d: 30, title: "알고리즘 문제 2개", cat: study, done: false),
            T(m: 7, d: 30, title: "독서 30분", cat: study,        done: true),
            // 금 7/31
            T(m: 7, d: 31, title: "주간 회고 정리", cat: work,    done: false),
            T(m: 7, d: 31, title: "집 청소", cat: life,           done: false),
            // 토 8/1
            T(m: 8, d: 1,  title: "북한산 등산", cat: life,       done: false),
            T(m: 8, d: 1,  title: "사이드 프로젝트", cat: study,  done: false),
            // 일 8/2
            T(m: 8, d: 2,  title: "가족 식사", cat: life,         done: false),
            T(m: 8, d: 2,  title: "다음 주 계획", cat: work,      done: false),
        ]
        // 같은 날 안에서의 순서 부여
        var orderByDay: [String: Int] = [:]
        for t in tasks {
            let day = dt(t.m, t.d)
            let key = "\(t.m)-\(t.d)"
            let ord = orderByDay[key, default: 0]
            orderByDay[key] = ord + 1
            let p = PlanTask(title: t.title, date: day, category: t.cat)
            p.order = ord
            p.isDone = t.done
            if t.done { p.doneAt = day }
            p.diary = diary
            ctx.insert(p)
        }

        // MARK: 개인일정 (월 전반 + 그 주)
        // (제목, 시작, 종료, 종일?, 색)
        struct E { let title: String; let start: Date; let end: Date; let allDay: Bool; let color: String }
        let events: [E] = [
            // 7월 전반에 뿌려 달력 셀에 막대가 보이도록
            E(title: "프로젝트 킥오프", start: dt(7, 3),  end: dt(7, 3),  allDay: true, color: navy),
            E(title: "정기 점검",     start: dt(7, 9),  end: dt(7, 9),  allDay: true, color: gold),
            E(title: "중간 보고",     start: dt(7, 15), end: dt(7, 15), allDay: true, color: navy),
            E(title: "워크숍",        start: dt(7, 17), end: dt(7, 18), allDay: true, color: teal),
            E(title: "건강검진",      start: dt(7, 22), end: dt(7, 22), allDay: true, color: red),
            E(title: "동창 모임",     start: dt(7, 24, 18, 0), end: dt(7, 24, 21, 0), allDay: false, color: gold),
            // 그 주(7/27~8/2)
            E(title: "디자인 리뷰",   start: dt(7, 29), end: dt(7, 29), allDay: true, color: green),
            E(title: "거래처 미팅",   start: dt(7, 30, 9, 30),  end: dt(7, 30, 10, 30), allDay: false, color: navy),
            E(title: "저녁 약속",     start: dt(7, 30, 19, 0),  end: dt(7, 30, 21, 0),  allDay: false, color: gold),
            E(title: "치과 예약",     start: dt(7, 31, 14, 0),  end: dt(7, 31, 14, 30), allDay: false, color: red),
            E(title: "가족 여행",     start: dt(8, 1),  end: dt(8, 2),  allDay: true, color: teal),
        ]
        for e in events {
            let ev = PlanEvent(title: e.title, startDate: e.start, endDate: e.end,
                               isAllDay: e.allDay, colorHex: e.color)
            ev.diary = diary
            ctx.insert(ev)
        }

        // MARK: 데일리 메모(7/30)
        let log = DailyLog(date: PlannCalendar.startOfDay(anchor),
                           memo: "오전에 집중이 잘 됐다. 보고서 마감까지 조금만 더!\n저녁 약속 전에 알고리즘 문제도 마무리하기.")
        log.diary = diary
        ctx.insert(log)
    }
}
#endif
