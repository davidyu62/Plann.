import SwiftUI
import SwiftData

// 페이지 삽입 공용 로직 — 추가 카탈로그(PagePickerSheet)와 "오늘로 가기" 허브가 공유한다.
extension Diary {
    // 페이지를 기간(연·월·주·일) 순서에 맞는 자리에 끼우고 저장한다.
    // 시간 페이지는 기간 순서에 맞는 자리에 자동으로 들어간다(예: 8월 뒤에 7월을 만들면 7월이 앞으로).
    @discardableResult
    func insertPage(kind: PageKind, anchor: Date, in ctx: ModelContext) -> NotePage {
        let page = NotePage(kind: kind.rawValue, title: kind.isTimePage ? "" : kind.title)
        page.anchorDate = anchor
        page.diary = self
        if kind == .checklist || kind == .tracker {
            let item = NoteItem(title: "", order: 0)
            item.page = page
            ctx.insert(item)
        }
        ctx.insert(page)
        // 기간(연·월·주·일) 순서상 알맞은 위치에 끼우고 전체 order를 다시 매긴다.
        let newKey = (kind.sortDate(for: anchor), kind.sortTier)
        let existing = (notes ?? [])
            .filter { $0.persistentModelID != page.persistentModelID }
            .sorted { $0.order < $1.order }
        // 자기보다 뒤 시점의 첫 페이지 앞에 끼운다. 없으면 맨 끝.
        var insertAt = existing.count
        for (i, p) in existing.enumerated() {
            let k = PageKind(rawValue: p.kind) ?? .blank
            if (k.sortDate(for: p.anchorDate), k.sortTier) > newKey { insertAt = i; break }
        }
        var arr = existing
        arr.insert(page, at: insertAt)
        for (i, p) in arr.enumerated() { p.order = i }
        // 먼저 저장해 persistentModelID를 영구 ID로 확정한다.
        // (저장 전 임시 ID를 selection으로 넘기면, 몇 초 뒤 autosave가 영구 ID로
        //  재매핑하는 순간 selection이 어떤 페이지와도 매칭되지 않아 인덱스 0=연간 속지로
        //  자동 이동해 버리는 버그가 생긴다.)
        try? ctx.save()
        return page
    }
}

