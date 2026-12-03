import SwiftUI
import SudokuCore

struct SettingsView: View {
    @AppStorage("mistakeMode") private var mistakeMode: MistakeMode = .conflicts
    @AppStorage("showNoteMistakes") private var showNoteMistakes = true
    @AppStorage("showTimer") private var showTimer = true
    @AppStorage("padLayout") private var padLayout: PadLayout = .standard
    @AppStorage("shiftClickNotes") private var shiftClickNotes = true
    @AppStorage("rightClickRemovesNote") private var rightClickRemovesNote = true
    @AppStorage("smartEntry") private var smartEntry = true
    @AppStorage("noteNotation") private var noteNotation: NoteNotation = .standard
    @State private var showWhatsNew = false

    var padFooter: String {
        if smartEntry {
            return "With Smart Entry on, the pad's digits enter notes, and tapping the last note left enters it as a digit. Turn Smart Entry off in Smart Grid to enter digits directly."
        }
        if padLayout == .twoPads { return "One pad enters values, the other enters notes." }
        return noteNotation == .auto
            ? "Keys beside the pad choose what it enters: digits or notes."
            : "Keys beside the pad choose what it enters: digits, notes in the cell's 3×3 grid, or notes centered in the cell."
    }

    var body: some View {
        Form {
            Section {
                Picker("Show mistakes", selection: $mistakeMode) {
                    ForEach(MistakeMode.allCases) { Text($0.label).tag($0) }
                }
                Toggle("Show mistakes in notes", isOn: $showNoteMistakes)
                    .disabled(mistakeMode == .off)
            } header: {
                Text("Mistakes")
            } footer: {
                Text("A note turns red when its digit is already placed in the same row, column or box.")
            }
            Section {
                Picker("Layout", selection: $padLayout) {
                    ForEach(PadLayout.allCases) { Text($0.label).tag($0) }
                }
            } header: {
                Text("Number pad")
            } footer: {
                Text(padFooter)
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
