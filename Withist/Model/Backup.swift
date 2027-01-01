import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// 書き出し・読み込み用のデータ。APIキーは含めない
struct Backup: Codable {
    struct GenreData: Codable {
        var id: UUID, kind: Kind, name: String, icon: String, tint: String, order: Int
    }

    struct ItemData: Codable {
        var id: UUID, kind: Kind, title: String, memo: String, genreID: UUID?, placeID: String?, date: Date?
        var authorID: String, createdAt: Date, updatedAt: Date, achievedAt: Date?, achievedPhoto: Data?
        // 2 で追加。1 のファイルにはない
        var photo: Data?, link: String?, reminderDays: Int?, repeatsYearly: Bool?
        // 3 で追加。共有しているときだけ入れる
        var isPrivate: Bool?
    }

    var version = 3
    var genres: [GenreData]
    var items: [ItemData]

    @MainActor static func export(_ context: ModelContext) throws -> Data {
        let genres = try context.fetch(FetchDescriptor<Genre>()).map {
            GenreData(id: $0.id, kind: Kind(rawValue: $0.kindRaw) ?? .wish, name: $0.name, icon: $0.icon, tint: $0.tintRaw, order: $0.order)
        }
        let isSharing = Share.shared.isOn
        let items = try context.fetch(FetchDescriptor<Item>()).map {
            ItemData(id: $0.id, kind: $0.kind, title: $0.title, memo: $0.memo, genreID: $0.genre?.id, placeID: $0.placeID, date: $0.date,
                     authorID: $0.authorID, createdAt: $0.createdAt, updatedAt: $0.updatedAt, achievedAt: $0.achievedAt, achievedPhoto: $0.achievedPhoto,
                     photo: $0.photo, link: $0.link, reminderDays: $0.reminderDays, repeatsYearly: $0.repeatsYearly, isPrivate: isSharing ? $0.isPrivate : nil)
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(Backup(genres: genres, items: items))
    }

    /// 同じIDのものは上書きし、ないものは追加する。今あるデータは消さない
    @MainActor static func restore(_ data: Data, into context: ModelContext) throws -> Int {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup = try decoder.decode(Backup.self, from: data)

        let currentGenres = try context.fetch(FetchDescriptor<Genre>())
        var genres = Dictionary(currentGenres.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for g in backup.genres {
            // 入れ直したアプリでは最初のカテゴリのIDが変わるので、同じ名前のものにまとめる
            let existing = genres[g.id] ?? currentGenres.first { $0.kindRaw == g.kind.rawValue && $0.name == g.name }
            let genre = existing ?? Genre(id: g.id, kind: g.kind, name: g.name, icon: g.icon, tint: .brand, order: g.order)
            if existing == nil { context.insert(genre) }
            genre.name = g.name
            genre.icon = g.icon
            genre.tintRaw = g.tint
            genre.order = g.order
            genres[g.id] = genre
        }

        let items = Dictionary(try context.fetch(FetchDescriptor<Item>()).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for i in backup.items {
            let item = items[i.id] ?? Item(kind: i.kind, title: i.title)
            if items[i.id] == nil {
                context.insert(item)
                // 共有していなかったころの控えを、知らないうちに相手に見せない
                item.isPrivate = i.isPrivate ?? Share.shared.isOn
            }
            item.id = i.id
            item.kindRaw = i.kind.rawValue
            item.title = i.title
            item.memo = i.memo
            item.genre = i.genreID.flatMap { genres[$0] }
            item.placeID = i.placeID
            item.date = i.date
            item.authorID = i.authorID
            item.createdAt = i.createdAt
            item.updatedAt = i.updatedAt
            item.achievedAt = i.achievedAt
            item.achievedPhoto = i.achievedPhoto
            item.photo = i.photo
            item.link = i.link
            item.reminderDays = i.reminderDays
            item.repeatsYearly = i.repeatsYearly ?? false
        }
        try context.save()
        return backup.items.count
    }
}

struct BackupFile: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    var data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
