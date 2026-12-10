import SwiftUI

/// While highlighting, this covers the pads: a swatch per color, an eraser and Done. Taps and
/// drags on the board paint with the chosen swatch; tapping a cell already that color clears it.
struct HighlightPalette: View {
    @Bindable var game: Game
    @AppStorage("highlightColor") private var lastColor = Int(HighlightColor.yellow.rawValue)
    @ScaledMetric private var swatch = 40.0

    var body: some View {
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { swatches }
                Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                    GridRow { ForEach(HighlightColor.allCases.prefix(4)) { swatchButton($0) } }
                    GridRow {
                        ForEach(HighlightColor.allCases.suffix(2)) { swatchButton($0) }
                        eraser
                    }
                }
            }
            HStack {
                Button("Clear All", systemImage: "trash", role: .destructive) { game.clearHighlights() }
                    .disabled(!game.hasHighlights)
                Spacer()
                Button("Done") { game.highlighting = nil }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(.regularMaterial)
                .strokeBorder(Color.primary.opacity(0.08))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Highlight colors")
    }

    @ViewBuilder var swatches: some View {
        ForEach(HighlightColor.allCases) { swatchButton($0) }
        eraser
    }

    func swatchButton(_ c: HighlightColor) -> some View {
        let on = game.highlighting == .color(c)
        return Button {
            game.highlighting = .color(c)
            lastColor = Int(c.rawValue)
        } label: {
            Circle()
                .fill(c.color.opacity(0.75))
                .frame(width: swatch, height: swatch)
                .overlay { Circle().strokeBorder(Color.primary, lineWidth: on ? 3 : 0) }
                .padding(3)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(c.name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    var eraser: some View {
        let on = game.highlighting == .eraser
        return Button { game.highlighting = .eraser } label: {
            Image(systemName: "eraser")
                .font(.title3)
                .frame(width: swatch, height: swatch)
                .background(Circle().fill(Color.primary.opacity(0.08)))
                .overlay { Circle().strokeBorder(Color.primary, lineWidth: on ? 3 : 0) }
                .padding(3)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove highlight")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
