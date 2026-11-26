import CoreGraphics
import XCTest
@testable import LotRadioCore

final class StatusItemVisibilityTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private let leftOfNotch = CGRect(x: 0, y: 875, width: 560, height: 25)
    private let rightOfNotch = CGRect(x: 880, y: 875, width: 560, height: 25)

    func testVisibleButtonOnScreenStaysPut() {
        let button = CGRect(x: 1200, y: 878, width: 28, height: 22)
        XCTAssertTrue(StatusItemVisibility.isOnScreen(
            isVisible: true,
            occlusionVisible: true,
            frame: button,
            screens: [screen]
        ))
        XCTAssertFalse(StatusItemVisibility.shouldOpenPlayer(buttonFound: true, buttonOnScreen: true))
    }

    func testHiddenOrOccludedButtonNeedsAWindow() {
        let button = CGRect(x: 1200, y: 878, width: 28, height: 22)
        XCTAssertFalse(StatusItemVisibility.isOnScreen(
            isVisible: false,
            occlusionVisible: true,
            frame: button,
            screens: [screen]
        ))
        XCTAssertFalse(StatusItemVisibility.isOnScreen(
            isVisible: true,
            occlusionVisible: false,
            frame: button,
            screens: [screen]
        ))
    }

    func testOffScreenFrameNeedsAWindow() {
        let button = CGRect(x: 2000, y: 878, width: 28, height: 22)
        XCTAssertFalse(StatusItemVisibility.isOnScreen(
            isVisible: true,
            occlusionVisible: true,
            frame: button,
            screens: [screen]
        ))
        XCTAssertTrue(StatusItemVisibility.shouldOpenPlayer(buttonFound: false, buttonOnScreen: false))
    }

    func testButtonInTheNotchIsNotOnScreen() {
        let notch = CGRect(x: 700, y: 878, width: 28, height: 22)
        XCTAssertFalse(StatusItemVisibility.isOnScreen(
            isVisible: true,
            occlusionVisible: true,
            frame: notch,
            screens: [screen],
            menuBarSideAreas: [leftOfNotch, rightOfNotch]
        ))
        let clear = CGRect(x: 1100, y: 878, width: 28, height: 22)
        XCTAssertTrue(StatusItemVisibility.isOnScreen(
            isVisible: true,
            occlusionVisible: true,
            frame: clear,
            screens: [screen],
            menuBarSideAreas: [leftOfNotch, rightOfNotch]
        ))
    }

    func testReopenAlwaysRevealsThePlayer() {
        XCTAssertTrue(StatusItemVisibility.shouldRevealOnReopen(hasVisibleWindows: false))
        XCTAssertTrue(StatusItemVisibility.shouldRevealOnReopen(hasVisibleWindows: true))
    }
}
