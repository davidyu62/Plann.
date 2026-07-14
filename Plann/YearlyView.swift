import SwiftUI
import SwiftData

struct YearlyView: View {
    @Bindable var diary: Diary
    @Binding var date: Date
    // 월 카드 탭 시: 그 달의 먼슬리 페이지가 있으면 열기(없으면 무시). 페이지 바인더에서 주입.
    var onOpenMonth: (Date) -> Void = { _ in }

    @Environment(\.modelContext) private var ctx
    @State private var showGoalAlert = false
    @State private var goalText = ""
    // 먼슬리 속지가 없는 달을 탭했을 때, 그 달의 월간 목표를 바로 추가하기 위한 상태
    @State private var addGoalMonth: Int?
    @State private var monthGoalText = ""
    @State private var editingGoal: YearlyGoal?
    @State private var editText = ""

    private var year: Int { PlannCalendar.year(of: date) }
    private var yearGoals: [YearlyGoal] {
        (diary.yearlyGoals ?? [])
            .filter { $0.year == year }
            .sorted { $0.order < $1.order }
    }

    private let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                monthsGrid
                Text("달을 누르면 그 달의 목표를 추가하거나 먼슬리 속지로 이동해요.")
                    .font(.caption2)
                    .foregroundStyle(Paper.ink3)
                goalsSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .alert("연간 목표 추가", isPresented: $showGoalAlert) {
            TextField("올해의 목표", text: $goalText)
            Button("추가") { addGoal() }
            Button("취소", role: .cancel) { goalText = "" }
        }
        .alert("월간 목표 추가",
               isPresented: Binding(get: { addGoalMonth != nil },
                                    set: { if !$0 { addGoalMonth = nil; monthGoalText = "" } }),
               presenting: addGoalMonth) { m in
            TextField("\(m)월 목표", text: $monthGoalText)
            Button("추가") { addMonthlyGoal(m) }
            Button("취소", role: .cancel) { monthGoalText = "" }
        } message: { m in
            Text("\(m)월 목표를 적어 보세요. (이 달의 먼슬리 속지를 추가하면 상세 관리도 할 수 있어요.)")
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
    }

    // 이 페이지는 특정 해에 고정 — 연 이동 화살표 없음(다른 해는 새 페이지로 추가).
    private var header: some View {
        Text(String(year))
            .font(.system(size: 26, weight: .bold, design: .serif))
            .foregroundStyle(Paper.ink)
            .frame(maxWidth: .infinity)
            .padding(.top, 2)
    }

    private var monthsGrid: some View {
        LazyVGrid(columns: cols, spacing: 8) {
            ForEach(1...12, id: \.self) { m in
                monthCard(m)
            }
        }
    }

    // 해당 월에 먼슬리 속지가 있는지
    private func hasMonthlyPage(_ m: Int) -> Bool {
        (diary.notes ?? []).contains { p in
            PageKind(rawValue: p.kind) == .monthly
                && PlannCalendar.year(of: p.anchorDate) == year
                && PlannCalendar.month(of: p.anchorDate) == m
        }
    }

    private func monthGoals(_ m: Int) -> [MonthlyGoal] {
        (diary.monthlyGoals ?? [])
            .filter { $0.year == year && $0.month == m }
            .sorted { $0.order < $1.order }
    }

    private func monthCard(_ m: Int) -> some View {
        Button { setMonth(m) } label: { monthCardLabel(m) }
            .buttonStyle(.plain)
    }

    @ViewBuilder
    private func monthCardLabel(_ m: Int) -> some View {
        let goals = monthGoals(m)
        let done = goals.filter { $0.isDone }.count
        let hasPage = hasMonthlyPage(m)
        let progress: Double = goals.isEmpty ? 0 : Double(done) / Double(goals.count)
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 3) {
                Text("\(m)월")
                    .font(.system(.subheadline, design: .serif).weight(.bold))
                    .foregroundStyle(Paper.ink)
                if hasPage {
                    Image(systemName: "doc.text")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(Paper.ink3)
                }
                Spacer(minLength: 0)
            }
            // 목표가 있으면 미리보기(최대 3개)를 연 달력에 노출 (먼슬리 속지 유무와 무관)
            if !goals.isEmpty {
                ForEach(goals.prefix(3)) { g in goalPreviewRow(g) }
                if goals.count > 3 {
                    Text("+\(goals.count - 3)")
                        .font(.system(size: 8))
                        .foregroundStyle(Paper.ink3)
                }
            }
            Text(goals.isEmpty ? "—" : "\(done)/\(goals.count)")
                .font(.caption2)
                .foregroundStyle(Paper.ink3)
            ProgressView(value: progress)
                .tint(Paper.secYear)
        }
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Paper.bg2))
    }

    private func goalPreviewRow(_ g: MonthlyGoal) -> some View {
        HStack(spacing: 3) {
            Image(systemName: g.isDone ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 8))
                .foregroundStyle(g.isDone ? Paper.secYear : Paper.ink3)
            Text(g.title)
                .font(.system(size: 9))
                .lineLimit(1)
                .strikethrough(g.isDone, color: Paper.ink3)
                .foregroundStyle(g.isDone ? Paper.ink3 : Paper.ink2)
        }
    }

    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                PaperSectionTitle(text: "\(year) 목표", swatch: Paper.secYear)
                Button { showGoalAlert = true } label: { Image(systemName: "plus.circle") }
                    .foregroundStyle(Paper.secYear)
            }
            if yearGoals.isEmpty {
                Text("올해의 큰 목표를 적어 보세요")
                    .font(.footnote).foregroundStyle(Paper.ink3)
            } else {
                ForEach(yearGoals) { g in
                    GoalRow(title: g.title, isDone: g.isDone, color: Paper.secYear,
                            onToggle: { g.isDone.toggle() },
                            onEdit: { editText = g.title; editingGoal = g },
                            onDelete: { deleteGoal(g) })
                }
            }
        }
    }

    private func setMonth(_ m: Int) {
        // 먼슬리 속지가 있으면 그 속지로 이동, 없으면 그 달의 월간 목표를 바로 추가하도록 안내.
        guard hasMonthlyPage(m) else {
            addGoalMonth = m
            return
        }
        var comps = PlannCalendar.cal().dateComponents([.year], from: date)
        comps.month = m
        comps.day = 1
        if let d = PlannCalendar.cal().date(from: comps) {
            onOpenMonth(d)
        }
    }

    private func addGoal() {
        let t = goalText.trimmingCharacters(in: .whitespaces)
        goalText = ""
        guard !t.isEmpty else { return }
        let g = YearlyGoal(year: year, title: t)
        g.order = yearGoals.count
        g.diary = diary
        ctx.insert(g)
    }

    private func deleteGoal(_ g: YearlyGoal) {
        ctx.delete(g)
        for (i, x) in yearGoals.filter({ $0 !== g }).enumerated() { x.order = i }
    }

    private func addMonthlyGoal(_ m: Int) {
        let t = monthGoalText.trimmingCharacters(in: .whitespaces)
        monthGoalText = ""
        guard !t.isEmpty else { return }
        let g = MonthlyGoal(year: year, month: m, title: t)
        g.order = monthGoals(m).count
        g.diary = diary
        ctx.insert(g)
    }
}
