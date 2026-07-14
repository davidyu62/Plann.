import SwiftUI
import SwiftData

// 종이 톤 시트 상단 바 (취소 / 제목 / 확인)
struct SheetHeader: View {
    let title: String
    var confirmTitle: String? = nil
    var confirmDisabled: Bool = false
    var onCancel: () -> Void
    var onConfirm: (() -> Void)? = nil

    var body: some View {
        ZStack {
            Text(title)
                .font(.system(.headline, design: .serif).weight(.bold))
                .foregroundStyle(Paper.ink)
            HStack {
                Button(action: onCancel) {
                    Text(L("취소", "Cancel")).foregroundStyle(Paper.ink2)
                }
                Spacer()
                if let confirmTitle, let onConfirm {
                    Button(action: onConfirm) {
                        Text(confirmTitle)
                            .fontWeight(.bold)
                            .foregroundStyle(confirmDisabled ? Paper.ink3 : Paper.secMonth)
                    }
                    .disabled(confirmDisabled)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Paper.line).frame(height: 1)
        }
    }
}

// 밑줄형 입력 필드 (종이에 쓰는 느낌)
struct PaperField<Content: View>: View {
    let label: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.caption.weight(.bold))
                .foregroundStyle(Paper.ink3)
            content
                .font(.system(size: 16, design: .serif))
                .foregroundStyle(Paper.ink)
            Rectangle().fill(Paper.lineStrong).frame(height: 1)
        }
    }
}

// 카테고리 선택 칩
struct CategoryChips: View {
    let categories: [Category]
    @Binding var selectedID: PersistentIdentifier?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(nil, name: L("없음", "None"), color: Paper.ink3)
                ForEach(categories) { c in
                    chip(c.persistentModelID, name: c.name, color: Color(hex: c.colorHex))
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func chip(_ id: PersistentIdentifier?, name: String, color: Color) -> some View {
        let isOn = selectedID == id
        return Button {
            selectedID = id
        } label: {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 9, height: 9)
                Text(name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isOn ? .white : Paper.ink2)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(
                Capsule().fill(isOn ? color : Paper.bg2)
            )
            .overlay(
                Capsule().stroke(Paper.lineStrong, lineWidth: isOn ? 0 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// 종이 카드 배경 (버튼/행 감싸기)
struct PaperCard<Content: View>: View {
    var selected: Bool = false
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 12).fill(Paper.bg2))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(selected ? Paper.secMonth : Paper.lineStrong.opacity(0.6),
                            lineWidth: selected ? 2 : 1)
            )
    }
}
