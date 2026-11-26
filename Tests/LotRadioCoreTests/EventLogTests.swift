import XCTest
@testable import LotRadioCore

final class EventLogTests: XCTestCase {
    func testFileLoggerWritesEventsAndErrorsLocally() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("LotRadioTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let logger = FileEventLogger(directory: dir)
        logger.event("play.requested", metadata: ["source": "test"])
        logger.error("stream.failed", message: "boom", stack: "frame-1\nframe-2")

        let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        let names = files.map(\.lastPathComponent)
        XCTAssertTrue(names.contains { $0.hasPrefix("events-") })
        XCTAssertTrue(names.contains { $0.hasPrefix("errors-") })

        let eventText = try String(contentsOf: files.first { $0.lastPathComponent.hasPrefix("events-") }!, encoding: .utf8)
        XCTAssertTrue(eventText.contains("play.requested"))
        XCTAssertTrue(eventText.contains("source=test"))

        let errorText = try String(contentsOf: files.first { $0.lastPathComponent.hasPrefix("errors-") }!, encoding: .utf8)
        XCTAssertTrue(errorText.contains("stream.failed"))
        XCTAssertTrue(errorText.contains("boom"))
        XCTAssertTrue(errorText.contains("frame-1"))
    }
}
