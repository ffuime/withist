import SwiftData
import SwiftUI

enum SortKey: String, CaseIterable, Identifiable {
    case newest, oldest, title, genre, date, achieved

    var id: String { rawValue }
    var title: String {
        switch self {
        case .newest: "追加が新しい順"
        case .oldest: "追加が古い順"
        case .title: "名前順"
        case .genre: "ジャンル順"
        case .date: "日付順"
        case .achieved: "達成が新しい順"
        }
    }

    static func options(_ kind: Kind) -> [SortKey] {
        [.newest, .oldest, .title, .genre, kind == .wish ? .achieved : .date]
    }
}

enum PlaceFilter: String, CaseIterable, Identifiable {
    case all, with, without

    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: "すべて"
        case .with: "場所あり"
        case .without: "場所なし"
        }
    }
}

enum GenreFilter: Hashable { case all, other, genre(UUID) }

struct ListScreen: View {
    let kind: Kind

    @Environment(\.modelContext) private var context
    @Query private var items: [Item]
    @Query private var genres: [Genre]
    @AppStorage private var sort: SortKey

    @State private var path: [UUID] = []
    @State private var showsAchieved = false
    @State private var genreFilter = GenreFilter.all
    @State private var placeFilter = PlaceFilter.all
    @State private var memoOnly = false

    @State private var isAdding = false
    @State private var isShowingSettings = false
    @State private var editing: Item?
    @State private var achieving: Item?
    @State private var deleting: Item?

    init(kind: Kind) {
        self.kind = kind
        let raw = kind.rawValue
        _items = Query(filter: #Predicate<Item> { $0.kindRaw == raw }, sort: \.createdAt, order: .reverse)
        _genres = Query(filter: #Predicate<Genre> { $0.kindRaw == raw }, sort: \.order)
        _sort = AppStorage(wrappedValue: .newest, "sort.\(raw)")
    }

    var body: some View {
        NavigationStack(path: $path) {
            list
                .navigationTitle(kind.title)
                .toolbarTitleDisplayMode(.inlineLarge)
                .toolbar { toolbar }
                .navigationDestination(for: UUID.self) { id in
                    if let item = items.first(where: { $0.id == id }) { DetailScreen(item: item) }
                }
        }
        .sheet(isPresented: $isAdding) { EditorSheet(kind: kind, item: nil, genre: selectedGenre) }
        .sheet(item: $editing) { EditorSheet(kind: kind, item: $0, genre: nil) }
        .sheet(item: $achieving) { AchieveSheet(item: $0) }
        .sheet(isPresented: $isShowingSettings) { SettingsScreen() }
        .deleteAlert($deleting) { item in
            withAnimation {
                context.delete(item)
                try? context.save()
            }
        }
    }

    // MARK: 一覧

    private var list: some View {
        let shown = visibleItems
        return List(shown) { item in
            NavigationLink(value: item.id) { ItemRow(item: item) }
                .navigationLinkIndicatorVisibility(.hidden)
                .listRowSeparator(item.id == shown.first?.id ? .hidden : .automatic, edges: .top)
                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    if kind == .wish { achieveButton(item) }
                    Button { editing = item } label: { Label("編集", image: "q-edit") }
                        .tint(.orange)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    // role を付けると、確認の前に行が消えて見えてしまう
                    Button { deleting = item } label: { Label("削除", image: "q-trash") }
                        .tint(.red)
                }
        }
        .listStyle(.plain)
        .contentMargins(.bottom, 88, for: .scrollContent)
        .overlay { if shown.isEmpty { emptyView } }
        .animation(.default, value: shown.map(\.id))
        .safeAreaBar(edge: .top, spacing: 0) { header }
        .overlay(alignment: .bottomTrailing) { addButton }
    }

    @ViewBuilder private func achieveButton(_ item: Item) -> some View {
        if item.isAchieved {
            Button { withAnimation { item.unachieve() } } label: { Label("未達成に戻す", image: "q-undo") }
                .tint(.gray)
        } else {
            Button { achieving = item } label: { Label("達成", image: "q-check") }
                .tint(Color.brandFill)
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal) {
                GlassEffectContainer(spacing: 4) {
                    HStack(spacing: 8) {
                        Chip(title: "すべて", isOn: activeGenre == .all) { select(.all) }
                        ForEach(genres) { genre in
                            Chip(title: genre.name, icon: genre.icon, isOn: activeGenre == .genre(genre.id)) { select(.genre(genre.id)) }
                        }
                        Chip(title: "その他", icon: "shapes", isOn: activeGenre == .other) { select(.other) }
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()

            if kind == .wish {
                Picker("達成の状態", selection: $showsAchieved.animation()) {
                    Text("未達成").tag(false)
                    Text("達成済み").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
            }
        }
        .padding(.vertical, 8)
    }

    private var addButton: some View {
        Button { isAdding = true } label: {
            QIcon(name: "plus", size: 26).frame(width: 44, height: 44)
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.circle)
        .tint(Color.brandFill)
        .accessibilityLabel("追加")
        .padding(.trailing, 18)
        .padding(.bottom, 14)
    }

    private var emptyView: some View {
        ContentUnavailableView {
            VStack(spacing: 14) {
                QIcon(name: kind.icon, size: 52).foregroundStyle(Color.brand)
                Text(emptyTitle)
            }
        } description: {
            Text(emptyMessage)
        } actions: {
            if isFiltered {
                Button("絞り込みを解除", action: clearFilters).buttonStyle(.glass)
            }
        }
    }

    private var emptyTitle: String {
        if isFiltered { return "当てはまるものがありません" }
        if showsAchieved { return "達成したものはまだありません" }
        return kind == .wish ? "やりたいことを入れよう" : "大切なことを残そう"
    }

    private var emptyMessage: String {
        if isFiltered { return "ジャンルや絞り込みを変えてみてください。" }
        if showsAchieved { return "達成すると、写真と一緒にここに並びます。" }
        return "右下の＋から追加できます。"
    }

    // MARK: ツールバー

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Menu {
                Picker("場所", selection: $placeFilter) {
                    ForEach(PlaceFilter.allCases) { Text($0.title).tag($0) }
                }
                Toggle("メモあり", isOn: $memoOnly)
                if isFiltered {
                    Button("絞り込みを解除", action: clearFilters)
                }
            } label: {
                Label("絞り込み", image: hasMenuFilter ? "q-filter-fill" : "q-filter")
            }
            Menu {
                Picker("並び替え", selection: $sort) {
                    ForEach(SortKey.options(kind)) { Text($0.title).tag($0) }
                }
            } label: {
                Label("並び替え", image: "q-sort")
            }
            Button { isShowingSettings = true } label: { Label("設定", image: "q-settings") }
        }
    }

    // MARK: 絞り込みと並び替え

    private var hasMenuFilter: Bool { placeFilter != .all || memoOnly }
    private var isFiltered: Bool { hasMenuFilter || activeGenre != .all }

    /// 選んでいたジャンルが設定で消されたら「すべて」に戻す
    private var activeGenre: GenreFilter {
        if case .genre(let id) = genreFilter, !genres.contains(where: { $0.id == id }) { return .all }
        return genreFilter
    }

    private var selectedGenre: Genre? {
        guard case .genre(let id) = activeGenre else { return nil }
        return genres.first { $0.id == id }
    }

    private func select(_ filter: GenreFilter) {
        withAnimation { genreFilter = activeGenre == filter ? .all : filter }
    }

    private func clearFilters() {
        withAnimation {
            genreFilter = .all
            placeFilter = .all
            memoOnly = false
        }
    }

    private var visibleItems: [Item] {
        let list = items.filter { item in
            if kind == .wish, item.isAchieved != showsAchieved { return false }
            switch activeGenre {
            case .all: break
            case .other: if item.genre != nil { return false }
            case .genre(let id): if item.genre?.id != id { return false }
            }
            switch placeFilter {
            case .all: break
            case .with: if item.placeID == nil { return false }
            case .without: if item.placeID != nil { return false }
            }
            return !memoOnly || !item.memo.isEmpty
        }
        // items は追加が新しい順。同じ値どうしはその並びを保つ
        switch sort {
        case .newest: return list
        case .oldest: return list.reversed()
        case .title: return list.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        case .genre: return list.sorted { ($0.genre?.order ?? .max) < ($1.genre?.order ?? .max) }
        case .date: return list.sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) }
        case .achieved: return list.sorted { ($0.achievedAt ?? $0.createdAt) > ($1.achievedAt ?? $1.createdAt) }
        }
    }
}

