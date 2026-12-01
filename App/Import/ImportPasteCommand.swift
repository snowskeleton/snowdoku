import SwiftUI

/// Command-V (and Edit → Paste) on the import screen: on the Mac, and on iPadOS 27 and later.
/// Earlier iPadOS has the on-screen Paste button only.
struct ImportPasteCommand: ViewModifier {
    let action: ([ImportPayload]) -> Void

    func body(content: Content) -> some View {
        #if os(macOS)
        content.pasteDestination(for: ImportPayload.self, action: action)
        #else
        if #available(iOS 27.0, *) {
            content.pasteDestination(for: ImportPayload.self, action: action)
        } else {
            content
        }
        #endif
    }
}
