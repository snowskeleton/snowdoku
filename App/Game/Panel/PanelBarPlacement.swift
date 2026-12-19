import SwiftUI

extension EnvironmentValues {
    /// The panel bar's own items (highlighter, menu) sit in the navigation bar instead, for screens
    /// where the system puts that bar in a column beside the content (the iPhone Duo's cover screen),
    /// so the board gets the bar's row.
    @Entry var panelBarInToolbar = false
}
