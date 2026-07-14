import SwiftUI
import SwiftData

struct NotePageView: View {
    @Environment(\.modelContext) private var ctx
    @Bindable var page: NotePage

    private var kind: PageKind { PageKind(rawValue: page.kind) ?? .blank }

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
        case .blank:    BlankEditor(page: page, grid: false)
        case .grid:     BlankEditor(page: page, grid: true)
        case .cornell:  CornellEditor(page: page)
        case .fourPane: FourPaneEditor(page: page)
        case .checklist: ChecklistEditor(page: page)
        case .tracker:  TrackerEditor(page: page)
        default:        EmptyView()   // 시간 페이지는 전용 뷰로 렌더(여기 오지 않음)
        }
    }
}

// 무지 / 모눈
struct BlankEditor: View {
    @Bindable var page: NotePage
    var grid: Bool
    var body: some View {
        ZStack(alignment: .topLeading) {
            if grid { GridPattern().opacity(0.7) }
            TextEditor(text: $page.text)
                .font(.system(size: 15, design: .serif))
                .foregroundStyle(Paper.ink)
                .scrollContentBackground(.hidden)
                .padding(12)
        }
    }
}

// 코넬 노트: 단서 / 본문 / 요약
struct CornellEditor: View {
    @Bindable var page: NotePage
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                VStack(alignment: .leading) {
                    Text(L("단서", "Cue")).font(.caption2.weight(.bold)).foregroundStyle(Paper.ink3)
                    TextEditor(text: $page.cue)
                        .font(.system(size: 13, design: .serif)).foregroundStyle(Paper.ink)
                        .scrollContentBackground(.hidden)
                }
                .padding(8)
                .frame(width: 110)
                Rectangle().fill(Paper.lineStrong).frame(width: 1)
                VStack(alignment: .leading) {
                    Text(L("본문", "Notes")).font(.caption2.weight(.bold)).foregroundStyle(Paper.ink3)
                    TextEditor(text: $page.text)
                        .font(.system(size: 13, design: .serif)).foregroundStyle(Paper.ink)
                        .scrollContentBackground(.hidden)
                }
                .padding(8)
            }
            Rectangle().fill(Paper.lineStrong).frame(height: 1)
            VStack(alignment: .leading) {
                Text(L("요약", "Summary")).font(.caption2.weight(.bold)).foregroundStyle(Paper.ink3)
                TextEditor(text: $page.summary)
                    .font(.system(size: 13, design: .serif)).foregroundStyle(Paper.ink)
                    .scrollContentBackground(.hidden)
            }
            .padding(8)
            .frame(height: 130)
        }
    }
}

// 4칸 노트
struct FourPaneEditor: View {
    @Bindable var page: NotePage
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                pane($page.q1); Rectangle().fill(Paper.lineStrong).frame(width: 1); pane($page.q2)
            }
            Rectangle().fill(Paper.lineStrong).frame(height: 1)
            HStack(spacing: 0) {
                pane($page.q3); Rectangle().fill(Paper.lineStrong).frame(width: 1); pane($page.q4)
            }
        }
    }
    private func pane(_ text: Binding<String>) -> some View {
        TextEditor(text: text)
            .font(.system(size: 13, design: .serif))
            .foregroundStyle(Paper.ink)
            .scrollContentBackground(.hidden)
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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

// 먼슬리 트래커: 습관 행 × 이번 달 일자 체크
struct TrackerEditor: View {
    @Environment(\.modelContext) private var ctx
    @Bindable var page: NotePage

    private var items: [NoteItem] { (page.items ?? []).sorted { $0.order < $1.order } }
    private var daysInMonth: Int {
        let cal = PlannCalendar.cal()
        return cal.range(of: .day, in: .month, for: Date())?.count ?? 30
    }

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            VStack(alignment: .leading, spacing: 6) {
                Text(PlannCalendar.format(Date(), "yyyy년 M월"))
                    .font(.system(.subheadline, design: .serif).weight(.bold))
                    .foregroundStyle(Paper.ink)
                ForEach(items) { item in
                    HStack(spacing: 4) {
                        TextField(L("습관", "Habit"), text: bindingTitle(item))
                            .font(.system(size: 12))
                            .frame(width: 90, alignment: .leading)
                            .foregroundStyle(Paper.ink)
                        ForEach(1...daysInMonth, id: \.self) { day in
                            let on = item.marks().contains(day)
                            Button { item.toggleMark(day) } label: {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(on ? Paper.secNote : Paper.bg2)
                                    .overlay(RoundedRectangle(cornerRadius: 3).stroke(Paper.lineStrong, lineWidth: 0.6))
                                    .frame(width: 16, height: 16)
                            }.buttonStyle(.plain)
                        }
                    }
                }
                Button {
                    let it = NoteItem(title: "", order: items.count); it.page = page; ctx.insert(it)
                } label: {
                    Label(L("습관 추가", "Add habit"), systemImage: "plus.circle").foregroundStyle(Paper.secNote)
                }
                .padding(.top, 4)
            }
            .padding(12)
        }
    }

    private func bindingTitle(_ item: NoteItem) -> Binding<String> {
        Binding(get: { item.title }, set: { item.title = $0 })
    }
}
