import SwiftUI
import SwiftData

struct AddContext: Identifiable {
    let id = UUID()
    let date: Date
}

struct DiaryContainerView: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Bindable var diary: Diary

    @AppStorage("resumeLastPage") private var resumeLastPage = true

    // 책장에서 다이어리를 누르면 표지를 거치지 않고 바로 속지로 진입한다.
    @State private var opened = true
    @State private var selectedPageID: PersistentIdentifier?
    @State private var addCtx: AddContext?
    @State private var showTemplates = false
    @State private var showCategories = false
    @State private var showEdit = false
    @State private var showPagePicker = false
    @State private var showOverview = false
    @State private var showJump = false
    @State private var confirmCreateToday = false

    // 다이어리 = 순서 있는 페이지(속지) 목록(바인더).
    private var pages: [NotePage] {
        (diary.notes ?? []).sorted { $0.order < $1.order }
    }

    var body: some View {
        ZStack {
            PaperBackground()
            if opened {
                VStack(spacing: 0) {
                    topBar
                    pageArea
                    pageBar
                }
                .transition(.opacity)
            } else {
                CoverView(diary: diary) {
                    withAnimation(.easeInOut(duration: 0.35)) { opened = true }
                }
                .overlay(alignment: .topLeading) {
                    backButton.padding(.horizontal, 16).padding(.top, 8)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .sheet(item: $addCtx) { c in AddTaskSheet(diary: diary, date: c.date) }
        .sheet(isPresented: $showTemplates) { TemplateListView(diary: diary) }
        .sheet(isPresented: $showCategories) { CategoryListView(diary: diary) }
        .sheet(isPresented: $showEdit) { DiaryEditSheet(diary: diary) }
        .sheet(isPresented: $showPagePicker) {
            PagePickerSheet(diary: diary) { selectedPageID = $0 }
        }
        .sheet(isPresented: $showOverview) {
            PageOverviewSheet(diary: diary, selectedPageID: $selectedPageID)
        }
        .sheet(isPresented: $showJump) {
            PageJumpSheet(diary: diary, selectedPageID: $selectedPageID)
        }
        .alert(L("오늘 페이지가 없어요", "No page for today"), isPresented: $confirmCreateToday) {
            Button(L("데일리 추가", "Add daily")) { createTodayDaily() }
            Button(L("취소", "Cancel"), role: .cancel) { }
        } message: {
            Text(L("오늘 데일리 페이지를 추가할까요? (무료)", "Add a daily page for today? (free)"))
        }
        .onAppear {
            Rollover.run(for: diary)
            restoreSelection()
        }
        .onChange(of: pages.count) { _, _ in ensureSelection() }
        .onChange(of: selectedPageID) { _, id in
            // 마지막으로 본 페이지 기록 (이어보기용)
            if let id, let p = pages.first(where: { $0.persistentModelID == id }) {
                diary.lastOpenedPageOrder = p.order
            }
        }
    }

    // 종이 톤 커스텀 헤더 (시스템 내비바 대체)
    private var topBar: some View {
        ZStack {
            Text(diary.title)
                .font(.system(.headline, design: .serif).weight(.bold))
                .foregroundStyle(Paper.ink)
            HStack {
                backButton
                Spacer()
                Menu {
                    Button { showOverview = true } label: {
                        Label(L("페이지 목록·순서", "Pages & order"), systemImage: "list.bullet")
                    }
                    Button { showPagePicker = true } label: {
                        Label(L("페이지 추가", "Add page"), systemImage: "plus")
                    }
                    Divider()
                    Button { showEdit = true } label: {
                        Label(L("이름·표지 색 변경", "Rename & cover"), systemImage: "pencil")
                    }
                    Button { showTemplates = true } label: {
                        Label(L("할 일 템플릿", "Templates"), systemImage: "doc.on.doc")
                    }
                    Button { showCategories = true } label: {
                        Label(L("카테고리 관리", "Categories"), systemImage: "tag")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Paper.ink2)
                        .frame(width: 40, height: 34)
                        .contentShape(Rectangle())
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { Rectangle().fill(Paper.line).frame(height: 1) }
    }

    private var backButton: some View {
        Button { dismiss() } label: {
            HStack(spacing: 2) {
                Image(systemName: "chevron.left").font(.system(size: 15, weight: .bold))
                Text(L("책장", "Shelf")).font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(Paper.ink2)
            .padding(.vertical, 4).padding(.trailing, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // 페이지 본문 영역 (바인더 스와이프 또는 빈 안내)
    @ViewBuilder
    private var pageArea: some View {
        if pages.isEmpty {
            VStack(spacing: 8) {
                Spacer()
                Text(L("빈 다이어리예요.", "Empty diary."))
                    .font(.system(.subheadline, design: .serif)).foregroundStyle(Paper.ink3)
                Text(L("아래 ＋ 로 첫 페이지를 추가하세요.", "Add your first page with ＋ below."))
                    .font(.caption).foregroundStyle(Paper.ink3)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            // selection을 Optional ID 대신 항상 유효 범위인 파생 Int 인덱스로 구동한다.
            // (Optional ID 태그는 재렌더 중 매칭이 어긋나면 첫 탭=연 속지로 튕기는 버그가 있음)
            TabView(selection: pageIndexBinding) {
                ForEach(Array(pages.enumerated()), id: \.element.persistentModelID) { i, page in
                    pageBody(page)
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
    }

    // 현재 선택 페이지의 인덱스(항상 유효). set에서만 selectedPageID를 갱신.
    private var pageIndexBinding: Binding<Int> {
        Binding(
            get: { max(0, pages.firstIndex { $0.persistentModelID == selectedPageID } ?? 0) },
            set: { i in if pages.indices.contains(i) { selectedPageID = pages[i].persistentModelID } }
        )
    }

    // 하단 페이지 바 — 컴팩트: ‹ [현재 페이지 (i/N)] › ＋. 가운데 알약을 누르면 그룹 점프 시트.
    // (평면 스트립은 페이지가 많아지면 못 쓰므로 폐기)
    @ViewBuilder
    private var pageBar: some View {
        HStack(spacing: 10) {
            if pages.isEmpty {
                Button { showPagePicker = true } label: {
                    Label(L("페이지 추가", "Add page"), systemImage: "plus")
                        .font(.subheadline.weight(.bold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background(Capsule().fill(Paper.secMonth))
                }
                .buttonStyle(.plain)
            } else {
                todayButton
                stepButton(-1)
                currentPill
                stepButton(1)
                addButton
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(Paper.bg2)
        .overlay(alignment: .top) { Rectangle().fill(Paper.line).frame(height: 1) }
    }

    private var currentPill: some View {
        let idx = currentIndex
        let p = pages[idx]
        let kind = PageKind(rawValue: p.kind) ?? .checklist
        return Button { showJump = true } label: {
            HStack(spacing: 7) {
                Image(systemName: kind.icon).font(.system(size: 12, weight: .bold)).foregroundStyle(kind.color)
                Text(pageLabel(p)).font(.subheadline.weight(.semibold)).foregroundStyle(Paper.ink).lineLimit(1)
                Text("\(idx + 1)/\(pages.count)").font(.caption2).foregroundStyle(Paper.ink3)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(Paper.ink3)
            }
            .padding(.horizontal, 14).padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .background(Capsule().fill(Paper.bg))
            .overlay(Capsule().stroke(Paper.lineStrong, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func stepButton(_ d: Int) -> some View {
        let disabled = pages.isEmpty || (d < 0 && currentIndex == 0) || (d > 0 && currentIndex >= pages.count - 1)
        return Button { goStep(d) } label: {
            Image(systemName: d < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(disabled ? Paper.ink3.opacity(0.4) : Paper.ink2)
                .frame(width: 30, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    private var addButton: some View {
        Button { showPagePicker = true } label: {
            Image(systemName: "plus")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Paper.ink2)
                .frame(width: 38, height: 34)
                .background(Capsule().stroke(Paper.lineStrong, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // "오늘로 가기" — 오늘이 포함된 페이지(데일리>위클리>먼슬리>연간)로 점프. 없으면 데일리 생성 알럿.
    private var todayButton: some View {
        // 현재 페이지가 이미 오늘 페이지면 흐리게(비활성화는 아님).
        let onToday: Bool = {
            guard let cur = pages.first(where: { $0.persistentModelID == selectedPageID }),
                  let today = todayPage(Date()) else { return false }
            return cur.persistentModelID == today.persistentModelID
        }()
        return Button { goToday() } label: {
            Image(systemName: PageKind.daily.icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Paper.secDay)
                .frame(width: 38, height: 34)
                .background(Capsule().stroke(Paper.lineStrong, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .opacity(onToday ? 0.4 : 1)
        .accessibilityLabel(L("오늘로 가기", "Go to today"))
    }

    private var currentIndex: Int {
        pages.firstIndex { $0.persistentModelID == selectedPageID } ?? 0
    }

    private func goStep(_ d: Int) {
        guard !pages.isEmpty else { return }
        let i = min(max(currentIndex + d, 0), pages.count - 1)
        withAnimation(.easeInOut(duration: 0.2)) { selectedPageID = pages[i].persistentModelID }
    }

    // 오늘이 포함된 페이지를 데일리>위클리>먼슬리>연간 우선순위로 찾는다(없으면 nil).
    // pages는 order 정렬이므로 first가 가장 앞선 후보다.
    private func todayPage(_ today: Date) -> NotePage? {
        for kind in [PageKind.daily, .weekly, .monthly, .yearly] {
            if let p = pages.first(where: {
                $0.kind == kind.rawValue && kind.sortDate(for: $0.anchorDate) == kind.sortDate(for: today)
            }) {
                return p
            }
        }
        return nil
    }

    // "오늘" 버튼 탭 — 오늘 페이지가 있으면 이동, 없으면 생성 확인 알럿.
    private func goToday() {
        let now = Date()
        if let page = todayPage(now) {
            withAnimation(.easeInOut(duration: 0.2)) { selectedPageID = page.persistentModelID }
        } else {
            confirmCreateToday = true
        }
    }

    // 오늘 데일리 페이지를 만들고 이동. 리워드 게이트를 거치지 않는 무료 예외
    // (하루 최대 1장, addedTodayCount에 자연 합산돼 그날 무료 슬롯을 소모한다 — DESIGN §14.2).
    private func createTodayDaily() {
        let now = Date()
        // 알럿이 떠 있는 사이 다른 경로로 오늘 페이지가 생겼을 수 있으니 재탐색 가드.
        if let page = todayPage(now) {
            withAnimation(.easeInOut(duration: 0.2)) { selectedPageID = page.persistentModelID }
            return
        }
        let page = diary.insertPage(kind: .daily, anchor: now, in: ctx)
        withAnimation(.easeInOut(duration: 0.2)) { selectedPageID = page.persistentModelID }
    }

    private func pageLabel(_ p: NotePage) -> String {
        let kind = PageKind(rawValue: p.kind) ?? .checklist
        if kind.isTimePage { return kind.periodLabel(for: p.anchorDate) }
        return p.title.isEmpty ? kind.title : p.title
    }

    @ViewBuilder
    private func pageBody(_ page: NotePage) -> some View {
        let kind = PageKind(rawValue: page.kind) ?? .checklist
        let anchor = Binding(get: { page.anchorDate }, set: { page.anchorDate = $0 })
        switch kind {
        case .yearly:
            VStack(spacing: 0) {
                SpiralBar()
                YearlyView(diary: diary, date: anchor,
                           onOpenMonth: { openExisting(.monthly, $0) })
            }
        case .monthly:
            VStack(spacing: 0) {
                SpiralBar()
                MonthlyView(diary: diary, date: anchor,
                            onAdd: { addCtx = AddContext(date: $0) },
                            onOpenDay: { openExisting(.daily, $0) })
            }
        case .weekly:
            VStack(spacing: 0) {
                SpiralBar()
                WeeklyView(diary: diary, date: anchor,
                           onAdd: { addCtx = AddContext(date: $0) })
            }
        case .daily:
            VStack(spacing: 0) {
                SpiralBar()
                DailyView(diary: diary, date: anchor,
                          onAdd: { addCtx = AddContext(date: $0) })
            }
        default:
            NotePageView(page: page)   // 노트 페이지: 자체 SpiralBar + 에디터
        }
    }

    // 다른 시간 페이지로 점프: 같은 기간의 페이지가 이미 있으면 그 페이지를 연다(없으면 무시).
    private func openExisting(_ kind: PageKind, _ date: Date) {
        if let match = pages.first(where: {
            PageKind(rawValue: $0.kind) == kind && samePeriod(kind, $0.anchorDate, date)
        }) {
            withAnimation { selectedPageID = match.persistentModelID }
        }
    }

    private func samePeriod(_ kind: PageKind, _ a: Date, _ b: Date) -> Bool {
        switch kind {
        case .daily:   return PlannCalendar.isSameDay(a, b)
        case .monthly: return PlannCalendar.year(of: a) == PlannCalendar.year(of: b)
                           && PlannCalendar.month(of: a) == PlannCalendar.month(of: b)
        case .weekly:  return PlannCalendar.startOfWeek(a) == PlannCalendar.startOfWeek(b)
        case .yearly:  return PlannCalendar.year(of: a) == PlannCalendar.year(of: b)
        default:       return false
        }
    }

    // 선택된 페이지가 사라졌거나 미설정이면 첫 페이지로.
    private func ensureSelection() {
        if let id = selectedPageID, pages.contains(where: { $0.persistentModelID == id }) { return }
        selectedPageID = pages.first?.persistentModelID
    }

    // 진입 시 선택 페이지 결정 — "이어보기" 설정이 켜져 있으면 마지막으로 본 페이지로.
    private func restoreSelection() {
        #if DEBUG
        // 스크린샷 하네스: 지정된 종류의 시간 페이지를 자동 선택.
        if ScreenshotHarness.isActive {
            let kind = ScreenshotHarness.targetKind
            if let p = pages.first(where: { $0.kind == kind.rawValue }) {
                selectedPageID = p.persistentModelID
                return
            }
        }
        #endif
        if let id = selectedPageID, pages.contains(where: { $0.persistentModelID == id }) { return }
        if resumeLastPage,
           let match = pages.first(where: { $0.order == diary.lastOpenedPageOrder }) {
            selectedPageID = match.persistentModelID
            return
        }
        selectedPageID = pages.first?.persistentModelID
    }
}

// 페이지 목록 — 점프 · 순서 변경 · 삭제 · 추가
struct PageOverviewSheet: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Bindable var diary: Diary
    @Binding var selectedPageID: PersistentIdentifier?
    @State private var showPicker = false

    private var pages: [NotePage] {
        (diary.notes ?? []).sorted { $0.order < $1.order }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(pages) { p in
                    let kind = PageKind(rawValue: p.kind) ?? .checklist
                    Button {
                        selectedPageID = p.persistentModelID
                        dismiss()
                    } label: { row(p, kind) }
                    .listRowBackground(Paper.bg)
                }
                .onMove(perform: move)
                .onDelete(perform: delete)
            }
            .scrollContentBackground(.hidden)
            .background(Paper.bg.ignoresSafeArea())
            .navigationTitle(L("페이지 목록", "Pages"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button(L("닫기", "Close")) { dismiss() } }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    EditButton()
                    Button { showPicker = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showPicker) {
                PagePickerSheet(diary: diary) { selectedPageID = $0; dismiss() }
            }
        }
    }

    private func row(_ p: NotePage, _ kind: PageKind) -> some View {
        HStack(spacing: 12) {
            Image(systemName: kind.icon).font(.system(size: 17))
                .foregroundStyle(kind.color).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title)
                    .font(.system(.body, design: .serif).weight(.semibold)).foregroundStyle(Paper.ink)
                if kind.isTimePage {
                    Text(kind.periodLabel(for: p.anchorDate)).font(.caption2).foregroundStyle(Paper.ink3)
                } else if !p.title.isEmpty {
                    Text(p.title).font(.caption2).foregroundStyle(Paper.ink3)
                }
            }
            Spacer()
            if p.persistentModelID == selectedPageID {
                Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(kind.color)
            }
        }
        .padding(.vertical, 2)
    }

    private func move(_ idx: IndexSet, _ to: Int) {
        var arr = pages
        arr.move(fromOffsets: idx, toOffset: to)
        for (i, p) in arr.enumerated() { p.order = i }
    }

    private func delete(_ idx: IndexSet) {
        var arr = pages
        for i in idx {
            if arr[i].persistentModelID == selectedPageID { selectedPageID = nil }
            ctx.delete(arr[i])
        }
        arr.remove(atOffsets: idx)
        for (i, p) in arr.enumerated() { p.order = i }   // 삭제 후 order 촘촘히 재부여
    }
}

// 페이지가 많아질 때의 이동 UI — 월별로 접히는(collapsible) 그룹 목록. 탭하면 그 페이지로 점프.
struct PageJumpSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var diary: Diary
    @Binding var selectedPageID: PersistentIdentifier?
    @State private var expanded: Set<String> = []
    @State private var showReorder = false

    private var pages: [NotePage] {
        (diary.notes ?? []).sorted { $0.order < $1.order }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(groups) { g in
                    DisclosureGroup(isExpanded: binding(for: g.id)) {
                        ForEach(g.pages) { p in
                            let kind = PageKind(rawValue: p.kind) ?? .checklist
                            Button {
                                selectedPageID = p.persistentModelID
                                dismiss()
                            } label: { row(p, kind) }
                            .listRowBackground(Paper.bg)
                        }
                    } label: {
                        HStack {
                            Text(g.title).font(.system(.subheadline, design: .serif).weight(.bold))
                                .foregroundStyle(Paper.ink)
                            Spacer()
                            Text("\(g.pages.count)").font(.caption).foregroundStyle(Paper.ink3)
                        }
                    }
                    .listRowBackground(Paper.bg)
                    .tint(Paper.ink2)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Paper.bg.ignoresSafeArea())
            .navigationTitle(L("페이지 이동", "Go to page"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button(L("닫기", "Close")) { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L("순서 변경", "Reorder")) { showReorder = true }
                }
            }
            .sheet(isPresented: $showReorder) {
                PageOverviewSheet(diary: diary, selectedPageID: $selectedPageID)
            }
        }
        .onAppear { expandCurrent() }
    }

    private func row(_ p: NotePage, _ kind: PageKind) -> some View {
        HStack(spacing: 12) {
            Image(systemName: kind.icon).font(.system(size: 15))
                .foregroundStyle(kind.color).frame(width: 24)
            Text(rowLabel(p, kind))
                .font(.system(.subheadline, design: .serif))
                .foregroundStyle(Paper.ink)
            Spacer()
            if p.persistentModelID == selectedPageID {
                Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(kind.color)
            }
        }
        .padding(.vertical, 1)
    }

    // 그룹 안에서는 종류+세부만 간결히 (그룹 헤더가 이미 연·월을 보여줌)
    private func rowLabel(_ p: NotePage, _ kind: PageKind) -> String {
        switch kind {
        case .yearly:  return L("연간", "Yearly")
        case .monthly: return L("먼슬리", "Monthly")
        case .weekly:  return "\(kind.periodLabel(for: p.anchorDate))"     // "2026 W28"
        case .daily:   return PlannCalendar.format(p.anchorDate, "M월 d일")
        default:       return p.title.isEmpty ? kind.title : p.title
        }
    }

    // 페이지를 연/월 그룹으로 묶는다(연간=그 해, 월·주·일=그 달, 노트=맨 끝 "노트").
    private var groups: [PageGroup] {
        var buckets: [String: (title: String, sort: Int, pages: [NotePage])] = [:]
        for p in pages {
            let kind = PageKind(rawValue: p.kind) ?? .checklist
            let id: String, title: String, sort: Int
            if !kind.isTimePage {
                id = "notes"; title = L("노트", "Notes"); sort = Int.max
            } else if kind == .yearly {
                let y = PlannCalendar.year(of: p.anchorDate)
                id = "y\(y)"; title = PlannCalendar.format(p.anchorDate, "yyyy년"); sort = y * 100
            } else {
                let y = PlannCalendar.year(of: p.anchorDate)
                let m = PlannCalendar.month(of: p.anchorDate)
                id = "\(y)-\(m)"; title = PlannCalendar.format(p.anchorDate, "yyyy년 M월"); sort = y * 100 + m
            }
            buckets[id, default: (title, sort, [])].pages.append(p)
        }
        return buckets
            .map { PageGroup(id: $0.key, title: $0.value.title, sortKey: $0.value.sort,
                            pages: $0.value.pages.sorted { $0.order < $1.order }) }
            .sorted { $0.sortKey < $1.sortKey }
    }

    private func binding(for id: String) -> Binding<Bool> {
        Binding(
            get: { expanded.contains(id) },
            set: { if $0 { expanded.insert(id) } else { expanded.remove(id) } }
        )
    }

    // 현재 선택된 페이지가 속한 그룹만 펼쳐 둔다.
    private func expandCurrent() {
        guard let sel = selectedPageID,
              let cur = pages.first(where: { $0.persistentModelID == sel }),
              let g = groups.first(where: { $0.pages.contains { $0.persistentModelID == cur.persistentModelID } })
        else {
            if let first = groups.first { expanded = [first.id] }
            return
        }
        expanded = [g.id]
    }
}

struct PageGroup: Identifiable {
    let id: String
    let title: String
    let sortKey: Int
    let pages: [NotePage]
}

// 겉표지
struct CoverView: View {
    let diary: Diary
    var onOpen: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            Button(action: onOpen) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(LinearGradient(colors: [Color(hex: diary.coverColorHex),
                                                      Color(hex: diary.coverColorHex).opacity(0.75)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .shadow(color: .black.opacity(0.3), radius: 14, x: 0, y: 10)
                    RoundedRectangle(cornerRadius: 7)
                        .inset(by: 14)
                        .stroke(Color.white.opacity(0.32), style: StrokeStyle(lineWidth: 1.4, dash: [5, 3]))
                    Text(diary.title)
                        .font(.system(size: 22, weight: .semibold, design: .serif))
                        .tracking(2)
                        .foregroundStyle(.white.opacity(0.95))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                .frame(maxWidth: 250, maxHeight: 350)
                .contentShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24)
            Text(L("표지를 눌러 펼치기", "Tap the cover to open"))
                .font(.caption).foregroundStyle(Paper.ink3)
                .padding(.top, 18)
            Spacer()
        }
    }
}
