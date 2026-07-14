import Foundation
import SwiftData

// 반복 주기
enum Recurrence: Int, CaseIterable, Identifiable {
    case none = 0, daily, weekly, biweekly, monthly
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .none: return "없음"
        case .daily: return "매일"
        case .weekly: return "매주"
        case .biweekly: return "격주"
        case .monthly: return "매월"
        }
    }
}

// MARK: - Diary (최상위: 여러 권의 다이어리 = 책장의 한 권)
@Model final class Diary {
    var title: String = ""
    var coverColorHex: String = "2A4670"
    var order: Int = 0
    var createdAt: Date = Date()
    // 마지막으로 보던 페이지의 order (설정 "마지막 페이지에서 이어보기"용)
    var lastOpenedPageOrder: Int = 0

    @Relationship(deleteRule: .cascade, inverse: \Category.diary) var categories: [Category]? = []
    @Relationship(deleteRule: .cascade, inverse: \PlanTask.diary) var tasks: [PlanTask]? = []
    @Relationship(deleteRule: .cascade, inverse: \YearlyGoal.diary) var yearlyGoals: [YearlyGoal]? = []
    @Relationship(deleteRule: .cascade, inverse: \MonthlyGoal.diary) var monthlyGoals: [MonthlyGoal]? = []
    @Relationship(deleteRule: .cascade, inverse: \WeeklyGoal.diary) var weeklyGoals: [WeeklyGoal]? = []
    @Relationship(deleteRule: .cascade, inverse: \TaskTemplate.diary) var templates: [TaskTemplate]? = []
    @Relationship(deleteRule: .cascade, inverse: \DailyLog.diary) var logs: [DailyLog]? = []
    @Relationship(deleteRule: .cascade, inverse: \NotePage.diary) var notes: [NotePage]? = []
    @Relationship(deleteRule: .cascade, inverse: \PlanEvent.diary) var events: [PlanEvent]? = []

    init(title: String, coverColorHex: String, order: Int = 0) {
        self.title = title
        self.coverColorHex = coverColorHex
        self.order = order
        self.createdAt = Date()
    }

    // 특정 날짜의 할 일
    func tasks(on day: Date) -> [PlanTask] {
        let c = PlannCalendar.cal()
        return (tasks ?? [])
            .filter { c.isDate($0.date, inSameDayAs: day) }
            .sorted { $0.order < $1.order }
    }

    // 특정 날짜에 걸치는 개인일정 (기간 일정은 시작~종료 사이 모든 날에 표시)
    // 정렬: 기간/종일 먼저 → 시작 시각 순
    func events(on day: Date) -> [PlanEvent] {
        let c = PlannCalendar.cal()
        let d = c.startOfDay(for: day)
        return (events ?? [])
            .filter { e in
                let s = c.startOfDay(for: e.startDate)
                let en = c.startOfDay(for: e.endDate)
                return d >= s && d <= en
            }
            .sorted {
                let a = $0.isAllDay || $0.isMultiDay
                let b = $1.isAllDay || $1.isMultiDay
                if a != b { return a }
                return $0.startDate < $1.startDate
            }
    }
}

// MARK: - Category (업무/생활/공부 등)
@Model final class Category {
    var name: String = ""
    var colorHex: String = "2A4670"
    var order: Int = 0
    var diary: Diary?
    @Relationship(inverse: \PlanTask.category) var tasks: [PlanTask]? = []

    init(name: String, colorHex: String, order: Int = 0) {
        self.name = name
        self.colorHex = colorHex
        self.order = order
    }
}

// MARK: - PlanTask (일별 할 일 · 실행 최소 단위)  ※ 'Task'는 동시성 타입과 충돌하므로 PlanTask 사용
@Model final class PlanTask {
    var title: String = ""
    var date: Date = Date()
    var isDone: Bool = false
    var doneAt: Date?
    var order: Int = 0
    var note: String?
    var templateID: UUID?
    var diary: Diary?
    var category: Category?
    var weeklyGoal: WeeklyGoal?