// 페이지 추가 카탈로그 — 시간 페이지(연·월·주·일) + 노트 양식(6종).
// 무료 쿼터(기본 5장 + 하루 1장) 초과 시 리워드 광고로 언락(수익화, RewardAds.swift 참조).
struct PagePickerSheet: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rewardProvider) private var rewardProvider
    @Bindable var diary: Diary
    // 추가된 페이지로 자동 이동시키기 위한 콜백(호출부에서 선택 페이지 갱신).
    var onAdded: (PersistentIdentifier) -> Void = { _ in }

    // 시간 페이지 기간 선택 대기 중인 종류
    @State private var periodKind: PageKind?
    @State private var periodDate = Date()
    // 광고 시청 대기 중인 추가 요청
    @State private var rewardPending: PendingAdd?
    // 같은 기간의 시간 페이지가 이미 있을 때(중복 방지 안내)
    @State private var dupPage: NotePage?

    private let cols = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    // 다음 페이지를 끼울 때 광고가 필요한지(기본 무료 5장 → 하루 1장 무료 → 이후 광고). 모든 종류 공통.
    private var locked: Bool {
        let pages = diary.notes ?? []
        let cal = Calendar.current
        let addedToday = pages.filter { cal.isDateInToday($0.createdAt) }.count
        return RewardGate.needsReward(existingNoteCount: pages.count, addedTodayCount: addedToday)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if locked {
                    Text(L("무료 페이지(기본 \(RewardGate.freeBaseQuota)장 + 하루 \(RewardGate.freeDailyQuota)장)를 다 썼어요. 새 페이지는 짧은 광고를 보고 받을 수 있어요.",
                           "You've used your free pages (\(RewardGate.freeBaseQuota) base + \(RewardGate.freeDailyQuota)/day). Get a new page by watching a short ad."))
                        .font(.footnote).foregroundStyle(Paper.ink3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16).padding(.top, 12)
                }
                sectionHeader(L("시간 페이지", "Time pages"))
                grid(PageKind.catalog.filter { $0.isTimePage })
                sectionHeader(L("노트 양식", "Note formats"))
                grid(PageKind.catalog.filter { !$0.isTimePage })
            }
            .background(Paper.bg.ignoresSafeArea())
            .navigationTitle(L("페이지 추가", "Add Page"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("닫기", "Close")) { dismiss() } }
            }
            // 시간 페이지: 기간 선택 단계
            .sheet(item: $periodKind) { kind in
                PeriodPickerSheet(kind: kind, date: $periodDate) {
                    periodKind = nil
                    commit(kind: kind, anchor: periodDate)
                }
            }
            // 광고 언락
            .sheet(item: $rewardPending) { p in
                RewardUnlockSheet(kind: p.kind, provider: rewardProvider) {
                    addPage(kind: p.kind, anchor: p.anchor)
                    dismiss()
                }
                .presentationDetents([.height(300)])
            }
            // 중복 시간 페이지 안내
            .alert(L("이미 있는 페이지", "Page already exists"),
                   isPresented: Binding(get: { dupPage != nil },
                                        set: { if !$0 { dupPage = nil } }),
                   presenting: dupPage) { p in
                Button(L("그 페이지로 이동", "Go to it")) {
                    onAdded(p.persistentModelID); dismiss()
                }
                Button(L("취소", "Cancel"), role: .cancel) { }
            } message: { _ in
                Text(L("같은 기간의 페이지는 하나만 만들 수 있어요.",
                       "Only one page can exist for the same period."))
            }
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        HStack {
            Text(text).font(.caption.weight(.bold)).foregroundStyle(Paper.ink3)
            Spacer()
        }
        .padding(.horizontal, 16).padding(.top, 14)
    }

    private func grid(_ kinds: [PageKind]) -> some View {
        LazyVGrid(columns: cols, spacing: 14) {
            ForEach(kinds) { kind in
                Button { tap(kind) } label: { card(kind) }
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16).padding(.top, 6)
    }

    private func tap(_ kind: PageKind) {
        if kind.needsPeriod {
            periodDate = Date()
            periodKind = kind          // 기간 선택 후 commit
        } else {
            commit(kind: kind, anchor: Date())
        }
    }

    // 게이트 판정 후 바로 추가하거나 광고 시청으로 넘긴다.
    private func commit(kind: PageKind, anchor: Date) {
        // 같은 기간의 시간 페이지는 하나만(중복 생성 금지). 이미 있으면 안내 후 그 페이지로 이동.
        if kind.isTimePage, let dup = existingTimePage(kind: kind, anchor: anchor) {
            dupPage = dup
            return
        }
        if locked {
            rewardPending = PendingAdd(kind: kind, anchor: anchor)
        } else {
            addPage(kind: kind, anchor: anchor)
            dismiss()
        }
    }

    // 같은 종류·같은 기간(연·월·주·일 시작점 기준)의 기존 페이지를 찾는다.
    private func existingTimePage(kind: PageKind, anchor: Date) -> NotePage? {
        let key = kind.sortDate(for: anchor)
        return (diary.notes ?? []).first {
            $0.kind == kind.rawValue && kind.sortDate(for: $0.anchorDate) == key
        }
    }

    private func card(_ kind: PageKind) -> some View {
        VStack(spacing: 10) {
            InsertThumb(kind: kind)
                .frame(height: 92)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 8).fill(Paper.bg))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Paper.lineStrong, lineWidth: 1))
                .overlay(alignment: .topTrailing) {
                    if locked {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 17))
                            .foregroundStyle(kind.color)
                            .padding(5)
                            .background(.ultraThinMaterial, in: Circle())
                            .padding(5)
                    }
                }
            Text(kind.title)
                .font(.system(.subheadline, design: .serif).weight(.semibold))
                .foregroundStyle(Paper.ink)
        }
    }

    // 페이지를 다이어리에 끼운다(저장만; 닫기는 호출부에서). 공용 삽입 로직(Diary.insertPage)에 위임.
    private func addPage(kind: PageKind, anchor: Date) {
        let page = diary.insertPage(kind: kind, anchor: anchor, in: ctx)
        onAdded(page.persistentModelID)   // 새로 만든 페이지로 이동
    }
}

// 광고 시청 대기 요청 (종류 + 기간 앵커)
struct PendingAdd: Identifiable {
    let id = UUID()
    let kind: PageKind
    let anchor: Date
}

