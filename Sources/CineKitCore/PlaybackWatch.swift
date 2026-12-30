/// Tells a channel that plays from one that is off air, which often hangs without an error (ADR 0026).
public struct PlaybackWatch: Sendable {
    public enum Phase: Sendable {
        case opening, playing, failed
    }

    private static let patience = Duration.seconds(15)

    public private(set) var phase = Phase.opening
    /// The last time it was not waiting for the channel. The clock stops with the Mac asleep, which is not the channel's fault.
    private var waitingSince: SuspendingClock.Instant

    public init(now: SuspendingClock.Instant) {
        waitingSince = now
    }

    public mutating func update(isPlaying: Bool, hasFailed: Bool, isPaused: Bool, now: SuspendingClock.Instant) {
        guard phase != .failed else { return }
        if isPlaying { phase = .playing }
        if isPlaying || isPaused { waitingSince = now }
        if hasFailed || now - waitingSince >= Self.patience { phase = .failed }
    }
}
