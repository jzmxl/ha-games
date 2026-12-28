import XCTest

/// Uses the app the way a finger would.
final class Touch: XCTestCase {
    private let app = XCUIApplication()
    override func setUp() { continueAfterFailure = false; try? FileManager.default.createDirectory(atPath: "/tmp/shots", withIntermediateDirectories: true) }
    private func open(_ s: String?) { app.launchArguments = s.map { ["-screen", $0] } ?? []; app.launch() }
    private func shot(_ n: String) { try? XCUIScreen.main.screenshot().image.jpegData(compressionQuality: 0.8)?.write(to: URL(fileURLWithPath: "/tmp/shots/t-\(n).jpg")) }
    private func any(_ text: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH[c] %@", text)).firstMatch }
    private func see(_ text: String, _ secs: Double = 6, _ line: UInt = #line) { XCTAssertTrue(any(text).waitForExistence(timeout: secs), "didn't see \(text)", line: line) }

    func testCheckersTapAndDrag() {
        open(nil)
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Checkers'")).firstMatch.tap()
        any("Play the bot").tap(); app.buttons["Play"].tap()
        see("Row 6 column 1, your piece"); any("Row 6 column 1, your piece").tap()
        see("Row 5 column 2, empty, you can move here"); any("Row 5 column 2, empty").tap()
        see("Row 5 column 2, your piece"); XCTAssertTrue(app.staticTexts["Your go"].waitForExistence(timeout: 6) || any("Your go").exists)
        any("Row 7 column 2, your piece").press(forDuration: 0.08, thenDragTo: any("Row 6 column 1, empty"))
        if !any("Row 6 column 1, your piece").waitForExistence(timeout: 2) { shot("checkers"); XCTAssertTrue(any("Your go. You have to jump").exists, "the drag didn't move the piece") }
        shot("checkers")
    }
    func testNoughtsAgainstBot() {
        open("daily"); see("Your go"); app.navigationBars.buttons.firstMatch.tap(); XCTAssertTrue(app.staticTexts["Games"].waitForExistence(timeout: 4))
        app.terminate(); open("noughts-setup"); app.buttons["Classic"].tap(); app.swipeUp(); app.buttons["Play"].tap()
        see("row 2 column 2, empty"); any("row 2 column 2, empty").tap(); see("row 2 column 2, cross"); see("Your go"); shot("noughts")
    }
    func testTumblePull() {
        open("tumble"); sleep(3)
        let before = app.staticTexts["0"]; XCTAssertTrue(before.exists)
        for (y, to) in [(0.52, 0.98), (0.47, 0.02), (0.56, 0.98), (0.50, 0.02), (0.60, 0.98), (0.44, 0.02)] {
            let x = to > 0.5 ? 0.56 : 0.44
            app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: to, dy: y + 0.06)), withVelocity: 160, thenHoldForDuration: 0.4)
            if app.staticTexts["1"].waitForExistence(timeout: 2.5) { shot("tumble"); return }
            if any("Timber").exists { shot("tumble-fell"); any("Stack it again").tap(); sleep(1) }
        }
        shot("tumble"); XCTFail("no block came out")
    }
    func testTumbleFalls() {
        open("tumble"); sleep(3)
        for i in 0..<14 where any("Steady").exists || any("Wobbling").exists || any("Tower:").exists {
            let l = i % 2 == 0
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62 - Double(i % 5) * 0.03)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: l ? 0.99 : 0.01, dy: 0.64)), withVelocity: 2600, thenHoldForDuration: 0.1)
            if i == 12 { shot("tumble-shaky") }
        }
        if any("Timber").waitForExistence(timeout: 3) { sleep(2); shot("tumble-fell") }
    }
    func testWordTiles() {
        open("word-demo"); see("T, 1 points")
        let spot = any("Empty, row 11, column 8"); see("Empty, row 11, column 8")
        // The tile floats above the finger, so let go a little below the square.
        let to = spot.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 0, dy: 46))
        any("T, 1 points").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.08, thenDragTo: to)
        see("Your T, row 11, column 8"); shot("words-drag")
        any("G, 3 points").tap(); any("Empty, row 11, column 9").tap(); see("Your G, row 11, column 9")
        any("Your T, row 11, column 8").tap(); see("Empty, row 11, column 8"); shot("words-tap")
        any("B, row 7, column 4").tap(); see("What", 5); shot("words-meaning")
    }
    func testHuePicks() {
        open("hue-question"); let g = app.buttons["Green"]; XCTAssertTrue(g.waitForExistence(timeout: 5)); XCTAssertFalse(g.isSelected); g.tap(); XCTAssertTrue(g.isSelected); shot("hue")
    }
    func testStartATable() {
        open("online"); app.buttons["Start a table"].tap(); see("Jamal (you)", 12); see("Share link"); shot("table")
        app.buttons["Share link"].tap(); sleep(3); shot("share")
    }
}
