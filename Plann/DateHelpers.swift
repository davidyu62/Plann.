import Foundation

// 사용자 설정(주 시작 요일)을 반영한 달력 헬퍼
//
// ※ 개념 분리:
//  - "주 시작 요일" 설정(displayWeekStart)은 **달력 표시 순서**만 정한다
//    (달력 열이 일요일부터냐 월요일부터냐). monthGrid·요일 헤더에만 쓴다.
//  - "한 주"의 실제 경계는 **항상 월요일 시작(월~일)** 이다(planWeekStart).
//    주간속지·주차 계산·주 범위 라벨은 표시 설정과 무관하게 월~일로 잡는다.
enum PlannCalendar {

    // 달력 표시용 시작 요일. weekStartDay: 1 = 일요일, 2 = 월요일 (기본 2)
    static var displayWeekStart: Int {
        let v = UserDefaults.standard.integer(forKey: "weekStartDay")
        return v == 1 ? 1 : 2
    }

    // 계획상 "한 주"는 항상 월요일 시작(고정). 표시 설정과 분리.
    static let planWeekStart = 2

    static func cal() -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale.current
        c.timeZone = TimeZone.current
        // 주차(weekOfYear) 계산이 표시 설정과 무관하게 월요일 기준으로 일관되도록 고정.
        c.firstWeekday = planWeekStart
        return c
    }

    // 사용자에게 보이는 그래픽 DatePicker 전용 달력. cal()과 동일하되
    // firstWeekday만 표시 설정(displayWeekStart)을 따른다 → 선택기 달력의
    // 요일 순서가 월간 달력과 일치한다. 주차 계산에는 쓰지 않는다.
    static func displayCal() -> Calendar {
        var c = cal()
        c.firstWeekday = displayWeekStart
        return c
    }

    // date가 속한 "한 주"(월요일 시작)의 시작일. Calendar.firstWeekday에 의존하지 않고
    // planWeekStart로 직접 계산한다(런타임/로케일이 firstWeekday를 되돌리는 문제 회피).
    static func startOfWeek(_ date: Date) -> Date {
        let c = cal()
        let today = c.startOfDay(for: date)
        let weekday = c.component(.weekday, from: today)   // 1=일 ... 7=토 (고정)
        let offset = (weekday - planWeekStart + 7) % 7
        return c.date(byAdding: .day, value: -offset, to: today) ?? today
    }

    // 달력 표시용: date가 속한 표시-주(설정 시작 요일 기준)의 시작일. monthGrid 전용.
    private static func startOfDisplayWeek(_ date: Date) -> Date {
        let c = cal()
        let today = c.startOfDay(for: date)
        let weekday = c.component(.weekday, from: today)
        let offset = (weekday - displayWeekStart + 7) % 7
        return c.date(byAdding: .day, value: -offset, to: today) ?? today
    }

    static func startOfDay(_ d: Date) -> Date {
        cal().startOfDay(for: d)
    }

    static func startOfMonth(_ d: Date) -> Date {
        let c = cal()
        return c.date(from: c.dateComponents([.year, .month], from: d)) ?? startOfDay(d)
    }

    static func startOfYear(_ d: Date) -> Date {
        let c = cal()
        return c.date(from: c.dateComponents([.year], from: d)) ?? startOfDay(d)
    }

    static func isSameDay(_ a: Date, _ b: Date) -> Bool {
        cal().isDate(a, inSameDayAs: b)
    }

    static func isToday(_ d: Date) -> Bool {
        cal().isDateInToday(d)
    }

    // 해당 월을 포함하는 6주(42칸) 그리드의 날짜들 (달력 표시 시작 요일 기준)
    static func monthGrid(for date: Date) -> [Date] {
        let c = cal()
        let comps = c.dateComponents([.year, .month], from: date)
        guard let firstOfMonth = c.date(from: comps) else { return [] }
        let start = startOfDisplayWeek(firstOfMonth)
        return (0..<42).compactMap { c.date(byAdding: .day, value: $0, to: start) }
    }

    // "한 주"(월요일 시작) 기준, date가 속한 주의 7일 (월~일)
    static func weekDays(for date: Date) -> [Date] {
        let c = cal()
        let start = startOfWeek(date)
        return (0..<7).compactMap { c.date(byAdding: .day, value: $0, to: start) }
    }

    // 달력 표시 시작 요일 기준으로 정렬된 요일 약자 (예: 일 월 화 … 토 / 월 화 … 일)
    static func orderedWeekdaySymbols() -> [String] {
        let syms = ["일", "월", "화", "수", "목", "금", "토"] // index 0 = 일요일
        var out: [String] = []
        for i in 0..<7 {
            out.append(syms[(displayWeekStart - 1 + i) % 7])
        }
        return out
    }

    static func year(of date: Date) -> Int { cal().component(.year, from: date) }
    static func month(of date: Date) -> Int { cal().component(.month, from: date) }
    static func day(of date: Date) -> Int { cal().component(.day, from: date) }
    static func weekOfYear(of date: Date) -> Int { cal().component(.weekOfYear, from: date) }
    static func isSunday(_ d: Date) -> Bool { cal().component(.weekday, from: d) == 1 }

    static func addMonths(_ n: Int, to date: Date) -> Date {
        cal().date(byAdding: .month, value: n, to: date) ?? date
    }
    static func addWeeks(_ n: Int, to date: Date) -> Date {
        cal().date(byAdding: .day, value: n * 7, to: date) ?? date
    }
    static func addDays(_ n: Int, to date: Date) -> Date {
        cal().date(byAdding: .day, value: n, to: date) ?? date
    }

    // 주 범위 라벨: "07.06(Mon) ~ 07.12(Sun)"  (W28 대신 사람이 읽는 날짜 범위)
    static func weekRangeLabel(for date: Date) -> String {
        let days = weekDays(for: date)
        guard let first = days.first, let last = days.last else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "MM.dd(EEE)"
        return "\(f.string(from: first)) ~ \(f.string(from: last))"
    }

    static func format(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = pattern
        return f.string(from: date)
    }

    static func formatEN(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = pattern
        return f.string(from: date)
    }

    // 시각 라벨(로케일 단시간 형식: "오후 3:00" / "3:00 PM")
    static func timeLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale.current
        f.timeStyle = .short
        f.dateStyle = .none
        return f.string(from: date)
    }
}
