import SwiftUI
import SwiftData

struct WeeklyView: View {
    @Bindable var diary: Diary
    @Binding var date: Date
    var onAdd: (Date) -> Void

    @Environment(\.modelContext) private var ctx
    // 주간속지는 "한 주"(항상 월~일)를 표시하므로 표시용 주 시작 요일 설정에 의존하지 않는다.
    @State private var showGoalAlert = false
    @State private var goalText = ""
    @State private var showLoad = false
    @State private var editingGoal: WeeklyGoal?
    @State private var editText = ""
    @State private var editingTask: PlanTask?
    @State private var taskEditText = ""

    private var days: [Date] { PlannCalendar.weekDays(for: date) }
    private var year: Int { PlannCalendar.year(of: date) }
    private var week: Int { PlannCalendar.weekOfYear(of: date) }
    private var weekGoals: [WeeklyGoal] {
        (diary.weeklyGoals ?? [])
            .filter { $0.year == year && $0.weekOfYear == week }
            .sorted { $0.order < $1.order }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                header
                goalsBox
                loadBar
                ForEach(days, id: \.self) { d in
                    dayRow(d)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .alert(L("주간 목표 추가", "Add weekly goal"), isPresented: $showGoalAlert) {
            TextField(L("목표", "Goal"), text: $goalText)
            Button(L("추가", "Add")) { addGoal() }
            Button(L("취소", "Cancel"), role: .cancel) { goalText = "" }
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
        .alert(L("할 일 수정", "Edit task"),
               isPresented: Binding(get: { editingTask != nil },
                                    set: { if !$0 { editingTask = nil; taskEditText = "" } }),
               presenting: editingTask) { t in
            TextField(L("할 일", "Task"), text: $taskEditText)
            Button(L("저장", "Save")) {
                let s = taskEditText.trimmingCharacters(in: .whitespaces)
                if !s.isEmpty { t.title = s }
                taskEditText = ""
            }
            Button(L("삭제", "Delete"), role: .destructive) { ctx.delete(t); taskEditText = "" }
            Button(L("취소", "Cancel"), role: .cancel) { taskEditText = "" }
        }
        .sheet(isPresented: $showLoad) {
            TemplateLoadSheet(diary: diary, anchor: date)
        }
    }

    private func deleteGoal(_ g: WeeklyGoal) {
        ctx.delete(g)
        for (i, x) in weekGoals.filter({ $0 !== g }).enumerated() { x.order = i }
    }

    private var loadBar: some View {
        HStack(spacing: 8) {
            Button { showLoad = true } label: {
                Label(L("템플릿 불러오기", "Load templates"), systemImage: "arrow.down.doc")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Paper.secMonth)
                    .padding(.horizontal, 11).padding(.vertical, 6)
                    .background(Capsule().stroke(Paper.lineStrong, lineWidth: 1))
            }
            Spacer()
        }
    }

    // 이 페이지는 특정 주에 고정 — 주 이동 화살표 없음(다른 주는 새 페이지로 추가).
    private var header: some View {
        VStack(spacing: 1) {
            Text(PlannCalendar.weekRangeLabel(for: date))
                .font(.system(.subheadline, design: .serif).weight(.bold))
        }
        .foregroundStyle(Paper.ink)
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    private var goalsBox: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("이번 주 목표")
                    .font(.system(.subheadline, design: .serif).weight(.bold))
                    .foregroundStyle(Paper.ink)
                Spacer()
                Button { showGoalAlert = true } label: { Image(systemName: "plus.circle") }
                    .foregroundStyle(Paper.secWeek)
            }
            if weekGoals.isEmpty {
                Text("이번 주 목표를 정해 보세요")
                    .font(.footnote).foregroundStyle(Paper.ink3)
            } else {
                ForEach(weekGoals) { g in
                    GoalRow(title: g.title, isDone: g.isDone, color: Paper.secWeek, checkSize: 15,
                            onToggle: { g.isDone.toggle() },
                            onEdit: { editText = g.title; editingGoal = g },
                            onDelete: { deleteGoal(g) })
                }
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Paper.lineStrong, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        )
    }

    private func dayRow(_ d: Date) -> some View {
        let tasks = diary.tasks(on: d)
        let done = tasks.filter { $0.isDone }.count
        let isToday = PlannCalendar.isToday(d)
        let isSunday = PlannCalendar.isSunday(d)
        // 오늘 = 주간 섹션 강조색(초록), 일요일(주말) = 빨강, 그 외 = 기본 잉크.
        // 예전엔 오늘을 데일리 섹션 적갈색(secDay)으로 칠해, 오늘이 월요일일 때
        // 월요일이 빨갛게 보이는(주말로 오인) 문제가 있었다.
        let numberColor: Color = isToday ? Paper.secWeek : (isSunday ? Paper.redMargin : Paper.ink)
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 7) {
                Text("\(PlannCalendar.day(of: d))")
                    .font(.system(.subheadline, design: .serif).weight(.bold))
                    .foregroundStyle(numberColor)
                Text(PlannCalendar.format(d, "E"))
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(isSunday ? Paper.redMargin : Paper.ink3)
                Spacer()
                if !tasks.isEmpty {
                    Text("\(done)/\(tasks.count)")
                        .font(.system(size: 9)).foregroundStyle(Paper.ink3)
                }
                Button { onAdd(d) } label: {
                    Image(systemName: "plus").font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(Paper.secMonth)
            }
            ForEach(tasks) { t in
                // GoalRow 재사용: 탭/길게눌러 수정·삭제(⋯ 어포던스 포함)
                GoalRow(title: t.title, isDone: t.isDone,
                        color: t.category.map { Color(hex: $0.colorHex) } ?? Paper.secWeek,
                        checkSize: 13, font: .system(size: 12),
                        onToggle: { t.toggle() },
                        onEdit: { taskEditText = t.title; editingTask = t },
                        onDelete: { ctx.delete(t) })
            }
            if tasks.isEmpty {
                Text("비어 있음").font(.system(size: 10)).foregroundStyle(Paper.ink3)
                    .padding(.leading, 2)
            }
        }
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) { Rectangle().fill(Paper.line).frame(height: 1) }
    }

    private func addGoal() {
        let t = goalText.trimmingCharacters(in: .whitespaces)
        goalText = ""
        guard !t.isEmpty else { return }
        let g = WeeklyGoal(year: year, weekOfYear: week, title: t)
        g.order = weekGoals.count
        g.diary = diary
        ctx.insert(g)
    }
}
