import SwiftData
import SwiftUI

/// 項目の条件。検索と抽選で使う
enum ItemTrait: String, CaseIterable, Identifiable {
    case place, photo, link, date, memo

    var id: String { rawValue }
    var title: String {
        switch self {
        case .place: "場所あり"
        case .photo: "写真あり"
        case .link: "リンクあり"
        case .date: "日付あり"
        case .memo: "メモあり"
        }
    }

    var icon: String {
        switch self {
        case .place: "map-pin"
        case .photo: "image"
        case .link: "link"
        case .date: "calendar"
        case .memo: "edit"
        }
    }

    func matches(_ item: Item) -> Bool {
        switch self {
        case .place: item.placeID != nil
        case .photo: item.photo != nil || item.achievedPhoto != nil
        case .link: item.linkURL != nil
        case .date: item.date != nil
        case .memo: !item.memo.isEmpty
        }
    }
}

/// 条件のチップの列。選んだものすべてに当てはまる項目に絞る
struct TraitChips: View {
    @Binding var traits: Set<ItemTrait>
    /// 渡すと、達成の状態でも絞れる
    var achieved: Binding<Bool?>?

    var body: some View {
        ScrollView(.horizontal) {
            GlassEffectContainer(spacing: 4) {
                HStack(spacing: 8) {
                    if let achieved {
                        state("未達成", false, achieved)
                        state("達成済み", true, achieved)
                    }
                    ForEach(ItemTrait.allCases) { trait in
                        Chip(title: trait.title, icon: trait.icon, isOn: traits.contains(trait)) {
                            withAnimation { if traits.remove(trait) == nil { traits.insert(trait) } }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    private func state(_ title: String, _ value: Bool, _ achieved: Binding<Bool?>) -> some View {
        Chip(title: title, isOn: achieved.wrappedValue == value) {
            withAnimation { achieved.wrappedValue = achieved.wrappedValue == value ? nil : value }
        }
    }
}

/// 検索と絞り込み。最初は何も絞らず、すべてを出す
struct SearchScreen: View {
    let kind: Kind

    @Query private var items: [Item]
    @Query private var genres: [Genre]
    @State private var text = ""
    @State private var categories = CategorySelection()
    @State private var traits: Set<ItemTrait> = []
    @State private var achieved: Bool?
    @FocusState private var isFocused: Bool

    init(kind: Kind) {
        self.kind = kind
        let raw = kind.rawValue
        _items = Query(filter: #Predicate<Item> { $0.kindRaw == raw }, sort: \.createdAt, order: .reverse)
        _genres = Query(filter: #Predicate<Genre> { $0.kindRaw == raw }, sort: \.order)
    }

    var body: some View {
        let shown = results
        ItemList(items: shown, genres: genres)
            .scrollDismissesKeyboard(.immediately)
            .overlay {
                if shown.isEmpty {
                    ContentUnavailableView {
                        VStack(spacing: 14) {
                            QIcon(name: "search", size: 44).foregroundStyle(Color.brand)
                            Text("見つかりませんでした")
                        }
                    } description: {
                        Text("言葉や絞り込みを変えてみてください。")
                    }
                }
            }
            .safeAreaBar(edge: .top, spacing: 0) { header(count: shown.count) }
            .tint(Color.brand)
            .toolbarTitleDisplayMode(.inline)
            .toolbarVisibility(.hidden, for: .tabBar)
            .task {
                // 画面が移り終わってからキーボードを出す
                try? await Task.sleep(for: .milliseconds(450))
                if text.isEmpty { isFocused = true }
            }
    }

    private func header(count: Int) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                QIcon(name: "search", size: 20).foregroundStyle(.secondary)
                TextField("\(kind.title)を検索", text: $text)
                    .focused($isFocused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                if !text.isEmpty {
                    Button { text = "" } label: {
                        QIcon(name: "close", size: 18).foregroundStyle(.secondary).frame(width: 32, height: 44).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("入力を消す")
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .glassEffect(.regular.interactive(), in: .capsule)
            .padding(.horizontal, 16)

            CategoryChips(genres: genres, selection: $categories)
            TraitChips(traits: $traits, achieved: kind == .wish ? $achieved : nil)

            Text("\(count)件")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
        }
        .padding(.vertical, 8)
    }

    private var results: [Item] {
        let words = text.searchKey.split(whereSeparator: \.isWhitespace)
        return items.filter { item in
            guard categories.contains(item), achieved == nil || item.isAchieved == achieved,
                  traits.allSatisfy({ $0.matches(item) }) else { return false }
            guard !words.isEmpty else { return true }
            let target = [item.title, item.memo, item.genreName, item.link ?? ""].joined(separator: "\n").searchKey
            return words.allSatisfy { target.contains($0) }
        }
    }
}

extension String {
    /// ひらがなとカタカナ、全角と半角、大文字と小文字の違いをなくす
    var searchKey: String {
        let folded = folding(options: [.caseInsensitive, .widthInsensitive], locale: nil)
        return folded.applyingTransform(.hiraganaToKatakana, reverse: false) ?? folded
    }
}
