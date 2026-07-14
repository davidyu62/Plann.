import SwiftUI
import SwiftData

// 템플릿 목록 (다이어리별)
struct TemplateListView: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Bindable var diary: Diary

    @State private var editing: TaskTemplate?
    @State private var showNew = false

    private var templates: [TaskTemplate] {
        (diary.templates ?? []).sorted { $0.order < $1.order }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(L("자주 하는 할 일을 요일·주기와 함께 저장해 두면, 주간에서 '불러오기'로 한 번에 넣을 수 있어요.",
                           "Save recurring tasks with a weekday and repeat rule, then add them to a week at once via ‘Load’."))
                        .font(.footnote)
                        .foregroundStyle(Paper.ink2)
                }
                Section {
                    if templates.isEmpty {
                        Text(L("아직 템플릿이 없어요", "No templates yet"))
                            .foregroundStyle(Paper.ink3)
                    }
                    ForEach(templates) { t in
                        Button { editing = t } label: { row(t) }
                            .buttonStyle(.plain)
                    }
                    .onDelete(perform: delete)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Paper.bg.ignoresSafeArea())
            .navigationTitle(L("할 일 템플릿", "Templates"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("완료", "Done")) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showNew = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showNew) {
                TemplateEditSheet(diary: diary, template: nil)
            }
            .sheet(item: $editing) { t in
                TemplateEditSheet(diary: diary, template: t)
            }
        }
    }

    private func row(_ t: TaskTemplate) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(t.category.map { Color(hex: $0.colorHex) } ?? Paper.ink3)
                .frame(width: 11, height: 11)
            VStack(alignment: .leading, spacing: 2) {
                Text(t.title).font(.body).foregroundStyle(Paper.ink)
                if let c = t.category {
                    Text(c.name).font(.caption2).foregroundStyle(Paper.ink3)
                }
            }
            Spacer()
            Text(TemplateFormat.badge(t))
                .font(.caption2.weight(.bold))
                .foregroundStyle(Paper.ink2)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Paper.bg2))
        }
    }

    private func delete(_ idx: IndexSet) {
        for i in idx { ctx.delete(templates[i]) }
    }
}

// 템플릿 만들기 / 편집
struct TemplateEditSheet: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Bindable var diary: Diary
    let template: TaskTemplate?

    @State private var title = ""
    @State private var categoryID: PersistentIdentifier?
    @State private var recurrence = Recurrence.weekly.rawValue
    @State private var weekdays: Set<Int> = [1]   // 1=월..7=일, 다중 선택
    @State private var useRange = false
    @State private var start = Date()
    @State private var end = Calendar.current.date(byAdding: .month, value: 3, to: Date()) ?? Date()

    private var cats: [Category] { (diary.categories ?? []).sorted { $0.order < $1.order } }
    private var isNew: Bool { template == nil }
    private var needsWeekday: Bool {
        let r = Recurrence(rawValue: recurrence)
        return r == .weekly || r == .biweekly || r == .monthly
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(L("할 일", "Task")) {
                    TextField(L("무엇을 반복할까요?", "What repeats?"), text: $title)
                }
                Section(L("카테고리", "Category")) {
                    Picker(L("카테고리", "Category"), selection: $categoryID) {
                        Text(L("없음", "None")).tag(PersistentIdentifier?.none)
                        ForEach(cats) { c in
                            Text(c.name).tag(Optional(c.persistentModelID))
                        }
                    }
                }
                Section(L("주기", "Repeat")) {
                    Picker(L("주기", "Repeat"), selection: $recurrence) {
                        ForEach(Recurrence.allCases) { r in
                            Text(L(r.label, engLabel(r))).tag(r.rawValue)
                        }
                    }
                    if needsWeekday {
                        WeekdayChips(selection: $weekdays)
                    }
                }
                Section {
                    Toggle(L("기간 지정", "Set period"), isOn: $useRange)
                    if useRange {
                        DatePicker(L("시작", "Start"), selection: $start, displayedComponents: .date)
                        DatePicker(L("종료", "End"), selection: $end, in: start..., displayedComponents: .date)
                    }
                } header: {
                    Text(L("기간", "Period"))
                } footer: {
                    Text(L("기간을 지정하지 않으면 불러올 때 그 주부터 1년간 반복됩니다.",
                           "Without a period, loading repeats for one year from that week."))
                }
            }
            .scrollContentBackground(.hidden)
            .background(Paper.bg.ignoresSafeArea())
            .navigationTitle(isNew ? L("새 템플릿", "New Template") : L("템플릿 편집", "Edit Template"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("취소", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("저장", "Save")) { save() }
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty
                                  || (needsWeekday && weekdays.isEmpty))
                }
            }
            .onAppear(perform: load)
        }
    }

    private func engLabel(_ r: Recurrence) -> String {
        switch r {
        case .none: return "Once"
        case .daily: return "Daily"
        case .weekly: return "Weekly"
        case .biweekly: return "Biweekly"
        case .monthly: return "Monthly"
        }
    }

    private func load() {
        guard let t = template else { return }
        title = t.title
        categoryID = t.category?.persistentModelID
        recurrence = t.recurrence
        let eff = t.effectiveWeekdays
        weekdays = eff.isEmpty ? [1] : Set(eff)
        if let s = t.startDate, let e = t.endDate {
            useRange = true; start = s; end = e
        }
    }

    private func save() {
        let target = template ?? TaskTemplate(title: "")
        target.title = title.trimmingCharacters(in: .whitespaces)
        target.recurrence = recurrence
        target.weekdaysMask = needsWeekday ? WeekdayMask.encode(weekdays) : 0
        target.weekday = needsWeekday ? weekdays.min() : nil   // 구버전 CloudKit 호환 미러링
        target.category = categoryID.flatMap { cid in cats.first { $0.persistentModelID == cid } }
        target.startDate = useRange ? PlannCalendar.startOfDay(start) : nil
        target.endDate = useRange ? PlannCalendar.startOfDay(end) : nil
        if isNew {
            target.order = diary.templates?.count ?? 0
            target.diary = diary
            ctx.insert(target)
        }
        dismiss()
    }
}

