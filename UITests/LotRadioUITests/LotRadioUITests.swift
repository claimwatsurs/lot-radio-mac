import XCTest

final class LotRadioUITests: XCTestCase {
    private var app: XCUIApplication!
    private var appURL: URL!

    override func setUpWithError() throws {
        continueAfterFailure = false
        appURL = URL(fileURLWithPath: appPath())
        app = makeApp()
        app.launch()
    }

    override func tearDownWithError() throws {
        app?.terminate()
    }

    func testThreeViewsMenusAndMinimumSize() throws {
        openMenuBarExtra()

        let main = app.windows["Lot Radio"]
        XCTAssertTrue(main.waitForExistence(timeout: 12), "The --uitest window did not open")
        assertCompact(main)
        main.buttons["play-pause"].click()
        snap("compact")

        assertMenuContents(in: main, showsFullScreen: true)
        chooseOcean(in: main)
        assertOceanChecked(in: main)
        assertScheduleOpensAndCloses(in: main)
        assertMenuDismisses(in: main)
        toggle("Show in Dock, off", becomes: "Show in Dock, on", in: main)
        XCTAssertTrue(dockShowsLotRadio(), "Show in Dock did not put Lot Radio in the Dock")
        toggle("Global shortcut, on", becomes: "Global shortcut, off", in: main)

        let mini = app.windows["Mini Player"]
        XCTAssertTrue(mini.waitForExistence(timeout: 8))
        assertPicture(mini, label: "mini")
        snap("mini-player")
        assertMiniClampsAndStaysHittable(mini)
        assertMenuContents(in: mini, showsFullScreen: true)
        assertOceanChecked(in: mini)
        assertScheduleOpensAndCloses(in: mini)
        toggle("Show in Dock, on", becomes: "Show in Dock, off", in: mini)
        toggle("Show in Dock, off", becomes: "Show in Dock, on", in: mini)
        toggle("Global shortcut, off", becomes: "Global shortcut, on", in: mini)
        toggle("Global shortcut, on", becomes: "Global shortcut, off", in: mini)

        mini.buttons["full-screen"].click()
        let full = fullScreenWindow()
        XCTAssertTrue(full.waitForExistence(timeout: 6))
        assertPicture(full, label: "full screen")
        snap("fullscreen")
        revealFullScreenBar(full)
        assertMenuContents(in: full, showsFullScreen: false)
        assertOceanChecked(in: full)
        assertScheduleOpensAndCloses(in: full)
        revealFullScreenBar(full)
        openMenu(in: full)
        app.menuItems["Mini Player"].click()
        XCTAssertTrue(mini.waitForExistence(timeout: 6))
        assertPicture(mini, label: "mini after full screen")

        mini.buttons["full-screen"].click()
        let fullAgain = fullScreenWindow()
        revealFullScreenBar(fullAgain)
        XCTAssertTrue(fullAgain.buttons["exit-full-screen"].waitForExistence(timeout: 4))
        fullAgain.buttons["exit-full-screen"].click()
        assertClosed(mini)
        assertCompact(main)

        main.buttons["open-mini-player"].click()
        XCTAssertTrue(mini.waitForExistence(timeout: 6))
        assertPicture(mini, label: "mini from compact")
        mini.buttons["close-mini"].click()
        assertClosed(mini)
        assertCompact(main)

        main.buttons["open-mini-player"].click()
        XCTAssertTrue(mini.waitForExistence(timeout: 6))
        openMenu(in: mini)
        app.menuItems["Mini Player"].click()
        assertClosed(mini)
        XCTAssertTrue(main.exists)
        XCTAssertGreaterThan(main.frame.height, 40)
        assertCompact(main)

        app.terminate()
        app = makeApp()
        app.launch()
        let relaunched = app.windows["Lot Radio"]
        XCTAssertTrue(relaunched.waitForExistence(timeout: 12))
        openMenu(in: relaunched)
        XCTAssertTrue(app.menuItems["Show in Dock, on"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.menuItems["Global shortcut, off"].waitForExistence(timeout: 3))
        app.typeKey(.escape, modifierFlags: [])
        assertOceanChecked(in: relaunched)
        let restored = app.windows["Mini Player"]
        XCTAssertTrue(restored.waitForExistence(timeout: 6))
        XCTAssertGreaterThanOrEqual(restored.frame.width, 358)
        XCTAssertLessThan(restored.frame.width, 420)
    }

    private func makeApp() -> XCUIApplication {
        let application = XCUIApplication(url: appURL)
        application.launchArguments = ["--uitest"]
        return application
    }

    private func assertCompact(_ window: XCUIElement) {
        XCTAssertGreaterThanOrEqual(window.frame.width, 350)
        XCTAssertLessThan(window.frame.height, 160)
        XCTAssertFalse(window.descendants(matching: .any)["video-surface"].exists)
        XCTAssertFalse(window.descendants(matching: .any)["video-player"].exists)
        for identifier in ["play-pause", "open-mini-player", "full-screen", "player-menu"] {
            let control = window.buttons[identifier]
            XCTAssertTrue(control.waitForExistence(timeout: 3), identifier)
            XCTAssertTrue(control.isHittable, identifier)
        }
        let volume = volume(in: window)
        XCTAssertTrue(volume.waitForExistence(timeout: 3))
        XCTAssertGreaterThanOrEqual(volume.frame.width, 110)
        XCTAssertTrue(volume.isHittable)
    }

    private func assertPicture(_ window: XCUIElement, label: String) {
        let player = window.descendants(matching: .any)["video-player"]
        XCTAssertTrue(player.waitForExistence(timeout: 20), label)
        XCTAssertEqual(player.value as? String, "attached", label)
        XCTAssertGreaterThanOrEqual(player.frame.width, 300, label)
        let ratio = player.frame.width / max(player.frame.height, 1)
        XCTAssertGreaterThan(ratio, 1.6, label)
        XCTAssertLessThan(ratio, 2.0, label)
    }

    private func assertMiniClampsAndStaysHittable(_ mini: XCUIElement) {
        let grip = mini.descendants(matching: .any)["resize-mini"]
        XCTAssertTrue(grip.waitForExistence(timeout: 3))
        let start = grip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.2, thenDragTo: start.withOffset(CGVector(dx: -520, dy: -300)))
        XCTAssertGreaterThanOrEqual(mini.frame.width, 358)
        XCTAssertGreaterThanOrEqual(mini.frame.height, 240)
        XCTAssertLessThan(mini.frame.width, 420)
        for identifier in ["play-pause", "full-screen", "close-mini", "player-menu"] {
            let control = mini.buttons[identifier]
            XCTAssertTrue(control.waitForExistence(timeout: 2), identifier)
            XCTAssertTrue(control.isHittable, identifier)
        }
        let slider = volume(in: mini)
        XCTAssertTrue(slider.waitForExistence(timeout: 2))
        XCTAssertTrue(slider.isHittable)
        XCTAssertGreaterThanOrEqual(slider.frame.width, 110)
    }

