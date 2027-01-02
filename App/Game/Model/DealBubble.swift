import SwiftUI

/// One dealt number at a moment of its life: its bubble springs to most of its size, keeps
/// swelling slowly with the digit in it, so it's never still, and pops, leaving a burst that fades.
struct DealBubble {
    /// Seconds since the bubble started to grow.
    let time: Double

    /// The bubble pops this long after it starts to grow.
    static let popAt = 0.7
    static let burst = 0.32
    static let duration = popAt + burst

    /// The size it springs to, as a share of its room, and how much the slow swelling adds by the pop.
    private static let sprung = 0.79, swell = 0.26
    /// Almost no bounce: springing back would fight the swelling, and the bubble would seem to stop.
    private static let spring = Spring(duration: 0.3, bounce: 0.12)
    /// The number's scale next to its bubble's size: magnified, as under any glass.
    private static let magnified = 1.18

    private static func size(at time: Double) -> Double {
        sprung * spring.value(target: 1, time: time) + swell * pow(time / popAt, 1.3)
    }

    /// The bubble's size, as a share of its room; 0 before it starts and once it has popped.
    var bubble: Double {
        guard time > 0, time < Self.popAt else { return 0 }
        return Self.size(at: time)
    }

    /// The number's scale: it grows with its bubble, and springs back to its own size as the bubble pops.
    var contents: Double {
        guard time > 0 else { return 0 }
        guard time >= Self.popAt else { return Self.magnified * Self.size(at: time) }
        let popped = Self.magnified * Self.size(at: Self.popAt)
        return popped + (1 - popped) * Spring(duration: 0.25, bounce: 0.45).value(target: 1, time: time - Self.popAt)
    }

    /// How far the burst has gone, 0 to 1; nil when there's none.
    var pop: Double? {
        let t = (time - Self.popAt) / Self.burst
        return (0..<1).contains(t) ? t : nil
    }
}
