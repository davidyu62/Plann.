import SwiftUI
import SwiftData

// 개인일정 추가/수정 시트를 여는 컨텍스트 (item 기반 sheet)
struct EventEditContext: Identifiable {
    let id = UUID()
    var event: PlanEvent? = nil   // nil이면 새 일정
    var date: Date = Date()       // 새 일정의 기본 날짜
}

// 일정 목록 한 줄 (월간·데일리 공용). 탭하면 수정.
struct EventRow: View {
    let event: PlanEvent
    var onTap: () -> Void = {}

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 9) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(hex: event.colorHex))
                    .frame(width: 3, height: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(event.title)
                        .font(.subheadline).foregroundStyle(Paper.ink).lineLimit(1)
                    Text(event.timeText)
                        .font(.caption2).foregroundStyle(Paper.ink3)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// 개인일정(약속 등) 추가·수정·삭제 시트
struct EventEditSheet: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Bindable var diary: Diary
    var event: PlanEvent?     // nil이면 새 일정
    var defaultDate: Date     // 새 일정의 기본 날짜

    @State private var title = ""
    @State private var startDate = Date()   // 시작 날짜(자정 기준)
    @State private var endDate = Date()      // 종료 날짜(자정 기준)
    @State private var isAllDay = true
    @State private var startTime = Date()
    @State private var endTime = Date()
    @State private var note = ""
    @State private var colorHex = Palette.coverColors.first ?? "2A4670"
    @FocusState private var focused: Bool

    private var isEditing: Bool { event != nil }
    private var canSave: Bool { !title.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        ZStack {
            Paper.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                SheetHeader(
                    title: isEditing ? L("일정 수정", "Edit Event") : L("일정 추가", "New Event"),
                    confirmTitle: L("저장", "Save"),
                    confirmDisabled: !canSave,
                    onCancel: { dismiss() },
                    onConfirm: { save() }
                )
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        PaperField(label: L("제목", "Title")) {
                            TextField(L("약속·일정 이름", "Event title"), text: $title)
                                .textFieldStyle(.plain)
                                .focused($focused)
                                .submitLabel(.done)
                        }

                        // 종일 / 시간
                        Toggle(isOn: $isAllDay.animation()) {
                            Text(L("종일", "All-day"))
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Paper.ink)
                        }
                        .tint(Paper.secMonth)

                        // 시작 / 종료 (기간 일정: 종료 날짜를 시작보다 뒤로)
                        VStack(alignment: .leading, spacing: 12) {
                            dateTimeRow(L("시작", "Start"), date: $startDate, time: $startTime)
                            dateTimeRow(L("종료", "End"), date: $endDate, time: $endTime)
                            if endDate < startDate {
                                Text(L("종료가 시작보다 빠릅니다. 저장 시 시작과 같아집니다.",
                                       "End is before start; it will be set equal on save."))
                                    .font(.caption2).foregroundStyle(Paper.secDay)
                            }
                        }

                        // 색 선택 (구분용)
                        VStack(alignment: .leading, spacing: 10) {
                            fieldLabel(L("색", "Color"))
                            colorPalette
                        }

                        PaperField(label: L("메모", "Note")) {
                            TextField(L("메모(선택)", "Note (optional)"), text: $note, axis: .vertical)
                                .textFieldStyle(.plain)
                                .lineLimit(1...4)
                        }

                        if isEditing {
                            Button(role: .destructive) { deleteEvent() } label: {
                                Label(L("일정 삭제", "Delete event"), systemImage: "trash")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Paper.secDay)
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 4)
                        }
                    }
                    .padding(22)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear(perform: load)
        .onChange(of: startDate) { _, new in if endDate < new { endDate = new } }
    }

    private func fieldLabel(_ t: String) -> some View {
        Text(t).font(.caption.weight(.bold)).foregroundStyle(Paper.ink3)
    }

    private func dateTimeRow(_ label: String, date: Binding<Date>, time: Binding<Date>) -> some View {
        HStack {
            Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(Paper.ink2)
            Spacer()
            DatePicker("", selection: date, displayedComponents: [.date])
                .environment(\.calendar, PlannCalendar.cal())
                .labelsHidden().tint(Paper.secMonth)
            if !isAllDay {
                DatePicker("", selection: time, displayedComponents: [.hourAndMinute])
                    .labelsHidden().tint(Paper.secMonth)
            }
        }
    }

    private var colorPalette: some View {
        let cols = [GridItem(.adaptive(minimum: 38), spacing: 12)]
        return LazyVGrid(columns: cols, alignment: .leading, spacing: 12) {
            ForEach(Palette.coverColors, id: \.self) { hex in
                let selected = hex == colorHex
                Circle()
                    .fill(Color(hex: hex))
                    .frame(width: 30, height: 30)
                    .overlay(
                        Circle().stroke(Paper.ink, lineWidth: selected ? 2.5 : 0)
                            .padding(-3)
                    )
                    .overlay(
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                            .opacity(selected ? 1 : 0)
                    )
                    .contentShape(Circle())
                    .onTapGesture { colorHex = hex }
            }
        }
    }

    // MARK: - 로드 / 저장

    private func load() {
        if let e = event {
            title = e.title
            startDate = PlannCalendar.startOfDay(e.startDate)
            endDate = PlannCalendar.startOfDay(e.endDate)
            isAllDay = e.isAllDay
            startTime = e.startDate
            endTime = e.endDate
            note = e.note
            colorHex = e.colorHex
        } else {
            startDate = PlannCalendar.startOfDay(defaultDate)
            endDate = startDate
            startTime = time(on: defaultDate, hour: 9, minute: 0)
            endTime = time(on: defaultDate, hour: 10, minute: 0)
            focused = true
        }
    }

    private func save() {
        let t = title.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        let sDay = PlannCalendar.startOfDay(startDate)
        let eDay = max(PlannCalendar.startOfDay(endDate), sDay)   // 종료가 시작보다 빠르면 보정
        let e = event ?? PlanEvent(title: t, startDate: sDay, endDate: eDay)
        e.title = t
        e.isAllDay = isAllDay
        e.colorHex = colorHex
        e.note = note
        if isAllDay {
            e.startDate = sDay
            e.endDate = eDay
        } else {
            e.startDate = combine(day: sDay, time: startTime)
            e.endDate = combine(day: eDay, time: endTime)
        }
        if event == nil {
            e.diary = diary
            ctx.insert(e)
        }
        dismiss()
    }

    private func deleteEvent() {
        if let e = event { ctx.delete(e) }
        dismiss()
    }

    // 날짜(day)의 연·월·일 + 시각(time)의 시·분을 합쳐 하나의 Date로.
    private func combine(day: Date, time: Date) -> Date {
        let c = PlannCalendar.cal()
        let d = c.dateComponents([.year, .month, .day], from: day)
        let hm = c.dateComponents([.hour, .minute], from: time)
        var m = DateComponents()
        m.year = d.year; m.month = d.month; m.day = d.day
        m.hour = hm.hour; m.minute = hm.minute
        return c.date(from: m) ?? day
    }

    private func time(on day: Date, hour: Int, minute: Int) -> Date {
        let c = PlannCalendar.cal()
        var m = c.dateComponents([.year, .month, .day], from: day)
        m.hour = hour; m.minute = minute
        return c.date(from: m) ?? day
    }
}
