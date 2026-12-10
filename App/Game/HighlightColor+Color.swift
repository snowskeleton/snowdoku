import SwiftUI

extension HighlightColor {
    var color: Color {
        switch self {
        case .yellow: .yellow
        case .green: .green
        case .blue: .blue
        case .purple: .purple
        case .pink: .pink
        case .orange: .orange
        }
    }
}
