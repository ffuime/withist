import CryptoKit
import SwiftData
import SwiftUI

struct Member: Codable, Identifiable, Equatable {
    let id: String
    var name: String, icon: String, tint: String

    var title: String { name.isEmpty ? "名前なし" : name }
}

/// グループでの共有。手元のデータを正として持ち、変わったところだけをサーバーとやり取りする。
///
/// 前回そろえた内容(Mark)を覚えておき、手元との差を送る。相手も同じ項目を変えていたら、欄ごとに両方の変更を残す。
@MainActor @Observable
final class Share {
    static let shared = Share()
    nonisolated static let server = URL(string: "https://withist.ffui.me")!

    private(set) var isOn = false
    private(set) var members: [Member] = []
    private(set) var code = ""
    private(set) var problem: String?
    /// グループから外されたときなど、画面で一度だけ知らせること
    var notice: String?

    @ObservationIgnored private var state = Saved()
    @ObservationIgnored private var context: ModelContext?
    @ObservationIgnored private var file: URL?
    @ObservationIgnored private var base = Share.server
    @ObservationIgnored private var running: Task<Void, Never>?
    @ObservationIgnored private var waiting: Task<Void, Never>?
    @ObservationIgnored private var again = false
    @ObservationIgnored private var isApplying = false
    /// 編集中の画面の数。開いているあいだは、相手の変更を反映しない
    @ObservationIgnored private var holds = 0

    typealias Fields = [String: String]

    private struct Mark: Codable { var type: String, rev: Int, data: Fields? }
    private struct PhotoHash: Codable { var updated: Date, hash: String? }
    private struct Saved: Codable {
        var token = "", code = "", rev = 0
        var members: [Member] = []
        /// 抜けた人も含めて、これまでに見た人。項目を追加した人の表示に使う
        var known: [String: Member] = [:]
        var marks: [String: Mark] = [:]
        var hashes: [String: PhotoHash] = [:]
    }

    // MARK: 始める・抜ける

    /// file を渡さなければ、状態を保存しない
    func start(_ context: ModelContext, file: URL?, server: URL = Share.server) {
        self.context = context
        self.file = file
        base = server
        if let file, let data = try? Data(contentsOf: file), let saved = try? JSONDecoder().decode(Saved.self, from: data) { state = saved }
        publish()
    }

    static var defaultFile: URL { URL.applicationSupportDirectory.appending(path: "share.json") }

    func member(_ id: String) -> Member? { members.first { $0.id == id } ?? state.known[id] }

    var inviteURL: URL { base.appending(path: "i/\(code)") }

    /// 招待のリンクでもコードでも、10文字のコードを取り出す
    nonisolated static func code(from text: String) -> String? {
        let code = (text.split(separator: "/").last.map(String.init) ?? "").uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        return code.count == 10 ? code : nil
    }

    func create(sharesAll: Bool) async throws {
        let entry: Entry = try await call("POST", "groups", body: ["me": me])
        try enter(entry, sharesAll: sharesAll)
    }

    func join(_ code: String, sharesAll: Bool) async throws {
        struct Body: Encodable { let code: String, me: Member }
        let entry: Entry = try await call("POST", "join", body: Body(code: code, me: me))
        try enter(entry, sharesAll: sharesAll)
    }

    private struct Entry: Decodable { let token: String, code: String }

    private func enter(_ entry: Entry, sharesAll: Bool) throws {
        guard let context else { return }
        for item in try context.fetch(FetchDescriptor<Item>()) {
            item.isPrivate = !sharesAll
            // アプリを入れ直す前の自分が追加したもの。IDが変わっているので、今の自分にそろえる
            if state.known[item.authorID] == nil { item.authorID = Profile.id }
        }
        try context.save()
        state = Saved(token: entry.token, code: entry.code, members: [me], known: state.known, hashes: state.hashes)
        store()
        Task { await sync() }
    }

    func leave() async throws {
        try await remove(Profile.id)
        close()
    }