// 시간 페이지 기간 선택 — 종류에 맞는 UI로: 연=연도, 월=연+월, 주=연+주차, 일=캘린더.
struct PeriodPickerSheet: View {
    let kind: PageKind
    @Binding var date: Date
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var year: Int
    @State private var month: Int

    init(kind: PageKind, date: Binding<Date>, onConfirm: @escaping () -> Void) {
        self.kind = kind
        self._date = date
        self.onConfirm = onConfirm
        let d = date.wrappedValue
        _year = State(initialValue: PlannCalendar.year(of: d))
        _month = State(initialValue: PlannCalendar.month(of: d))
    }

    private let monthCols = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(
                title: L("\(kind.title) 페이지 기간", "\(kind.title) period"),
                confirmTitle: L("추가", "Add"),
                onCancel: { dismiss() },
                onConfirm: { onConfirm() }
            )
            VStack(spacing: 18) {
                Text(L("이 페이지가 고정될 기간을 고르세요.", "Pick the period this page is fixed to."))
                    .font(.footnote).foregroundStyle(Paper.ink3)
                    .frame(maxWidth: .infinity, alignment: .leading)

                picker

                // 주간은 달력에서 월~일 한 주가 통째로 강조되므로 별도 범위 라벨을 두지 않는다.
                if kind != .weekly {
                    Text(kind.periodLabel(for: date))
                        .font(.system(.title3, design: .serif).weight(.bold))
                        .foregroundStyle(kind.color)
                }
                Spacer(minLength: 0)
            }
            .padding(18)
        }
        .background(Paper.bg.ignoresSafeArea())
        .presentationDetents([.large])
        .onAppear { sync() }
        .onChange(of: year) { _, _ in sync() }
        .onChange(of: month) { _, _ in sync() }
    }

    @ViewBuilder
    private var picker: some View {
        switch kind {
        case .yearly:
            Picker("", selection: $year) {
                ForEach(years, id: \.self) { y in
                    Text(verbatim: String(y)).tag(y)   // 천 단위 구분기호 없이
                }
            }
            .pickerStyle(.wheel)
            .tint(kind.color)

        case .monthly:
            VStack(spacing: 16) {
                yearStepper
                LazyVGrid(columns: monthCols, spacing: 10) {
                    ForEach(1...12, id: \.self) { m in monthChip(m) }
                }
            }

        case .weekly:
            // 달력에서 아무 날이나 누르면 그 주(월~일) 전체가 강조된다. 헷갈리지 않도록 주 단위로 선택.
            WeekRangePicker(date: $date, tint: kind.color)

        case .daily:
            DatePicker("", selection: $date, displayedComponents: [.date])
                .datePickerStyle(.graphical)
                .environment(\.calendar, PlannCalendar.cal())   // 설정의 주 시작 요일 존중
                .tint(kind.color)

        default:
            EmptyView()
        }
    }

    private var yearStepper: some View {
        HStack {
            Button { year -= 1 } label: {
                Image(systemName: "chevron.left").font(.headline).foregroundStyle(kind.color)
            }
            Spacer()
            Text(verbatim: "\(year)\(L("년", ""))")
                .font(.system(.title2, design: .serif).weight(.bold))
                .foregroundStyle(Paper.ink)
            Spacer()
            Button { year += 1 } label: {
                Image(systemName: "chevron.right").font(.headline).foregroundStyle(kind.color)
            }
        }
        .padding(.horizontal, 8)
    }

    private func monthChip(_ m: Int) -> some View {
        let selected = m == month
        return Button { month = m } label: {
            Text(monthSymbol(m))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(selected ? .white : Paper.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 10).fill(selected ? kind.color : Paper.bg2))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Paper.lineStrong, lineWidth: selected ? 0 : 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 계산

    private var years: [Int] {
        let now = PlannCalendar.year(of: Date())
        let lo = min(now - 5, year - 1)
        let hi = max(now + 10, year + 1)
        return Array(lo...hi)
    }

    private func monthSymbol(_ m: Int) -> String {
        // 앱 언어 설정을 존중 (한국어 "1월", 영어 "Jan") — 기기 로케일이 아니라 설정을 따른다
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        let syms = f.shortMonthSymbols ?? []
        let en = (m >= 1 && m <= syms.count) ? syms[m - 1] : "\(m)"
        return L("\(m)월", en)
    }

    private func dateFrom(year: Int, month: Int, day: Int) -> Date {
        var c = DateComponents(); c.year = year; c.month = month; c.day = day
        return PlannCalendar.cal().date(from: c) ?? date
    }

    // 선택값을 anchorDate(=date)로 반영. 주간·일간은 DatePicker가 직접 바인딩하므로 제외.
    private func sync() {
        switch kind {
        case .yearly:  date = dateFrom(year: year, month: 1, day: 1)
        case .monthly: date = dateFrom(year: year, month: month, day: 1)
        default:       break
        }
    }
}

