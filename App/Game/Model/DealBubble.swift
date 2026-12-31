import SwiftUI

/// One dealt digit (or cell of notes) at a moment of its life: its bubble springs in as the armed digit's glass does,
/// holds the digit magnified for a moment, swells, and pops, leaving a burst that fades.
struct DealBubble {
    /// Seconds since the bubble started to grow.
    let time: Double
    /// How much the bubble magnifies what's in it, as the highlight's glass does (`CellView.magnification`).
    var magnification = 1.15

    /// The bubble pops this long after it starts to grow.
    static let popAt = 0.7
    /// It swells just before.
    static let swell = 0.09
    static let burst = 0.32
    static let duration = popAt + burst

    /// The bubble's full size, as a share of its cell: a little short of it, so neighbours stay apart.
    static let size = 0.94
    /// The highlight glass's own spring (`GlassHighlights`).
    private static let spring = Spring(duration: 0.35, bounce: 0.3)

    /// The bubble's size, as a share of its cell; 0 before it starts and once it has popped.
    var bubble: Double {
        guard time > 0, time < Self.popAt else { return 0 }
        let swelling = max(0, (time - (Self.popAt - Self.swell)) / Self.swell)
        return Self.size * Self.spring.value(target: 1, time: time) + 0.08 * swelling * swelling
    }

    /// The contents' scale: it grows with its bubble, magnified as under any glass, and springs back
    /// to its own size as the bubble pops.
    var contents: Double {
        guard time > 0 else { return 0 }
        guard time >= Self.popAt else { return magnification * Self.spring.value(target: 1, time: time) }
        return magnification - (magnification - 1) * Spring(duration: 0.25, bounce: 0.45).value(target: 1, time: time - Self.popAt)
    }

    /// How far the burst has gone, 0 to 1; nil when there's none.
    var pop: Double? {
        let t = (time - Self.popAt) / Self.burst
        return (0..<1).contains(t) ? t : nil
    }
}
