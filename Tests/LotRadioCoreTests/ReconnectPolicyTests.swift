import XCTest
@testable import LotRadioCore

final class ReconnectPolicyTests: XCTestCase {
    func testExponentialBackoffCapsAtMax() {
        let policy = ReconnectPolicy.standard
        XCTAssertEqual(policy.delay(forAttempt: 0), 1)
        XCTAssertEqual(policy.delay(forAttempt: 1), 2)
        XCTAssertEqual(policy.delay(forAttempt: 2), 4)
        XCTAssertEqual(policy.delay(forAttempt: 3), 8)
        XCTAssertEqual(policy.delay(forAttempt: 4), 16)
        XCTAssertEqual(policy.delay(forAttempt: 5), 30)
        XCTAssertEqual(policy.delay(forAttempt: 6), 30)
        XCTAssertEqual(policy.delay(forAttempt: 7), 30)
    }

    func testRetryLimit() {
        let policy = ReconnectPolicy.standard
        XCTAssertTrue(policy.shouldRetry(attempt: 0))
        XCTAssertTrue(policy.shouldRetry(attempt: 7))
        XCTAssertFalse(policy.shouldRetry(attempt: 8))
        XCTAssertFalse(policy.shouldRetry(attempt: -1))
    }
}
