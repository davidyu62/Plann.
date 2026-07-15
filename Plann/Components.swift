import SwiftUI

// 체크박스
struct CheckBox: View {
    var isDone: Bool
    var color: Color = Paper.secWeek
    var size: CGFloat = 18

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(isDone ? color : Color.clear)
            RoundedRectangle(cornerRadius: 4)
                .stroke(isDone ? color : Paper.ink2, lineWidth: 1.6)
            if isDone {
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.5, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
    }
}

// 목표 한 줄 — 체크 토글 + 길게 눌러 수정·삭제. (연·월·주 목표 공용)
struct GoalRow: View {
    let title: String
    let isDone: Bool
    var color: Color = Paper.secWeek
    var checkSize: CGFloat = 16
    var font: Font = .subheadline
    let onToggle: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onToggle) {
                CheckBox(isDone: isDone, color: color, size: checkSize)
            }
            .buttonStyle(.plain)
            // 텍스트(행)를 누르면 체크가 토글된다. 수정·삭제는 오른쪽 ⋯ 메뉴(및 길게 누르기)로.
            Button(action: onToggle) {
                HStack(spacing: 0) {
                    Text(title)
                        .font(font)
                        .strikethrough(isDone, color: Paper.ink3)
                        .foregroundStyle(isDone ? Paper.ink3 : Paper.ink)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Menu {
                Button { onEdit() } label: { Label(L("수정", "Edit"), systemImage: "pencil") }
                Button(role: .destructive) { onDelete() } label: {
                    Label(L("삭제", "Delete"), systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.caption2)
                    .foregroundStyle(Paper.ink3)
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 2)
        .contextMenu {
            Button { onEdit() } label: { Label(L("수정", "Edit"), systemImage: "pencil") }
            Button(role: .destructive) { onDelete() } label: {
                Label(L("삭제", "Delete"), systemImage: "trash")
            }
        }
    }
}

// 스프링 제본 바
struct SpiralBar: View {
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<12, id: \.self) { i in
                Capsule()
                    .fill(LinearGradient(colors: [Color(hex: "E3E1DC"), Color(hex: "9A968E")],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 9, height: 15)
                if i < 11 { Spacer(minLength: 0) }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
    }
}

// 종이 배경
struct PaperBackground: View {
    var body: some View {
        Paper.bg.ignoresSafeArea()
    }
}

// 섹션 소제목 (밑줄)
struct PaperSectionTitle: View {
    var text: String
    var swatch: Color?

    var body: some View {
        HStack(spacing: 6) {
            if let swatch {
                RoundedRectangle(cornerRadius: 2).fill(swatch).frame(width: 8, height: 8)
            }
            Text(text)
                .font(.system(.subheadline, design: .serif).weight(.bold))
                .foregroundStyle(Paper.ink)
            Spacer()
        }
        .padding(.bottom, 3)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Paper.lineStrong).frame(height: 1)
        }
    }
}