    init(title: String, date: Date, category: Category? = nil) {
        self.title = title
        self.date = date
        self.category = category
    }

    func toggle() {
        isDone.toggle()
        doneAt = isDone ? Date() : nil
    }
}

// MARK: - PlanEvent (개인일정 · 약속 등)  ※ 할 일(PlanTask)과 별개: 특정 기간에 일어나는 이벤트
@Model final class PlanEvent {
    var title: String = ""
    var startDate: Date = Date()     // 시작 일시(종일이면 날짜만 의미)
    var endDate: Date = Date()       // 종료 일시(기간 일정이면 시작과 다른 날). 단일이면 시작과 같은 날.
    var isAllDay: Bool = true
    var colorHex: String = "2A4670"  // 사용자가 고른 구분 색
    var note: String = ""
    var createdAt: Date = Date()
    var diary: Diary?

    init(title: String, startDate: Date, endDate: Date, isAllDay: Bool = true, colorHex: String = "2A4670") {
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.colorHex = colorHex
        self.createdAt = Date()
    }

    // 시작~종료가 서로 다른 날이면 기간(여러 날) 일정
    var isMultiDay: Bool { !PlannCalendar.isSameDay(startDate, endDate) }

    // 목록에 표시할 라벨
    // 기간: "7/14 ~ 7/18"(종일) · "7/14 오후 3:00 ~ 7/18 오전 10:00"(시간)
    // 단일: "종일" · "오후 3:00" · "오후 3:00 ~ 4:00"
    var timeText: String {
        if isMultiDay {
            let s = PlannCalendar.format(startDate, "M/d")
            let e = PlannCalendar.format(endDate, "M/d")
            if isAllDay { return "\(s) ~ \(e)" }
            return "\(s) \(PlannCalendar.timeLabel(startDate)) ~ \(e) \(PlannCalendar.timeLabel(endDate))"
        }
        if isAllDay { return L("종일", "All-day") }
        let s = PlannCalendar.timeLabel(startDate)
        let e = PlannCalendar.timeLabel(endDate)
        return s == e ? s : "\(s) ~ \(e)"
    }
}

// MARK: - Goals
@Model final class YearlyGoal {
    var year: Int = 2026
    var title: String = ""
    var detail: String?
    var isDone: Bool = false
    var order: Int = 0
    var diary: Diary?
    @Relationship(inverse: \MonthlyGoal.parentYearly) var monthlyGoals: [MonthlyGoal]? = []

    init(year: Int, title: String) {
        self.year = year
        self.title = title
    }
}

@Model final class MonthlyGoal {
    var year: Int = 2026
    var month: Int = 1
    var title: String = ""
    var isDone: Bool = false
    var order: Int = 0
    var diary: Diary?
    var parentYearly: YearlyGoal?
    @Relationship(inverse: \WeeklyGoal.parentMonthly) var weeklyGoals: [WeeklyGoal]? = []

    init(year: Int, month: Int, title: String) {
        self.year = year
        self.month = month
        self.title = title
    }
}

@Model final class WeeklyGoal {
    var year: Int = 2026
    var weekOfYear: Int = 1
    var title: String = ""
    var isDone: Bool = false
    var order: Int = 0
    var diary: Diary?
    var parentMonthly: MonthlyGoal?
    @Relationship(inverse: \PlanTask.weeklyGoal) var tasks: [PlanTask]? = []

    init(year: Int, weekOfYear: Int, title: String) {
        self.year = year
        self.weekOfYear = weekOfYear
        self.title = title
    }
}

