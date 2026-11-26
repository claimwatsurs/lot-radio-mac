import XCTest
@testable import LotRadioCore

final class PlaybackRecoveryTests: XCTestCase {
    func testNetworkReturnRestartsOnlyFailedOrInProgressSessions() {
        for phase in [PlaybackPhase.connecting, .reconnecting, .failed] {
            XCTAssertTrue(
                PlaybackRecovery.shouldRestartAfterNetworkReturns(
                    becameSatisfied: true,
                    userIntendedToPlay: true,
                    phase: phase
                ),
                "expected restart for \(phase)"
            )
        }
        for phase in [PlaybackPhase.idle, .playing, .paused] {
            XCTAssertFalse(
                PlaybackRecovery.shouldRestartAfterNetworkReturns(
                    becameSatisfied: true,
                    userIntendedToPlay: true,
                    phase: phase
                )
            )
        }
    }

    func testNetworkReturnDoesNothingUnlessThePathJustCameBack() {
        XCTAssertFalse(
            PlaybackRecovery.shouldRestartAfterNetworkReturns(
                becameSatisfied: false,
                userIntendedToPlay: true,
                phase: .failed
            )
        )
    }

    func testNetworkReturnRespectsPause() {
        XCTAssertFalse(
            PlaybackRecovery.shouldRestartAfterNetworkReturns(
                becameSatisfied: true,
                userIntendedToPlay: false,
                phase: .failed
            )
        )
    }

    func testAudioOnlyAppliesImmediatelyOnlyWhileTheSessionIsActive() {
        XCTAssertTrue(
            PlaybackRecovery.shouldApplyAudioOnlyImmediately(userIntendedToPlay: true, phase: .playing)
        )
        XCTAssertTrue(
            PlaybackRecovery.shouldApplyAudioOnlyImmediately(userIntendedToPlay: true, phase: .connecting)
        )
        XCTAssertTrue(
            PlaybackRecovery.shouldApplyAudioOnlyImmediately(userIntendedToPlay: true, phase: .reconnecting)
        )
        XCTAssertFalse(
            PlaybackRecovery.shouldApplyAudioOnlyImmediately(userIntendedToPlay: true, phase: .paused)
        )
        XCTAssertFalse(
            PlaybackRecovery.shouldApplyAudioOnlyImmediately(userIntendedToPlay: false, phase: .playing)
        )
    }

    func testStallGraceResumesALiveItemAndReconnectsAFailedOne() {
        XCTAssertEqual(StallRecovery.graceInterval, 5)
        XCTAssertEqual(
            StallRecovery.action(userIntendedToPlay: true, item: .ready, alreadyPlaying: false),
            .resume
        )
        XCTAssertEqual(
            StallRecovery.action(userIntendedToPlay: true, item: .unknown, alreadyPlaying: false),
            .resume
        )
        XCTAssertEqual(
            StallRecovery.action(userIntendedToPlay: true, item: .ready, alreadyPlaying: true),
            .resume
        )
        XCTAssertEqual(
            StallRecovery.action(userIntendedToPlay: true, item: .failed, alreadyPlaying: false),
            .reconnect
        )
        XCTAssertEqual(
            StallRecovery.action(userIntendedToPlay: false, item: .ready, alreadyPlaying: false),
            .ignore
        )
        XCTAssertEqual(
            StallRecovery.action(userIntendedToPlay: true, item: .gone, alreadyPlaying: false),
            .ignore
        )
    }
}
