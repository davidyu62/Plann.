import SwiftUI
import SwiftData

struct MonthlyView: View {
    @Bindable var diary: Diary
    @Binding var date: Date
    var onAdd: (Date) -> Void
    // 날짜 셀 탭 시: 그 날의 데일리 페이지가 있으면 열기(없으면 무시). 페이지 바인더에서 주입.
    var onOpenDay: (Date) -> Void = { _ in }

    @Environment(\.modelContext) private var ctx
    // 표시용 주 시작 요일 설정을 관찰 → 바뀌면 달력 열 순서가 즉시 다시 그려진다
    // (PlannCalendar.displayWeekStart는 UserDefaults 직접 읽기라 SwiftUI가 추적 못 함).
    @AppStorage("weekStartDay") private var weekStartDay = 2
    @State private var showGoalAlert = false
    @State private var goalText = ""
    @State private var selectedDay: Date?
    @State private var editingGoal: MonthlyGoal?
    @State private var editText = ""
    @State private var eventCtx: EventEditContext?

    private var days: [Date] { PlannCalendar.monthGrid(for: date) }
    private var curMonth: Int { PlannCalendar.month(of: date) }
    private var year: Int { PlannCalendar.year(of: date) }
    private var monthGoals: [MonthlyGoal] {
        (diary.monthlyGoals ?? [])
            .filter { $0.year == year && $0.month == curMonth }
            .sorted { $0.order < $1.order }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                header
                goalsSection
                weekdayRow
                grid
                daySection
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .alert("월간 목표 추가", isPresented: $showGoalAlert) {
            TextField("목표", text: $goalText)
            Button("추가") { addGoal() }
            Button("취소", role: .cancel) { goalText = "" }
        }
        .alert(L("목표 수정", "Edit goal"),
               isPresented: Binding(get: { editingGoal != nil },
                                    set: { if !$0 { editingGoal = nil; editText = "" } }),
               presenting: editingGoal) { g in
            TextField(L("목표", "Goal"), text: $editText)
            Button(L("저장", "Save")) {
                let t = editText.trimmingCharacters(in: .whitespaces)
                if !t.isEmpty { g.title = t }
                editText = ""
            }
            Button(L("삭제", "Delete"), role: .destructive) { deleteGoal(g); editText = "" }
            Button(L("취소", "Cancel"), role: .cancel) { editText = "" }
        }
        .sheet(item: $eventCtx) { c in
            EventEditSheet(diary: diary, event: c.event, defaultDate: c.date)
        }
        .onAppear {
            if selectedDay == nil, PlannCalendar.month(of: Date()) == curMonth,
               PlannCalendar.year(of: Date()) == year {
                selectedDay = PlannCalendar.startOfDay(Date())
            }
            #if DEBUG
            // 스크린샷 하네스: 시스템 날짜가 이 달이 아니어도 앵커 날짜를 선택해
            // 하단 일정·할 일 패널이 채워져 보이도록 한다.
            if ScreenshotHarness.isActive, selectedDay == nil {
                selectedDay = PlannCalendar.startOfDay(date)
            }
            #endif
        }
    }

    // 이 페이지는 특정 달에 고정 — 월 이동 화살표 없음(다른 달은 새 페이지로 추가).
    private var header: some View {
        Text(PlannCalendar.format(date, "yyyy년 M월"))
            .font(.system(.title3, design: .serif).weight(.bold))
            .foregroundStyle(Paper.ink)
            .frame(maxWidth: .infinity)
            .padding(.top, 2)
    }

