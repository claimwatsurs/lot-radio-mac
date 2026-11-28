import XCTest

final class LotRadioUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        let path = appPath()
        let url = URL(fileURLWithPath: path)
        app = XCUIApplication(url: url)
        app.launchArguments = ["--uitest"]
        app.launch()
    }

    override func tearDownWithError() throws {
        app?.terminate()
    }

    func testMenusScheduleAndMiniPlayer() throws {
        let main = app.windows["Lot Radio"]
        XCTAssertTrue(main.waitForExistence(timeout: 12), "The --uitest window did not open")
        snap("main-window")

        openMenu(in: main)
        snap("main-menu")
        walkSubmenus(in: main)
        toggle("Show in Dock, off", becomes: "Show in Dock, on", in: main)
        toggle("Show in Dock, on", becomes: "Show in Dock, off", in: main)
        toggle("Global shortcut, on", becomes: "Global shortcut, off", in: main)
        toggle("Global shortcut, off", becomes: "Global shortcut, on", in: main)

        openMenu(in: main)
        app.menuItems["Schedule"].click()
        let close = app.buttons["schedule-close"]
        XCTAssertTrue(close.waitForExistence(timeout: 4))
        snap("schedule-panel")
        close.click()
        XCTAssertTrue(close.waitForNonExistence(timeout: 3))

        openMenu(in: main)
        app.menuItems["Schedule"].click()
        XCTAssertTrue(close.waitForExistence(timeout: 4))
        openMenu(in: main)
        app.menuItems["Schedule"].click()
        XCTAssertTrue(close.waitForNonExistence(timeout: 3))

        openMenu(in: main)
        app.menuItems["Share"].click()
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.menuItems["Theme"].waitForNonExistence(timeout: 2))

        openMenu(in: main)
        main.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.7)).click()
        XCTAssertTrue(app.menuItems["Theme"].waitForNonExistence(timeout: 2))

        let mini = app.windows["Mini Player"]
        XCTAssertTrue(mini.waitForExistence(timeout: 8))
        openMenu(in: mini)
        snap("mini-menu")
        app.menuItems["Theme"].click()
        XCTAssertTrue(app.menuItems["Lot Yellow"].waitForExistence(timeout: 3))
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(.escape, modifierFlags: [])
        openMenu(in: mini)
        app.menuItems["Mini Player"].click()
        XCTAssertTrue(mini.waitForNonExistence(timeout: 4))

        openMenu(in: main)
        app.menuItems["Mini Player"].click()
        XCTAssertTrue(mini.waitForExistence(timeout: 6))
    }

    private func openMenu(in window: XCUIElement) {
        window.click()
        let button = window.buttons["player-menu"]
        XCTAssertTrue(button.waitForExistence(timeout: 6))
        button.click()
        let theme = app.menuItems["Theme"]
        if !theme.waitForExistence(timeout: 6) {
            let note = app.debugDescription
            let url = URL(fileURLWithPath: "/tmp/uitest-shots/hierarchy.txt")
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? note.write(to: url, atomically: true, encoding: .utf8)
            XCTFail("Theme did not appear. Hierarchy written to hierarchy.txt")
        }
    }

    private func walkSubmenus(in window: XCUIElement) {
        app.menuItems["Theme"].click()
        XCTAssertTrue(app.menuItems["Ocean"].waitForExistence(timeout: 3))
        app.menuItems["Ocean"].click()
        openMenu(in: window)
        app.menuItems["Layout"].click()
        XCTAssertTrue(app.menuItems["Compact"].waitForExistence(timeout: 3))
        app.menuItems["Video"].click()
        openMenu(in: window)
        app.menuItems["Show Info"].click()
        snap("show-info")
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(.escape, modifierFlags: [])
        openMenu(in: window)
        app.menuItems["About"].click()
        XCTAssertTrue(app.menuItems["Show logs"].waitForExistence(timeout: 3))
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(.escape, modifierFlags: [])
    }

    private func toggle(_ from: String, becomes: String, in window: XCUIElement) {
        openMenu(in: window)
        let item = app.menuItems[from]
        XCTAssertTrue(item.waitForExistence(timeout: 3), "Missing \(from)")
        item.click()
        openMenu(in: window)
        XCTAssertTrue(app.menuItems[becomes].waitForExistence(timeout: 3), "Expected \(becomes)")
        app.typeKey(.escape, modifierFlags: [])
    }

    private func snap(_ name: String) {
        let url = URL(fileURLWithPath: "/tmp/uitest-shots", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: url.appendingPathComponent("\(name).png"))
    }

    private func appPath() -> String {
        if let env = ProcessInfo.processInfo.environment["LOTRADIO_APP"], !env.isEmpty {
            return env
        }
        let pointer = URL(fileURLWithPath: "/tmp/lotradio-app-path")
        if let text = try? String(contentsOf: pointer, encoding: .utf8) {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        return "dist/LotRadio.app"
    }
}
