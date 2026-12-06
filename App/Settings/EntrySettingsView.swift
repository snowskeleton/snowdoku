import SwiftUI

/// Settings → Entry: how digits and notes go in. The pad, Smart Entry, notes, typo protection and,
/// with a pointer, Shift-click.
struct EntrySettingsView: View {
    @AppStorage("padLayout") private var padLayout: PadLayout = .standard
    @AppStorage("smartEntry") private var smartEntry = true
    @AppStorage("noteNotation") private var noteNotation: NoteNotation = .standard
    @AppStorage("autoRemoveNotes") private var autoRemoveNotes = true
    @AppStorage("smartEntrySkipsClashes") private var skipsClashes = true
    @AppStorage("protectValues") private var protectValues = true
    @AppStorage("reenterUndoes") private var reenterUndoes = true
    @AppStorage("shiftClickNotes") private var shiftClickNotes = true

    var padFooter: String {
        if smartEntry {
            return "With Smart Entry on, the pad's digits enter notes, and tapping the last note left enters it as a digit."
        }
        if padLayout == .twoPads { return "One pad enters values, the other enters notes." }
        return noteNotation == .auto
            ? "Keys beside the pad choose what it enters: digits or notes."
            : "Keys beside the pad choose what it enters: digits, notes in the cell's 3×3 grid, or notes centered in the cell."
    }

    var body: some View {
        Form {
            Section {
                NavigationLink(value: SettingsRoute.smartEntry) {
                    LabeledContent("Smart Entry", value: smartEntry ? "On" : "Off")
                }
                Picker("Number pad", selection: $padLayout) {
                    ForEach(PadLayout.allCases) { Text($0.label).tag($0) }
                }
            } footer: {
                Text(padFooter)
            }
            Section {
                Picker("Note style", selection: $noteNotation) {
                    ForEach(NoteNotation.allCases) { Text($0.label).tag($0) }
                }
                Toggle("Remove notes when placing a digit", isOn: $autoRemoveNotes)
                Toggle("Skip notes that break a rule", isOn: $skipsClashes)
            } header: {
                Text("Notes")
            } footer: {
                Text("Auto centers up to three notes and uses the grid from four; Manual always uses the grid, with a Center key on the one pad for centered notes. Placing a digit can clear it from the notes in its row, column and box. Dragging a note across cells, or adding one to several selected cells, can leave out the cells where that digit is already placed nearby.")
            }
            Section {
                Toggle("Don't type over digits", isOn: $protectValues)
                Toggle("Entering a digit again undoes it", isOn: $reenterUndoes)
            } header: {
                Text("Typo protection")
            } footer: {
                Text("A digit can't replace another until you clear the cell. Entering the digit you just placed again takes it back and restores the notes it cleared.")
            }
            if showsPointerSettings {
                Section {
                    Toggle("Shift-click enters a note", isOn: $shiftClickNotes)
                } header: {
                    Text("Mouse and trackpad")
                } footer: {
                    Text("With a digit chosen on either pad, Shift-click puts it in a cell as a note.")
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Entry")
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
