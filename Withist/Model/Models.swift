import SwiftData
import SwiftUI

/// タブの種類
enum Kind: String, Codable, CaseIterable, Identifiable {
    case wish, precious

    var id: String { rawValue }
    var title: String { self == .wish ? "やりたい" : "大切" }
    var icon: String { self == .wish ? "star" : "heart" }
}

@Model
final class Genre {
    var id: UUID = UUID()
    var kindRaw: String = Kind.wish.rawValue
    var name: String = ""
    var icon: String = "shapes"
    var tintRaw: String = Tint.brand.rawValue
    var order: Int = 0
    @Relationship(deleteRule: .nullify, inverse: \Item.genre) var items: [Item] = []

    init(id: UUID = UUID(), kind: Kind, name: String, icon: String, tint: Tint, order: Int) {
        self.id = id
        self.kindRaw = kind.rawValue
        self.name = name
        self.icon = icon
        self.tintRaw = tint.rawValue
        self.order = order
    }

    var tint: Tint { Tint(rawValue: tintRaw) ?? .brand }
}

@Model
final class Item {
    var id: UUID = UUID()
    var kindRaw: String = Kind.wish.rawValue
    var title: String = ""
    var memo: String = ""
    /// nil は「その他」
    var genre: Genre?
    /// Google の場所ID。規約上、保存してよいのはIDだけなので、写真や住所は保存しない
    var placeID: String?
    /// 「大切」の日付
    var date: Date?
    var authorID: String = ""
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var achievedAt: Date?
    @Attribute(.externalStorage) var achievedPhoto: Data?

    init(kind: Kind, title: String, memo: String = "", genre: Genre? = nil, placeID: String? = nil, date: Date? = nil) {
        self.kindRaw = kind.rawValue
        self.title = title
        self.memo = memo
        self.genre = genre
        self.placeID = placeID
        self.date = date
        self.authorID = Profile.id
    }

    var kind: Kind { Kind(rawValue: kindRaw) ?? .wish }
    var isAchieved: Bool { achievedAt != nil }
    var genreName: String { genre?.name ?? "その他" }
    var genreIcon: String { genre?.icon ?? "shapes" }
    var genreTint: Tint { genre?.tint ?? .gray }

    func achieve(photo: Data?) {
        achievedPhoto = photo
        achievedAt = Date()
        updatedAt = Date()
    }

    func unachieve() {
        achievedPhoto = nil
        achievedAt = nil
        updatedAt = Date()
    }
}

/// ジャンルやプロフィールの色
enum Tint: String, CaseIterable, Identifiable {
    case brand, teal, green, yellow, orange, red, pink, purple, brown, gray

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .brand: .accentColor
        case .teal: .teal
        case .green: .green
        case .yellow: .yellow
        case .orange: .orange
        case .red: .red
        case .pink: .pink
        case .purple: .purple
        case .brown: .brown
        case .gray: .gray
        }
    }

    var label: String {
        switch self {
        case .brand: "ブランド"
        case .teal: "青緑"
        case .green: "緑"
        case .yellow: "黄"
        case .orange: "オレンジ"
        case .red: "赤"
        case .pink: "ピンク"
        case .purple: "紫"
        case .brown: "茶"
        case .gray: "グレー"
        }
    }
}

/// 自分のプロフィール。共有を付けるときは id で人を区別する
enum Profile {
    static let nameKey = "profile.name"
    static let iconKey = "profile.icon"
    static let tintKey = "profile.tint"

    static var id: String {
        let key = "profile.id", store = UserDefaults.standard
        if let id = store.string(forKey: key) { return id }
        let id = UUID().uuidString
        store.set(id, forKey: key)
        return id
    }
}

enum Seed {
    private static let genres: [Kind: [(String, String, Tint)]] = [
        .wish: [
            ("ごはん", "utensils", .orange), ("カフェ", "coffee", .brown), ("旅行", "suitcase", .brand),
            ("景色・自然", "mountain", .green), ("遊び", "ferris-wheel", .pink), ("買いもの", "shopping-bag", .purple),
            ("イベント", "ticket", .red), ("おうち", "home", .teal),
        ],
        .precious: [
            ("約束・ルール", "handshake", .brand), ("記念日", "calendar-heart", .pink),
            ("好み・覚え書き", "notebook", .orange), ("思い出・言葉", "message-heart", .purple),
        ],
    ]

    /// 初回起動時だけ、最初のジャンルを入れる
    static func run(_ context: ModelContext, force: Bool = false) {
        let key = "seeded"
        guard force || !UserDefaults.standard.bool(forKey: key) else { return }
        for (kind, list) in genres {
            for (order, g) in list.enumerated() {
                context.insert(Genre(kind: kind, name: g.0, icon: g.1, tint: g.2, order: order))
            }
        }
        try? context.save()
        if !force { UserDefaults.standard.set(true, forKey: key) }
    }
}
