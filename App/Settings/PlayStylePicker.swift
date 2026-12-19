import SwiftUI

/// Settings → Play style: pick a preset, then change anything from there. It reads Custom as soon
/// as the settings match no preset (`PlayStyle.current`).
struct PlayStylePicker: View {
    @State private var current = PlayStyle.current()

    var body: some View {
        GlassSection(footer: current?.summary ?? "Your own mix.") {
            LabeledContent("Play style") {
                Picker("Play style", selection: Binding(get: { current }, set: { style in
                    style?.apply()
                    current = PlayStyle.current()
                })) {
                    ForEach(PlayStyle.allCases) { Text($0.label).tag(PlayStyle?.some($0)) }
                    if current == nil { Text("Custom").tag(PlayStyle?.none) }
                }
                .labelsHidden()
            }
            .glassRow()
        }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification).receive(on: RunLoop.main)) { _ in
            current = PlayStyle.current()
        }
        .onAppear { current = PlayStyle.current() }
    }
}
