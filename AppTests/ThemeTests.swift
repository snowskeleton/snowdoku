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
}
