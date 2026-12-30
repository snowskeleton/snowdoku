import SwiftUI
#if os(macOS)
import AppKit
#else
import GameController
#endif

/// Which digit a key press means, on any keyboard layout.
enum NumberKey {
    /// `character`: what the key typed. `key`: the number-row key that's down, by its place on the keyboard.
    /// A typed digit is that digit (the number pad's too). Otherwise the key's place decides, since what the
    /// number row types besides digits differs: Shift+7 is & in the US and / in Germany, and a French 1 is a
    /// plain &. With no place known, the symbol is read as the US or French layout's.
    static func digit(_ character: Character?, shift: Bool, key: Int?) -> Int? {
        if let n = character?.wholeNumberValue { return (1...9).contains(n) ? n : nil }
        return key ?? character.flatMap { (shift ? us : french)[$0] }
    }

    /// Shift and the number row, US.
    private static let us: [Character: Int] = ["!": 1, "@": 2, "#": 3, "$": 4, "%": 5, "^": 6, "&": 7, "*": 8, "(": 9]
    /// The number row without Shift, French: the Mac's, and the PC's where it differs.
    private static let french: [Character: Int] = ["&": 1, "é": 2, "\"": 3, "'": 4, "(": 5, "§": 6, "-": 6, "è": 7, "!": 8, "_": 8, "ç": 9]

    /// The number-row key being pressed, 1 to 9, if that can be told.
    @MainActor static var pressed: Int? {
        #if os(macOS)
        guard let e = NSApp.currentEvent, e.type == .keyDown else { return nil }
        return [18, 19, 20, 21, 23, 22, 26, 28, 25].firstIndex(of: Int(e.keyCode)).map { $0 + 1 }
        #else
        guard let keyboard = GCKeyboard.coalesced?.keyboardInput else { return nil }
        let codes: [GCKeyCode] = [.one, .two, .three, .four, .five, .six, .seven, .eight, .nine]
        let down = codes.indices.filter { keyboard.button(forKeyCode: codes[$0])?.isPressed == true }
        return down.count == 1 ? down[0] + 1 : nil
        #endif
    }
}
