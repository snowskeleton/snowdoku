import SwiftUI

/// The highlighted digit's mark on a cell, drawn as a Liquid Glass bubble (iOS / macOS 26).
/// It pops in with a spring when its digit is picked and shrinks away when another is.
struct GlassBubble: View {
    enum Kind: Equatable { case value, note }

    let kind: Kind?
    let size: CGFloat
    /// Seconds to wait before popping, so a new digit's bubbles ripple out from the selection.
    let delay: Double
    let tint: Double

    var body: some View {
        ZStack {
            if let kind {
                bubble(kind)
                    .transition(.scale(scale: 0.3).combined(with: .opacity))
            }
        }
        .frame(width: size, height: size)
        .animation(.spring(duration: 0.4, bounce: 0.45).delay(delay), value: kind)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    func bubble(_ kind: Kind) -> some View {
        let inset = size * (kind == .value ? 0.07 : 0.16)
        if #available(iOS 26, macOS 26, *) {
            Color.clear
                .glassEffect(.regular.tint(.accentColor.opacity(kind == .value ? tint : tint * 0.6)), in: Circle())
                .padding(inset)
        }
    }
}

extension GlassBubble {
    static var isAvailable: Bool {
        if #available(iOS 26, macOS 26, *) { return true }
        return false
    }
}
