import Foundation

// 대한민국 공휴일 — 로컬 계산(외부 API·데이터 없음).
// 양력 고정 공휴일 + 음력 공휴일(설날·추석·부처님오신날) + 대체공휴일.
// 음력은 iOS 음력(.chinese) 캘린더로 어느 해든 계산. 연도별 맵을 만들어 대체공휴일까지 해소 후 캐시.
enum Holidays {
    private static let greg = Calendar(identifier: .gregorian)
    private static let lunarCal = Calendar(identifier: .chinese)

    // 대체공휴일 트리거: 없음 / 토·일 / 일·중복 / 토·일·중복
    private enum Sub { case none, satSun, sunOrHoliday, satSunOrHoliday }

    private struct Occ {
        let date: Date
        let ko: String
        let en: String
        let sub: Sub
        let after: Date   // 대체일 탐색 시작 기준(연휴는 마지막 날)
    }

    // 해당 날짜의 공휴일 이름(현재 앱 언어). 공휴일이 아니면 nil.
    static func name(for date: Date) -> String? {
        let y = greg.component(.year, from: date)
        if let p = yearMap(y)[greg.startOfDay(for: date)] { return L(p.0, p.1) }
        return nil
    }

    static func isHoliday(_ date: Date) -> Bool {
        let y = greg.component(.year, from: date)
        return yearMap(y)[greg.startOfDay(for: date)] != nil
    }

    // MARK: - 연도별 맵 (대체공휴일 포함)

    private static var yearCache: [Int: [Date: (String, String)]] = [:]
    private static func yearMap(_ y: Int) -> [Date: (String, String)] {
        if let m = yearCache[y] { return m }
        let m = build(y)
        yearCache[y] = m
        return m
    }

    private static func build(_ y: Int) -> [Date: (String, String)] {
        var occs: [Occ] = []
        func gDay(_ m: Int, _ d: Int) -> Date? {
            var c = DateComponents(); c.year = y; c.month = m; c.day = d
            return greg.date(from: c).map { greg.startOfDay(for: $0) }
        }

        // 양력 고정 공휴일
        let solar: [(Int, Int, String, String, Sub)] = [
            (1, 1, "신정", "New Year’s Day", .none),
            (3, 1, "삼일절", "Independence Movement Day", .satSun),
            (5, 5, "어린이날", "Children’s Day", .satSunOrHoliday),
            (6, 6, "현충일", "Memorial Day", .none),
            (8, 15, "광복절", "Liberation Day", .satSun),
            (10, 3, "개천절", "National Foundation Day", .satSun),
            (10, 9, "한글날", "Hangeul Day", .satSun),
            (12, 25, "성탄절", "Christmas", .satSunOrHoliday),
        ]
        for (m, d, ko, en, s) in solar {
            if let dt = gDay(m, d) { occs.append(Occ(date: dt, ko: ko, en: en, sub: s, after: dt)) }
        }

        // 음력: 설날·추석 3일 연휴, 부처님오신날 당일
        func block(_ center: Date) -> [Date] {
            [-1, 0, 1].compactMap { greg.date(byAdding: .day, value: $0, to: center) }.map { greg.startOfDay(for: $0) }
        }
        if let seol = lunar(year: y, month: 1, day: 1) {
            let b = block(seol); let end = b.max() ?? seol
            for dt in b { occs.append(Occ(date: dt, ko: "설날", en: "Korean New Year", sub: .sunOrHoliday, after: end)) }
        }
        if let chuseok = lunar(year: y, month: 8, day: 15) {
            let b = block(chuseok); let end = b.max() ?? chuseok
            for dt in b { occs.append(Occ(date: dt, ko: "추석", en: "Chuseok", sub: .sunOrHoliday, after: end)) }
        }
        if let buddha = lunar(year: y, month: 4, day: 8) {
            occs.append(Occ(date: buddha, ko: "부처님오신날", en: "Buddha’s Birthday", sub: .satSunOrHoliday, after: buddha))
        }

        // 기본 공휴일 맵 + 날짜 집합
        var map: [Date: (String, String)] = [:]
        for o in occs where map[o.date] == nil { map[o.date] = (o.ko, o.en) }
        var occupied = Set(occs.map { $0.date })

        // 날짜별 대체공휴일 필요 판단(같은 날 여러 공휴일이면 한 번만)
        var byDate: [Date: [Occ]] = [:]
        for o in occs { byDate[o.date, default: []].append(o) }

        struct Req { let date: Date; let after: Date }
        var reqs: [Req] = []
        for (dt, list) in byDate {
            let wd = greg.component(.weekday, from: dt)   // 1=일 … 7=토
            let isSun = wd == 1, isSat = wd == 7
            let overlap = Set(list.map { $0.ko }).count >= 2   // 서로 다른 공휴일이 겹침
            var need = false
            for o in list {
                switch o.sub {
                case .none: break
                case .satSun: if isSat || isSun { need = true }
                case .sunOrHoliday: if isSun || overlap { need = true }
                case .satSunOrHoliday: if isSat || isSun || overlap { need = true }
                }
            }
            if need { reqs.append(Req(date: dt, after: list.map { $0.after }.max() ?? dt)) }
        }

        // 대체일 배정: 기준일 다음날부터 토·일·기존 공휴일이 아닌 첫 날
        for r in reqs.sorted(by: { $0.after == $1.after ? $0.date < $1.date : $0.after < $1.after }) {
            var cursor = greg.date(byAdding: .day, value: 1, to: r.after)!
            while true {
                let wd = greg.component(.weekday, from: cursor)
                if wd != 1 && wd != 7 && !occupied.contains(cursor) { break }
                cursor = greg.date(byAdding: .day, value: 1, to: cursor)!
            }
            occupied.insert(cursor)
            if map[cursor] == nil { map[cursor] = ("대체공휴일", "Substitute Holiday") }
        }
        return map
    }

    // MARK: - 음력 → 양력 (연·holiday별 캐시)

    private static var lunarCache: [String: Date?] = [:]
    private static func lunar(year y: Int, month lm: Int, day ld: Int) -> Date? {
        let key = "\(y)-\(lm)-\(ld)"
        if let v = lunarCache[key] { return v }
        let result = computeLunar(year: y, month: lm, day: ld)
        lunarCache[key] = result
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
