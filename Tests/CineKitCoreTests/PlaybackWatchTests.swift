import Testing
@testable import CineKitCore

struct PlaybackWatchTests {
    let start = SuspendingClock.now

    private func watch(_ updates: (seconds: Int, isPlaying: Bool, hasFailed: Bool, isPaused: Bool)...) -> PlaybackWatch {
        var watch = PlaybackWatch(now: start)
        for update in updates {
            watch.update(isPlaying: update.isPlaying, hasFailed: update.hasFailed, isPaused: update.isPaused, now: start + .seconds(update.seconds))
        }
        return watch
    }

    @Test func opensUntilItPlays() {
        #expect(watch().phase == .opening)
        #expect(watch((14, false, false, false)).phase == .opening)
        #expect(watch((14, true, false, false)).phase == .playing)
    }

    @Test func playerErrorFailsAtOnce() {
        #expect(watch((1, false, true, false)).phase == .failed)
        #expect(watch((1, true, false, false), (2, false, true, false)).phase == .failed)
    }

    @Test func fifteenSecondsWithoutOpeningFail() {
        #expect(watch((15, false, false, false)).phase == .failed)
    }

    @Test func fifteenSecondsStalledFail() {
        #expect(watch((60, true, false, false), (74, false, false, false)).phase == .playing)
        #expect(watch((60, true, false, false), (75, false, false, false)).phase == .failed)
    }

    @Test func pausedTimeDoesNotCount() {
        #expect(watch((5, true, false, false), (600, false, false, true)).phase == .playing)
        #expect(watch((5, true, false, false), (600, false, false, true), (614, false, false, false)).phase == .playing)
    }

    @Test func failedIsFinal() {
        #expect(watch((15, false, false, false), (16, true, false, false)).phase == .failed)
    }
}
