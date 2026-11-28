import SwiftUI

/// A tap or click on the board, reported at its location in the view's own space, with whether Shift
/// was held and whether it was a finger touch (not a pointer). `secondary` listens for right-clicks instead. SwiftUI's tap gesture reports neither
/// modifiers nor buttons, so this wraps the platform recognizer. (The Mac reads Shift from NSEvent in
/// a plain SwiftUI tap and uses this only for right-clicks.)
#if os(iOS)
struct BoardClick: UIGestureRecognizerRepresentable {
    var secondary = false
    let action: (CGPoint, _ shift: Bool, _ touch: Bool) -> Void

    /// Remembers whether the tap was a finger (`.direct`) rather than a pointer or pencil.
    final class Recognizer: UITapGestureRecognizer {
        var direct = false

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            direct = touches.first?.type == .direct
            super.touchesBegan(touches, with: event)
        }
    }

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        let g = Recognizer()
        g.buttonMaskRequired = secondary ? .secondary : .primary
        return g
    }

    func handleUIGestureRecognizerAction(_ g: Recognizer, context: Context) {
        if g.state == .ended { action(context.converter.localLocation, g.modifierFlags.contains(.shift), g.direct) }
    }
}
#else
struct BoardClick: NSGestureRecognizerRepresentable {
    var secondary = false
    let action: (CGPoint, _ shift: Bool, _ touch: Bool) -> Void

    func makeNSGestureRecognizer(context: Context) -> NSClickGestureRecognizer {
        let g = NSClickGestureRecognizer()
        g.buttonMask = secondary ? 0x2 : 0x1
        return g
    }

    func handleNSGestureRecognizerAction(_ g: NSClickGestureRecognizer, context: Context) {
        if g.state == .ended { action(context.converter.localLocation, NSEvent.modifierFlags.contains(.shift), false) }
    }
}
#endif

/// A long press on the board (iOS: a touch held in place), in board-local points: `began` once
/// the press is recognized, so the player feels it while still holding, then `ended` on release.
enum BoardPressEvent {
    case began(CGPoint)
    case ended

    /// How long a press must be held.
    static let holdDuration = 0.4
}

#if os(iOS)
struct BoardLongPress: UIGestureRecognizerRepresentable {
    let action: (BoardPressEvent) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let g = UILongPressGestureRecognizer()
        g.minimumPressDuration = BoardPressEvent.holdDuration
        return g
    }

    func handleUIGestureRecognizerAction(_ g: UILongPressGestureRecognizer, context: Context) {
        switch g.state {
        case .began: action(.began(context.converter.localLocation))
        case .ended: action(.ended)
        default: break
        }
    }
}
#endif

/// Right-clicks on the board. Attaching an AppKit recognizer needs macOS 26; earlier Macs go without.
struct RightClick: ViewModifier {
    let action: (CGPoint) -> Void

    func body(content: Content) -> some View {
        #if os(iOS)
        content.gesture(BoardClick(secondary: true) { p, _, _ in action(p) })
        #else
        if #available(macOS 26, *) {
            content.gesture(BoardClick(secondary: true) { p, _, _ in action(p) })
        } else {
            content
        }
        #endif
    }
}
