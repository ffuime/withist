#if DEBUG
import SwiftData
import SwiftUI

/// 画面確認用の見本データ。起動時に -demo を付けたときだけ使い、保存はしない
enum Demo {
    static let isOn = ProcessInfo.processInfo.arguments.contains("-demo")

    @MainActor private static func empty(_ name: String) -> ModelContainer {
        let container = try! ModelContainer(for: Item.self, Genre.self, configurations: ModelConfiguration(name, isStoredInMemoryOnly: true))
        Seed.run(container.mainContext, force: true)
        return container
    }

    @MainActor static func container() -> ModelContainer {
        let original = empty("original")
        let context = original.mainContext
        let genres = Dictionary(((try? context.fetch(FetchDescriptor<Genre>())) ?? []).map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
        var time = Date()
        func add(_ kind: Kind, _ title: String, _ memo: String, _ genre: String?, place: String? = nil, date: Date? = nil) -> Item {
            let item = Item(kind: kind, title: title, memo: memo, genre: genre.flatMap { genres[$0] }, placeID: place, date: date)
            context.insert(item)
            item.createdAt = time
            time -= 3600
            return item
        }
        _ = add(.wish, "湖畔のコテージ", "秋の紅葉の時期に2泊したい。朝は霧が出るらしいので、早起きして湖のまわりを散歩する。\n車で3時間くらい。", "旅行", place: "demo-wide")
        _ = add(.wish, "川沿いの喫茶店", "窓ぎわの席でプリンを食べる", "カフェ", place: "demo-tall")
        _ = add(.wish, "星がよく見える高原", "", "景色・自然")
        _ = add(.wish, "手打ちそばを自分たちで打ってみる体験教室", "予約は1週間前まで", "ごはん")
        _ = add(.wish, "模様替え", "本棚を窓の横へ動かす", "おうち")
        _ = add(.wish, "気球に乗る", "風の弱い朝だけ", nil)
        add(.wish, "花火大会", "浴衣で行く", "イベント").achieve(photo: picture(.init(width: 900, height: 1200), [.systemIndigo, .systemPink]).jpegData(compressionQuality: 0.8))
        add(.wish, "遊園地", "観覧車は夜に乗る", "遊び").achieve(photo: nil)
        _ = add(.precious, "はじめて会った日", "雨の日だった", "記念日", date: Date(timeIntervalSince1970: 1_650_000_000))
        _ = add(.precious, "けんかした日も、おやすみは言う", "", "約束・ルール")
        _ = add(.precious, "えびアレルギー", "外食のときは必ず確認する。だしにも注意", "好み・覚え書き")
        _ = add(.precious, "「ゆっくりでいいよ」", "引っ越しの準備で焦っていたときの言葉", "思い出・言葉")
        let sky = add(.wish, "屋上のプラネタリウム", "", "イベント", date: Date().addingTimeInterval(86_400 * 20))
        sky.photo = picture(.init(width: 900, height: 1200), [.systemPurple, .systemBlue]).jpegData(compressionQuality: 0.8)
        sky.link = "example.com/planetarium"
        sky.reminderDays = 1
        try? context.save()
        Places.shared.setDemo([
            "demo-wide": PlacePhoto(image: picture(.init(width: 1200, height: 750), [.systemTeal, .systemGreen]), credit: "見本の撮影者"),
            "demo-tall": PlacePhoto(image: picture(.init(width: 800, height: 1100), [.systemOrange, .systemBrown]), credit: "見本の撮影者"),
        ])
        // 通知の確認用。いまから指定した分数だけあとに知らせる
        let defaults = UserDefaults.standard
        if let delay = Int(defaults.string(forKey: "demoReminder") ?? "") {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: Date())
            defaults.set((parts.hour! * 60 + parts.minute! + delay) % 1440, forKey: Reminders.timeKey)
        } else {
            defaults.removeObject(forKey: Reminders.timeKey)
        }
        precondition("ぷりん ｶﾌｪ Ａbc".searchKey == "プリン カフェ abc")
        precondition(IconCatalog.search("") == IconCatalog.category && IconCatalog.search("らーめん").contains("ramen"))
        precondition(IconCatalog.search("ごはん 和食").contains("onigiri") && IconCatalog.search("zzz").isEmpty)
        precondition(Share.code(from: "abcde-23456") == "ABCDE23456" && Share.code(from: "https://a.b/i/ABCDE23456") == "ABCDE23456" && Share.code(from: "abc") == nil)
        // 別々の欄の変更は両方残り、同じ欄なら手元が残る。消した欄も伝わる
        precondition(Share.merge(local: ["a": "1", "b": "9", "c": "1"], base: ["a": "1", "b": "1", "c": "1", "d": "1"], remote: ["a": "2", "b": "2", "d": "1"])
            == ["a": "2", "b": "9"])
        // 一度書き出して別の入れ物に読み込み、バックアップの往復も一緒に確かめる
        let restored = empty("restored")
        let count = try! Backup.restore(Backup.export(context), into: restored.mainContext)
        precondition(count == 13 && (try! restored.mainContext.fetchCount(FetchDescriptor<Genre>())) == 12)
        let copy = try! restored.mainContext.fetch(FetchDescriptor<Item>()).first { $0.id == sky.id }!
        precondition(copy.photo == sky.photo && copy.link == sky.link && copy.reminderDays == 1 && copy.genre?.name == "イベント")
        precondition(WebLink.url("example.com/a")?.absoluteString == "https://example.com/a" && WebLink.url("http://a.jp") != nil)
        precondition(["", "abc", "a b.com", "javascript:alert(1)", "ftp://a.com"].allSatisfy { WebLink.url($0) == nil })
        return restored
    }

    private static func picture(_ size: CGSize, _ colors: [UIColor]) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { c in
            let gradient = CGGradient(colorsSpace: nil, colors: colors.map(\.cgColor) as CFArray, locations: nil)!
            c.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            UIColor.white.withAlphaComponent(0.7).setFill()
            c.cgContext.fillEllipse(in: CGRect(x: size.width * 0.62, y: size.height * 0.16, width: size.width * 0.18, height: size.width * 0.18))
        }
    }
}
#endif
