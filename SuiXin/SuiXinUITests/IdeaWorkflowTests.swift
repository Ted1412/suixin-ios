import XCTest

final class IdeaWorkflowTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testSaveSearchAndContinueOneRecordAcrossRelaunches() {
        let app = XCUIApplication()
        app.launchEnvironment["SUIXIN_UI_TEST_STORE"] = UUID().uuidString
        app.launch()

        let draft = app.textViews["idea-draft"]
        let save = app.buttons["idea-save"]
        XCTAssertTrue(draft.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)
        draft.tap()
        draft.typeText("Garden notebook")
        XCTAssertTrue(save.isEnabled)
        save.tap()
        XCTAssertTrue(row(in: app, containing: "Garden notebook").firstMatch.waitForExistence(timeout: 5))

        draft.tap()
        draft.typeText("Museum sketch")
        save.tap()
        XCTAssertTrue(row(in: app, containing: "Museum sketch").firstMatch.waitForExistence(timeout: 5))

        app.terminate()
        app.launch()
        app.buttons["toggle-search"].tap()
        let search = app.textFields["idea-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("garden\n")
        let original = row(in: app, containing: "Garden notebook").firstMatch
        XCTAssertTrue(original.waitForExistence(timeout: 5))
        XCTAssertFalse(row(in: app, containing: "Museum sketch").firstMatch.exists)

        original.tap()
        XCTAssertTrue(app.navigationBars["记录"].waitForExistence(timeout: 5))
        draft.tap()
        draft.typeText(" Revision")
        save.tap()
        XCTAssertTrue(app.navigationBars["随心"].waitForExistence(timeout: 5))

        app.terminate()
        app.launch()
        let revised = row(in: app, containing: "Revision")
        XCTAssertTrue(revised.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(row(in: app, containing: "Garden notebook").count, 1)
        XCTAssertTrue(app.buttons.matching(identifier: "idea-row").firstMatch.label.contains("Museum sketch"))
    }

    @MainActor
    func testDenyingMicrophonePermissionKeepsTheDraftEditable() {
        let app = XCUIApplication()
        app.launchEnvironment["SUIXIN_UI_TEST_STORE"] = UUID().uuidString
        app.resetAuthorizationStatus(for: .microphone)
        app.launch()
        defer {
            app.terminate()
            app.resetAuthorizationStatus(for: .microphone)
        }

        let draft = app.textViews["idea-draft"]
        XCTAssertTrue(draft.waitForExistence(timeout: 5))
        draft.tap()
        draft.typeText("Draft before voice")
        app.buttons["idea-voice"].tap()

        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let denyLabels = ["Don’t Allow", "Don't Allow", "不允许"]
        let deny = system.alerts.buttons.matching(NSPredicate(format: "label IN %@", denyLabels)).firstMatch
        XCTAssertTrue(deny.waitForExistence(timeout: 8))
        deny.tap()

        let status = app.staticTexts["voice-status"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertTrue(status.label.contains("麦克风权限"))
        XCTAssertEqual(draft.value as? String, "Draft before voice")
        app.buttons["idea-save"].tap()
        XCTAssertTrue(row(in: app, containing: "Draft before voice").firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    private func row(in app: XCUIApplication, containing text: String) -> XCUIElementQuery {
        app.buttons.matching(identifier: "idea-row").matching(NSPredicate(format: "label CONTAINS %@", text))
    }
}
