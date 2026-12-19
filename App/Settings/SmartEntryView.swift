import SwiftUI

/// Settings → Entry → Smart Entry: what it may use to rule digits out, and looping examples of
/// what it does. Turning it on or off is the Entry page's Number pad choice.
struct SmartEntryView: View {
    @AppStorage("smartEntry") private var smartEntry = true

    var body: some View {
        ScrollViewReader { proxy in
            GlassPage(spacing: 24) {
                GlassSection {
                    Text(SmartEntryExamples.summary).glassRow()
                }
                GlassSection(title: "Techniques") {
                    ForEach(SmartEntryLogicOption.allCases) { SmartEntryLogicToggle($0).glassRow() }
                }
                .disabled(!smartEntry)
                SmartEntryExamples()
            }
            #if DEBUG
            // -smartEntryPage bottom: open scrolled down, to screenshot the last demo.
            .task {
                if ProcessInfo.processInfo.arguments.contains("bottom") {
                    try? await Task.sleep(for: .milliseconds(300))
                    proxy.scrollTo("takeBack", anchor: .top)
                }
            }
            #endif
        }
        .navigationTitle("Smart Entry")
    }
}
