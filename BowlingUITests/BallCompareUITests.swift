import XCTest

/// Compare sorts by every column (#31), run on an iPhone SE to be the done check: each
/// column shows through the Columns menu, its header sorts high to low, then low to high.
/// Then the grid stays on screen at larger text sizes, with every column it allows on.
final class BallCompareUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// The demo's order for each column, high to low then low to high, on the owner's
    /// games: Phaze II 8 games, Spare Plastic 1 game with only a spare figure, Hy-Road none.
    /// Blanks go last both ways, A to Z.
    private let expected: [(title: String, high: [String], low: [String])] = [
        ("Average", ["Phaze II", "Hy-Road", "Spare Plastic"], ["Phaze II", "Hy-Road", "Spare Plastic"]),
        ("Strike %", ["Phaze II", "Hy-Road", "Spare Plastic"], ["Phaze II", "Hy-Road", "Spare Plastic"]),
        ("Spare %", ["Spare Plastic", "Phaze II", "Hy-Road"], ["Phaze II", "Spare Plastic", "Hy-Road"]),
        ("Games", ["Phaze II", "Spare Plastic", "Hy-Road"], ["Hy-Road", "Spare Plastic", "Phaze II"]),
        ("First ball", ["Phaze II", "Hy-Road", "Spare Plastic"], ["Phaze II", "Hy-Road", "Spare Plastic"]),
    ]

    @MainActor
    func testSortsByEveryColumn() throws {
        let app = launch()
        XCTAssertEqual(rows(app).count, 3, "The demo's active balls changed")
        // Off the default Average sort, so each column's first tap starts high to low.
        header("Ball", in: app).tap()
        XCTAssertEqual(names(app), ["Hy-Road", "Phaze II", "Spare Plastic"])

        // Compact width starts on Average, Strike % and Spare %, all an SE fits; Games and
        // First ball each take Spare %'s place.
        for (title, high, low) in expected {
            if title == "Games" { toggleColumn("Spare %", in: app); toggleColumn("Games", in: app) }
            if title == "First ball" { toggleColumn("Games", in: app); toggleColumn("First ball", in: app) }
            let header = self.header(title, in: app)
            XCTAssertTrue(waitUntilHittable(header), "\(title) header isn't on screen")

            header.tap()
            XCTAssertEqual(header.value as? String, "Sorted high to low", title)
            XCTAssertEqual(names(app), high, "\(title) high to low")

            header.tap()
            XCTAssertEqual(header.value as? String, "Sorted low to high", title)
            XCTAssertEqual(names(app), low, "\(title) low to high")
        }

        // Hiding the sorted column sorts by Average again.
        toggleColumn("First ball", in: app)
        XCTAssertEqual(header("Average", in: app).value as? String, "Sorted high to low")

        header("Ball", in: app).tap()
        XCTAssertEqual(names(app), ["Hy-Road", "Phaze II", "Spare Plastic"])
        header("Ball", in: app).tap()
        XCTAssertEqual(names(app), ["Spare Plastic", "Phaze II", "Hy-Road"])
    }

    /// With Games and First ball turned on too where the Columns menu allows, every row
    /// and header stays inside the screen: the grid at the default size (three columns),
    /// at xxLarge and xxxLarge (two), and cards at an accessibility size.
    @MainActor
    func testFitsTheScreenAtEachTextSize() throws {
        for size in [nil, "UICTContentSizeCategoryXXL", "UICTContentSizeCategoryXXXL",
                     "UICTContentSizeCategoryAccessibilityL"] {
            let app = launch(textSize: size)
            toggleColumn("Games", in: app)
            toggleColumn("First ball", in: app)
            let screen = app.windows.firstMatch.frame
            let elements = app.buttons.matching(identifier: "compare.row").allElementsBoundByIndex
                + app.buttons.matching(identifier: "compare.header").allElementsBoundByIndex
            XCTAssertGreaterThanOrEqual(elements.count, 3, size ?? "default")
            if size == nil { XCTAssertEqual(app.buttons.matching(identifier: "compare.header").count, 4, "Ball and three columns") }
            for element in elements where element.exists {
                XCTAssertGreaterThanOrEqual(element.frame.minX, screen.minX, "\(element.label) at \(size ?? "default")")
                XCTAssertLessThanOrEqual(element.frame.maxX, screen.maxX, "\(element.label) at \(size ?? "default")")
            }
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "Compare at \(size ?? "default")"
            shot.lifetime = .keepAlways
            add(shot)
            app.terminate()
        }
    }

    @MainActor
    private func launch(textSize: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        // English, US numbers: the labels below read "196.5" and "Sorted high to low".
        app.launchArguments = ["-uiTesting", "-demoStore", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if let textSize { app.launchArguments += ["-UIPreferredContentSizeCategoryName", textSize] }
        app.launch()

        app.tabBars.buttons["Arsenal"].tap()
        let compare = app.navigationBars.buttons["Compare"]
        XCTAssertTrue(compare.waitForExistence(timeout: 30))
        XCTAssertTrue(waitUntilHittable(compare))
        compare.tap()
        XCTAssertTrue(app.navigationBars["Compare"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons.matching(identifier: "compare.row").firstMatch.waitForExistence(timeout: 15))
        return app
    }

    /// The rows' ball names, top to bottom.
    @MainActor
    private func names(_ app: XCUIApplication) -> [String] {
        rows(app).map { String($0.split(separator: ",")[0]) }
    }

    /// The rows' labels, top to bottom: "Phaze II, 12 games, Average 196.5 over 10, ...".
    @MainActor
    private func rows(_ app: XCUIApplication) -> [String] {
        app.buttons.matching(identifier: "compare.row").allElementsBoundByIndex.map(\.label)
    }

    @MainActor
    private func toggleColumn(_ title: String, in app: XCUIApplication) {
        app.navigationBars.buttons["Columns"].tap()
        // The menu's toggle, not the column's header of the same name.
        let item = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != 'compare.header'", title)).firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 5), "No \(title) in the Columns menu")
        if item.isEnabled { item.tap() }
        // A menu toggle can leave the menu open; a tap on the title closes it.
        if item.exists, item.isHittable {
            app.navigationBars["Compare"].staticTexts["Compare"].tap()
        }
    }

    @MainActor
    private func header(_ title: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@ AND identifier == 'compare.header'", title)).firstMatch
    }

    @MainActor
    private func waitUntilHittable(_ element: XCUIElement) -> Bool {
        let hittable = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: element)
        return XCTWaiter().wait(for: [hittable], timeout: 15) == .completed
    }
}
