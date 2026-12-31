import XCTest

/// Taps "Draw my routes" the way a runner would, and expects something to happen.
@MainActor final class RouteButtonTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws { continueAfterFailure = false }

    func testPostcardsTabDrawsTheRoutes() throws {
        try open("weekNine", ["-tab", "postcards"])
        let isDrawn = app.buttons.matching(NSPredicate(format: "label CONTAINS 'My run'")).firstMatch.waitForExistence(timeout: 10)
        try save("route-tap-tab")
        XCTAssertTrue(isDrawn, "the runner's own runs appear")
    }

    func testPostcardsTabSaysWhyThereIsNoRoute() throws {
        try open("firstDay", ["-open", "today", "-tab", "postcards"])
        let isExplained = app.staticTexts["No route to draw yet"].waitForExistence(timeout: 10)
        try save("route-tap-none")
        XCTAssertTrue(isExplained, "the page says why nothing was drawn")
    }

    func testRecapDrawsTheRoute() throws {
        try open("freshMorning", ["-open", "recap"])
        XCTAssertTrue(app.buttons["Send this run as a postcard"].waitForExistence(timeout: 10))
        try save("route-tap-recap")
    }

    private func open(_ sample: String, _ rest: [String]) throws {
        app.launchArguments = ["-sample", sample] + rest
        app.launch()
        let button = app.buttons["Draw my routes"]
        for _ in 0..<12 where !(button.exists && button.isHittable && button.frame.maxY < app.frame.maxY - 110) { app.swipeUp(velocity: .slow) }
        if !button.exists { try save("route-tap-lost") }
        XCTAssertTrue(button.exists, "the button is on the page")
        button.tap()
    }

    /// Saves a picture where the build can collect it.
    private func save(_ name: String) throws {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS"] else { return }
        try app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
    }
}
