import SwiftUI
import SudokuCore

struct SettingsView: View {
    @AppStorage("mistakeMode") private var mistakeMode: MistakeMode = .conflicts
    @AppStorage("showTimer") private var showTimer = true
    @AppStorage("padLayout") private var padLayout: PadLayout = .standard
    @AppStorage("shiftClickNotes") private var shiftClickNotes = true
    @AppStorage("rightClickRemovesNote") private var rightClickRemovesNote = true
    @State private var showWhatsNew = false

    var body: some View {
        Form {
            Section("Mistakes") {
                Picker("Show mistakes", selection: $mistakeMode) {
                    ForEach(MistakeMode.allCases) { Text($0.label).tag($0) }
                }
            }
            Section {
                Picker("Layout", selection: $padLayout) {
                    ForEach(PadLayout.allCases) { Text($0.label).tag($0) }
                }
            } header: {
                Text("Number pad")
            } footer: {
                Text((padLayout == .twoPads
                      ? "One pad enters values, the other enters notes."
                      : "Keys beside the pad choose what it enters: digits, notes in the cell's 3×3 grid, or notes centered in the cell."))
            }
            Section {
                NavigationLink("Smart Grid", value: SettingsRoute.smartGrid)
            } footer: {
                Text("Notes, typo protection, highlighting, finishing endgames, and Smart Entry.")
            }
            if showsPointerSettings {
                Section {
                    Toggle("Shift-click enters a note", isOn: $shiftClickNotes)
                    Toggle("Right-click removes a note", isOn: $rightClickRemovesNote)
                } header: {
                    Text("Mouse and trackpad")
                } footer: {
                    Text("With a digit chosen on either pad, Shift-click puts it in a cell as a note, and right-click takes that note out.")
                }
            }
            Section("Display") {
                Toggle("Show timer", isOn: $showTimer)
            }
            Section("About") {
                LabeledContent("Version", value: Changelog.currentVersion)
                Button("What's New") { showWhatsNew = true }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Settings")
        .sheet(isPresented: $showWhatsNew) { WhatsNewView() }
        .navigationDestination(for: SettingsRoute.self) { $0.destination }
        #if DEBUG
        .task {
            if ProcessInfo.processInfo.arguments.contains("-whatsNew") { showWhatsNew = true }
            if ProcessInfo.processInfo.arguments.contains("-smartEntryPage") { SettingsNavigation.shared.path = [.smartEntry] }
        }
        #endif
    }

    /// Mac and iPad have a pointer; iPhone doesn't.
    var showsPointerSettings: Bool {
        #if os(iOS)
        UIDevice.current.userInterfaceIdiom == .pad
        #else
        true
        #endif
    }
}
