import XCTest

/// Taps through the real app on the watch simulator, laid out as on the 38 mm Series 3.
final class WatchUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchEnvironment["TAMA_CANVAS"] = "136x170"
        app.launch()
        XCTAssertTrue(dock(0).waitForExistence(timeout: 20))
    }

    private func element(_ id: String) -> XCUIElement {
        return app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func dock(_ index: Int) -> XCUIElement { return element("dock.\(index)") }

    private func press(_ target: XCUIElement) {
        target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    /// Taps a point of the landscape content (170x136, crown at the bottom), as a finger would.
    /// The game redraws 25 times a second and the simulator then reports wrong frames for its buttons.
    private func tapContent(x: CGFloat, y: CGFloat) {
        let screen = app.frame
        let left = (screen.width - 136) / 2
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: left + y, dy: 170 - x)).tap()
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func expectPet(_ message: String) {
        if !dock(0).waitForExistence(timeout: 6) {
            print("SCREEN \(message)\n\(app.debugDescription)")
            shot("fail-\(message)")
            XCTFail("no pet screen: \(message)")
        }
    }

    /// Swipes the wheel one icon at a time from the heart, as a finger does.
    private func scroll(to index: Int) {
        for current in 0..<index {
            let center = CGVector(dx: 0.5, dy: 0.5)
            dock(current + 1).coordinate(withNormalizedOffset: center)
                .press(forDuration: 0.05, thenDragTo: dock(current).coordinate(withNormalizedOffset: center))
            Thread.sleep(forTimeInterval: 0.6)
        }
        XCTAssertFalse(element("settings.close").exists, "a swipe must not open anything")
        XCTAssertFalse(element("game.close").exists, "a swipe must not open anything")
    }

    func testSettingsOpenAndCloseRepeatedly() {
        shot("01-start")
        for round in 1...3 {
            scroll(to: 6)
            if round == 1 { shot("02-dock-settings") }
            press(dock(6))
            XCTAssertTrue(element("settings.close").waitForExistence(timeout: 5), "settings, round \(round)")
            if round == 1 {
                shot("03-settings-1")
                press(element("settings.pet"))
                press(element("settings.next"))
                XCTAssertTrue(element("settings.network").waitForExistence(timeout: 5))
                shot("04-settings-2")
                press(element("settings.next"))
                XCTAssertTrue(element("settings.test").waitForExistence(timeout: 5))
                shot("05-settings-3")
            }
            press(element("settings.close"))
            expectPet("settings-\(round)")
        }
        shot("06-after-settings")
    }

    func testGameOpensAndClosesWithBothModes() {
        for round in 1...2 {
            scroll(to: 2)
            press(dock(2))
            XCTAssertTrue(element("game.close").waitForExistence(timeout: 5), "game, round \(round)")
            Thread.sleep(forTimeInterval: 2)
            shot("10-balloons-\(round)")
            tapContent(x: 146, y: 16)
            XCTAssertTrue(element("card.0").waitForExistence(timeout: 5), "memory cards, round \(round)")
            Thread.sleep(forTimeInterval: 1)
            shot("11-memory-\(round)")
            tapContent(x: 24, y: 16)
            expectPet("game-\(round)")
        }
    }

    func testFeedingWithQuickTapsFillsUpAndReturns() {
        press(dock(1))
        XCTAssertTrue(element("feeding.close").waitForExistence(timeout: 5))
        shot("20-feeding")
        let pet = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.5))
        for spoonful in 0..<9 {
            pet.tap()
            if spoonful == 3 { shot("20-spoonful") }
        }
        shot("21-fed")
        XCTAssertTrue(dock(0).waitForExistence(timeout: 12), "feeding ends by itself")
    }

    func testPetReactions() {
        let pet = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.5))
        shot("30-idle")
        pet.tap()
        Thread.sleep(forTimeInterval: 0.6)
        shot("31-tap")
        Thread.sleep(forTimeInterval: 4)
        pet.press(forDuration: 0.9)
        shot("32-hug")
        Thread.sleep(forTimeInterval: 5)
        for icon in [3, 5] {
            scroll(to: icon)
            press(dock(icon))
            Thread.sleep(forTimeInterval: 0.7)
            shot("33-icon-\(icon)")
            press(dock(icon - 1))
            Thread.sleep(forTimeInterval: 1)
            if element("feeding.close").exists { press(element("feeding.close")) }
            app.terminate()
            app.launch()
            XCTAssertTrue(dock(0).waitForExistence(timeout: 20))
        }
    }

    func testButterflyVisitsAndCanBeCaught() {
        app.terminate()
        app.launchEnvironment["TAMA_BUTTERFLY"] = "1"
        app.launch()
        XCTAssertTrue(element("butterfly").waitForExistence(timeout: 20))
        Thread.sleep(forTimeInterval: 2)
        shot("50-butterfly")
        press(element("butterfly"))
        Thread.sleep(forTimeInterval: 0.6)
        shot("51-caught")
        XCTAssertFalse(element("butterfly").exists)
    }

    func testEveryOrientationKeepsSettingsReachable() {
        for turn in 1...3 {
            scroll(to: 6)
            press(dock(6))
            XCTAssertTrue(element("settings.orientation").waitForExistence(timeout: 5))
            press(element("settings.orientation"))
            Thread.sleep(forTimeInterval: 1)
            shot("40-settings-turn-\(turn)")
            press(element("settings.close"))
            expectPet("turn-\(turn)")
            Thread.sleep(forTimeInterval: 1)
            shot("41-pet-turn-\(turn)")
        }
    }
}