struct ItemRow: View {
    let item: Item

    var body: some View {
        HStack(spacing: 12) {
            ItemImage(item: item, style: .thumbnail).frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.body.weight(.semibold))
                    .strikethrough(item.isAchieved)
                if !detail.isEmpty {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .strikethrough(item.isAchieved)
                }
            }
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                QIcon(name: item.genreIcon, size: 20)
                    .foregroundStyle(item.genreTint.color)
                    .accessibilityElement()
                    .accessibilityLabel(item.genreName)
                Avatar(size: 24)
            }
        }
        .opacity(item.isAchieved ? 0.5 : 1)
        .contentShape(.rect)
    }

    /// 改行は空白にして、1行に入るだけ見せる
    private var detail: String {
        let memo = item.memo.split(whereSeparator: \.isNewline).joined(separator: " ")
        return [item.date?.japanese, memo.isEmpty ? nil : memo].compactMap { $0 }.joined(separator: "・")
    }
}

extension View {
    func deleteAlert(_ item: Binding<Item?>, delete: @escaping (Item) -> Void) -> some View {
        alert("削除しますか？", isPresented: Binding { item.wrappedValue != nil } set: { if !$0 { item.wrappedValue = nil } },
              presenting: item.wrappedValue) { target in
            Button("削除", role: .destructive) { delete(target) }
            Button("キャンセル", role: .cancel) {}
        } message: { target in
            Text("「\(target.title)」を削除します。元に戻せません。")
        }
    }
}
