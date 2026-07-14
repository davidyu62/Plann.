import SwiftUI
import UIKit

// MARK: - Color from hex
extension Color {
    // 라이트/다크에 따라 자동 전환되는 색
    static func adaptive(_ lightHex: String, _ darkHex: String) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(traits.userInterfaceStyle == .dark ? Color(hex: darkHex) : Color(hex: lightHex))
        })
    }

    init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r, g, b, a: Double
        switch s.count {
        case 8:
            r = Double((v >> 24) & 0xff) / 255
            g = Double((v >> 16) & 0xff) / 255
            b = Double((v >> 8) & 0xff) / 255
            a = Double(v & 0xff) / 255
        case 6:
            r = Double((v >> 16) & 0xff) / 255
            g = Double((v >> 8) & 0xff) / 255
            b = Double(v & 0xff) / 255
            a = 1
        default:
            r = 0; g = 0; b = 0; a = 1
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

// MARK: - Paper palette (다이어리 종이 톤 · White/Black 테마 자동 대응)
enum Paper {
    static let bg = Color.adaptive("F4EFE3", "2A251E")
    static let bg2 = Color.adaptive("EFE8D8", "241F19")
    static let line = Color.adaptive("DCD3BE", "3A342A")
    static let lineStrong = Color.adaptive("C9BFA6", "494130")
    static let ink = Color.adaptive("322F29", "ECE3D2")
    static let ink2 = Color.adaptive("6A6357", "B7AD99")
    static let ink3 = Color.adaptive("9C9585", "857C6B")
    static let redMargin = Color.adaptive("CF938C", "D98A92")

    static let secYear = Color.adaptive("A97D4C", "C6A164")
    static let secMonth = Color.adaptive("2A4670", "7E8BE0")
    static let secWeek = Color.adaptive("35553E", "6FB58A")
    static let secDay = Color.adaptive("7A343E", "D98A92")
    static let secNote = Color.adaptive("4A463E", "B7AD99")
}

// MARK: - Cover color palette
enum Palette {
    static let coverColors: [String] = [
        "2A4670", "35553E", "7A343E", "B58A54",
        "3B3A34", "B47C86", "C29A3E", "2E5A5A"
    ]
}

// MARK: - PageKind (다이어리에 끼우는 모든 속지 종류: 시간 페이지 4종 + 노트 양식 6종)
// rawValue 주의: 기존 노트 속지(NotePage.kind에 저장된 0~5)를 보존하기 위해 노트는 0~5 그대로 두고
// 시간 페이지(연·월·주·일)를 6~9에 덧붙인다. UI 노출 순서는 `catalog`(시간 → 노트)로 별도 관리.
enum PageKind: Int, CaseIterable, Identifiable {
    // 노트 양식 (기존 rawValue 유지)
    case checklist = 0, cornell = 1, blank = 2, grid = 3, fourPane = 4, tracker = 5
    // 시간 페이지 (신규)
    case yearly = 6, monthly = 7, weekly = 8, daily = 9

    var id: Int { rawValue }

    // 시간 페이지(특정 기간에 고정)인가. 노트는 기간이 없다.
    var isTimePage: Bool { self == .yearly || self == .monthly || self == .weekly || self == .daily }
    // 추가 시 기간 선택이 필요한가(= 시간 페이지).
    var needsPeriod: Bool { isTimePage }

    // 카탈로그/개요 노출 순서 (시간 페이지 먼저, 그다음 노트 양식)
    static let catalog: [PageKind] = [.yearly, .monthly, .weekly, .daily,
                                      .checklist, .cornell, .blank, .grid, .fourPane, .tracker]

    // 짧은 라벨 (개요·썸네일 배지)
    var shortLabel: String {
        switch self {
        case .yearly: return L("연", "Y")
        case .monthly: return L("월", "M")
        case .weekly: return L("주", "W")
        case .daily: return L("일", "D")
        case .checklist: return L("체크", "List")
        case .cornell: return L("코넬", "Cornell")
        case .blank: return L("무지", "Blank")
        case .grid: return L("모눈", "Grid")
        case .fourPane: return L("4칸", "4-pane")
        case .tracker: return L("트래커", "Tracker")
        }
    }

    var title: String {
        switch self {
        case .yearly: return L("연간", "Yearly")
        case .monthly: return L("먼슬리", "Monthly")
        case .weekly: return L("위클리", "Weekly")
        case .daily: return L("데일리", "Daily")
        case .checklist: return L("체크리스트", "Checklist")
        case .cornell: return L("코넬 노트", "Cornell")
        case .blank: return L("무지 노트", "Blank")
        case .grid: return L("모눈 노트", "Grid")
        case .fourPane: return L("4칸 노트", "Four-pane")
        case .tracker: return L("먼슬리 트래커", "Monthly Tracker")
        }
    }

    var icon: String {
        switch self {
        case .yearly: return "calendar"
        case .monthly: return "calendar.badge.clock"
        case .weekly: return "calendar.day.timeline.left"
        case .daily: return "sun.max"
        case .checklist: return "checklist"
        case .cornell: return "rectangle.split.2x1"
        case .blank: return "doc"
        case .grid: return "grid"
        case .fourPane: return "rectangle.split.2x2"
        case .tracker: return "square.grid.3x3"
        }
    }

    var color: Color {
        switch self {
        case .yearly: return Paper.secYear
        case .monthly: return Paper.secMonth
        case .weekly: return Paper.secWeek
        case .daily: return Paper.secDay
        default: return Paper.secNote
        }
    }

    // 바인더 정렬용 — 같은 시점이면 연 < 월 < 주 < 일 순, 노트 양식은 맨 뒤.
    var sortTier: Int {
        switch self {
        case .yearly:  return 0
        case .monthly: return 1
        case .weekly:  return 2
        case .daily:   return 3
        default:       return 4
        }
    }

    // 페이지가 바인더에서 놓일 시점(정렬 기준일). 날짜 없는 노트 양식은 맨 뒤(distantFuture).
    func sortDate(for anchor: Date) -> Date {
        switch self {
        case .yearly:  return PlannCalendar.startOfYear(anchor)
        case .monthly: return PlannCalendar.startOfMonth(anchor)
        case .weekly:  return PlannCalendar.weekDays(for: anchor).first ?? PlannCalendar.startOfDay(anchor)
        case .daily:   return PlannCalendar.startOfDay(anchor)
        default:       return .distantFuture
        }
    }

    // 시간 페이지가 특정 기간에 고정됐을 때, 그 기간을 사람이 읽는 라벨로.
    func periodLabel(for date: Date) -> String {
        switch self {
        case .yearly:  return PlannCalendar.format(date, "yyyy년")
        case .monthly: return PlannCalendar.format(date, "yyyy년 M월")
        case .weekly:  return PlannCalendar.weekRangeLabel(for: date)
        case .daily:   return PlannCalendar.format(date, "yyyy년 M월 d일")
        default:       return ""
        }
    }
}
