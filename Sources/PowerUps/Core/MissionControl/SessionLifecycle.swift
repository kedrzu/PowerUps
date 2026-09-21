import Foundation

/// Turns a stream of "is the exposé backdrop there?" readings into begin and end
/// events, with a deliberately lopsided debounce.
///
/// Opening is reported on the first sighting: latency is what the user feels,
/// and arming a moment too early costs nothing because clicks are gated on the
/// live reading anyway.
///
/// Closing waits. A three-finger swipe tears the backdrop down and rebuilds it
/// mid-gesture, so a session that ends on the first miss dies in the user's
/// hand. Five misses at 120 ms is ~600 ms — longer than the gap, far shorter
/// than anyone can exit Mission Control and reach for a middle click.
struct SessionLifecycle: Equatable, Sendable {

    enum Effect: Equatable, Sendable {
        case none
        case begin
        case end
    }

    private(set) var isActive = false
    private var misses = 0

    /// Consecutive misses before a session is considered over.
    var missThreshold = 5

    mutating func tick(surfacePresent: Bool) -> Effect {
        if surfacePresent {
            misses = 0
            guard !isActive else { return .none }
            isActive = true
            return .begin
        }

        guard isActive else { return .none }
        misses += 1
        guard misses >= missThreshold else { return .none }
        isActive = false
        misses = 0
        return .end
    }

    /// Forgets everything, without emitting an effect. Used when the power-up
    /// itself is switched off, where the caller already knows to tear down.
    mutating func reset() {
        isActive = false
        misses = 0
    }
}
