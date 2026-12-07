import SwiftUI

/// A tap or click on the board, reported at its location in the view's own space, with whether Shift
/// was held and whether it was a finger (not a pointer or pencil). SwiftUI's tap gesture reports
/// neither, so this wraps UIKit's recognizer. (The Mac reads Shift from NSEvent in a plain SwiftUI tap.)
#if os(iOS)
struct BoardClick: UIGestureRecognizerRepresentable {
    let action: (CGPoint, _ shift: Bool, _ touch: Bool) -> Void

    /// Remembers whether the tap was a finger (`.direct`).
    final class Recognizer: UITapGestureRecognizer {
        var direct = false

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            direct = touches.first?.type == .direct
            super.touchesBegan(touches, with: event)
        }
    }

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        let g = Recognizer()
        g.buttonMaskRequired = .primary
        return g
    }

    func handleUIGestureRecognizerAction(_ g: Recognizer, context: Context) {
        if g.state == .ended { action(context.converter.localLocation, g.modifierFlags.contains(.shift), g.direct) }
    }
}
#endif

/// A long press on the board (iOS only; the Mac has keyboard shortcuts), in board-local points:
/// `began` once the press is recognized, so the player feels it while still holding, then `ended`
/// on release.
#if os(iOS)
enum BoardPressEvent {
    case began(CGPoint)
    case ended

    /// How long a press must be held.
    static let holdDuration = 0.4
}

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
