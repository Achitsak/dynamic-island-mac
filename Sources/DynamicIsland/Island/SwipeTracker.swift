import AppKit

/// Turns two-finger scrolling on a trackpad (or Magic Mouse) into single swipes.
struct SwipeTracker {
    enum Direction {
        case left, right, up, down
    }

    /// How far the fingers travel before it counts, in points.
    static let threshold: CGFloat = 32

    private var x: CGFloat = 0
    private var y: CGFloat = 0
    private var done = false

    mutating func track(_ event: NSEvent) -> Direction? {
        // Ordinary mouse wheels and the glide after lifting the fingers don't count.
        guard event.hasPreciseScrollingDeltas, event.momentumPhase.isEmpty else { return nil }
        // Deltas follow the content; with "natural" scrolling off that is the opposite of the fingers.
        let sign: CGFloat = event.isDirectionInvertedFromDevice ? 1 : -1
        return track(dx: event.scrollingDeltaX * sign, dy: event.scrollingDeltaY * sign, begins: event.phase == .began)
    }

    /// Returns a direction at most once per gesture.
    mutating func track(dx: CGFloat, dy: CGFloat, begins: Bool) -> Direction? {
        if begins { self = SwipeTracker() }
        guard !done else { return nil }
        x += dx
        y += dy
        let (across, along) = (abs(x), abs(y))
        guard max(across, along) >= Self.threshold else { return nil }
        // Diagonal so far: wait until it is clearly one or the other.
        guard max(across, along) > 1.5 * min(across, along) else { return nil }
        done = true
        if across > along { return x < 0 ? .left : .right }
        return y < 0 ? .up : .down
    }
}
