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
    @State private var reminderEnabled = false
    @State private var reminderDate = Date()   // DatePicker 바인딩(non-optional). 토글 OFF여도 마지막 고른 값 보존
    @State private var suggestedOnce = false   // 기본 제안 시각을 1회만 세팅하기 위한 플래그
    @State private var didLoad = false   // 초기 로드 중 자동 시간조정 방지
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

                        // 시간 설정 (끄면 날짜만/종일, 켜면 시작·종료 시간 지정)
                        Toggle(isOn: Binding(
                            get: { !isAllDay },
                            set: { isAllDay = !$0 }
                        ).animation()) {
                            Text(L("시간 설정", "Set time"))
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Paper.ink)
                        }
                        .tint(Paper.secMonth)

                        // 시작 / 종료 (Grid로 두 행의 날짜·시간 열 너비를 동일하게 정렬)
                        VStack(alignment: .leading, spacing: 8) {
                            Grid(horizontalSpacing: 10, verticalSpacing: 12) {
                                dateTimeRow(L("시작", "Start"), date: $startDate, time: $startTime)
                                dateTimeRow(L("종료", "End"), date: $endDate, time: $endTime)
                            }
                            if endDate < startDate {
                                Text(L("종료가 시작보다 빠릅니다. 저장 시 시작과 같아집니다.",
                                       "End is before start; it will be set equal on save."))
                                    .font(.caption2).foregroundStyle(Paper.secDay)
                            }
                        }

                        // 알림 (직접 시각 선택 · 토글 OFF = 알림 없음)
                        VStack(alignment: .leading, spacing: 10) {
                            Toggle(isOn: $reminderEnabled.animation()) {
                                Text(L("알림", "Reminder"))
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(Paper.ink)
                            }
                            .tint(Paper.secMonth)

                            if reminderEnabled {
                                HStack {
                                    DatePicker("", selection: $reminderDate, displayedComponents: [.date, .hourAndMinute])
                                        .environment(\.calendar, PlannCalendar.displayCal())
                                        .labelsHidden().tint(Paper.secMonth)
                                    Spacer()
                                }
                                if reminderDate <= Date() {
                                    Text(L("이미 지난 시각입니다. 저장해도 알림이 울리지 않습니다.",
                                           "This time has already passed; no notification will fire."))
                                        .font(.caption2).foregroundStyle(Paper.secDay)
                                }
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
        // 시작시간을 고르면 종료시간을 자동으로 1시간 뒤로 맞춘다.(초기 로드 제외)
        .onChange(of: startTime) { _, new in
            guard didLoad else { return }
            endTime = PlannCalendar.cal().date(byAdding: .hour, value: 1, to: new) ?? new
        }
        // 알림 토글을 처음 켤 때만 기본 제안 시각을 세팅(종일=시작일 09:00, 시간=시작 1시간 전).
        .onChange(of: reminderEnabled) { _, on in
            guard on, didLoad else { return }
            // 토글을 켜는 즉시 알림 권한 요청(팝업). 앱이 iOS 설정 알림 목록에 등록되게 한다.
            NotificationScheduler.requestAuthorizationIfNeeded()
            guard !suggestedOnce else { return }
            reminderDate = isAllDay
                ? time(on: startDate, hour: 9, minute: 0)
                : (PlannCalendar.cal().date(byAdding: .hour, value: -1, to: startTime) ?? startTime)
            suggestedOnce = true
        }
    }

    private func fieldLabel(_ t: String) -> some View {
        Text(t).font(.caption.weight(.bold)).foregroundStyle(Paper.ink3)
    }

    @ViewBuilder
    private func dateTimeRow(_ label: String, date: Binding<Date>, time: Binding<Date>) -> some View {
        GridRow {
            // 라벨 열: 남는 폭을 차지해 날짜·시간 열을 오른쪽으로 밀어낸다.
            Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(Paper.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
            DatePicker("", selection: date, displayedComponents: [.date])
                .environment(\.calendar, PlannCalendar.displayCal())
                .labelsHidden().tint(Paper.secMonth)
                .gridColumnAlignment(.trailing)
            if !isAllDay {
                DatePicker("", selection: time, displayedComponents: [.hourAndMinute])
                    .labelsHidden().tint(Paper.secMonth)
                    .gridColumnAlignment(.trailing)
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
            reminderEnabled = e.reminderDate != nil
            reminderDate = e.reminderDate ?? reminderDate
            suggestedOnce = e.reminderDate != nil
        } else {
            isAllDay = false   // 새 일정은 시간 설정을 켠 상태로 진입(시간 바로 등록 가능)
            startDate = PlannCalendar.startOfDay(defaultDate)
            endDate = startDate
            startTime = time(on: defaultDate, hour: 9, minute: 0)
            endTime = time(on: defaultDate, hour: 10, minute: 0)
            reminderDate = time(on: defaultDate, hour: 9, minute: 0)
            focused = true
        }
        didLoad = true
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
        e.reminderDate = reminderEnabled ? reminderDate : nil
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
        NotificationScheduler.schedule(for: e)   // 신규/수정 공통(설정 없으면 내부에서 취소 처리)
        dismiss()
    }

    private func deleteEvent() {
        if let e = event {
            let id = e.id
            ctx.delete(e)
            NotificationScheduler.cancel(eventID: id)
        }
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