// 리워드 광고로 페이지 언락 — 문방구 "낱장 교환권" 시트
struct RewardUnlockSheet: View {
    let kind: PageKind
    let provider: RewardSlotProvider
    let onGranted: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var working = false

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: L("페이지 받기", "Get a Page"), onCancel: { dismiss() })
            VStack(spacing: 14) {
                Image(systemName: kind.icon)
                    .font(.system(size: 30))
                    .foregroundStyle(kind.color)
                    .frame(height: 44)
                Text(L("‘\(kind.title)’ 페이지를 끼우려면\n짧은 광고를 보고 받을 수 있어요.",
                       "Watch a short ad to add the ‘\(kind.title)’ page."))
                    .font(.system(.subheadline, design: .serif))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Paper.ink)
                Button(action: redeem) {
                    HStack(spacing: 8) {
                        if working { ProgressView().tint(.white) }
                        Label(L("광고 보고 받기", "Watch ad & get"), systemImage: "play.rectangle.fill")
                            .font(.subheadline.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(Capsule().fill(kind.color))
                }
                .buttonStyle(.plain)
                .disabled(working)
                Text(L("광고는 개인화되지 않으며, 당신의 계획 데이터는 전달되지 않습니다.",
                       "Ads aren't personalized, and your planner data is never shared."))
                    .font(.caption2)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Paper.ink3)
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            Spacer(minLength: 0)
        }
        .background(Paper.bg.ignoresSafeArea())
    }

    private func redeem() {
        working = true
        Task {
            let outcome = await provider.requestReward()
            working = false
            if RewardGate.grants(outcome) { onGranted() }
            dismiss()
        }
    }
}

// 카탈로그 썸네일 (미니 레이아웃)
struct InsertThumb: View {
    let kind: PageKind
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            switch kind {
            case .yearly:
                VStack(spacing: 4) {
                    ForEach(0..<4, id: \.self) { _ in
                        HStack(spacing: 4) {
                            ForEach(0..<3, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 2).fill(Paper.line).aspectRatio(1.3, contentMode: .fit)
                            }
                        }
                    }
                }.padding(12)
            case .monthly:
                VStack(spacing: 3) {
                    ForEach(0..<5, id: \.self) { _ in
                        HStack(spacing: 3) {
                            ForEach(0..<7, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 1).fill(Paper.line).aspectRatio(1, contentMode: .fit)
                            }
                        }
                    }
                }.padding(12)
            case .weekly:
                VStack(spacing: 5) {
                    ForEach(0..<4, id: \.self) { _ in
                        HStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 2).fill(Paper.lineStrong).frame(width: 14)
                            RoundedRectangle(cornerRadius: 1).fill(Paper.line).frame(height: 6)
                        }
                    }
                }.padding(12)
            case .daily:
                VStack(alignment: .leading, spacing: 6) {
                    RoundedRectangle(cornerRadius: 2).fill(Paper.lineStrong).frame(width: w * 0.4, height: 8)
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 1).fill(Paper.line).frame(height: 4)
                    }
                }.padding(12)
            case .checklist:
                VStack(spacing: 5) {
                    ForEach(0..<3, id: \.self) { _ in
                        HStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 2).stroke(Paper.lineStrong, lineWidth: 1).frame(width: 7, height: 7)
                            RoundedRectangle(cornerRadius: 1).fill(Paper.lineStrong).frame(height: 3)
                        }
                    }
                }.padding(12)
            case .cornell:
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2).fill(Paper.line).frame(width: w * 0.28)
                    RoundedRectangle(cornerRadius: 2).fill(Paper.line)
                }.padding(12)
            case .blank:
                RoundedRectangle(cornerRadius: 3).fill(Paper.line).padding(14)
            case .grid:
                GridPattern().padding(12)
            case .fourPane:
                VStack(spacing: 4) {
                    HStack(spacing: 4) { RoundedRectangle(cornerRadius: 2).fill(Paper.line); RoundedRectangle(cornerRadius: 2).fill(Paper.line) }
                    HStack(spacing: 4) { RoundedRectangle(cornerRadius: 2).fill(Paper.line); RoundedRectangle(cornerRadius: 2).fill(Paper.line) }
                }.padding(12)
            case .tracker:
                VStack(spacing: 3) {
                    ForEach(0..<4, id: \.self) { _ in
                        HStack(spacing: 3) {
                            ForEach(0..<6, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 1).fill(Paper.line).aspectRatio(1, contentMode: .fit)
                            }
                        }
                    }
                }.padding(12)
            }
        }
    }
}

