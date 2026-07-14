import SwiftUI
import SwiftData

// 카테고리 색 팔레트 (편집 시 선택)
enum CategoryPalette {
    static let colors: [String] = [
        "2A4670", "35553E", "C29A3E", "7A343E",
        "4A5A8A", "5E7C4E", "B47C86", "2E5A5A",
        "8A5A2A", "6B4A7A", "A97D4C", "3B3A34"
    ]
}

// 카테고리 관리 (다이어리별) — 추가·편집·삭제·순서 변경
struct CategoryListView: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Bindable var diary: Diary

    @State private var editing: Category?
    @State private var showNew = false

    private var categories: [Category] {
        (diary.categories ?? []).sorted { $0.order < $1.order }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(L("할 일을 분류하는 카테고리예요. 색과 이름을 바꾸거나 순서를 정리할 수 있어요.",
                           "Categories group your tasks. Rename, recolor, or reorder them here."))
                        .font(.footnote)
                        .foregroundStyle(Paper.ink2)
                }
                Section {
                    if categories.isEmpty {
                        Text(L("카테고리가 없어요", "No categories yet"))
                            .foregroundStyle(Paper.ink3)
                    }
                    ForEach(categories) { c in
                        Button { editing = c } label: { row(c) }
                            .buttonStyle(.plain)
                    }
                    .onDelete(perform: delete)
                    .onMove(perform: move)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Paper.bg.ignoresSafeArea())
            .navigationTitle(L("카테고리 관리", "Categories"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("완료", "Done")) { dismiss() }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    EditButton()
                    Button { showNew = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showNew) {
                CategoryEditSheet(diary: diary, category: nil)
            }
            .sheet(item: $editing) { c in
                CategoryEditSheet(diary: diary, category: c)
            }
        }
    }

    private func row(_ c: Category) -> some View {
        HStack(spacing: 12) {
            Circle()
                .fill(Color(hex: c.colorHex))
                .frame(width: 15, height: 15)
                .overlay(Circle().stroke(Paper.lineStrong.opacity(0.5), lineWidth: 1))
            Text(c.name).font(.body).foregroundStyle(Paper.ink)
            Spacer()
            Text(L("\(c.tasks?.count ?? 0)개", "\(c.tasks?.count ?? 0)"))
                .font(.caption2)
                .foregroundStyle(Paper.ink3)
        }
    }

    private func delete(_ idx: IndexSet) {
        let list = categories
        for i in idx { ctx.delete(list[i]) }
        renumber()
    }

    private func move(_ src: IndexSet, _ dst: Int) {
        var list = categories
        list.move(fromOffsets: src, toOffset: dst)
        for (i, c) in list.enumerated() { c.order = i }
    }

    private func renumber() {
        for (i, c) in categories.enumerated() { c.order = i }
    }
}

// 카테고리 만들기 / 편집 (이름 + 색)
struct CategoryEditSheet: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Bindable var diary: Diary
    let category: Category?

    @State private var name = ""
    @State private var colorHex = CategoryPalette.colors[0]

    private var isNew: Bool { category == nil }
    private let columns = [GridItem(.adaptive(minimum: 52), spacing: 12)]

    var body: some View {
        ZStack {
            Paper.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                SheetHeader(
                    title: isNew ? L("새 카테고리", "New Category") : L("카테고리 편집", "Edit Category"),
                    confirmTitle: L("저장", "Save"),
                    confirmDisabled: name.trimmingCharacters(in: .whitespaces).isEmpty,
                    onCancel: { dismiss() },
                    onConfirm: { save() }
                )
                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        // 미리보기 칩
                        HStack(spacing: 8) {
                            Circle().fill(Color(hex: colorHex)).frame(width: 11, height: 11)
                            Text(name.isEmpty ? L("카테고리 이름", "Category name") : name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(name.isEmpty ? Paper.ink3 : .white)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(Capsule().fill(name.isEmpty ? Paper.bg2 : Color(hex: colorHex)))
                        .overlay(Capsule().stroke(Paper.lineStrong, lineWidth: name.isEmpty ? 1 : 0))
                        .frame(maxWidth: .infinity, alignment: .center)

                        PaperField(label: L("이름", "Name")) {
                            TextField(L("예: 운동, 독서", "e.g. Fitness, Reading"), text: $name)
                                .textFieldStyle(.plain)
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            Text(L("색", "Color"))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Paper.ink3)
                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(CategoryPalette.colors, id: \.self) { hex in
                                    Button { colorHex = hex } label: {
                                        Circle()
                                            .fill(Color(hex: hex))
                                            .frame(height: 44)
                                            .overlay(
                                                Circle().stroke(Paper.ink, lineWidth: colorHex == hex ? 3 : 0)
                                            )
                                            .overlay(
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 15, weight: .bold))
                                                    .foregroundStyle(.white)
                                                    .opacity(colorHex == hex ? 1 : 0)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(20)
                }
            }
        }
        .presentationDragIndicator(.visible)
        .onAppear(perform: load)
    }

    private func load() {
        guard let c = category else { return }
        name = c.name
        colorHex = c.colorHex
    }

    private func save() {
        let target = category ?? Category(name: "", colorHex: colorHex)
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.colorHex = colorHex
        if isNew {
            target.order = diary.categories?.count ?? 0
            target.diary = diary
            ctx.insert(target)
        }
        dismiss()
    }
}
