import SwiftUI
import SwiftData

// 새 다이어리 만들기 / 기존 다이어리 이름·색 변경
struct DiaryEditSheet: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Diary.order) private var diaries: [Diary]

    let diary: Diary?          // nil이면 새로 만들기
    @State private var title = ""
    @State private var color = Palette.coverColors[0]
    @FocusState private var focused: Bool

    private var isNew: Bool { diary == nil }
    private var canSave: Bool { !title.trimmingCharacters(in: .whitespaces).isEmpty }
    private let swatchCols = Array(repeating: GridItem(.flexible(), spacing: 14), count: 4)

    var body: some View {
        ZStack {
            Paper.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                SheetHeader(
                    title: isNew ? L("새 다이어리", "New Diary") : L("다이어리 편집", "Edit Diary"),
                    confirmTitle: isNew ? L("만들기", "Create") : L("저장", "Save"),
                    confirmDisabled: !canSave,
                    onCancel: { dismiss() },
                    onConfirm: { save() }
                )
                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        // 미리보기 표지
                        HStack {
                            Spacer()
                            coverPreview
                            Spacer()
                        }
                        .padding(.top, 6)

                        PaperField(label: L("제목", "Title")) {
                            TextField(L("예: 2026 다이어리", "e.g. 2026 Diary"), text: $title)
                                .textFieldStyle(.plain)
                                .focused($focused)
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            Text(L("표지 색", "Cover color"))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Paper.ink3)
                            LazyVGrid(columns: swatchCols, spacing: 16) {
                                ForEach(Palette.coverColors, id: \.self) { hex in
                                    Circle()
                                        .fill(LinearGradient(colors: [Color(hex: hex), Color(hex: hex).opacity(0.72)],
                                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 44, height: 44)
                                        .overlay(
                                            Circle().stroke(Paper.ink, lineWidth: color == hex ? 2.5 : 0)
                                        )
                                        .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                                        .onTapGesture { color = hex }
                                }
                            }
                        }
                    }
                    .padding(22)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear(perform: load)
    }

    private var coverPreview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(LinearGradient(colors: [Color(hex: color), Color(hex: color).opacity(0.72)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .shadow(color: .black.opacity(0.25), radius: 8, y: 5)
            RoundedRectangle(cornerRadius: 6)
                .inset(by: 8)
                .stroke(Color.white.opacity(0.3), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
            Text(title.isEmpty ? L("제목", "Title") : title)
                .font(.system(size: 15, weight: .bold, design: .serif))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .padding(10)
        }
        .frame(width: 130, height: 170)
    }

    private func load() {
        if let diary {
            title = diary.title
            color = diary.coverColorHex
        } else {
            focused = true
        }
    }

    private func save() {
        if let diary {
            diary.title = title.trimmingCharacters(in: .whitespaces)
            diary.coverColorHex = color
        } else {
            let d = Diary(title: title.trimmingCharacters(in: .whitespaces),
                          coverColorHex: color, order: diaries.count)
            ctx.insert(d)
            Seed.defaultCategories(for: d, in: ctx)
        }
        dismiss()
    }
}