// 주 단위 선택기 — 아무 날이나 누르면 그 날이 속한 주(월~일) 7일 전체가 강조된다.
// 표준 그래픽 DatePicker가 하루만 강조하던 문제를 해결(요구사항: 13일 선택 시 13~19일이 모두 선택돼 보이게).
struct WeekRangePicker: View {
    @Binding var date: Date
    let tint: Color

    // 표시용 주 시작 요일 설정을 관찰 → 바뀌면 그리드 열·요일 헤더 순서가 즉시 다시 그려진다.
    // (선택되는 "한 주"는 표시 설정과 무관하게 항상 월~일이다 — weekDays 참조.)
    @AppStorage("weekStartDay") private var weekStartDay = 2
    @State private var visibleMonth: Date = Date()

    private let cols = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    // 화면에 보이는 달의 6주 그리드(42일)
    private var gridDays: [Date] { PlannCalendar.monthGrid(for: visibleMonth) }
    // 현재 선택된 주의 7일(비교용 시작일 집합)
    private var selectedWeekStarts: Set<Date> {
        Set(PlannCalendar.weekDays(for: date).map { PlannCalendar.startOfDay($0) })
    }

    var body: some View {
        VStack(spacing: 10) {
            header
            HStack(spacing: 0) {
                ForEach(PlannCalendar.orderedWeekdaySymbols(), id: \.self) { s in
                    Text(s).font(.caption2.weight(.semibold))
                        .foregroundStyle(Paper.ink3)
                        .frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: cols, spacing: 4) {
                ForEach(gridDays, id: \.self) { day in dayCell(day) }
            }
        }
        .onAppear { visibleMonth = date }
    }

    private var header: some View {
        HStack {
            Button { shiftMonth(-1) } label: {
                Image(systemName: "chevron.left").font(.headline).foregroundStyle(tint)
            }
            Spacer()
            Text(monthTitle)
                .font(.system(.title3, design: .serif).weight(.bold))
                .foregroundStyle(Paper.ink)
            Spacer()
            Button { shiftMonth(1) } label: {
                Image(systemName: "chevron.right").font(.headline).foregroundStyle(tint)
            }
        }
        .padding(.horizontal, 8)
    }

    private var monthTitle: String {
        let en = PlannCalendar.formatEN(visibleMonth, "MMMM yyyy")
        return L(PlannCalendar.format(visibleMonth, "yyyy년 M월"), en)
    }

    private func dayCell(_ day: Date) -> some View {
        let start = PlannCalendar.startOfDay(day)
        let inWeek = selectedWeekStarts.contains(start)
        let inMonth = PlannCalendar.month(of: day) == PlannCalendar.month(of: visibleMonth)
        let isToday = PlannCalendar.isToday(day)
        return Text("\(PlannCalendar.day(of: day))")
            .font(.system(size: 15, weight: inWeek ? .bold : .regular))
            .foregroundStyle(inWeek ? .white : (inMonth ? Paper.ink : Paper.ink3.opacity(0.5)))
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(inWeek ? tint : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .stroke(isToday && !inWeek ? tint : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
            .onTapGesture { date = day }
    }

    private func shiftMonth(_ n: Int) {
        visibleMonth = PlannCalendar.addMonths(n, to: visibleMonth)
    }
}

struct GridPattern: View {
    var body: some View {
        GeometryReader { geo in
            Path { p in
                let step: CGFloat = 8
                var x: CGFloat = 0
                while x < geo.size.width { p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: geo.size.height)); x += step }
                var y: CGFloat = 0
                while y < geo.size.height { p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: geo.size.width, y: y)); y += step }
            }
            .stroke(Paper.line, lineWidth: 0.6)
        }
    }
}
