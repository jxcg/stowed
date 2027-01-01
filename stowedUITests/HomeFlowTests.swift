import XCTest

// Each flow does one job, asserts only what it set up, and leaves
// no cleanup behind: names carry a unique suffix, so leftovers from earlier runs
// cannot break a later run. The logic under the screens is covered by the unit
// tests in stowedTests; these cover what only a running app can.
final class HomeFlowTests: XCTestCase {

    @MainActor
    func testKeepsakeSurvivesRelaunchAndReopensFromArchive() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-tripsView", "journey"]
        app.launch()
        let names = createTripWithBagAndItem(app)
        app.buttons["BackButton"].tap()
        app.buttons["I’m back home"].tap()
        app.buttons["Save keepsake"].tap()
        XCTAssertTrue(app.buttons["What I packed"].waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        app.buttons["All trips"].tap()
        app.searchFields.firstMatch.tap()
        app.searchFields.firstMatch.typeText(names.trip)
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", names.trip)).firstMatch.tap()
        app.buttons["What I packed"].tap()
        XCTAssertTrue(app.staticTexts["\(names.item) × 1"].waitForExistence(timeout: 5))
        app.buttons["BackButton"].tap()
        app.buttons["Reopen trip"].tap()
        XCTAssertTrue(app.staticTexts[names.bag].waitForExistence(timeout: 5))
    }

    // Creating a trip, a bag, and an item, end to end.
    @MainActor
    func testCreateTripBagAndItem() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-tripsView", "stack", "-showIcons", "YES"]
        app.launch()

