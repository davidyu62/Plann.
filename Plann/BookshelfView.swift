import SwiftUI
import SwiftData

struct BookshelfView: View {
    @Environment(\.modelContext) private var ctx
    @Query(sort: \Diary.order) private var diaries: [Diary]
    @State private var showAdd = false
    @State private var openDiary: Diary?
    @State private var renameTarget: Diary?
    @State private var showSettings = false

    private let cols = [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)]

    var body: some View {
        NavigationStack {
            ScrollView {
                if diaries.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(columns: cols, spacing: 18) {
                        ForEach(diaries) { d in
                            Button { openDiary = d } label: { BookSpine(diary: d) }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button("이름·색 변경") { renameTarget = d }
                                    Button("삭제", role: .destructive) { delete(d) }
                                }
                        }
                        Button { showAdd = true } label: { AddBookTile() }
                            .buttonStyle(.plain)
                    }
                    .padding(18)
                }
            }
            .background(Paper.bg2.ignoresSafeArea())
            .navigationTitle(L("내 책장", "My Shelf"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: { Image(systemName: "plus") }
                }
            }
            .navigationDestination(item: $openDiary) { d in
                DiaryContainerView(diary: d)
            }
            .sheet(isPresented: $showAdd) {
                DiaryEditSheet(diary: nil)
            }
            .sheet(item: $renameTarget) { d in
                DiaryEditSheet(diary: d)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            #if DEBUG
            // 스크린샷 하네스: 첫 다이어리를 자동으로 연다.
            .onAppear {
                if ScreenshotHarness.isActive, openDiary == nil, let first = diaries.first {
                    openDiary = first
                }
            }
            #endif
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "book.closed")
                .font(.system(size: 46))
                .foregroundStyle(Paper.ink3)
            Text("아직 다이어리가 없어요")
                .font(.system(.headline, design: .serif))
                .foregroundStyle(Paper.ink)
            Text("＋ 를 눌러 첫 다이어리를 만들어 보세요")
                .font(.subheadline)
                .foregroundStyle(Paper.ink2)
        }
        .padding(.top, 120)
        .frame(maxWidth: .infinity)
    }

    private func delete(_ d: Diary) {
        let ids = (d.events ?? []).map(\.id)
        ctx.delete(d)
        NotificationScheduler.cancel(eventIDs: ids)
    }
}

// 책장 위의 한 권 (표지)
struct BookSpine: View {
    let diary: Diary

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(LinearGradient(colors: [Color(hex: diary.coverColorHex),
                                              Color(hex: diary.coverColorHex).opacity(0.72)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .shadow(color: .black.opacity(0.24), radius: 6, x: 0, y: 4)
            RoundedRectangle(cornerRadius: 5)
                .inset(by: 8)
                .stroke(Color.white.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            HStack(spacing: 0) {
                Rectangle()
                    .fill(LinearGradient(colors: [.black.opacity(0.35), .clear],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: 10)
                Spacer()
            }
            Text(diary.title)
                .font(.system(size: 15, weight: .bold, design: .serif))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .padding(.horizontal, 12)
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct AddBookTile: View {
    var body: some View {
        VStack(spacing: 6) {
            Text("＋").font(.system(size: 28, weight: .regular))
            Text("새 다이어리").font(.system(size: 12, weight: .bold))
        }
        .foregroundStyle(Paper.ink3)
        .frame(maxWidth: .infinity)
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Paper.lineStrong, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
        )
    }
}