    func remove(_ member: String) async throws {
        let _: Empty = try await call("DELETE", "members/\(member)")
        if member != Profile.id { await sync() }
    }

    func renewCode() async throws {
        struct Reply: Decodable { let code: String }
        let reply: Reply = try await call("POST", "code")
        state.code = reply.code
        store()
    }

    /// 共有をやめる。項目は手元に残す
    private func close() {
        state = Saved(known: state.known)
        store()
        for item in (try? context?.fetch(FetchDescriptor<Item>())) ?? [] { item.isPrivate = false }
        try? context?.save()
    }

    // MARK: 同期

    func hold() { holds += 1 }

    func release() {
        holds -= 1
        changed()
    }

    /// 手元で保存があったら、少し待ってまとめて送る
    func changed() {
        guard isOn, !isApplying else { return }
        waiting?.cancel()
        waiting = Task {
            try? await Task.sleep(for: .milliseconds(700))
            if !Task.isCancelled { await sync() }
        }
    }

    func sync() async {
        guard isOn else { return }
        if let running {
            again = true
            return await running.value
        }
        let task = Task {
            repeat {
                again = false
                await run()
            } while again && isOn
            running = nil
        }
        running = task
        await task.value
    }

    private func run() async {
        do {
            while try await exchange() {}
            if problem != nil { problem = nil }
        } catch Problem.notMember {
            close()
            notice = "グループから外れました。項目はこのiPhoneに残っています。"
        } catch {
            let text = error.localizedDescription
            if problem != text { problem = text }
        }
    }

    private struct Change { let id: String, type: String, base: Int, data: Fields? }
    private struct Sent: Encodable {
        let id: String, type: String, base: Int, data: String?

        private enum Key: CodingKey { case id, type, base, data }