        let names = createTripWithBagAndItem(app, firstItem: "Camera")
        app.descendants(matching: .any)[names.item].firstMatch.tap()
        let symbol = app.textFields["Emoji"]
        symbol.tap()
        symbol.typeText("⭐")
        app.buttons["Save"].tap()
        app.descendants(matching: .any)[names.item].firstMatch.tap()
        XCTAssertEqual(symbol.value as? String, "⭐")
        XCUIDevice.shared.press(.home)
    }

    // #139: a hidden icon must not change behind the user's back.
    @MainActor
    func testRenamingABagKeepsItsHiddenIcon() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-tripsView", "stack", "-showIcons", "NO"]
        app.launch()
        let trip = "Trip \(UUID().uuidString.prefix(8))"
        app.buttons["Trips"].firstMatch.tap()
        app.buttons["Add trip"].tap()
        app.textFields["Trip name"].tap()
        app.textFields["Trip name"].typeText(trip)
        app.buttons["Create trip"].tap()
        app.buttons["Add your first bag"].tap()
        let name = app.textFields["Bag name"]
        name.tap()
        name.typeText("Backpack 2")
        app.buttons["Save"].tap()

        app.staticTexts["Backpack 2"].swipeLeft()
        app.buttons["Rename"].tap()
        name.tap()
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 10) + "Weekend")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Weekend"].waitForExistence(timeout: 5))

        app.terminate()
        app.launchArguments = ["-tripsView", "stack", "-showIcons", "YES"]
        app.launch()
        app.buttons.containing(NSPredicate(format: "label CONTAINS[c] %@", trip)).firstMatch.tap()
        app.staticTexts["Weekend"].swipeLeft()
        app.buttons["Rename"].tap()
        XCTAssertEqual(app.textFields["Emoji"].value as? String, "🎒")
    }

    // #146: opening an iPhone Duo rebuilds this form. Needs a Duo simulator on iOS 27.3 or later,
    // and Xcode 27.3 (Swift 6.4.4), the first whose tests can move the hinge.
    #if compiler(>=6.4.4)
    @MainActor
    func testOpeningTheDuoKeepsAHalfTypedBagName() throws {
        guard let hinge = XCUIDevice.shared.hinge else { throw XCTSkip("No hinge") }
        continueAfterFailure = false
        hinge.angle = 0
        defer { hinge.angle = 0 }
        let app = XCUIApplication()
        app.launchArguments = ["-tripsView", "journey"]
        app.launch()
        if app.buttons["Create a trip"].waitForExistence(timeout: 2) {
            app.buttons["Create a trip"].tap()
            app.buttons["London"].tap()
            app.buttons["Create trip"].tap()
            app.buttons["BackButton"].tap()
        }
        app.buttons.matching(NSPredicate(format: "label IN {'Add your first bag', 'Add bag'}")).firstMatch.tap()
        let name = app.textFields["Bag name"]
        name.tap()
        name.typeText("Blue du")
        hinge.angle = .pi
        let kept = expectation(for: NSPredicate(format: "value == 'Blue du'"), evaluatedWith: name)
        // Wait out the move to the inner display before looking.
        Thread.sleep(forTimeInterval: 2)
        wait(for: [kept], timeout: 3)
    }

    @MainActor
    func testAnOpenDuoShowsABagBesideTheTrip() throws {
        guard let hinge = XCUIDevice.shared.hinge else { throw XCTSkip("No hinge") }
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        hinge.angle = .pi
        defer { XCUIDevice.shared.orientation = .portrait; hinge.angle = 0 }
        let app = XCUIApplication()
        app.launchArguments = ["-tripsView", "journey"]
        app.launch()
        app.buttons["Add trip"].tap()
        app.textFields["Trip name"].tap()
        app.textFields["Trip name"].typeText("Trip \(UUID().uuidString.prefix(8))")
        app.buttons["Create trip"].tap()
        for (button, bag) in [("Add your first bag", "Backpack"), ("Add bag", "Suitcase")] {
            app.buttons[button].firstMatch.tap()
            app.textFields["Bag name"].tap()
            app.textFields["Bag name"].typeText(bag)
            app.buttons["Save"].tap()
        }

        // Picking a bag fills the other half. The trip stays.
        app.staticTexts["Suitcase"].firstMatch.tap()
        app.textFields["Add item"].tap()
        app.textFields["Add item"].typeText("Jacket\n")
        XCTAssertTrue(app.buttons["Jacket"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["My bags"].exists)

        // Closing and opening keeps the picked bag, not the first one, and a half-typed item.
        app.textFields["Add item"].typeText("Blue sc")
        hinge.angle = 0
        // Wait out each move between displays before looking.
        Thread.sleep(forTimeInterval: 2)
        XCTAssertFalse(app.buttons["Jacket"].exists)
        hinge.angle = .pi
        Thread.sleep(forTimeInterval: 2)
        XCTAssertTrue(app.buttons["Jacket"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["Add item"].value as? String, "Blue sc")

        // Turned, there is no room beside the trip, so a bag opens as its own screen.
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.buttons["Jacket"].waitForNonExistence(timeout: 5))
        app.staticTexts["Backpack"].firstMatch.tap()
        XCTAssertTrue(app.textFields["Add item"].waitForExistence(timeout: 5))
        XCTAssertNotEqual(app.textFields["Add item"].value as? String, "Blue sc")
        app.buttons["BackButton"].tap()

        // Turned back, the bag just opened is the one beside the trip.
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.textFields["Add item"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Jacket"].exists)
    }
    #endif

    @MainActor
    func testDeckSwipesChangeCardsWithoutOpeningATrip() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-tripsView", "deck"]
        app.launch()
        app.buttons["Trips"].firstMatch.tap()
        for _ in 0..<2 {
            let name = "Trip \(UUID().uuidString.prefix(8))"
            app.buttons["Add trip"].tap()
            let field = app.textFields["Trip name"]
            field.tap()
            field.typeText(name)
            app.buttons["Create trip"].tap()
            app.buttons["BackButton"].tap()
        }

        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'BAGS'")).firstMatch
        let start = card.label
        app.pageIndicators["Trips"].coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        let selected = card.label
        XCTAssertNotEqual(selected, start)

        let quick = app.buttons["Quick view"]
        quick.tap()
        let back = app.buttons["Back to the card"]
        app.swipeUp(velocity: .fast)
        XCTAssertTrue(back.exists)
        back.tap()
        app.swipeLeft()
        XCTAssertTrue(quick.exists)
        let next = card.label
        XCTAssertNotEqual(next, selected)
        app.swipeRight()
        XCTAssertTrue(quick.exists)
        XCTAssertNotEqual(card.label, next)
    }

    // What no unit test can check: the data reached disk before the app died.
    @MainActor
    func testDataSurvivesImmediateTermination() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-tripsView", "stack"]
        app.launch()
        let names = createTripWithBagAndItem(app)

        // No pause on purpose: autosave must not be what gets this to disk.
        app.terminate()
        app.launch()
        app.buttons["Trips"].firstMatch.tap()
        let card = app.buttons.containing(NSPredicate(format: "label CONTAINS[c] %@", names.trip)).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), "trip lost after termination")
        card.tap()
        XCTAssertTrue(app.staticTexts[names.bag].waitForExistence(timeout: 10), "bag lost after termination")
        app.staticTexts[names.bag].tap()
        XCTAssertTrue(app.descendants(matching: .any)[names.item].waitForExistence(timeout: 10), "item lost after termination")
        XCUIDevice.shared.press(.home)
    }

    // #110: the return check one item at a time.
    @MainActor
    func testReturnCheckOneAtATime() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-tripsView", "stack"]
        app.launch()
        let suffix = UUID().uuidString.prefix(8)
        let first = "Aaa \(suffix)"
        let second = "Bbb \(suffix)"
        let names = createTripWithBagAndItem(app, firstItem: first, secondItem: second)

        app.buttons["BackButton"].tap()
        app.buttons["Start return check"].tap()
        app.buttons["Re-import everything I packed"].tap()
        app.staticTexts[names.bag].tap()
        app.buttons["Confirm \(first)"].tap()
        app.buttons["Uncheck \(first)"].tap()
        app.buttons["BackButton"].tap()
        let returnLink = app.buttons.containing(NSPredicate(format: "label CONTAINS[c] %@", "Return check")).firstMatch
        XCTAssertTrue(returnLink.waitForExistence(timeout: 10))
        returnLink.tap()
        app.buttons["One at a time"].tap()

        let current = app.descendants(matching: .any)["currentItem"]
        XCTAssertTrue(current.waitForExistence(timeout: 10))
        XCTAssertTrue(current.label.contains(first))
        app.buttons["Later"].tap()
        XCTAssertTrue(current.label.contains(second))
        app.buttons["Got it"].tap()
        XCTAssertTrue(current.label.contains(first))
        app.buttons["Got it"].tap()
        XCTAssertTrue(app.staticTexts["Everything's accounted for. Safe travels home."].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Got it"].isEnabled)
        XCUIDevice.shared.press(.home)
    }

    // Shared setup: a trip holding a bag holding one or two items.
    // Ends inside the bag, after the last item's row has appeared.
    @MainActor
    @discardableResult
    private func createTripWithBagAndItem(
        _ app: XCUIApplication,
        firstItem: String? = nil,
        secondItem: String? = nil
    ) -> (trip: String, bag: String, item: String) {
        let suffix = UUID().uuidString.prefix(8)
        let tripName = "Trip \(suffix)"
        let bagName = "Bag \(suffix)"
        let itemName = firstItem ?? "Item \(suffix)"

        app.buttons["Trips"].firstMatch.tap()
        app.buttons["Add trip"].tap()
        XCTAssertTrue(app.textFields["Trip name"].waitForExistence(timeout: 10))
        app.textFields["Trip name"].tap()
        app.textFields["Trip name"].typeText(tripName)
        app.buttons["Create trip"].tap()
        XCTAssertTrue(app.navigationBars[tripName].waitForExistence(timeout: 10))

        app.buttons["Add bag"].tap()
        XCTAssertTrue(app.textFields["Bag name"].waitForExistence(timeout: 10))
        app.textFields["Bag name"].tap()
        app.textFields["Bag name"].typeText(bagName)
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts[bagName].waitForExistence(timeout: 10))
        app.staticTexts[bagName].tap()

        let addField = app.textFields["Add item"]
        XCTAssertTrue(addField.waitForExistence(timeout: 10))
        addField.tap()
        addField.typeText(itemName)
        app.buttons["Add"].tap()
        XCTAssertTrue(app.descendants(matching: .any)[itemName].waitForExistence(timeout: 10))
        if let secondItem {
            addField.typeText(secondItem)
            app.buttons["Add"].tap()
            XCTAssertTrue(app.descendants(matching: .any)[secondItem].waitForExistence(timeout: 10))
        }
        return (tripName, bagName, itemName)
    }
}
