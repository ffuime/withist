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
        shot("05-detail-wide")
        app.buttons["達成"].tap()
        XCTAssertTrue(app.buttons["達成にする"].waitForExistence(timeout: 5))
        shot("06-achieve")
        app.buttons["達成にする"].tap()
        XCTAssertTrue(app.buttons["未達成に戻す"].waitForExistence(timeout: 5))
        shot("07-detail-achieved")
        app.buttons["削除"].firstMatch.tap()
        XCTAssertTrue(app.alerts.buttons["削除"].waitForExistence(timeout: 5))
        app.alerts.buttons["削除"].tap()
        XCTAssertTrue(app.buttons["追加"].waitForExistence(timeout: 5))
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
        app.alerts.buttons["キャンセル"].tap()
        XCTAssertTrue(cafe.waitForExistence(timeout: 5))

        // 右へ払い切る → 達成
        drag(cafe, from: 0.05, to: 0.98)
        XCTAssertTrue(app.buttons["達成にする"].waitForExistence(timeout: 5))
        app.buttons["達成にする"].tap()
        XCTAssertTrue(cafe.waitForNonExistence(timeout: 5))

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
        title.typeText("Coffee without sugar")
        shot("22-add")
        app.buttons["保存"].firstMatch.tap()
        XCTAssertTrue(row("Coffee without sugar").waitForExistence(timeout: 5))
        row("Coffee without sugar").tap()
        shot("23-detail-icon")
        XCTAssertFalse(app.buttons["達成"].exists)
        app.navigationBars.buttons.firstMatch.tap()

        XCTAssertTrue(app.buttons["設定"].waitForExistence(timeout: 5))
        app.buttons["設定"].firstMatch.tap()
        XCTAssertTrue(app.buttons["ライト"].waitForExistence(timeout: 5))
        shot("24-settings-dark")
        app.buttons["ライト"].tap()
        XCTAssertTrue(app.buttons["ライト"].isSelected)
        shot("24b-settings-light")
        row("やりたい").tap()
        XCTAssertTrue(app.buttons["ジャンルを追加"].waitForExistence(timeout: 5))
        shot("25-genres")
        app.buttons["ごはん"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["ジャンルを編集"].waitForExistence(timeout: 5))
        shot("26-genre-editor")
    }
}
