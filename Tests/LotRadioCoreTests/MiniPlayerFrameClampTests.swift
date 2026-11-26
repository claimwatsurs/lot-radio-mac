import CoreGraphics
import XCTest
@testable import LotRadioCore

final class MiniPlayerFrameClampTests: XCTestCase {
    private let main = CGRect(x: 0, y: 0, width: 1440, height: 800)
    private let side = CGRect(x: 1440, y: 0, width: 1440, height: 800)

    func testFrameMostlyOnScreenIsKept() {
        let saved = CGRect(x: 100, y: 80, width: 480, height: 270)
        let result = MiniPlayerFrameClamp.restored(saved: saved, visibleScreens: [main], mainVisibleFrame: main)
        XCTAssertEqual(result, saved)

        let mostly = CGRect(x: 1100, y: 80, width: 480, height: 270)
        XCTAssertTrue(MiniPlayerFrameClamp.mostlyOnScreen(mostly, screens: [main]))
        XCTAssertEqual(
            MiniPlayerFrameClamp.restored(saved: mostly, visibleScreens: [main], mainVisibleFrame: main),
            mostly
        )
    }

    func testFrameMostlyOffScreenIsCenteredOnTheMainScreen() {
        let saved = CGRect(x: 1300, y: 80, width: 480, height: 270)
        XCTAssertFalse(MiniPlayerFrameClamp.mostlyOnScreen(saved, screens: [main]))
        let result = MiniPlayerFrameClamp.restored(saved: saved, visibleScreens: [main], mainVisibleFrame: main)
        XCTAssertEqual(result, MiniPlayerFrameClamp.centered(size: saved.size, on: main))
        XCTAssertEqual(result.midX, main.midX, accuracy: 0.001)
        XCTAssertEqual(result.midY, main.midY, accuracy: 0.001)
        XCTAssertTrue(main.contains(result))
    }

    func testSplitAcrossTwoScreensCountsTheUnion() {
        let saved = CGRect(x: 1200, y: 100, width: 480, height: 270)
        XCTAssertTrue(MiniPlayerFrameClamp.mostlyOnScreen(saved, screens: [main, side]))
        XCTAssertEqual(
            MiniPlayerFrameClamp.restored(saved: saved, visibleScreens: [main, side], mainVisibleFrame: main),
            saved
        )
    }

    func testOverlappingScreensAreNotDoubleCounted() {
        let saved = CGRect(x: 1200, y: 80, width: 480, height: 270)
        XCTAssertFalse(MiniPlayerFrameClamp.mostlyOnScreen(saved, screens: [main, main]))
        let result = MiniPlayerFrameClamp.restored(saved: saved, visibleScreens: [main, main], mainVisibleFrame: main)
        XCTAssertEqual(result.midX, main.midX, accuracy: 0.001)
    }

    func testRecentersOnTheScreenHoldingTheLargestPart() {
        let saved = CGRect(x: 2700, y: 100, width: 480, height: 270)
        XCTAssertFalse(MiniPlayerFrameClamp.mostlyOnScreen(saved, screens: [main, side]))
        XCTAssertEqual(MiniPlayerFrameClamp.screenHoldingLargestPart(of: saved, screens: [main, side]), side)
        let result = MiniPlayerFrameClamp.restored(saved: saved, visibleScreens: [main, side], mainVisibleFrame: main)
        XCTAssertEqual(result, MiniPlayerFrameClamp.centered(size: saved.size, on: side))
    }

    func testOversizedFrameIsShrunkToTheMainScreen() {
        let saved = CGRect(x: -4000, y: -4000, width: 4000, height: 3000)
        let result = MiniPlayerFrameClamp.restored(saved: saved, visibleScreens: [main], mainVisibleFrame: main)
        XCTAssertEqual(result, main)
    }

    func testTabSwipeIgnoresVerticalDrags() {
        XCTAssertNil(TabSwipe.tabDelta(width: 20, height: 120))
        XCTAssertNil(TabSwipe.tabDelta(width: 80, height: 50))
        XCTAssertEqual(TabSwipe.tabDelta(width: -90, height: 10), 1)
        XCTAssertEqual(TabSwipe.tabDelta(width: 90, height: -12), -1)
    }
}
