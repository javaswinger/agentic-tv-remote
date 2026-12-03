import XCTest

/// Takes the screenshots used in articles and the README. Not part of scripts/test.sh:
/// run scripts/screenshots.sh, which also joins them into one image.
///
/// The app runs with `-screenshots`: demo rooms whose addresses never resolve, so no real
/// TV or box is touched, and the devices show as not connected. Find it needs the TMDB and
/// MDBList keys in Config/Local.xcconfig and an internet connection.
final class ScreenshotTests: XCTestCase {
    private var outputDir: URL {
        let env = ProcessInfo.processInfo.environment
        return URL(fileURLWithPath: env["SCREENSHOT_DIR"] ?? NSTemporaryDirectory())
    }

    private var searchWords: String {
        ProcessInfo.processInfo.environment["SCREENSHOT_SEARCH"] ?? "Breaking Bad"
    }

    private func save(_ name: String) throws {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)
        try png.write(to: outputDir.appendingPathComponent("\(name).png"))
    }

    func testScreens() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshots"]
        app.launch()

        // Let the connection attempts settle on a status.
        sleep(12)
        try save("1-remote-top")

        let page = app.scrollViews.firstMatch
        page.swipeUp(velocity: .slow)
        sleep(2)
        try save("2-remote-bottom")

        page.swipeDown(velocity: .fast)
        sleep(1)
        let field = app.textFields["Type or dictate"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(searchWords)
        app.buttons["Find"].firstMatch.tap()

        // Wait for results and posters.
        XCTAssertTrue(app.staticTexts["Looking it up…"].waitForNonExistence(timeout: 20))
        sleep(4)
        try save("3-find")

        app.scrollViews.firstMatch.swipeUp(velocity: .slow)
        sleep(3)
        try save("4-find-more")
    }
}
