import SwiftUI
import Testing
@testable import Snowdoku

/// A picked color becomes the deep stop of the icon's gradient, and the other two follow from it.
@Suite struct ThemeTests {
    /// The icon's own blue gives back the icon's three colors.
    @Test func defaultIsTheIcon() {
        let theme = Theme(hex: "", dark: false)
        #expect(Theme.hex(theme.deep) == "007CA9")
        #expect(Theme.hex(theme.middle) == "32B3D4")
        #expect(Theme.hex(theme.light) == "63E9FF")
        #expect(Theme.hex(Theme(hex: "", dark: true).accent) == "32B3D4")
    }

    @Test func pickedColorIsTheDeepStop() {
        let theme = Theme(hex: "A93000", dark: false)
        #expect(Theme.hex(theme.deep) == "A93000")
        #expect(Theme.hex(theme.accent) == "A93000")
        #expect(Theme.hex(Theme.color(hex: "A93000")) == "A93000")
    }

    @Test func badHexFallsBackToTheIcon() {
        #expect(Theme.hex(Theme(hex: "nope", dark: false).deep) == "007CA9")
    }

    /// Any pick reads on the board: white in light mode, black or navy in dark mode, yellow.
    @Test(arguments: ["FFFFFF", "FFFF00", "000000", "000040", "00FF00", "C2410C"], [false, true])
    func accentIsReadable(hex: String, dark: Bool) {
        let accent = Theme.rgb(hex: Theme.hex(Theme(hex: hex, dark: dark).accent))!
        let surface: Theme.RGB = dark ? (0, 0, 0) : (1, 1, 1)
        // Rounded to a byte on the way out, so allow a hair under.
        #expect(Theme.contrast(accent, surface) >= Theme.minimumContrast - 0.05)
    }

    /// A pick that already reads well stays exactly as picked.
    @Test func readablePickIsUntouched() {
        #expect(Theme.hex(Theme(hex: "7A1FA2", dark: false).accent) == "7A1FA2")
    }
}