    private func assertMenuContents(in window: XCUIElement, showsFullScreen: Bool) {
        openMenu(in: window)
        XCTAssertFalse(app.menuItems["Layout"].exists)
        XCTAssertFalse(app.menuItems["Themes"].exists)
        XCTAssertFalse(app.menuItems["Show video"].exists)
        XCTAssertFalse(app.menuItems["Video + Info"].exists)
        XCTAssertEqual(app.menuItems["Full Screen"].exists, showsFullScreen)
        XCTAssertTrue(app.menuItems["Mini Player"].exists)
        XCTAssertTrue(app.menuItems["Schedule"].exists)
        XCTAssertTrue(app.menuItems["Theme"].exists)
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
        app.menuItems["About"].click()
        XCTAssertTrue(app.menuItems["Show logs"].waitForExistence(timeout: 3))
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(.escape, modifierFlags: [])
        openMenu(in: window)
        let quit = app.menuItems["Quit"]
        XCTAssertTrue(quit.waitForExistence(timeout: 2))
        XCTAssertTrue(quit.isEnabled)
        app.typeKey(.escape, modifierFlags: [])
    }

    private func assertScheduleOpensAndCloses(in window: XCUIElement) {
        openMenu(in: window)
        app.menuItems["Schedule"].click()
        let close = window.buttons["schedule-close"]
        XCTAssertTrue(close.waitForExistence(timeout: 4))
        let times = window.descendants(matching: .any)["schedule-tz-label"]
        XCTAssertTrue(times.waitForExistence(timeout: 4))
        XCTAssertTrue(times.isHittable)
        let label = times.label
        XCTAssertTrue(label.hasPrefix("Times in "), "time-zone label was \(label)")
        let zone = String(label.dropFirst("Times in ".count))
        XCTAssertFalse(zone.isEmpty, "time-zone label was \(label)")
        for raw in ["CST", "CDT", "EST", "EDT", "MST", "MDT", "PST", "PDT"] {
            XCTAssertNotEqual(zone, raw, "time-zone label should use the short name, got \(label)")
        }
        close.click()
        XCTAssertTrue(close.waitForNonExistence(timeout: 3))
        openMenu(in: window)
        app.menuItems["Schedule"].click()
        XCTAssertTrue(close.waitForExistence(timeout: 4))
        openMenu(in: window)
        app.menuItems["Schedule"].click()
        XCTAssertTrue(close.waitForNonExistence(timeout: 3))
    }

