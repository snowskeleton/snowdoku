import SwiftUI

extension EnvironmentValues {
    /// The colors picked in Settings → Appearance, for this window's light or dark mode (`themed()`).
    @Entry var theme: Theme = .standard
}
