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
        openMenuBarExtra()

        let main = app.windows["Lot Radio"]
        XCTAssertTrue(main.waitForExistence(timeout: 12), "The --uitest window did not open")
        snap("main-window")

        openMenu(in: main)
        snap("main-menu")
        walkSubmenus(in: main)
        assertOceanChecked(in: main)
        assertNoLayoutItem()
        assertShowVideoResizes(main)
        assertMenuItemsHaveAnEffect(in: main)
        toggle("Show in Dock, off", becomes: "Show in Dock, on", in: main)
        XCTAssertTrue(dockShowsLotRadio(), "Show in Dock did not put Lot Radio in the Dock")
        toggle("Show in Dock, on", becomes: "Show in Dock, off", in: main)
        XCTAssertTrue(dockHidesLotRadio(), "Show in Dock left Lot Radio in the Dock")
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
        XCTAssertFalse(app.menuItems["Layout"].exists)
        XCTAssertFalse(app.menuItems["Show video"].exists)
        assertOceanChecked(in: mini)
        openMenu(in: mini)
        app.menuItems["Mini Player"].click()
        XCTAssertTrue(mini.waitForNonExistence(timeout: 4))

        openMenu(in: main)
        app.menuItems["Show video"].click()
        windowHover(main)
        main.buttons["full-screen"].click()
        let full = app.windows.allElementsBoundByIndex.max { $0.frame.width < $1.frame.width }
        let fullMenu = full?.buttons["player-menu"] ?? app.buttons["player-menu"]
        XCTAssertTrue(fullMenu.waitForExistence(timeout: 4))
        fullMenu.click()
        XCTAssertFalse(app.menuItems["Layout"].exists)
        XCTAssertFalse(app.menuItems["Themes"].exists)
        app.menuItems["Mini Player"].click()
        XCTAssertTrue(mini.waitForExistence(timeout: 6))
        let player = mini.descendants(matching: .any)["video-player"]
        XCTAssertTrue(player.waitForExistence(timeout: 4))
        XCTAssertEqual(player.value as? String, "attached")
        XCTAssertGreaterThan(player.frame.width, 0)
    }

    private func windowHover(_ window: XCUIElement) {
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).hover()
    }

    private func openMenu(in window: XCUIElement) {
        window.click()
        let button = window.buttons["player-menu"]
        XCTAssertTrue(button.waitForExistence(timeout: 6))
        button.click()
        XCTAssertTrue(app.menuItems["Theme"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.menuItems["Layout"].exists)
        XCTAssertFalse(app.menuItems["Themes"].exists)
        XCTAssertFalse(app.menuItems["Video + Info"].exists)
    }

    private func assertNoLayoutItem() {
        openMenu(in: app.windows["Lot Radio"])
        XCTAssertFalse(app.menuItems["Layout"].exists)
        app.typeKey(.escape, modifierFlags: [])
    }

    private func videoSurface(in window: XCUIElement) -> XCUIElement {
        window.descendants(matching: .any)["video-surface"]
    }

    private func assertShowVideoResizes(_ window: XCUIElement) {
        XCTAssertFalse(videoSurface(in: window).exists)
        XCTAssertLessThan(window.frame.height, 180)
        openMenu(in: window)
        app.menuItems["Show video"].click()
        let video = videoSurface(in: window)
        XCTAssertTrue(video.waitForExistence(timeout: 4))
        XCTAssertGreaterThanOrEqual(video.frame.width, 300)
        let ratio = video.frame.width / max(video.frame.height, 1)
        XCTAssertGreaterThan(ratio, 1.6)
        XCTAssertLessThan(ratio, 2.0)
        windowHover(window)
        if window.buttons["play-pause"].waitForExistence(timeout: 2) {
            window.buttons["play-pause"].click()
        } else {
            window.typeKey(.space, modifierFlags: [])
        }
        XCTAssertGreaterThanOrEqual(video.frame.width, 300)
        openMenu(in: window)
        app.menuItems["Show video"].click()
        XCTAssertTrue(video.waitForNonExistence(timeout: 4))
        XCTAssertLessThan(window.frame.height, 180)
    }

    private func assertMenuItemsHaveAnEffect(in window: XCUIElement) {
        openMenu(in: window)
        app.menuItems["Share"].click()
        XCTAssertTrue(app.menuItems["Copy Link"].waitForExistence(timeout: 3))
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(.escape, modifierFlags: [])
        openMenu(in: window)
        app.menuItems["Show Info"].click()
        XCTAssertTrue(app.menuItems["Show Info"].exists || window.staticTexts["Show Info"].exists)
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(.escape, modifierFlags: [])
        openMenu(in: window)
        let site = app.menuItems["Open thelotradio.com"]
        XCTAssertTrue(site.waitForExistence(timeout: 2))
        XCTAssertTrue(site.isEnabled)
        app.typeKey(.escape, modifierFlags: [])
        openMenu(in: window)
        let quit = app.menuItems["Quit"]
        XCTAssertTrue(quit.waitForExistence(timeout: 2))
        XCTAssertTrue(quit.isEnabled)
        app.typeKey(.escape, modifierFlags: [])
    }

    private func openMenuBarExtra() {
        let status = app.statusItems["Lot Radio"]
        XCTAssertTrue(status.waitForExistence(timeout: 8), "The menu-bar status item did not appear")
        status.click()
        let popover = app.windows.allElementsBoundByIndex.first { window in
            window.title != "Lot Radio"
                && window.title != "Mini Player"
                && window.buttons["player-menu"].exists
        }
        guard let popover else { return }
        popover.buttons["player-menu"].click()
        if app.menuItems["Theme"].waitForExistence(timeout: 2) {
            app.typeKey(.escape, modifierFlags: [])
        }
    }

    private func assertOceanChecked(in window: XCUIElement) {
        openMenu(in: window)
        app.menuItems["Theme"].click()
        let ocean = app.menuItems["Ocean"]
        let mint = app.menuItems["Mint"]
        XCTAssertTrue(ocean.waitForExistence(timeout: 3))
        XCTAssertTrue(mint.waitForExistence(timeout: 3))
        XCTAssertTrue(isChecked(ocean), "Ocean should be checked")
        XCTAssertFalse(isChecked(mint), "Mint should not be checked")
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(.escape, modifierFlags: [])
    }

    private func isChecked(_ item: XCUIElement) -> Bool {
        if item.isSelected { return true }
        if let number = item.value as? NSNumber { return number.intValue == 1 }
        if let text = item.value as? String { return text == "1" }
        return false
    }

    private func dockIcon() -> XCUIElement {
        XCUIApplication(bundleIdentifier: "com.apple.dock")
            .descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Lot Radio'"))
            .firstMatch
    }

    private func dockShowsLotRadio() -> Bool {
        dockIcon().waitForExistence(timeout: 4)
    }

    private func dockHidesLotRadio() -> Bool {
        dockIcon().waitForNonExistence(timeout: 4)
    }

    private func walkSubmenus(in window: XCUIElement) {
        app.menuItems["Theme"].click()
        XCTAssertTrue(app.menuItems["Ocean"].waitForExistence(timeout: 3))
        app.menuItems["Ocean"].click()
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
