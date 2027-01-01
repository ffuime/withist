import SwiftUI

/// Qicons のアイコン
struct QIcon: View {
    enum Style: String { case outline = "", fill = "-fill", duotone = "-duotone" }

    let name: String
    var style = Style.outline
    var size: CGFloat = 24

    var body: some View {
        Image("q-\(name)\(style.rawValue)")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// 人のアイコン。authorID を渡さなければ自分
struct Avatar: View {
    @AppStorage(Profile.iconKey) private var icon = "smile"
    @AppStorage(Profile.tintKey) private var tint = Tint.brand
    @AppStorage(Profile.nameKey) private var name = ""
    var size: CGFloat = 24
    var authorID: String?

    /// 自分でなければ、グループの人。アプリを入れ直す前に抜けた人などは、名前が分からない
    private var other: Member? {
        guard let authorID, authorID != Profile.id else { return nil }
        return Share.shared.member(authorID) ?? (Share.shared.isOn ? Member(id: "", name: "", icon: "user", tint: Tint.gray.rawValue) : nil)
    }

    var body: some View {
        let other = other
        let name = other?.title ?? name, icon = other?.icon ?? icon, tint = other.map { Tint(rawValue: $0.tint) ?? .gray } ?? tint
        QIcon(name: icon, style: .fill, size: size * 0.66)
            .foregroundStyle(tint.color)
            .frame(width: size, height: size)
            .background(tint.color.opacity(0.18), in: .circle)
            .accessibilityElement()
            .accessibilityLabel(name.isEmpty ? "自分が追加" : "\(name)が追加")
    }
}

/// カテゴリのアイコンを1:1の面いっぱいに置いたもの。画像がないときに使う
struct GenreTile: View {
    let icon: String
    let tint: Tint

    var body: some View {
        GeometryReader { geo in
            QIcon(name: icon, style: .duotone, size: geo.size.width * 0.5)
                .foregroundStyle(tint.color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(tint.color.opacity(0.16))
        .background(Color(.systemBackground))
    }
}

struct Chip: View {
    let title: String
    var icon: String?
    var tint = Tint.brand
    let isOn: Bool
    let action: () -> Void
    var longPress: (() -> Void)?

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 6) {
            if let icon { QIcon(name: icon, size: 17) }
            Text(title).font(.subheadline.weight(.medium))
        }
        .padding(.horizontal, 14)
        .frame(height: 36)
        .foregroundStyle(isOn ? tint.onColor(scheme) : Color.primary)
        .contentShape(.capsule)
        .glassEffect(isOn ? .regular.tint(tint.color).interactive() : .regular.interactive(), in: .capsule)
        .onTapGesture(perform: action)
        .onLongPressGesture(minimumDuration: 0.4) { longPress?() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, action)
        .accessibilityActions {
            if let longPress { Button("複数選択", action: longPress) }
        }
    }
}

/// 選んだカテゴリ。空なら「すべて」
struct CategorySelection: Equatable {
    enum Key: Hashable { case other, genre(UUID) }

    private(set) var keys: Set<Key> = []
    /// 長押しで入る。この間は、タップで足したり外したりする
    private(set) var isMultiple = false

    var isAll: Bool { keys.isEmpty }

    static func key(_ genre: Genre?) -> Key { genre.map { .genre($0.id) } ?? .other }

    func contains(_ item: Item) -> Bool { keys.isEmpty || keys.contains(Self.key(item.genre)) }

    mutating func clear() { self = CategorySelection() }

    mutating func tap(_ key: Key) {
        if isMultiple { toggle(key) } else { keys = keys == [key] ? [] : [key] }
    }

    mutating func longPress(_ key: Key) {
        if isMultiple {
            toggle(key)
        } else {
            isMultiple = true
            keys.insert(key)
        }
    }

    private mutating func toggle(_ key: Key) {
        if keys.remove(key) == nil { keys.insert(key) }
        if keys.isEmpty { isMultiple = false }
    }

    /// 設定で消されたカテゴリを外す
    mutating func keep(_ genres: [Genre]) {
        keys = keys.intersection(genres.map { .genre($0.id) } + [.other])
        if keys.isEmpty { isMultiple = false }
    }
}

/// 横に流せるカテゴリの列。長押しで複数選べる
struct CategoryChips: View {
    let genres: [Genre]
    @Binding var selection: CategorySelection
    /// 渡すと、いちばん右に設定のボタンが付く
    var openSettings: (() -> Void)?

    var body: some View {
        ScrollView(.horizontal) {
            GlassEffectContainer(spacing: 4) {
                HStack(spacing: 8) {
                    Chip(title: "すべて", isOn: selection.isAll) { change { $0.clear() } }
                    ForEach(genres) { chip($0.name, icon: $0.icon, tint: $0.tint, key: .genre($0.id)) }
                    chip("その他", icon: "shapes", tint: .gray, key: .other)
                    if let openSettings {
                        Button(action: openSettings) {
                            QIcon(name: "settings-4", size: 20)
                                .foregroundStyle(Color.primary)
                                .frame(width: 36, height: 36)
                                .contentShape(.circle)
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: .circle)
                        .accessibilityLabel("カテゴリの設定")
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .sensoryFeedback(.selection, trigger: selection)
        .onChange(of: genres.map(\.id)) { selection.keep(genres) }
    }

    private func chip(_ title: String, icon: String, tint: Tint, key: CategorySelection.Key) -> some View {
        Chip(title: title, icon: icon, tint: tint, isOn: selection.keys.contains(key)) {
            change { $0.tap(key) }
        } longPress: {
            change { $0.longPress(key) }
        }
    }

    private func change(_ body: (inout CategorySelection) -> Void) {
        withAnimation { body(&selection) }
    }
}

/// 横いっぱいに広げない、画面の主役のボタン
struct MainButton: View {
    let title: String
    var icon: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { QIcon(name: icon, size: 22) }
                Text(title)
            }
            .font(.headline)
            .frame(width: 184, height: 38)
        }
        .buttonStyle(.glassProminent)
        .tint(Color.brandFill)
    }
}

/// 枠のない、文字だけの小さなボタン
struct TextButton: View {
    let title: String
    var icon: String?
    let action: () -> Void

    init(_ title: String, icon: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { QIcon(name: icon, size: 17) }
                Text(title)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 10)
            .frame(minHeight: 40)
            .contentShape(.rect)
        }
        .buttonStyle(.borderless)
    }
}

/// ツールバーの決定ボタン。青い面に白いチェック
struct ConfirmButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) { Label(title, image: "q-check") }
            .buttonStyle(.glassProminent)
            .tint(Color.brandFill)
    }
}

extension Color {
    /// ブランドカラー。緑寄りの青
    static let brand = Color("AccentColor")
    /// 白い文字を載せる面に使うブランドカラー
    static let brandFill = Color("BrandFill")
}

extension Date {
    var japanese: String { formatted(.dateTime.year().month().day().locale(Locale(identifier: "ja_JP"))) }
}