// MARK: - TaskTemplate (사전 정의 할 일 · 요일/주기/기간 + 주간 불러오기)
@Model final class TaskTemplate {
    var uuid: UUID = UUID()   // 생성된 Task와 연결하는 안정적 식별자
    var title: String = ""
    var note: String?
    var weekday: Int?          // [레거시] 1=월..7=일 단일 요일. 마이그레이션 fallback + 구버전 CloudKit 호환용
    var weekdaysMask: Int = 0  // [신규] 다중 요일 비트마스크. bit0=월(our 1)..bit6=일(our 7). 0=미지정(레거시 weekday 참조)
    var recurrence: Int = Recurrence.weekly.rawValue
    var startDate: Date?
    var endDate: Date?
    var order: Int = 0
    var diary: Diary?
    var category: Category?

    init(title: String) {
        self.title = title
    }
}

// our-weekday(1=월..7=일) 집합 ↔ 비트마스크(bit0=월..bit6=일)
enum WeekdayMask {
    static func encode(_ days: Set<Int>) -> Int {
        days.filter { (1...7).contains($0) }.reduce(0) { $0 | (1 << ($1 - 1)) }
    }
    static func decode(_ mask: Int) -> Set<Int> {
        Set((1...7).filter { mask & (1 << ($0 - 1)) != 0 })
    }
}

extension TaskTemplate {
    // 유효 요일 집합: mask≠0이면 마스크 비트, mask==0이고 weekday≠nil이면 레거시 단일 요일, 둘 다 없으면 빈 배열.
    // 항상 월→일(1..7) 오름차순.
    var effectiveWeekdays: [Int] {
        if weekdaysMask != 0 { return WeekdayMask.decode(weekdaysMask).sorted() }
        if let wd = weekday, (1...7).contains(wd) { return [wd] }
        return []
    }
}

// MARK: - DailyLog (하루 메모)
@Model final class DailyLog {
    var date: Date = Date()
    var memo: String = ""
    var diary: Diary?

    init(date: Date, memo: String = "") {
        self.date = date
        self.memo = memo
    }
}

// MARK: - NotePage (다이어리 페이지 = 속지: 시간 4종[연·월·주·일] + 노트 6종)
// 하나의 다이어리는 이 페이지들의 순서 있는 목록(바인더)이다. `kind`는 PageKind.rawValue.
@Model final class NotePage {
    var kind: Int = 0            // PageKind rawValue
    var title: String = ""
    var order: Int = 0
    var createdAt: Date = Date()
    // 시간 페이지(연·월·주·일)가 고정된 기간의 앵커 날짜. 노트 페이지는 사용하지 않음.
    var anchorDate: Date = Date()
    // 텍스트형 속지 내용
    var text: String = ""        // 무지/모눈 본문, 코넬 본문
    var cue: String = ""         // 코넬 단서
    var summary: String = ""     // 코넬 요약
    var q1: String = ""          // 4칸
    var q2: String = ""
    var q3: String = ""
    var q4: String = ""
    var diary: Diary?
    @Relationship(deleteRule: .cascade, inverse: \NoteItem.page) var items: [NoteItem]? = []

    init(kind: Int, title: String) {
        self.kind = kind
        self.title = title
        self.createdAt = Date()
    }
}

// 체크리스트 항목 / 트래커 습관 행
@Model final class NoteItem {
    var title: String = ""
    var done: Bool = false       // 체크리스트
    var marksCSV: String = ""    // 트래커: 체크된 일자 "3,5,12"
    var order: Int = 0
    var page: NotePage?

    init(title: String, order: Int = 0) {
        self.title = title
        self.order = order
    }

    // 트래커용 마크 헬퍼
    func marks() -> Set<Int> {
        Set(marksCSV.split(separator: ",").compactMap { Int($0) })
    }
    func setMarks(_ s: Set<Int>) {
        marksCSV = s.sorted().map(String.init).joined(separator: ",")
    }
    func toggleMark(_ day: Int) {
        var s = marks()
        if s.contains(day) { s.remove(day) } else { s.insert(day) }
        setMarks(s)
    }
}