    private var weekdayRow: some View {
        HStack(spacing: 3) {
            ForEach(Array(PlannCalendar.orderedWeekdaySymbols().enumerated()), id: \.offset) { pair in
                Text(pair.element)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(pair.element == "일" ? Paper.redMargin : Paper.ink2)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var grid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7), spacing: 3) {
            ForEach(days, id: \.self) { d in
                let dayTasks = diary.tasks(on: d)
                let dayEvents = diary.events(on: d)
                MonthDayCell(
                    date: d,
                    inMonth: PlannCalendar.month(of: d) == curMonth,
                    isSelected: selectedDay.map { PlannCalendar.isSameDay($0, d) } ?? false,
                    taskCount: dayTasks.count,
                    doneCount: dayTasks.filter { $0.isDone }.count,
                    eventColors: dayEvents.prefix(2).map { Color(hex: $0.colorHex) },
                    holidayName: Holidays.name(for: d)
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.15)) { selectedDay = d }
                }
            }
        }
    }

    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                PaperSectionTitle(text: "\(curMonth)월 목표", swatch: Paper.secMonth)
                Button { showGoalAlert = true } label: { Image(systemName: "plus.circle") }
                    .foregroundStyle(Paper.secMonth)
            }
            if monthGoals.isEmpty {
                Text("이 달의 목표를 추가해 보세요")
                    .font(.footnote)
                    .foregroundStyle(Paper.ink3)
                    .padding(.vertical, 4)
            } else {
                ForEach(monthGoals) { g in
                    GoalRow(title: g.title, isDone: g.isDone, color: Paper.secMonth,
                            onToggle: { g.isDone.toggle() },
                            onEdit: { editText = g.title; editingGoal = g },
                            onDelete: { deleteGoal(g) })
                }
            }
        }
        .padding(.top, 4)
    }

    // 달력에서 고른 날의 할 일 — 인라인 체크 + 추가 + 데일리 페이지 열기
    @ViewBuilder
    private var daySection: some View {
        if let d = selectedDay {
            let tasks = diary.tasks(on: d)
            let events = diary.events(on: d)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(PlannCalendar.format(d, "M월 d일 (E)"))
                        .font(.system(.subheadline, design: .serif).weight(.bold))
                        .foregroundStyle(Paper.ink)
                    if let h = Holidays.name(for: d) {
                        Text(h)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Paper.redMargin)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(Paper.redMargin.opacity(0.12)))
                    }
                    Spacer()
                    Button { onOpenDay(d) } label: {
                        Image(systemName: "arrow.up.right.square")
                    }
                    .foregroundStyle(Paper.ink3)
                }

                // 개인일정
                HStack {
                    Text(L("일정", "Events"))
                        .font(.caption.weight(.bold)).foregroundStyle(Paper.secYear)
                    Spacer()
                    Button { eventCtx = EventEditContext(date: d) } label: {
                        Label(L("일정 추가", "Add event"), systemImage: "plus")
                            .font(.caption.weight(.bold)).labelStyle(.iconOnly)
                    }
                    .foregroundStyle(Paper.secYear)
                }
                if events.isEmpty {
                    Text(L("이 날의 일정이 없어요", "No events this day"))
                        .font(.footnote).foregroundStyle(Paper.ink3).padding(.vertical, 2)
                } else {
                    ForEach(events) { e in
                        EventRow(event: e) { eventCtx = EventEditContext(event: e, date: d) }
                    }
                }

                Divider().overlay(Paper.line).padding(.vertical, 2)

                // 할 일
                HStack {
                    Text(L("할 일", "Tasks"))
                        .font(.caption.weight(.bold)).foregroundStyle(Paper.secMonth)
                    Spacer()
                    Button { onAdd(d) } label: {
                        Label(L("할 일 추가", "Add task"), systemImage: "plus")
                            .font(.caption.weight(.bold)).labelStyle(.iconOnly)
                    }
                    .foregroundStyle(Paper.secMonth)
                }
                if tasks.isEmpty {
                    Text("이 날의 할 일이 없어요")
                        .font(.footnote)
                        .foregroundStyle(Paper.ink3)
                        .padding(.vertical, 2)
                } else {
                    ForEach(tasks) { t in
                        HStack(spacing: 8) {
                            Button { t.toggle() } label: {
                                CheckBox(isDone: t.isDone,
                                         color: t.category.map { Color(hex: $0.colorHex) } ?? Paper.secWeek,
                                         size: 16)
                            }
                            .buttonStyle(.plain)
                            Text(t.title)
                                .font(.subheadline)
                                .strikethrough(t.isDone, color: Paper.ink3)
                                .foregroundStyle(t.isDone ? Paper.ink3 : Paper.ink)
                            Spacer()
                            if let c = t.category {
                                Circle().fill(Color(hex: c.colorHex)).frame(width: 6, height: 6)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            .padding(11)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Paper.lineStrong, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            )
            .padding(.top, 4)
        } else {
            Text(L("날짜를 누르면 그 날의 일정·할 일이 여기에 보여요",
                   "Tap a date to see its events and tasks"))
                .font(.footnote)
                .foregroundStyle(Paper.ink3)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 8)
        }
    }

    private func addGoal() {
        let t = goalText.trimmingCharacters(in: .whitespaces)
        goalText = ""
        guard !t.isEmpty else { return }
        let g = MonthlyGoal(year: year, month: curMonth, title: t)
        g.order = monthGoals.count
        g.diary = diary
        ctx.insert(g)
    }

    private func deleteGoal(_ g: MonthlyGoal) {
        ctx.delete(g)
        for (i, x) in monthGoals.filter({ $0 !== g }).enumerated() { x.order = i }
    }
}

struct MonthDayCell: View {
    let date: Date
    let inMonth: Bool
    var isSelected: Bool = false
    let taskCount: Int
    let doneCount: Int
    var eventColors: [Color] = []
    var holidayName: String? = nil

    private var isToday: Bool { PlannCalendar.isToday(date) }
    private var isSunday: Bool { PlannCalendar.isSunday(date) }
    private var isHoliday: Bool { holidayName != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            dayNumber
            if let h = holidayName {
                Text(h)
                    .font(.system(size: 7, weight: .semibold))
                    .foregroundStyle(Paper.redMargin)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            eventBars
            dots
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(inMonth ? Paper.bg : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isSelected ? Paper.secMonth : Paper.line,
                        lineWidth: isSelected ? 2 : (inMonth ? 1 : 0))
        )
        .opacity(inMonth ? 1 : 0.5)
    }

    private var dayNumber: some View {
        Text("\(PlannCalendar.day(of: date))")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(numberColor)
            .padding(.horizontal, isToday ? 4 : 0)
            .padding(.vertical, isToday ? 1 : 0)
            .background(
                Group {
                    if isToday {
                        RoundedRectangle(cornerRadius: 4).fill(Paper.secMonth)
                    }
                }
            )
    }

    private var numberColor: Color {
        if isToday { return .white }
        if isSunday || isHoliday { return Paper.redMargin }
        return Paper.ink
    }

    private var dots: some View {
        HStack(spacing: 2) {
            ForEach(0..<min(taskCount, 3), id: \.self) { i in
                Circle()
                    .fill(i < doneCount ? Paper.secWeek : Paper.secMonth)
                    .frame(width: 4, height: 4)
            }
        }
    }

    // 개인일정 표시(최대 2개, 카테고리 색 얇은 막대). 할 일 점과 구분.
    private var eventBars: some View {
        VStack(alignment: .leading, spacing: 1) {
            ForEach(Array(eventColors.prefix(2).enumerated()), id: \.offset) { _, c in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(c)
                    .frame(height: 3)
            }
        }
    }
}
