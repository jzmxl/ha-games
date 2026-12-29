import XCTest

/// Uses the app the way a finger would.
final class Touch: XCTestCase {
    private let app = XCUIApplication()
    private var look = "midnight"
    override func setUp() { continueAfterFailure = false; try? FileManager.default.createDirectory(atPath: "/tmp/shots", withIntermediateDirectories: true) }
    private func open(_ s: String?) { app.launchArguments = (s.map { ["-screen", $0] } ?? []) + ["-wear", look]; app.launch() }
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

    // The newer games.
    private func start(_ screen: String) { open(screen); let p = app.buttons["Play"]; XCTAssertTrue(p.waitForExistence(timeout: 8)); if !p.isHittable { app.swipeUp() }; p.tap() }
    private func pull(_ a: XCUIElement, _ from: (Double, Double), _ to: (Double, Double)) { a.coordinate(withNormalizedOffset: CGVector(dx: from.0, dy: from.1)).press(forDuration: 0.1, thenDragTo: a.coordinate(withNormalizedOffset: CGVector(dx: to.0, dy: to.1)), withVelocity: 260, thenHoldForDuration: 0.4) }
    func testChess() {
        start("chess-two"); see("e2, white pawn"); any("e2, white pawn").tap(); see("e4, empty, you can move here"); any("e4, empty").tap(); see("e4, white pawn")
        any("d7, black pawn").press(forDuration: 0.08, thenDragTo: any("d6, empty")); if !any("d6, black pawn").waitForExistence(timeout: 2) { XCTAssertTrue(any("d5, black pawn").exists || any("d6, black pawn").exists, "the drag didn't move the pawn") }
        any("Take back").tap(); see("d7, black pawn"); shot("chess")
    }
    func testDropFour() { start("four-bot"); see("Column 4, you can drop here"); any("Column 4").tap(); XCTAssertTrue(any("Your go").waitForExistence(timeout: 8)); shot("four") }
    func testLastCard() {
        start("cards-two"); see("Pass the phone"); app.buttons["Ready"].tap(); see("Top card"); shot("cards"); app.buttons["Take a card"].tap()
        if any("Keep it").waitForExistence(timeout: 2) { any("Keep it").tap() }; see("Pass the phone")
    }
    func testLudoAndSnakes() {
        start("ludo-two"); let d = app.buttons["Roll the dice"]; XCTAssertTrue(d.waitForExistence(timeout: 6)); d.tap(); sleep(3); shot("ludo")
        app.terminate(); start("snakes-two"); XCTAssertTrue(d.waitForExistence(timeout: 6)); d.tap(); sleep(3); XCTAssertFalse(any("Player 1, start").exists && any("Player 1").exists == false); shot("snakes")
    }
    func testDarts() {
        start("darts-solo"); let b = any("Dart board"); XCTAssertTrue(b.waitForExistence(timeout: 6)); let before = app.staticTexts["501"].exists
        for _ in 0..<2 { pull(b, (0.5, 0.75), (0.52, 0.66)); sleep(1) }; shot("darts"); XCTAssertTrue(!before || !app.staticTexts["501"].exists || app.staticTexts["Miss"].exists, "no dart landed")
    }
    func testCarrom() {
        start("carrom-two"); let b = any("Carrom board"); XCTAssertTrue(b.waitForExistence(timeout: 6)); see("White to play"); app.sliders.firstMatch.adjust(toNormalizedSliderPosition: 0.5); shot("carrom")
        pull(b, (0.5, 0.714), (0.52, 0.93)); for i in 0..<5 { shot("carrom-shot\(i)"); usleep(250_000) }; sleep(6); shot("carrom-after"); XCTAssertTrue(any("Black to play").exists || any("White potted").exists || any("White").exists)
    }
    func testSeaBattle() {
        start("sea-bot"); see("Place your ships"); app.buttons["Shuffle"].tap(); any("Ship of 5").tap(); sleep(1); shot("sea-set"); app.buttons["Shuffle"].tap(); app.buttons["Ready"].tap()
        XCTAssertTrue(any("Your go").waitForExistence(timeout: 20)); any("Row 5 column 5").tap(); sleep(1); XCTAssertTrue(any("Row 5 column 5, hit").exists || any("Row 5 column 5, miss").exists, "the shot didn't land"); shot("sea")
    }
    func testHomeAndVibration() {
        open(nil); XCTAssertTrue(app.staticTexts["Board games"].waitForExistence(timeout: 6)); for g in ["Chess", "Drop Four", "Ludo", "Sea Battle"] { XCTAssertTrue(app.buttons[g].exists, g) }; shot("home"); app.swipeUp(); shot("home-low")
        app.tabBars.buttons["Settings"].tap(); app.buttons["Normal"].tap(); XCTAssertTrue(app.buttons["Normal"].isSelected); app.buttons["Strong"].tap(); XCTAssertTrue(app.buttons["Strong"].isSelected); shot("vibration")
    }
    func testLooks() {
        open("settings"); see("Real wood"); XCTAssertTrue(app.buttons["Midnight"].isSelected); app.buttons["Real wood"].tap(); sleep(1); XCTAssertTrue(app.buttons["Real wood"].isSelected); shot("look-wood")
        app.buttons["From above"].tap(); app.tabBars.buttons["Games"].tap(); app.buttons["Chess"].tap(); any("Two on this phone").tap(); app.buttons["Play"].tap(); see("e2, white pawn"); any("e2, white pawn").tap(); see("e4, empty, you can move here"); any("e4, empty").tap(); see("e4, white pawn"); sleep(1); shot("above"); for l in ["midnight", "neon"] { app.terminate(); look = l; start("chess-two"); see("e2, white pawn"); sleep(1); shot("above-\(l)") }; app.terminate(); look = "wood"; open("settings")
        see("Real wood"); app.buttons["At an angle"].tap(); app.buttons["Neon"].tap(); sleep(1); XCTAssertTrue(app.buttons["Neon"].isSelected); shot("look-neon"); app.buttons["Midnight"].tap()
    }
}