        /// 削除は data を null で送る。自動で作られる形だと、null の欄が省かれてしまう
        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: Key.self)
            try container.encode(id, forKey: .id)
            try container.encode(type, forKey: .type)
            try container.encode(base, forKey: .base)
            try container.encode(data, forKey: .data)
        }
    }
    private struct Record: Decodable { let id: String, type: String, rev: Int, data: String? }
    private struct Reply: Decodable { let rev: Int, code: String, members: [Member], accepted: [String], records: [Record] }

    /// 1回分のやり取り。まだ送るものがあれば true
    private func exchange() async throws -> Bool {
        let token = state.token
        guard !token.isEmpty else { return false }
        let batch = Array(try changes().prefix(25))
        for change in batch {
            let isReady = try await upload(change)
            if !isReady { return true }
        }

        struct Body: Encodable { let since: Int, changes: [Sent], me: Member }
        let sent = try batch.map { Sent(id: $0.id, type: $0.type, base: $0.base, data: try $0.data.map(Self.encode)) }
        if let long = sent.first(where: { ($0.data?.utf16.count ?? 0) > 30_000 }) {
            throw Problem.other("「\(batch.first { $0.id == long.id }?.data?["title"] ?? "")」は長すぎて共有できません。")
        }
        let reply: Reply = try await call("POST", "sync", body: Body(since: state.rev, changes: sent, me: me))
        guard state.token == token else { return false }

        let accepted = Set(reply.accepted)
        for change in batch where accepted.contains(change.id) {
            state.marks[change.id] = Mark(type: change.type, rev: reply.rev, data: change.data)
        }
        let isNew = !accepted.isEmpty || reply.code != state.code || reply.members != state.members
        if isNew {
            state.code = reply.code
            state.members = reply.members
            for member in reply.members { state.known[member.id] = member }
            store()
        }

        let records = reply.records.filter { $0.rev > state.marks[$0.id]?.rev ?? 0 }
        let photos = try await download(records)
        try await closeDetail(of: records)
        guard state.token == token, holds == 0 else { return false }
        guard try apply(records, photos: photos) else { return true }
        if state.rev != reply.rev || !records.isEmpty {
            state.rev = reply.rev
            store()
        }
        let rest = try !changes().isEmpty
        if rest, !batch.isEmpty, accepted.isEmpty, records.isEmpty { throw Problem.full }
        return rest
    }

    /// 手元と、前回そろえた内容との差。カテゴリを先に送る
    private func changes() throws -> [Change] {
        guard let context else { return [] }
        let items = try context.fetch(FetchDescriptor<Item>()).filter { !$0.isPrivate }
        // カテゴリは、共有する項目で使われて初めて相手に見せる
        let used = Set(items.compactMap { $0.genre?.id })
        var now: [String: (type: String, data: Fields)] = [:]
        for genre in try context.fetch(FetchDescriptor<Genre>()) where used.contains(genre.id) || state.marks[genre.id.uuidString]?.data != nil {
            now[genre.id.uuidString] = ("genre", fields(genre))
        }
        for item in items { now[item.id.uuidString] = ("item", fields(item)) }

        var changes = now.filter { state.marks[$0.key]?.data != $0.value.data }
            .map { Change(id: $0.key, type: $0.value.type, base: state.marks[$0.key]?.rev ?? 0, data: $0.value.data) }
        changes += state.marks.filter { $0.value.data != nil && now[$0.key] == nil }
            .map { Change(id: $0.key, type: $0.value.type, base: $0.value.rev, data: nil) }
        return changes.sorted { ($0.type, $0.id) < ($1.type, $1.id) }
    }

    /// 相手の変更を手元に反映する。写真が足りず、やり直しがいるときは false
    private func apply(_ records: [Record], photos: [String: Data]) throws -> Bool {
        guard let context, !records.isEmpty else { return true }
        isApplying = true
        defer { isApplying = false }
        var isComplete = true
        var items = Dictionary(try context.fetch(FetchDescriptor<Item>()).map { ($0.id.uuidString, $0) }, uniquingKeysWith: { a, _ in a })
        var genres = Dictionary(try context.fetch(FetchDescriptor<Genre>()).map { ($0.id.uuidString, $0) }, uniquingKeysWith: { a, _ in a })

        try withAnimation {
            for record in records.sorted(by: { ($0.type, $0.rev) < ($1.type, $1.rev) }) {
                guard let id = UUID(uuidString: record.id) else { continue }
                let remote = try record.data.map(Self.decode), mark = state.marks[record.id]
                let done = Mark(type: record.type, rev: record.rev, data: remote)

                if record.type == "genre" {
                    if genres[record.id] == nil, mark?.data == nil, let remote {
                        // 同じ名前のカテゴリが手元にもあれば、1つにまとめる
                        let same = genres.values.first { $0.kindRaw == remote["kind"] && $0.name == remote["name"] && state.marks[$0.id.uuidString] == nil }
                        if let same { genres[same.id.uuidString] = nil }
                        let genre = same ?? Genre(id: id, kind: .wish, name: "", icon: "shapes", tint: .brand, order: 0)
                        genre.id = id
                        if same == nil { context.insert(genre) }
                        genres[record.id] = genre
                        set(genre, remote)
                    } else if let genre = genres[record.id] {
                        let local = fields(genre)
                        if let remote {
                            set(genre, Self.merge(local: local, base: mark?.data, remote: remote))
                        } else if local == mark?.data {
                            context.delete(genre)
                            genres[record.id] = nil
                        }
                    }
                    state.marks[record.id] = done
                    continue
                }

                let item = items[record.id]
                let local = item.flatMap { $0.isPrivate ? nil : fields($0) }
                if let remote {
                    // 手元で消した(または自分だけにした)ばかりなら、次に送るときに相手からも消える
                    if local != nil || mark?.data == nil {
                        let merged = local.map { Self.merge(local: $0, base: mark?.data, remote: remote) } ?? remote
                        let target = item ?? Item(kind: .wish, title: "")
                        guard canSet(target, merged, photos) else {
                            isComplete = false
                            continue
                        }
                        if item == nil {
                            target.id = id
                            context.insert(target)
                            items[record.id] = target
                        }
                        target.isPrivate = false
                        set(target, merged, genres: genres, photos: photos)
                    }
                } else if let item, let local {
                    if local == mark?.data {
                        context.delete(item)
                        items[record.id] = nil
                    } else if mark == nil {
                        // 前に抜けたときの控え。グループではもう消えているので、自分だけのものとして残す
                        item.isPrivate = true
                    }
                }
                state.marks[record.id] = done
            }
            if context.hasChanges { try context.save() }
        }
        return isComplete
    }

    /// 欄ごとに合わせる。手元で変えた欄は手元を、そのほかは相手を使う
    nonisolated static func merge(local: Fields, base: Fields?, remote: Fields) -> Fields {
        guard let base else { return remote }
        var result: Fields = [:]
        for key in Set(local.keys).union(remote.keys) {
            result[key] = local[key] != base[key] ? local[key] : remote[key]
        }
        return result
    }

    /// 消される項目の詳細を開いていたら、先に閉じる
    private func closeDetail(of records: [Record]) async throws {
        guard let shown = Router.shared.shown?.uuidString, records.contains(where: { $0.id == shown && $0.data == nil }) else { return }
        Router.shared.close = true
        try await Task.sleep(for: .milliseconds(600))
    }

    // MARK: 項目と、送る形の変換

    private func fields(_ genre: Genre) -> Fields {
        ["kind": genre.kindRaw, "name": genre.name, "icon": genre.icon, "tint": genre.tintRaw, "order": String(genre.order)]
    }

    private func set(_ genre: Genre, _ fields: Fields) {
        genre.kindRaw = fields["kind"] ?? genre.kindRaw
        genre.name = fields["name"] ?? ""
        genre.icon = fields["icon"] ?? "shapes"
        genre.tintRaw = fields["tint"] ?? Tint.brand.rawValue
        genre.order = fields["order"].flatMap { Int($0) } ?? 0
    }

    private func fields(_ item: Item) -> Fields {
        func text(_ date: Date) -> String { String(date.timeIntervalSinceReferenceDate) }
        var fields = ["kind": item.kindRaw, "title": item.title, "memo": item.memo, "author": item.authorID,
                      "created": text(item.createdAt), "yearly": item.repeatsYearly ? "1" : "0"]
        fields["genre"] = item.genre?.id.uuidString
        fields["place"] = item.placeID
        fields["link"] = item.link
        fields["date"] = item.date.map(text)
        fields["remind"] = item.reminderDays.map { String($0) }
        fields["achieved"] = item.achievedAt.map(text)
        fields["photo"] = hash(item, \.photo, "photo")
        fields["achievedPhoto"] = hash(item, \.achievedPhoto, "achieved")
        fields["updated"] = text(item.updatedAt)
        return fields
    }

    private func set(_ item: Item, _ fields: Fields, genres: [String: Genre], photos: [String: Data]) {
        func date(_ key: String) -> Date? { fields[key].flatMap { Double($0) }.map { Date(timeIntervalSinceReferenceDate: $0) } }
        if fields["photo"] != hash(item, \.photo, "photo") { item.photo = fields["photo"].flatMap { photos[$0] }.flatMap { $0.isEmpty ? nil : $0 } }
        if fields["achievedPhoto"] != hash(item, \.achievedPhoto, "achieved") {
            item.achievedPhoto = fields["achievedPhoto"].flatMap { photos[$0] }.flatMap { $0.isEmpty ? nil : $0 }
        }
        item.kindRaw = fields["kind"] ?? item.kindRaw
        item.title = fields["title"] ?? ""
        item.memo = fields["memo"] ?? ""
        item.genre = fields["genre"].flatMap { genres[$0] }
        item.placeID = fields["place"]
        item.link = fields["link"]
        item.date = date("date")
        item.reminderDays = fields["remind"].flatMap { Int($0) }
        item.repeatsYearly = fields["yearly"] == "1"
        item.authorID = fields["author"] ?? ""
        item.createdAt = date("created") ?? item.createdAt
        item.achievedAt = date("achieved")
        item.updatedAt = date("updated") ?? Date()
        state.hashes["\(item.id).photo"] = PhotoHash(updated: item.updatedAt, hash: item.photo == nil ? nil : fields["photo"])
        state.hashes["\(item.id).achieved"] = PhotoHash(updated: item.updatedAt, hash: item.achievedPhoto == nil ? nil : fields["achievedPhoto"])
    }

    private func canSet(_ item: Item, _ fields: Fields, _ photos: [String: Data]) -> Bool {
        func has(_ key: String, _ now: String?) -> Bool { fields[key].map { $0 == now || photos[$0] != nil } ?? true }
        return has("photo", hash(item, \.photo, "photo")) && has("achievedPhoto", hash(item, \.achievedPhoto, "achieved"))
    }

    // MARK: 写真

    nonisolated private static func digest(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }

    /// 写真の中身から決まる名前。毎回読み直さないよう、項目が更新されるまで覚えておく
    private func hash(_ item: Item, _ path: ReferenceWritableKeyPath<Item, Data?>, _ key: String) -> String? {
        let key = "\(item.id).\(key)"
        if let saved = state.hashes[key], saved.updated == item.updatedAt { return saved.hash }
        if let data = item[keyPath: path], data.count > Photos.maxBytes { item[keyPath: path] = Photos.fit(data) }
        let hash = item[keyPath: path].map(Self.digest)
        state.hashes[key] = PhotoHash(updated: item.updatedAt, hash: hash)
        return hash
    }

    /// 新しく付いた写真を先に送る。送る前に写真が変わっていたら false
    private func upload(_ change: Change) async throws -> Bool {
        guard change.type == "item", let data = change.data, let context, let id = UUID(uuidString: change.id) else { return true }
        let old = state.marks[change.id]?.data
        for (field, path) in [("photo", \Item.photo), ("achievedPhoto", \Item.achievedPhoto)] as [(String, ReferenceWritableKeyPath<Item, Data?>)] {
            guard let hash = data[field], hash != old?[field] else { continue }
            struct Found: Decodable { let exists: Bool }
            let found: Found = try await call("POST", "photos/\(hash)")
            if found.exists { continue }
            let item = try context.fetch(FetchDescriptor<Item>(predicate: #Predicate { $0.id == id })).first
            guard let photo = item?[keyPath: path], Self.digest(photo) == hash else {
                state.hashes["\(id).photo"] = nil
                state.hashes["\(id).achieved"] = nil
                return false
            }
            _ = try await send("PUT", "photos/\(hash)", data: photo.base64EncodedData())
        }
        return true
    }

    /// 手元にない写真を受け取る。サーバーからも消えていたら空のデータにする
    private func download(_ records: [Record]) async throws -> [String: Data] {
        guard let context else { return [:] }
        let items = Dictionary(try context.fetch(FetchDescriptor<Item>()).map { ($0.id.uuidString, $0) }, uniquingKeysWith: { a, _ in a })
        var wanted = Set<String>()
        for record in records where record.type == "item" {
            guard let data = record.data else { continue }
            let fields = try Self.decode(data), item = items[record.id]
            if let hash = fields["photo"], hash != item.flatMap({ self.hash($0, \.photo, "photo") }) { wanted.insert(hash) }
            if let hash = fields["achievedPhoto"], hash != item.flatMap({ self.hash($0, \.achievedPhoto, "achieved") }) { wanted.insert(hash) }
        }
        var photos: [String: Data] = [:]
        for hash in wanted {
            do {
                let text = try await send("GET", "photos/\(hash)")
                let data = Data(base64Encoded: text) ?? Data()
                photos[hash] = Self.digest(data) == hash ? data : Data()
            } catch Problem.notFound {
                photos[hash] = Data()
            }
        }
        return photos
    }

    // MARK: 通信

    enum Problem: LocalizedError, Equatable {
        case offline, notMember, notFound, groupFull, full, busy, other(String)

        var errorDescription: String? {
            switch self {
            case .offline: "サーバーにつながりませんでした。"
            case .notMember: "このグループのメンバーではありません。"
            case .notFound: "招待コードが見つかりません。"
            case .groupFull: "このグループは人数がいっぱいです。"
            case .full: "共有の保存場所がいっぱいです。"
            case .busy: "混み合っています。1分ほど待ってからもう一度お試しください。"
            case .other(let text): text
            }
        }
    }

    private struct Empty: Decodable {}

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        return URLSession(configuration: configuration)
    }()

    private var me: Member {
        let store = UserDefaults.standard
        return Member(id: Profile.id, name: String((store.string(forKey: Profile.nameKey) ?? "").prefix(30)),
                      icon: store.string(forKey: Profile.iconKey) ?? "smile", tint: store.string(forKey: Profile.tintKey) ?? Tint.brand.rawValue)
    }

    private func call<T: Decodable>(_ method: String, _ path: String) async throws -> T {
        let reply = try await send(method, path)
        return try JSONDecoder().decode(T.self, from: reply)
    }

    private func call<T: Decodable, Body: Encodable>(_ method: String, _ path: String, body: Body) async throws -> T {
        let reply = try await send(method, path, data: JSONEncoder().encode(body))
        return try JSONDecoder().decode(T.self, from: reply)
    }

    private func send(_ method: String, _ path: String, data: Data? = nil) async throws -> Data {
        var request = URLRequest(url: base.appending(path: path))
        request.httpMethod = method
        request.httpBody = data
        if !state.token.isEmpty { request.setValue("Bearer \(state.token)", forHTTPHeaderField: "Authorization") }
        guard let (reply, response) = try? await Self.session.data(for: request), let http = response as? HTTPURLResponse else { throw Problem.offline }
        switch http.statusCode {
        case 200: return reply
        case 401: throw Problem.notMember
        case 404: throw Problem.notFound
        case 409: throw Problem.groupFull
        case 429: throw Problem.busy
        case 507: throw Problem.full
        default: throw Problem.other("サーバーでエラーが起きました(\(http.statusCode))。")
        }
    }

    nonisolated private static func encode(_ fields: Fields) throws -> String { String(decoding: try JSONEncoder().encode(fields), as: UTF8.self) }
    nonisolated private static func decode(_ text: String) throws -> Fields { try JSONDecoder().decode(Fields.self, from: Data(text.utf8)) }

    private func store() {
        publish()
        guard let file else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(state).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// 画面に出す値を、変わったときだけ書き換える
    private func publish() {
        if isOn == state.token.isEmpty { isOn = !state.token.isEmpty }
        if members != state.members { members = state.members }
        if code != state.code { code = state.code }
        if !isOn, problem != nil { problem = nil }
    }
}

/// アプリを開いているあいだ、ときどき相手の変更を受け取る
struct ShareSync: View {
    @Environment(\.scenePhase) private var phase

    private struct Key: Hashable { let isOn: Bool, isActive: Bool }

    var body: some View {
        Color.clear
            .task(id: Key(isOn: Share.shared.isOn, isActive: phase == .active)) {
                guard Share.shared.isOn, phase == .active else { return }
                while !Task.isCancelled {
                    await Share.shared.sync()
                    try? await Task.sleep(for: .seconds(8))
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave)) { _ in Share.shared.changed() }
            .onChange(of: phase) {
                // 閉じる直前の変更も送りきる
                guard phase == .background, Share.shared.isOn else { return }
                let id = UIApplication.shared.beginBackgroundTask()
                Task {
                    await Share.shared.sync()
                    UIApplication.shared.endBackgroundTask(id)
                }
            }
    }
}
