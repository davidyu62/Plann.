import SwiftUI
import SwiftData

struct AddTaskSheet: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss

    @Bindable var diary: Diary
    var date: Date

    @State private var title = ""
    @State private var categoryID: PersistentIdentifier?
    @FocusState private var focused: Bool

    private var cats: [Category] {
        (diary.categories ?? []).sorted { $0.order < $1.order }
    }
    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        ZStack {
            Paper.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                SheetHeader(
                    title: L("할 일 추가", "New Task"),
                    confirmTitle: L("추가", "Add"),
                    confirmDisabled: !canSave,
                    onCancel: { dismiss() },
                    onConfirm: { add() }
                )
                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        PaperField(label: L("할 일", "Task")) {
                            TextField(L("무엇을 할까요?", "What to do?"), text: $title)
                                .textFieldStyle(.plain)
                                .focused($focused)
                                .submitLabel(.done)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text(L("카테고리", "Category"))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Paper.ink3)
                            CategoryChips(categories: cats, selectedID: $categoryID)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text(L("날짜", "Date"))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Paper.ink3)
                            HStack(spacing: 8) {
                                Image(systemName: "calendar")
                                    .foregroundStyle(Paper.secMonth)
                                Text(PlannCalendar.format(date, L("yyyy년 M월 d일 (E)", "EEE, MMM d, yyyy")))
                                    .font(.system(size: 15, design: .serif))
                                    .foregroundStyle(Paper.ink)
                            }
                        }
                    }
                    .padding(22)
                }
            }
        }
        .presentationDetents([.height(360), .large])
        .presentationDragIndicator(.visible)
        .onAppear { focused = true }
    }

    private func add() {
        let t = PlanTask(title: title.trimmingCharacters(in: .whitespaces),
                         date: PlannCalendar.startOfDay(date))
        t.diary = diary
        if let cid = categoryID {
            t.category = cats.first { $0.persistentModelID == cid }
        }
        t.order = diary.tasks?.count ?? 0
        ctx.insert(t)
        dismiss()
    }
}
