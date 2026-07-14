import SwiftUI
import SwiftData

struct DailyView: View {
    @Bindable var diary: Diary
    @Binding var date: Date
    var onAdd: (Date) -> Void

    @Environment(\.modelContext) private var ctx
    @State private var memoText = ""
    @State private var eventCtx: EventEditContext?

    private var cats: [Category] { (diary.categories ?? []).sorted { $0.order < $1.order } }
    private var dayTasks: [PlanTask] { diary.tasks(on: date) }
    private var dayEvents: [PlanEvent] { diary.events(on: date) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                header
                eventsSection
                addBar
                categorizedTasks
                if dayTasks.isEmpty { emptyRow }
                memoSection
            }
            .padding(16)
            .padding(.bottom, 24)
        }
        .sheet(item: $eventCtx) { c in
            EventEditSheet(diary: diary, event: c.event, defaultDate: c.date)
        }
        .onAppear { loadMemo() }
        .onChange(of: date) { _, _ in loadMemo() }
    }

    @ViewBuilder
    private var eventsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                PaperSectionTitle(text: L("일정", "Events"), swatch: Paper.secYear)
                Button { eventCtx = EventEditContext(date: date) } label: {
                    Image(systemName: "plus.circle")
                }
                .foregroundStyle(Paper.secYear)
            }
            if dayEvents.isEmpty {
                Text(L("이 날의 일정이 없어요", "No events this day"))
                    .font(.footnote).foregroundStyle(Paper.ink3).padding(.vertical, 2)
            } else {
                ForEach(dayEvents) { e in
                    EventRow(event: e) { eventCtx = EventEditContext(event: e, date: date) }
                }
            }
        }
        .padding(.bottom, 2)
    }

    // 이 페이지는 특정 날짜에 고정 — 날짜 이동 화살표 없음(다른 날은 새 페이지로 추가).
    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(PlannCalendar.day(of: date))")
                .font(.system(size: 30, weight: .bold, design: .serif))
            Text(PlannCalendar.format(date, "yyyy년 M월 · EEEE"))
                .font(.subheadline).foregroundStyle(Paper.ink2)
        }
        .frame(maxWidth: .infinity)
        .foregroundStyle(Paper.ink)
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private var categorizedTasks: some View {
        ForEach(cats) { c in
            let ts = dayTasks.filter { $0.category?.persistentModelID == c.persistentModelID }
            if !ts.isEmpty {
                PaperSectionTitle(text: c.name, swatch: Color(hex: c.colorHex))
                ForEach(ts) { t in taskRow(t, Color(hex: c.colorHex)) }
            }
        }
        let others = dayTasks.filter { $0.category == nil }
        if !others.isEmpty {
            PaperSectionTitle(text: "기타", swatch: Paper.ink3)
            ForEach(others) { t in taskRow(t, Paper.ink3) }
        }
    }

    private func taskRow(_ t: PlanTask, _ color: Color) -> some View {
        HStack(spacing: 8) {
            Button { t.toggle() } label: {
                CheckBox(isDone: t.isDone, color: color, size: 16)
            }
            .buttonStyle(.plain)
            Text(t.title)
                .font(.system(size: 13))
                .strikethrough(t.isDone, color: Paper.ink3)
                .foregroundStyle(t.isDone ? Paper.ink3 : Paper.ink)
            Spacer()
        }
        .padding(.vertical, 3)
        .contextMenu {
            Button("삭제", role: .destructive) { ctx.delete(t) }
        }
    }

    private var addBar: some View {
        HStack {
            Spacer()
            Button { onAdd(date) } label: {
                Label(L("할 일 추가", "Add task"), systemImage: "plus")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Paper.secDay)
                    .padding(.horizontal, 11).padding(.vertical, 6)
                    .background(Capsule().stroke(Paper.lineStrong, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    private var emptyRow: some View {
        Text(L("이 날의 할 일이 없어요.  ＋ 할 일 추가로 추가하세요.",
               "No tasks for this day. Use ＋ Add task."))
            .font(.footnote)
            .foregroundStyle(Paper.ink3)
            .padding(.vertical, 14)
    }

    private var memoSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            PaperSectionTitle(text: "메모", swatch: nil)
            TextField("오늘의 메모…", text: $memoText, axis: .vertical)
                .font(.system(size: 13, design: .serif))
                .foregroundStyle(Paper.ink2)
                .lineLimit(3...8)
                .onChange(of: memoText) { _, _ in saveMemo() }
        }
        .padding(.top, 8)
    }

    private func currentLog() -> DailyLog? {
        (diary.logs ?? []).first { PlannCalendar.isSameDay($0.date, date) }
    }

    private func loadMemo() {
        memoText = currentLog()?.memo ?? ""
    }

    private func saveMemo() {
        if let log = currentLog() {
            log.memo = memoText
        } else if !memoText.trimmingCharacters(in: .whitespaces).isEmpty {
            let log = DailyLog(date: PlannCalendar.startOfDay(date), memo: memoText)
            log.diary = diary
            ctx.insert(log)
        }
    }
}
