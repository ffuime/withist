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
        case .genre: "カテゴリ順"
        case .date: "日付順"
        case .achieved: "達成が新しい順"
        }
    }

    static func storageKey(_ kind: Kind) -> String { "sort.\(kind.rawValue)" }

    static func options(_ kind: Kind) -> [SortKey] {
        [.newest, .oldest, .title, .genre, .date] + (kind == .wish ? [.achieved] : [])
    }

    /// 渡す並びは追加が新しい順。同じ値どうしはその並びを保つ
    func sorted(_ list: [Item]) -> [Item] {
        switch self {
        case .newest: list
        case .oldest: list.reversed()
        case .title: list.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        case .genre: list.sorted { ($0.genre?.order ?? .max) < ($1.genre?.order ?? .max) }
        case .date: list.sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) }
        case .achieved: list.sorted { ($0.achievedAt ?? $0.createdAt) > ($1.achievedAt ?? $1.createdAt) }
        }
    }
}

/// 並び替えのメニュー。タブごとに覚える
struct SortMenu: View {
    @AppStorage private var sort: SortKey
    private let kind: Kind

    init(kind: Kind) {
        self.kind = kind
        _sort = AppStorage(wrappedValue: .newest, SortKey.storageKey(kind))
    }

    var body: some View {
        Menu {
            Picker("並び替え", selection: $sort) {
                ForEach(SortKey.options(kind)) { Text($0.title).tag($0) }
            }
        } label: {
            Label("並び替え", image: "q-sort")
        }
    }
}

struct ListScreen: View {
    let kind: Kind

    @Query private var items: [Item]
    @Query private var genres: [Genre]
    @AppStorage private var sort: SortKey

    @State private var showsAchieved = false
    @State private var categories = CategorySelection()
    @State private var isAdding = false
    @State private var isShowingCategories = false

    init(kind: Kind) {
        self.kind = kind
        let raw = kind.rawValue
        _items = Query(filter: #Predicate<Item> { $0.kindRaw == raw }, sort: \.createdAt, order: .reverse)
        _genres = Query(filter: #Predicate<Genre> { $0.kindRaw == raw }, sort: \.order)
        _sort = AppStorage(wrappedValue: .newest, SortKey.storageKey(kind))
    }

    var body: some View {
        list
            .sheet(isPresented: $isAdding) { EditorSheet(kind: kind, item: nil, genre: selectedGenre) }
            .sheet(isPresented: $isShowingCategories) { GenresSheet(kind: kind) }
    }

    // MARK: 一覧

    private var list: some View {
        let shown = visibleItems
        return ItemList(items: shown, genres: genres)
            .contentMargins(.bottom, 104, for: .scrollContent)
            .overlay { if shown.isEmpty { emptyView } }
            .gesture(BlankSwipe { direction in
                guard kind == .wish else { return }
                withAnimation { showsAchieved = direction < 0 }
            })
            .safeAreaBar(edge: .top, spacing: 0) { header }
            .overlay(alignment: .bottomTrailing) { addButton }
            .sensoryFeedback(.selection, trigger: showsAchieved)
    }

    private var header: some View {
        VStack(spacing: 10) {
            CategoryChips(genres: genres, selection: $categories) { isShowingCategories = true }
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
            QIcon(name: "plus", size: 34)
                .foregroundStyle(.white)
                .frame(width: 72, height: 72)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(Color.brandFill).interactive(), in: .circle)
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
        } actions: {
            if !categories.isAll {
                TextButton("すべて表示") { withAnimation { categories.clear() } }
            }
        }
    }

    private var emptyTitle: String {
        if !categories.isAll { return "当てはまるものがありません" }
        if showsAchieved { return "達成したものはまだありません" }
        return kind == .wish ? "やりたいことを入れよう" : "大切なことを残そう"
    }

    /// 追加するときに最初から選んでおくカテゴリ。1つだけ選んでいるときに使う
    private var selectedGenre: Genre? {
        guard categories.keys.count == 1, case .genre(let id) = categories.keys.first else { return nil }
        return genres.first { $0.id == id }
    }

    private var visibleItems: [Item] {
        sort.sorted(items.filter { (kind == .precious || $0.isAchieved == showsAchieved) && categories.contains($0) })
    }
}
