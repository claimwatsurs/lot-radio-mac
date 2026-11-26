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

    func testPauseInvalidatesAQueuedRecovery() {
        var token = PlaybackSessionToken()
        let generation = PlaybackSession.userDidStart(&token)
        XCTAssertTrue(PlaybackSession.recoveryMayApply(startedGeneration: generation, token: token))
        PlaybackSession.userDidPause(&token)
        XCTAssertFalse(token.userWantsPlayback)
        XCTAssertFalse(PlaybackSession.recoveryMayApply(startedGeneration: generation, token: token))
        XCTAssertNotEqual(token.generation, generation)
    }

    func testRecoveryDoesNotTurnPlaybackBackOn() {
        var token = PlaybackSessionToken()
        XCTAssertFalse(PlaybackSession.recoveryMayApply(startedGeneration: token.generation, token: token))
    }

    func testOfflineWaitDoesNotCountAsARetry() {
        XCTAssertTrue(PlaybackSession.shouldDeferReconnect(pathSatisfied: false))
        XCTAssertFalse(PlaybackSession.shouldDeferReconnect(pathSatisfied: true))
        XCTAssertFalse(PlaybackSession.shouldDeferReconnect(pathSatisfied: nil))
    }

    func testUnpauseKeepsAUsableItem() {
        XCTAssertTrue(PlaybackSession.shouldResumeExistingItem(.ready))
        XCTAssertTrue(PlaybackSession.shouldResumeExistingItem(.unknown))
        XCTAssertFalse(PlaybackSession.shouldResumeExistingItem(.failed))
        XCTAssertFalse(PlaybackSession.shouldResumeExistingItem(.gone))
    }
}
