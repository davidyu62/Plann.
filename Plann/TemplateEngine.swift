import Foundation
import SwiftData

// 사전 정의 할 일(TaskTemplate)을 실제 Task로 펼쳐 넣는 엔진.
// 기본 동작: 지정 기간(startDate~endDate) 끝까지 주기에 맞춰 반복 생성. 기간 미지정 시 시작일로부터 1년.
enum TemplateEngine {

    @discardableResult
    static func apply(_ template: TaskTemplate, to diary: Diary, anchor: Date, ctx: ModelContext) -> Int {
        let cal = PlannCalendar.cal()
        let start = PlannCalendar.startOfDay(template.startDate ?? anchor)
        let defaultEnd = cal.date(byAdding: .year, value: 1, to: start) ?? start
        let end = PlannCalendar.startOfDay(template.endDate ?? defaultEnd)
        guard end >= start else { return 0 }

        let rec = Recurrence(rawValue: template.recurrence) ?? .weekly
        let dates = occurrences(rec: rec, weekday: template.weekday, start: start, end: end, cal: cal)

        var created = 0
        let existing = diary.tasks ?? []
        for day in dates {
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

    private static func occurrences(rec: Recurrence, weekday: Int?, start: Date, end: Date, cal: Calendar) -> [Date] {
        var out: [Date] = []
        switch rec {
        case .none:
            out = [start]
        case .daily:
            var d = start
            while d <= end {
                out.append(d)
                guard let n = cal.date(byAdding: .day, value: 1, to: d) else { break }
                d = n
                if out.count > 800 { break }
            }
        case .weekly, .biweekly:
            let step = (rec == .biweekly) ? 2 : 1
            guard var d = firstMatchingWeekday(weekday ?? 1, from: start, cal: cal) else { break }
            while d <= end {
                out.append(d)
                guard let n = cal.date(byAdding: .day, value: 7 * step, to: d) else { break }
                d = n
                if out.count > 200 { break }
            }
        case .monthly:
            var monthCursor = start
            while monthCursor <= end {
                if let wd = weekday {
                    if let d = firstWeekdayInMonth(wd, of: monthCursor, cal: cal), d >= start, d <= end {
                        out.append(d)
                    }
                } else {
                    out.append(monthCursor)
                }
                guard let n = cal.date(byAdding: .month, value: 1, to: monthCursor) else { break }
                monthCursor = n
                if out.count > 60 { break }
            }
        }
        return out
    }

    // our weekday(1=월..7=일) → Calendar weekday(1=일..7=토)
    private static func calWeekday(_ our: Int) -> Int { (our % 7) + 1 }

    private static func firstMatchingWeekday(_ our: Int, from: Date, cal: Calendar) -> Date? {
        let target = calWeekday(our)
        for i in 0..<7 {
            guard let d = cal.date(byAdding: .day, value: i, to: from) else { continue }
            if cal.component(.weekday, from: d) == target { return d }
        }
        return from
    }

    private static func firstWeekdayInMonth(_ our: Int, of date: Date, cal: Calendar) -> Date? {
        let comps = cal.dateComponents([.year, .month], from: date)
        guard let firstOfMonth = cal.date(from: comps) else { return nil }
        return firstMatchingWeekday(our, from: firstOfMonth, cal: cal)
    }
}

// 요일/주기 표시 헬퍼
enum TemplateFormat {
    static let weekdayNames = ["월", "화", "수", "목", "금", "토", "일"]

    static func weekdayName(_ our: Int) -> String {
        guard our >= 1, our <= 7 else { return "" }
        return weekdayNames[our - 1]
    }

    static func badge(_ t: TaskTemplate) -> String {
        let rec = Recurrence(rawValue: t.recurrence)?.label ?? ""
        if let wd = t.weekday, Recurrence(rawValue: t.recurrence) != .daily {
            return "\(rec) \(weekdayName(wd))"
        }
        return rec
    }
}
