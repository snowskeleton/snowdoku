import SwiftUI

/// Offers the reminders before the system's own prompt, which can be shown only once.
struct ReminderOfferView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var answered = false

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "bell")
                .font(.largeTitle)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text("Reminders").font(.title2.bold())
            Text("An occasional nudge to play the daily.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            VStack(spacing: 10) {
                Button { answer(true) } label: { Text("Remind Me").frame(maxWidth: .infinity) }
                    .glassProminentButton()
                Button { answer(false) } label: { Text("Not Now").frame(maxWidth: .infinity) }
                    .glassButton()
            }
            .controlSize(.large)
            .padding(.top, 8)
        }
        .padding(24)
        .frame(maxWidth: 420)
        .fixedSize(horizontal: false, vertical: true)
        .modifier(FittedSheet())
        // Swiped away.
        .onDisappear { if !answered { Metrics.reminderOfferAnswered("dismissed") } }
    }

    private func answer(_ yes: Bool) {
        answered = true
        Metrics.reminderOfferAnswered(yes ? "yes" : "no")
        dismiss()
        if yes { Task { await Reminders.shared.setWanted(true, from: "offer") } }
    }
}

/// A sheet as tall as its content, at any text size.
private struct FittedSheet: ViewModifier {
    @State private var height = 320.0

    func body(content: Content) -> some View {
        ScrollView { content.frame(maxWidth: .infinity).onGeometryChange(for: Double.self) { $0.size.height } action: { height = $0 } }
            .scrollBounceBehavior(.basedOnSize)
            .presentationDetents([.height(height)])
            #if os(macOS)
            .frame(width: 360, height: height)
            #endif
    }
}
