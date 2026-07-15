import Foundation

// 대한민국 공휴일 — 로컬 계산(외부 API·데이터 없음).
// 양력 고정 공휴일 + 음력 공휴일(설날·추석·부처님오신날)을 iOS 음력(.chinese) 캘린더로 어느 해든 계산.
// ※ 대체공휴일은 아직 미포함(규칙이 연도별로 달라 추후 반영).
enum Holidays {
    private static let greg = Calendar(identifier: .gregorian)
    private static let lunarCal = Calendar(identifier: .chinese)

    // 양력 고정 공휴일 "월-일" → (한국어, 영어)
    private static let solar: [String: (String, String)] = [
        "1-1":   ("신정", "New Year’s Day"),
        "3-1":   ("삼일절", "Independence Movement Day"),
        "5-5":   ("어린이날", "Children’s Day"),
        "6-6":   ("현충일", "Memorial Day"),
        "8-15":  ("광복절", "Liberation Day"),
        "10-3":  ("개천절", "National Foundation Day"),
        "10-9":  ("한글날", "Hangeul Day"),
        "12-25": ("성탄절", "Christmas"),
    ]

    // 해당 날짜의 공휴일 이름(현재 앱 언어). 공휴일이 아니면 nil.
    static func name(for date: Date) -> String? {
        guard let pair = pair(for: date) else { return nil }
        return L(pair.0, pair.1)
    }

    // 공휴일 여부만 필요할 때.
    static func isHoliday(_ date: Date) -> Bool { pair(for: date) != nil }

    // (한국어, 영어) 이름 쌍.
    private static func pair(for date: Date) -> (String, String)? {
        let c = greg.dateComponents([.year, .month, .day], from: date)
        guard let y = c.year, let m = c.month, let d = c.day else { return nil }
        let day = greg.startOfDay(for: date)

        if let s = solar["\(m)-\(d)"] { return s }

        // 설날 연휴(음력 1/1 전날·당일·다음날)
        if let seol = lunar(year: y, month: 1, day: 1), within(day, seol, [-1, 0, 1]) {
            return ("설날", "Korean New Year")
        }
        // 추석 연휴(음력 8/15 전날·당일·다음날)
        if let chuseok = lunar(year: y, month: 8, day: 15), within(day, chuseok, [-1, 0, 1]) {
            return ("추석", "Chuseok")
        }
        // 부처님오신날(음력 4/8, 당일)
        if let buddha = lunar(year: y, month: 4, day: 8), greg.isDate(day, inSameDayAs: buddha) {
            return ("부처님오신날", "Buddha’s Birthday")
        }
        return nil
    }

    private static func within(_ d: Date, _ base: Date, _ offsets: [Int]) -> Bool {
        offsets.contains { off in
            guard let x = greg.date(byAdding: .day, value: off, to: base) else { return false }
            return greg.isDate(d, inSameDayAs: x)
        }
    }

    // 음력(month/day)이 그 양력 연도에 떨어지는 양력 날짜. 연·holiday별 캐시.
    private static var cache: [String: Date?] = [:]
    private static func lunar(year y: Int, month lm: Int, day ld: Int) -> Date? {
        let key = "\(y)-\(lm)-\(ld)"
        if let v = cache[key] { return v }
        let result = computeLunar(year: y, month: lm, day: ld)
        cache[key] = result
        return result
    }

    private static func computeLunar(year y: Int, month lm: Int, day ld: Int) -> Date? {
        var comps = DateComponents(); comps.year = y; comps.month = 1; comps.day = 1
        guard let start = greg.date(from: comps) else { return nil }
        for i in 0..<366 {
            guard let day = greg.date(byAdding: .day, value: i, to: start) else { break }
            if greg.component(.year, from: day) != y { break }
            let lc = lunarCal.dateComponents([.month, .day, .isLeapMonth], from: day)
            if lc.month == lm, lc.day == ld, !(lc.isLeapMonth ?? false) {
                return greg.startOfDay(for: day)
            }
        }
        return nil
    }
}
