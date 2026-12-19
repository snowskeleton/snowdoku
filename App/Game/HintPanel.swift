import SwiftUI
import SudokuCore

struct HintPanel: View {
    @Bindable var game: Game
    /// The tallest the panel may be (the controls' height): past it the text scrolls, so the panel
    /// never covers the board.
    let maxHeight: Double
    /// The technique page opened from the hint, in a sheet over the game.
    @State private var learning: Technique?
    /// How far the panel is being dragged down; past a short way, letting go closes it.
    @State private var drag = 0.0

    var body: some View {
        if let h = game.hint {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    Image(systemName: "lightbulb.fill").foregroundStyle(.yellow)
                    FitsOrScrolls {
                        Text(text(h)).fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("hintText")
                    }
                    Spacer(minLength: 0)
                    Button("Close hint", systemImage: "xmark.circle.fill", action: close)
                        .labelStyle(.iconOnly)
                        .buttonStyle(.plain)
                        .font(.title2)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 52, minHeight: 52)
                        .contentShape(.rect)
                        .padding(-14) // keep the big target without pushing the text down
                }
                CardButtons {
                    if h.steps, h.level < .answer {
                        Button("More", action: showMore)
                            .buttonStyle(.bordered)
                    }
                    // Once the hint names the technique, link to its page.
                    if case .step(let s, _) = h.hint, h.level >= .technique, s.technique != .bruteForce {
                        Button { learning = s.technique } label: {
                            Label("Learn", systemImage: "book")
                        }
                        .buttonStyle(.bordered)
                        .accessibilityLabel("Learn \(s.technique.name)")
                    }
                } trailing: {
                    if applicable(h) {
                        Button(applyLabel(h), action: apply)
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: maxHeight > 0 ? maxHeight : nil, alignment: .topLeading)
            .fixedSize(horizontal: false, vertical: true)
            .background {
                RoundedRectangle(cornerRadius: 16)
                    .fill(.regularMaterial)
                    .strokeBorder(Color.primary.opacity(0.08))
            }
            .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("hintPanel")
            // A card has the controls' height at most; past this size it would show only a line or two.
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            // Swipe down to close, as with a sheet.
            .offset(y: drag)
            .gesture(DragGesture(minimumDistance: 12)
                .onChanged { drag = max(0, $0.translation.height) }
                .onEnded { e in
                    if e.translation.height > 40 || e.predictedEndTranslation.height > 120 { close() }
                    withAnimation(.spring(duration: 0.25)) { drag = 0 }
                })
            .sheet(item: $learning, onDismiss: game.resumeClock) { t in
                NavigationStack {
                    TechniqueDetailView(technique: t, showsPractice: false)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { learning = nil }
                            }
                        }
                }
                .onAppear(perform: game.pauseClock)
                #if os(macOS)
                .frame(minWidth: 480, idealWidth: 560, minHeight: 560, idealHeight: 720)
                #endif
            }
        }
    }

    func close() { withAnimation { game.hint = nil } }
    func showMore() { withAnimation { game.requestHint() } }
    func apply() { withAnimation { game.applyHint() } }

    func text(_ h: HintSession) -> String {
        switch h.hint {
        case .solved: return "The puzzle is solved!"
        case .wrongValues(let cells):
            let what = cells.count == 1 ? "\(Geometry.cellName(cells[0])) has the wrong value." : "\(cells.count) cells have wrong values."
            guard let n = game.undosToLastCorrect else { return what }
            return what + " The last board without \(cells.count == 1 ? "it" : "them") was \(counted(n, "move")) ago."
        case .missingCandidates(let cs):
            // Removed by the player, or (Snyder) left out of a box's marks.
            return "\(cs.count == 1 ? "A note you need is" : "Notes you need are") missing: \(cs.prefix(4).map(\.description).formatted())\(cs.count > 4 ? "…" : "")."
        case .unfinishedNotes(let u):
            return u.hintText(h.level)
        case .clashingNotes(let c):
            return c.hintText(h.level)
        case .step(let s, _) where h.unfinished:
            if h.level == .answer { return "The last hint isn't finished: \(s.conclusion). \(s.explanation)" }
            return "The last hint isn't finished. " + s.hintText(h.level)
        case .step(let s, let instances):
            return s.hintText(h.level, instances: instances)
        }
    }

    func applicable(_ h: HintSession) -> Bool {
        switch h.hint {
        case .solved: false
        case .step, .unfinishedNotes, .clashingNotes: h.level == .answer
        default: true
        }
    }

    func applyLabel(_ h: HintSession) -> String {
        switch h.hint {
        case .wrongValues: game.undosToLastCorrect == nil ? "Clear them" : "Go back"
        case .missingCandidates: "Restore notes"
        case .unfinishedNotes: "Add notes"
        case .clashingNotes(let c): c.notes.count == 1 ? "Remove note" : "Remove notes"
        default: "Apply"
        }
    }
}
