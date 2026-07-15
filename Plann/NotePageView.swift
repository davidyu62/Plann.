import SwiftUI
import SwiftData

struct NotePageView: View {
    @Environment(\.modelContext) private var ctx
    @Bindable var page: NotePage

    private var kind: PageKind { PageKind(rawValue: page.kind) ?? .checklist }

    var body: some View {
        ZStack {
            Paper.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                SpiralBar()
                editor
            }
        }
    }

    @ViewBuilder
    private var editor: some View {
        switch kind {
        case .checklist: ChecklistEditor(page: page)
        default:        EmptyView()   // 시간 페이지는 전용 뷰로 렌더(여기 오지 않음)
        }
    }
}

// 체크리스트
struct ChecklistEditor: View {
    @Environment(\.modelContext) private var ctx
    @Bindable var page: NotePage

    private var items: [NoteItem] { (page.items ?? []).sorted { $0.order < $1.order } }

    var body: some View {
        List {
            ForEach(items) { item in
                HStack(spacing: 10) {
                    Button { item.done.toggle() } label: {
                        CheckBox(isDone: item.done, color: Paper.secNote, size: 18)
                    }.buttonStyle(.plain)
                    TextField(L("항목", "Item"), text: bindingTitle(item))
                        .strikethrough(item.done, color: Paper.ink3)
                        .foregroundStyle(item.done ? Paper.ink3 : Paper.ink)
                }
                .listRowBackground(Paper.bg)
            }
            .onDelete { idx in for i in idx { ctx.delete(items[i]) } }

            Button {
                let it = NoteItem(title: "", order: items.count); it.page = page; ctx.insert(it)
            } label: {
                Label(L("항목 추가", "Add item"), systemImage: "plus.circle").foregroundStyle(Paper.secNote)
            }
            .listRowBackground(Paper.bg)
        }
        .scrollContentBackground(.hidden)
    }

    private func bindingTitle(_ item: NoteItem) -> Binding<String> {
        Binding(get: { item.title }, set: { item.title = $0 })
    }
}
