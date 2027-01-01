import XCTest

/// 主な操作を見本データで通し、画面を撮る
final class WithistUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() {
        if (testRun?.failureCount ?? 0) > 0 { shot("99-failed-\(name.filter(\.isLetter))") }
    }

    private func launch(_ arguments: String...) {
        app = XCUIApplication()
        app.launchArguments = ["-demo"] + arguments
        app.launch()
    }

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 1)
        let png = XCUIScreen.main.screenshot().pngRepresentation
        if let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] {
            try? png.write(to: URL(filePath: folder).appending(path: "\(name).png"))
        }
    }

    private func row(_ title: String) -> XCUIElement {
        app.cells.containing(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
    }

    private func drag(_ element: XCUIElement, from: CGFloat, to: CGFloat) {
        element.coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: element.coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.5)))
    }

    func testListFilterAndDetail() {
        launch("-theme", "light")
        XCTAssertTrue(row("湖畔のコテージ").waitForExistence(timeout: 20))
        shot("01-wish")

        app.buttons["カフェ"].firstMatch.tap()
        XCTAssertTrue(row("川沿いの喫茶店").waitForExistence(timeout: 5))
        XCTAssertTrue(row("湖畔のコテージ").waitForNonExistence(timeout: 5))
        shot("02-chip")
        // 行のない所を払うと、達成済みと未達成が入れ替わる
        swipeBlank(from: 0.85, to: 0.15)
        XCTAssertTrue(app.buttons["達成済み"].firstMatch.wait(for: \.isSelected, toEqual: true, timeout: 5))
        swipeBlank(from: 0.15, to: 0.85)
        XCTAssertTrue(app.buttons["未達成"].firstMatch.wait(for: \.isSelected, toEqual: true, timeout: 5))
        XCTAssertTrue(row("川沿いの喫茶店").waitForExistence(timeout: 5))

        // 長押しで複数選択
        app.buttons["旅行"].firstMatch.press(forDuration: 1)
        XCTAssertTrue(row("湖畔のコテージ").waitForExistence(timeout: 5))
        XCTAssertTrue(row("川沿いの喫茶店").exists)
        app.buttons["ごはん"].firstMatch.tap()
        XCTAssertTrue(row("手打ちそば").waitForExistence(timeout: 5))
        XCTAssertFalse(row("模様替え").exists)
        shot("02b-multiple")

        // いちばん右のボタンからカテゴリの設定を開く
        let settings = app.buttons["カテゴリの設定"].firstMatch
        for _ in 0..<6 where !isOnScreen(settings) { dragChips(from: 0.9, to: 0.1) }
        shot("02c-chips-end")
        settings.tap()
        XCTAssertTrue(app.buttons["カテゴリを追加"].waitForExistence(timeout: 5))
        app.buttons["編集"].firstMatch.tap()
        shot("02d-categories-editing")
        app.buttons["閉じる"].firstMatch.tap()
        XCTAssertTrue(app.buttons["カテゴリを追加"].waitForNonExistence(timeout: 5))
        for _ in 0..<6 where !isOnScreen(app.buttons["すべて"].firstMatch) { dragChips(from: 0.1, to: 0.9) }
        app.buttons["すべて"].firstMatch.tap()

        app.buttons["並び替え"].firstMatch.tap()
        shot("03-sort")
        app.buttons["追加が古い順"].firstMatch.tap()
        app.buttons["並び替え"].firstMatch.tap()
        app.buttons["追加が新しい順"].firstMatch.tap()

        app.buttons["達成済み"].firstMatch.tap()
        XCTAssertTrue(row("花火大会").waitForExistence(timeout: 5))
        shot("04-achieved")
        app.buttons["未達成"].firstMatch.tap()

        row("湖畔のコテージ").tap()
        XCTAssertTrue(app.buttons["達成"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.tabBars.buttons["大切"].exists && app.tabBars.buttons["大切"].isHittable)
        shot("05-detail-wide")
        app.buttons["達成"].tap()
        XCTAssertTrue(app.buttons["達成にする"].waitForExistence(timeout: 5))
        shot("06-achieve")
        app.buttons["達成にする"].tap()
        XCTAssertTrue(app.buttons["未達成に戻す"].waitForExistence(timeout: 5))
        shot("07-detail-achieved")
        app.buttons["未達成に戻す"].firstMatch.tap()
        XCTAssertTrue(app.alerts.buttons["キャンセル"].waitForExistence(timeout: 5))
        shot("07b-revert")
        app.alerts.buttons["キャンセル"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 5))
        app.buttons["削除"].firstMatch.tap()
        XCTAssertTrue(app.alerts.buttons["削除"].waitForExistence(timeout: 5))
        app.alerts.buttons["削除"].tap()
        XCTAssertTrue(app.buttons["追加"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["大切"].wait(for: \.isHittable, toEqual: true, timeout: 5))
        app.buttons["達成済み"].firstMatch.tap()
        XCTAssertTrue(row("花火大会").waitForExistence(timeout: 5))
        XCTAssertFalse(row("湖畔のコテージ").exists)
    }

    func testAchieveWithPhoto() {
        launch("-theme", "light")
        XCTAssertTrue(row("星がよく見える高原").waitForExistence(timeout: 20))
        row("星がよく見える高原").tap()
        XCTAssertTrue(app.buttons["達成"].waitForExistence(timeout: 5))
        shot("30-detail-icon")
        app.buttons["達成"].tap()
        XCTAssertTrue(app.buttons["写真を添える"].waitForExistence(timeout: 5))
        app.buttons["写真を添える"].tap()
        // 選択画面は読み込みに時間がかかる。写真のマス目が出るまで待つ
        let photo = app.images.matching(NSPredicate(format: "identifier == 'PXGGridLayout-Info' OR label BEGINSWITH 'Photo, '")).firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 90))
        shot("30b-picker")
        // 選択画面は別プロセスなので、表示直後のタップが届かないことがある。届くまで押し直す
        let picked = app.buttons["写真を外す"]
        for _ in 0..<4 where !picked.exists {
            if photo.exists { photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
            _ = picked.waitForExistence(timeout: 15)
        }
        XCTAssertTrue(picked.exists)
        shot("31-photo-selected")
        app.buttons["切り抜く"].firstMatch.tap()
        XCTAssertTrue(app.buttons["完了"].waitForExistence(timeout: 5))
        shot("31b-crop")
        Thread.sleep(forTimeInterval: 2)
        shot("31b2-crop-idle")
        app.buttons["4:3"].tap()
        Thread.sleep(forTimeInterval: 1)
        app.buttons["16:9"].tap()
        Thread.sleep(forTimeInterval: 1)
        app.buttons["4:3"].tap()
        Thread.sleep(forTimeInterval: 1)
        app.descendants(matching: .any)["切り抜く写真"].firstMatch.pinch(withScale: 2, velocity: 1)
        shot("31c-crop-zoomed")
        app.buttons["完了"].tap()
        XCTAssertTrue(app.buttons["完了"].waitForNonExistence(timeout: 5))
        shot("31d-cropped")
        app.buttons["達成にする"].tap()
        XCTAssertTrue(app.buttons["未達成に戻す"].waitForExistence(timeout: 5))
        shot("32-detail-photo")
    }

    func testSwipes() {
        launch("-theme", "light")
        let cafe = row("川沿いの喫茶店")
        XCTAssertTrue(cafe.waitForExistence(timeout: 20))

        drag(cafe, from: 0.3, to: 0.65)
        XCTAssertTrue(app.buttons["編集"].waitForExistence(timeout: 5))
        shot("10-swipe-right")
        app.buttons["編集"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["編集"].waitForExistence(timeout: 5))
        shot("11-edit")
        app.buttons["閉じる"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["編集"].waitForNonExistence(timeout: 5))

        // 左へ払い切る → 確認 → キャンセルなら残る
        drag(cafe, from: 0.95, to: 0.02)
        XCTAssertTrue(app.alerts.buttons["キャンセル"].waitForExistence(timeout: 5))
        shot("12-delete")
        XCTAssertFalse(cafe.exists, "払いきった行は端まで動いて消える")
        app.alerts.buttons["キャンセル"].tap()
        XCTAssertTrue(cafe.waitForExistence(timeout: 5), "やめたら戻る")
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 5))
        shot("12b-delete-cancelled")

        // 右へ払い切って、達成せずに閉じても戻る
        drag(cafe, from: 0.05, to: 0.98)
        XCTAssertTrue(app.buttons["達成にする"].waitForExistence(timeout: 5))
        XCTAssertFalse(cafe.exists)
        app.buttons["閉じる"].firstMatch.tap()
        XCTAssertTrue(cafe.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["達成にする"].waitForNonExistence(timeout: 5))

        // 右へ払い切る → 達成
        drag(cafe, from: 0.05, to: 0.98)
        XCTAssertTrue(app.buttons["達成にする"].waitForExistence(timeout: 5))
        app.buttons["達成にする"].tap()
        XCTAssertTrue(cafe.waitForNonExistence(timeout: 5))

        // 長押しのメニューからカテゴリを変える
        row("気球に乗る").press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["カテゴリを変更"].waitForExistence(timeout: 5))
        shot("13-menu")
        // 出たばかりのメニューにはタップが届かないことがある。次の段が出るまで押し直す
        let fun = app.buttons.matching(NSPredicate(format: "label == '遊び'"))
        func shown() -> XCUIElement? { fun.allElementsBoundByIndex.last { isOnScreen($0) } }
        for _ in 0..<4 where shown() == nil {
            app.buttons["カテゴリを変更"].tap()
            Thread.sleep(forTimeInterval: 1.5)
        }
        shown()?.tap()
        XCTAssertTrue(app.buttons["カテゴリを変更"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.images["遊び"].firstMatch.exists || row("遊び").exists)

        drag(row("模様替え"), from: 0.95, to: 0.02)
        app.alerts.buttons["削除"].tap()
        XCTAssertTrue(row("模様替え").waitForNonExistence(timeout: 5))
    }

    func testAddPreciousAndSettings() {
        // 起動引数は設定の保存より優先されるので、ここでは付けずに実際に切り替える
        launch()
        XCTAssertTrue(row("湖畔のコテージ").waitForExistence(timeout: 20))
        app.buttons["設定"].firstMatch.tap()
        XCTAssertTrue(app.buttons["ダーク"].waitForExistence(timeout: 5))
        app.buttons["ダーク"].tap()
        XCTAssertTrue(app.buttons["ダーク"].isSelected)
        app.buttons["閉じる"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["設定"].waitForNonExistence(timeout: 5))
        shot("20-wish-dark")
        app.tabBars.buttons["大切"].tap()
        XCTAssertTrue(row("えびアレルギー").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["達成済み"].exists)
        shot("21-precious-dark")

        app.buttons["追加"].firstMatch.tap()
        let title = app.textFields["大切なこと"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
        shot("22-add")
        title.typeText("Coffee without sugar")
        app.swipeUp()
        app.buttons["リンクを追加"].firstMatch.tap()
        app.textFields["リンク"].typeText("bad")
        XCTAssertFalse(app.buttons["保存"].firstMatch.isEnabled)
        app.textFields["リンク"].typeText(".example.com/coffee")
        XCTAssertTrue(app.buttons["保存"].firstMatch.isEnabled)
        shot("22b-link")
        app.buttons["保存"].firstMatch.tap()
        XCTAssertTrue(row("Coffee without sugar").waitForExistence(timeout: 5))
        row("Coffee without sugar").tap()
        XCTAssertTrue(app.buttons["bad.example.com"].exists || app.links["bad.example.com"].exists)
        shot("23-detail-icon")
        XCTAssertFalse(app.buttons["達成"].exists)
        app.navigationBars.buttons.firstMatch.tap()

        // 戻る動きが終わるまで待つ
        XCTAssertTrue(app.tabBars.buttons["大切"].wait(for: \.isHittable, toEqual: true, timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        app.buttons["設定"].firstMatch.tap()
        XCTAssertTrue(app.buttons["ライト"].waitForExistence(timeout: 5))
        shot("24-settings-dark")
        app.buttons["ライト"].tap()
        XCTAssertTrue(app.buttons["ライト"].isSelected)
        shot("24b-settings-light")
        row("やりたい").tap()
        XCTAssertTrue(app.buttons["カテゴリを追加"].waitForExistence(timeout: 5))
        shot("25-genres")
        app.buttons["ごはん"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["編集"].waitForExistence(timeout: 5))
        shot("26-genre-editor")
        let search = app.textFields["アイコンを検索"]
        for _ in 0..<3 where !search.isHittable { app.swipeUp(velocity: .slow) }
        search.tap()
        search.typeText("ramen")
        XCTAssertTrue(app.buttons["ラーメン"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["コーヒー"].exists)
        shot("27-icon-search")
        // 候補が1つだと、行全体が1つのボタンとして見えることがある
        let ramen = app.buttons["ラーメン"]
        if ramen.frame.width < 100 { ramen.tap() } else {
            ramen.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 40, dy: 43)).tap()
        }
        app.buttons["保存"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["編集"].waitForNonExistence(timeout: 5))
        shot("28-icon-changed")
    }

    func testSearch() {
        launch("-theme", "light")
        XCTAssertTrue(row("湖畔のコテージ").waitForExistence(timeout: 20))
        app.buttons["検索"].firstMatch.tap()
        let field = app.textFields["やりたいを検索"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["9件"].waitForExistence(timeout: 5))
        shot("40-search")
        field.tap()
        field.typeText("EXAMPLE")
        XCTAssertTrue(app.staticTexts["1件"].waitForExistence(timeout: 5))
        XCTAssertTrue(row("屋上のプラネタリウム").exists)
        shot("41-search-word")
        app.buttons["入力を消す"].tap()
        app.buttons["達成済み"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["2件"].waitForExistence(timeout: 5))
        app.buttons["達成済み"].firstMatch.tap()
        app.buttons["場所あり"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["2件"].waitForExistence(timeout: 5))
        app.buttons["カフェ"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["1件"].waitForExistence(timeout: 5))
        shot("42-search-filter")
        row("川沿いの喫茶店").tap()
        XCTAssertTrue(app.buttons["達成"].waitForExistence(timeout: 5))
    }

    func testDraw() {
        launch("-theme", "light")
        XCTAssertTrue(row("湖畔のコテージ").waitForExistence(timeout: 20))
        // 「大切」の長押しでは開かない
        app.tabBars.buttons["大切"].press(forDuration: 1.2)
        XCTAssertFalse(app.buttons["抽選する"].waitForExistence(timeout: 2))
        app.tabBars.buttons["やりたい"].press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["抽選する"].waitForExistence(timeout: 5))
        shot("50-draw")
        app.buttons["抽選する"].tap()
        XCTAssertTrue(app.buttons["詳細を見る"].waitForExistence(timeout: 10))
        shot("51-draw-result")
        app.buttons["カフェ"].firstMatch.tap()
        XCTAssertTrue(app.buttons["抽選する"].waitForExistence(timeout: 5))
        app.buttons["抽選する"].tap()
        XCTAssertTrue(app.buttons["詳細を見る"].waitForExistence(timeout: 10))
        app.buttons["詳細を見る"].tap()
        XCTAssertTrue(app.buttons["達成"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["川沿いの喫茶店"].firstMatch.exists)
    }

    /// 日付を入れると本当に通知が届き、押すとその項目が開く
    func testReminder() {
        launch("-theme", "light", "-demoReminder", "3")
        XCTAssertTrue(row("湖畔のコテージ").waitForExistence(timeout: 20))
        app.buttons["追加"].firstMatch.tap()
        let title = app.textFields["やりたいこと"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
        title.typeText("Picnic day")
        app.swipeUp()
        app.swipeUp()
        app.switches["予定日"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.alerts.buttons.matching(NSPredicate(format: "label IN {'Allow', '許可'}")).firstMatch
        XCTAssertTrue(allow.waitForExistence(timeout: 10))
        allow.tap()
        app.swipeUp()
        shot("60-date")
        app.buttons["保存"].firstMatch.tap()
        XCTAssertTrue(row("Picnic day").waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        let banner = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Picnic day'")).firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 200))
        shot("61-notification")
        banner.tap()
        XCTAssertTrue(app.buttons["達成"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Picnic day"].firstMatch.exists)
        shot("62-opened")
    }

    /// もう1人がサーバーの向こうにいるつもりで、共有をひと通り確かめる。手元で server を動かしておく
    func testShare() throws {
        let server = "http://127.0.0.1:8787"
        func call(_ method: String, _ path: String, token: String = "", body: Any? = nil, raw: Data? = nil) throws -> Data {
            var request = URLRequest(url: URL(string: "\(server)/\(path)")!)
            request.httpMethod = method
            request.httpBody = try raw ?? body.map { try JSONSerialization.data(withJSONObject: $0) }
            if !token.isEmpty { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
            var result: Result<Data, Error> = .success(Data())
            let done = expectation(description: path)
            URLSession.shared.dataTask(with: request) { data, response, error in
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                result = status == 200 ? .success(data ?? Data()) : .failure(error ?? NSError(domain: "\(method) \(path)", code: status))
                done.fulfill()
            }.resume()
            wait(for: [done], timeout: 20)
            return try result.get()
        }
        func object(_ data: Data) throws -> [String: Any] { try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any]) }

        launch("-theme", "light", "-server", server, "-profile.name", "Sora")
        XCTAssertTrue(row("湖畔のコテージ").waitForExistence(timeout: 20))
        app.buttons["設定"].firstMatch.tap()
        XCTAssertTrue(row("グループ").waitForExistence(timeout: 5))
        row("グループ").tap()
        XCTAssertTrue(app.buttons["グループを作る"].waitForExistence(timeout: 5))
        shot("70-share")
        app.buttons["グループを作る"].tap()
        XCTAssertTrue(app.alerts.buttons["全部共有する"].waitForExistence(timeout: 5))
        shot("71-share-all")
        app.alerts.buttons["全部共有する"].tap()
        XCTAssertTrue(app.buttons["招待する"].waitForExistence(timeout: 15))
        app.buttons["招待する"].tap()
        let codeText = app.staticTexts["invite-code"]
        XCTAssertTrue(codeText.waitForExistence(timeout: 5))
        shot("72-invite")
        let code = codeText.label.replacingOccurrences(of: "-", with: "")

        // もう1人が参加して、全部受け取る
        let me: [String: Any] = ["id": UUID().uuidString, "name": "Hana", "icon": "cat", "tint": "pink"]
        let token = try XCTUnwrap(object(call("POST", "join", body: ["code": code, "me": me]))["token"] as? String)
        var records: [String: (rev: Int, type: String, data: [String: String]?)] = [:], rev = 0
        func sync(_ changes: [[String: Any]] = []) throws {
            let reply = try object(call("POST", "sync", token: token, body: ["since": rev, "me": me, "changes": changes]))
            for r in try XCTUnwrap(reply["records"] as? [[String: Any]]) {
                let data = try (r["data"] as? String).map { try XCTUnwrap(JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: String]) }
                records[r["id"] as! String] = (r["rev"] as! Int, r["type"] as! String, data)
            }
            if !changes.isEmpty { XCTAssertEqual((reply["accepted"] as? [String])?.count, changes.count) }
            rev = reply["rev"] as! Int
            // 自分が送ったものは返ってこないので、控えに入れる
            for c in changes {
                let data = try (c["data"] as? String).map { try XCTUnwrap(JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: String]) }
                records[c["id"] as! String] = (rev, c["type"] as! String, data)
            }
        }
        func text(_ fields: [String: String]?) throws -> Any {
            try fields.map { String(decoding: try JSONSerialization.data(withJSONObject: $0), as: UTF8.self) } ?? NSNull()
        }
        func find(_ title: String) -> (id: String, rev: Int, data: [String: String])? {
            records.first { $0.value.data?["title"] == title }.map { ($0.key, $0.value.rev, $0.value.data!) }
        }
        func until(_ what: String, _ condition: () -> Bool) throws {
            for _ in 0..<20 {
                try sync()
                if condition() { return }
                Thread.sleep(forTimeInterval: 1)
            }
            XCTFail(what)
        }
        try until("13件が届く") { records.values.filter { $0.type == "item" && $0.data != nil }.count == 13 }
        let sky = try XCTUnwrap(find("屋上のプラネタリウム"))
        let photo = try call("GET", "photos/\(try XCTUnwrap(sky.data["photo"]))", token: token)
        XCTAssertNotNil(Data(base64Encoded: photo).flatMap(UIImage.init))

        // 相手の追加・変更・削除が届く。カテゴリ名が同じものは1つのまま
        let room = try XCTUnwrap(find("模様替え")), soba = try XCTUnwrap(find("手打ちそばを自分たちで打ってみる体験教室"))
        var edited = soba.data
        edited["title"] = "Soba class"
        let added = ["kind": "wish", "title": "Hana's picnic", "memo": "sandwiches", "author": me["id"] as! String, "created": "999999999",
                     "updated": "999999999", "yearly": "0", "photo": sky.data["photo"]!]
        try sync([["id": UUID().uuidString, "type": "item", "base": 0, "data": text(added)],
                  ["id": soba.id, "type": "item", "base": soba.rev, "data": text(edited)],
                  ["id": room.id, "type": "item", "base": room.rev, "data": text(nil)]])
        app.buttons["閉じる"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Hana"].waitForExistence(timeout: 20))
        shot("73-members")
        app.navigationBars["共有"].buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["閉じる"].waitForExistence(timeout: 5))
        app.buttons["閉じる"].firstMatch.tap()
        XCTAssertTrue(row("Hana's picnic").waitForExistence(timeout: 20))
        XCTAssertTrue(row("Hanaが追加").exists)
        XCTAssertTrue(row("Soba class").exists)
        XCTAssertFalse(row("模様替え").exists)
        shot("74-shared-list")

        // こちらの操作も相手に届く。自分だけにすると、相手からは消える
        row("川沿いの喫茶店").press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["自分だけにする"].waitForExistence(timeout: 5))
        shot("75-menu-private")
        for _ in 0..<4 where app.buttons["自分だけにする"].exists {
            app.buttons["自分だけにする"].tap()
            _ = app.buttons["自分だけにする"].waitForNonExistence(timeout: 3)
        }
        try until("自分だけにした項目が消える") { find("川沿いの喫茶店") == nil }
        XCTAssertTrue(row("川沿いの喫茶店").exists)
        shot("76-private-row")
        drag(row("Hana's picnic"), from: 0.05, to: 0.98)
        XCTAssertTrue(app.buttons["達成にする"].waitForExistence(timeout: 5))
        app.buttons["達成にする"].tap()
        try until("達成が届く") { find("Hana's picnic")?.data["achieved"] != nil }

        // 開いている詳細を相手が消したら、一覧に戻る
        row("星がよく見える高原").tap()
        XCTAssertTrue(app.buttons["達成"].waitForExistence(timeout: 5))
        let star = try XCTUnwrap(find("星がよく見える高原"))
        try sync([["id": star.id, "type": "item", "base": star.rev, "data": text(nil)]])
        XCTAssertTrue(app.buttons["追加"].waitForExistence(timeout: 20))
        XCTAssertTrue(row("星がよく見える高原").waitForNonExistence(timeout: 5))

        // 抜けても、項目は手元に残る
        app.buttons["設定"].firstMatch.tap()
        XCTAssertTrue(row("グループ").waitForExistence(timeout: 5))
        row("グループ").tap()
        XCTAssertTrue(app.buttons["グループから抜ける"].waitForExistence(timeout: 5))
        app.buttons["グループから抜ける"].tap()
        XCTAssertTrue(app.alerts.buttons["抜ける"].waitForExistence(timeout: 5))
        app.alerts.buttons["抜ける"].tap()
        XCTAssertTrue(app.buttons["グループを作る"].waitForExistence(timeout: 15))

        // コードを入れて、同じグループに入り直す。手元に残った控えと、グループの項目が二重にならない
        let now = try XCTUnwrap(object(call("POST", "code", token: token))["code"] as? String)
        let field = app.textFields["招待コード"]
        field.tap()
        field.typeText(now)
        app.buttons["参加する"].tap()
        XCTAssertTrue(app.alerts.buttons["自分だけのままにする"].waitForExistence(timeout: 5))
        app.alerts.buttons["自分だけのままにする"].tap()
        XCTAssertTrue(app.staticTexts["Hana"].waitForExistence(timeout: 20))
        app.navigationBars["共有"].buttons.firstMatch.tap()
        app.buttons["閉じる"].firstMatch.tap()
        XCTAssertTrue(row("Soba class").waitForExistence(timeout: 10))
        try until("グループの項目はそのまま") { find("Soba class") != nil && find("湖畔のコテージ") != nil && find("川沿いの喫茶店") == nil }
        XCTAssertEqual(app.cells.containing(NSPredicate(format: "label CONTAINS '湖畔のコテージ'")).count, 1)
        shot("78-rejoined")

        // 招待のリンクを開くと、コードが入った参加の画面が出る(アプリは見本データで起動し直す)
        app.open(URL(string: "withist://join/\(now)")!)
        XCTAssertTrue(app.buttons["参加する"].waitForExistence(timeout: 20))
        XCTAssertEqual(app.textFields["招待コード"].value as? String, now)
        shot("77-join")
    }

    /// 画面の外にある要素に isHittable を聞くと失敗になるので、位置で確かめる
    private func isOnScreen(_ element: XCUIElement) -> Bool {
        element.exists && !element.frame.isEmpty && app.frame.contains(element.frame)
    }

    private func dragChips(from: CGFloat, to: CGFloat) {
        app.coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.162))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.162)))
    }

    private func swipeBlank(from: CGFloat, to: CGFloat) {
        app.coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.66))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.66)))
    }
}
