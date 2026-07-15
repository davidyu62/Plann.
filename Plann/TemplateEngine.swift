import Foundation
import SwiftData

// 사전 정의 할 일(TaskTemplate)을 실제 Task로 펼쳐 넣는 엔진.
// 불러오기는 anchor가 속한 "그 주(월~일)"에만 반영한다(기간·장기 반복 없음).
//   - 매일: 그 주 7일 전체
//   - 그 외(매주/격주/매월): 선택한 요일에 해당하는 그 주의 날짜
//   - 없음: anchor 당일
enum TemplateEngine {

    @discardableResult
    static func apply(_ template: TaskTemplate, to diary: Diary, anchor: Date, ctx: ModelContext) -> Int {
        let cal = PlannCalendar.cal()
        let week = PlannCalendar.weekDays(for: anchor)   // [월..일] 7일
        guard week.count == 7 else { return 0 }

        let rec = Recurrence(rawValue: template.recurrence) ?? .weekly
        let targets: [Date]
        switch rec {
        case .daily:
            targets = week.map { PlannCalendar.startOfDay($0) }
        case .none:
            targets = [PlannCalendar.startOfDay(anchor)]
        default: // 매주/격주/매월 — 그 주의 선택 요일들 (단일 주라 서로 동일하게 동작)
            let days = template.effectiveWeekdays.isEmpty ? [1] : template.effectiveWeekdays
            targets = days.compactMap { (1...7).contains($0) ? PlannCalendar.startOfDay(week[$0 - 1]) : nil }
        }

        var created = 0
        let existing = diary.tasks ?? []
        for day in targets.sorted() {
            let dup = existing.contains {
                $0.templateID == template.uuid && cal.isDate($0.date, inSameDayAs: day)
            }
            if dup { continue }
            let t = PlanTask(title: template.title, date: day)
            t.category = template.category
            t.note = template.note
            t.templateID = template.uuid
            t.diary = diary
            t.order = (diary.tasks?.count ?? 0) + created
            ctx.insert(t)
            created += 1
        }
        return created
    }
}

// 요일/주기 표시 헬퍼
enum TemplateFormat {
    static let weekdayNames = ["월", "화", "수", "목", "금", "토", "일"]
    static let weekdayNamesEn = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    static func weekdayName(_ our: Int) -> String {
        guard our >= 1, our <= 7 else { return "" }
        return L(weekdayNames[our - 1], weekdayNamesEn[our - 1])
    }

    static func recurrenceLabel(_ r: Recurrence) -> String {
        switch r {
        case .none: return L("없음", "Once")
        case .daily: return L("매일", "Daily")
        case .weekly: return L("매주", "Weekly")
        case .biweekly: return L("격주", "Biweekly")
        case .monthly: return L("매월", "Monthly")
        }
    }

    static func badge(_ t: TaskTemplate) -> String {
        guard let rec = Recurrence(rawValue: t.recurrence) else { return "" }
        let recLabel = recurrenceLabel(rec)
        let days = t.effectiveWeekdays   // 월→일 오름차순
        guard !days.isEmpty, rec != .daily, rec != .none else { return recLabel }
        if days.count == 7 { return L("매일", "Every day") }
        let names = days.map(weekdayName).joined(separator: "·")
        return "\(recLabel) \(names)"    // 예: "매주 월·수·금"
    }
}