    private func assertMenuDismisses(in window: XCUIElement) {
        openMenu(in: window)
        app.menuItems["Share"].click()
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.menuItems["Theme"].waitForNonExistence(timeout: 2))
        openMenu(in: window)
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.18, dy: 0.72)).click()
        XCTAssertTrue(app.menuItems["Theme"].waitForNonExistence(timeout: 2))
    }

    private func chooseOcean(in window: XCUIElement) {
        openMenu(in: window)
        app.menuItems["Theme"].click()
        XCTAssertTrue(app.menuItems["Ocean"].waitForExistence(timeout: 3))
        app.menuItems["Ocean"].click()
    }

    private func assertClosed(_ window: XCUIElement) {
        let deadline = Date().addingTimeInterval(4)
        while Date() < deadline {
            if !window.exists || !window.isHittable { return }
            usleep(200_000)
        }
        XCTAssertFalse(window.isHittable)
    }

    private func openMenu(in window: XCUIElement) {
        if window.frame.width > 700 {
            revealFullScreenBar(window)
        } else {
            window.click()
        }
        let button = window.buttons["player-menu"]
        XCTAssertTrue(button.waitForExistence(timeout: 6))
        button.click()
        XCTAssertTrue(app.menuItems["Theme"].waitForExistence(timeout: 6))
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

    private func revealFullScreenBar(_ window: XCUIElement) {
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).hover()
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.92)).hover()
    }

    private func fullScreenWindow() -> XCUIElement {
        let deadline = Date().addingTimeInterval(6)
        while Date() < deadline {
            if let match = app.windows.allElementsBoundByIndex.max(by: { $0.frame.width < $1.frame.width }),
               match.frame.width > 700 {
                return match
            }
            usleep(200_000)
        }
        return app.windows.allElementsBoundByIndex.max { $0.frame.width < $1.frame.width } ?? app.windows.firstMatch
    }

    private func volume(in window: XCUIElement) -> XCUIElement {
        let slider = window.sliders["volume"]
        if slider.exists { return slider }
        return window.descendants(matching: .any)["volume"]
    }

    private func dockIcon() -> XCUIElement {
        XCUIApplication(bundleIdentifier: "com.apple.dock")
            .descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Lot Radio'"))
            .firstMatch
    }

    private func dockShowsLotRadio() -> Bool {
        dockIcon().waitForExistence(timeout: 6)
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
