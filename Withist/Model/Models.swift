import SwiftData
import SwiftUI

/// タブの種類
enum Kind: String, Codable, CaseIterable, Identifiable {
    case wish, precious

    var id: String { rawValue }
    var title: String { self == .wish ? "やりたい" : "大切" }
    var icon: String { self == .wish ? "star" : "heart" }
}

/// 画面での呼び名は「カテゴリ」。保存済みのデータを引き継ぐため、型の名前は Genre のまま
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
    /// 「やりたい」では予定日、「大切」では記念日など
    var date: Date?
    /// 日付の何日前に知らせるか。nil は知らせない
    var reminderDays: Int?
    var repeatsYearly: Bool = false
    var link: String?
    var authorID: String = ""
    /// 共有しているときも、自分だけに見せる
    var isPrivate: Bool = false
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var achievedAt: Date?
    /// 自分で付けた写真
    @Attribute(.externalStorage) var photo: Data?
    /// 達成したときの写真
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
    var linkURL: URL? { link.flatMap(WebLink.url) }
    var mapURL: URL? { placeID.flatMap { Places.mapURL(placeID: $0, title: title) } }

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

enum WebLink {
    /// 入力された文字をWebのリンクに直す。https:// は省ける
    static func url(_ text: String) -> URL? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(where: \.isWhitespace),
              let url = URL(string: text.contains("://") ? text : "https://\(text)"),
              let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host(), host.contains("."), !host.hasPrefix("."), !host.hasSuffix(".") else { return nil }
        return url
    }
}

/// カテゴリやプロフィールの色
enum Tint: String, CaseIterable, Identifiable {
    case red, coral, orange, amber, yellow, lime, green, forest, mint, teal, cyan, sky, brand, blue, navy, indigo,
         lavender, purple, magenta, pink, rose, wine, brown, caramel, sand, olive, slate, gray, ink

    var id: String { rawValue }

    /// 名前、ライトの色、ダークの色
    private var spec: (label: String, light: UInt32, dark: UInt32) {
        switch self {
        case .red: ("赤", 0xE5383B, 0xFF6B6D)
        case .coral: ("コーラル", 0xF0705A, 0xFF8F7C)
        case .orange: ("オレンジ", 0xF08A24, 0xFFA34D)
        case .amber: ("山吹", 0xEFA50E, 0xFFBE3D)
        case .yellow: ("黄", 0xE8BE00, 0xFFD93B)
        case .lime: ("黄緑", 0x86B817, 0xA9D94A)
        case .green: ("緑", 0x35AC4F, 0x5FD07A)
        case .forest: ("深緑", 0x1F7A4D, 0x4FB584)
        case .mint: ("ミント", 0x2DBE9C, 0x62DDC0)
        case .teal: ("青緑", 0x0F9AA0, 0x45C6CB)
        case .cyan: ("シアン", 0x14AECB, 0x50D2EA)
        case .sky: ("空色", 0x4AA8E8, 0x7CC5F7)
        case .brand: ("ブランド", 0x007DB0, 0x3DB7E8)
        case .blue: ("青", 0x2F6FE4, 0x6A9CFF)
        case .navy: ("紺", 0x27457F, 0x7C9BDB)
        case .indigo: ("藍", 0x5057D5, 0x8B91FF)
        case .lavender: ("ラベンダー", 0x9C86E0, 0xBBA9F5)
        case .purple: ("紫", 0x9146CF, 0xBE80F2)
        case .magenta: ("マゼンタ", 0xC936A6, 0xEC74CF)
        case .pink: ("ピンク", 0xEC5A95, 0xFF8AB8)
        case .rose: ("ローズ", 0xD4416B, 0xF57C9D)
        case .wine: ("ワイン", 0x8E2C4B, 0xD0708F)
        case .brown: ("茶", 0x8A5A3B, 0xC29070)
        case .caramel: ("キャラメル", 0xBA7A3C, 0xDDA267)
        case .sand: ("ベージュ", 0xB59F78, 0xD6C39F)
        case .olive: ("オリーブ", 0x7D8032, 0xB2B560)
        case .slate: ("青灰", 0x5B7083, 0x93A8BB)
        case .gray: ("グレー", 0x8A8A8F, 0xA5A5AB)
        case .ink: ("墨", 0x3A3A3F, 0xC9C9CF)
        }
    }

    var label: String { spec.label }

    var color: Color {
        let spec = spec
        return Color(uiColor: UIColor { UIColor(hex: $0.userInterfaceStyle == .dark ? spec.dark : spec.light) })
    }

    /// この色の面に載せる文字の色。白と黒のうち、差が大きいほうを使う
    func onColor(_ scheme: ColorScheme) -> Color {
        let hex = scheme == .dark ? spec.dark : spec.light
        func linear(_ shift: UInt32) -> Double {
            let v = Double((hex >> shift) & 0xFF) / 255
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        let luminance = 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0)
        // 黒のほうが読みやすくても、中間の明るさまでは見た目の軽い白を選ぶ
        return luminance > 0.36 ? .black : .white
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// 自分のプロフィール。共有では id で人を区別する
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

    /// 初回起動時だけ、最初のカテゴリを入れる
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