// 주간에서 템플릿 불러오기
struct TemplateLoadSheet: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Bindable var diary: Diary
    var anchor: Date

    @State private var selected = Set<PersistentIdentifier>()
    @State private var resultMessage: String?

    private var templates: [TaskTemplate] {
        (diary.templates ?? []).sorted { $0.order < $1.order }
    }

    var body: some View {
        ZStack {
            Paper.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                SheetHeader(
                    title: L("템플릿 불러오기", "Load Templates"),
                    confirmTitle: L("불러오기", "Load"),
                    confirmDisabled: selected.isEmpty,
                    onCancel: { dismiss() },
                    onConfirm: { load() }
                )
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(L("이번 주부터 각 템플릿의 기간이 끝날 때까지 반복 추가됩니다.",
                               "Repeats from this week until each template’s period ends."))
                            .font(.footnote)
                            .foregroundStyle(Paper.ink2)
                            .padding(.bottom, 2)

                        if templates.isEmpty {
                            Text(L("먼저 할 일 템플릿을 만들어 주세요.", "Create a template first."))
                                .font(.subheadline)
                                .foregroundStyle(Paper.ink3)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 40)
                        }

                        ForEach(templates) { t in
                            let isOn = selected.contains(t.persistentModelID)
                            Button { toggle(t.persistentModelID) } label: {
                                PaperCard(selected: isOn) {
                                    HStack(spacing: 11) {
                                        Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 20))
                                            .foregroundStyle(isOn ? Paper.secMonth : Paper.ink3)
                                        Circle().fill(t.category.map { Color(hex: $0.colorHex) } ?? Paper.ink3)
                                            .frame(width: 10, height: 10)
                                        Text(t.title)
                                            .font(.system(.body, design: .serif).weight(.semibold))
                                            .foregroundStyle(Paper.ink)
                                        Spacer()
                                        Text(TemplateFormat.badge(t))
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(Paper.ink2)
                                            .padding(.horizontal, 8).padding(.vertical, 3)
                                            .background(Capsule().fill(Paper.bg))
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }

                        if let msg = resultMessage {
                            Label(msg, systemImage: "checkmark.seal.fill")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Paper.secWeek)
                                .padding(.top, 6)
                        }
                    }
                    .padding(20)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private func toggle(_ id: PersistentIdentifier) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    private func load() {
        var total = 0
        for t in templates where selected.contains(t.persistentModelID) {
            total += TemplateEngine.apply(t, to: diary, anchor: anchor, ctx: ctx)
        }
        resultMessage = L("\(total)개의 할 일을 추가했어요.", "Added \(total) tasks.")
        selected.removeAll()
    }
}

// 요일 다중 선택 칩 (월~일 7개 토글, our 1=월..7=일)
struct WeekdayChips: View {
    @Binding var selection: Set<Int>

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...7, id: \.self) { wd in
                let isOn = selection.contains(wd)
                Button {
                    if isOn { selection.remove(wd) } else { selection.insert(wd) }
                } label: {
                    Text(TemplateFormat.weekdayName(wd))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isOn ? .white : Paper.ink2)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(isOn ? Paper.secWeek : Paper.bg2))
                        .overlay(Capsule().stroke(Paper.lineStrong, lineWidth: isOn ? 0 : 1))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
