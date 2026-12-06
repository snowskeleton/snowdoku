import SwiftUI

/// Settings → Entry: how digits and notes go in. Smart Entry, the pad, notes, typo protection and,
/// with a pointer, Shift-click. Each setting has its own section, so its explanation sits right
/// under it.
struct EntrySettingsView: View {
    @AppStorage("padLayout") private var padLayout: PadLayout = .standard
    @AppStorage("smartEntry") private var smartEntry = true
    @AppStorage("noteNotation") private var noteNotation: NoteNotation = .standard
    @AppStorage("autoRemoveNotes") private var autoRemoveNotes = true
    @AppStorage("dragNotes") private var dragNotes = true
    @AppStorage("smartEntrySkipsClashes") private var skipsClashes = true
    @AppStorage("protectValues") private var protectValues = true
    @AppStorage("reenterUndoes") private var reenterUndoes = true
    @AppStorage("shiftClickNotes") private var shiftClickNotes = true

    var padFooter: String {
        switch (smartEntry, padLayout) {
        case (true, .onePad): "With Smart Entry, the digits sit in a 3×3 grid with Undo, Fill and Hint beside them."
        case (true, .twoPads): "With Smart Entry, the digits sit in one row under a row of Undo, Erase, Fill and Hint."
        case (false, .twoPads): "One pad enters digits, the other enters notes."
        case (false, .onePad):
            noteNotation == .auto
                ? "Keys beside the pad choose what it enters: digits or notes."
                : "Keys beside the pad choose what it enters: digits, notes in the cell's 3×3 grid, or notes centered in the cell."
        }
    }

    var body: some View {
        Form {
            Section {
                NavigationLink(value: SettingsRoute.smartEntry) {
                    LabeledContent("Smart Entry", value: smartEntry ? "On" : "Off")
                }
            } footer: {
                Text("The pad enters notes, and a digit your notes prove goes in as a digit, so you never switch modes.")
            }
            Section {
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
            } header: {
                Text("Notes")
            } footer: {
                Text(noteNotation == .auto
                     ? "Auto centers a cell's notes while it has three or fewer, and uses the 3×3 grid from four."
                     : "Manual always uses the 3×3 grid. The one pad gets a Center key for notes centered in the cell.")
            }
            Section {
                Toggle("Remove notes when placing a digit", isOn: $autoRemoveNotes)
            } footer: {
                Text("Placing a digit clears that digit from the notes in its row, column and box.")
            }
            Section {
                Toggle("Drag to add notes", isOn: $dragNotes)
            } footer: {
                Text("With a digit chosen, drag across cells to note it in each one. With none chosen, drag to select several cells, then tap a digit to note it in all of them.")
            }
            if dragNotes {
                Section {
                    Toggle("Skip notes that break a rule", isOn: $skipsClashes)
                        .padding(.leading)
                } footer: {
                    Text("Noting by drag, or in several selected cells, leaves out the cells where that digit is already placed in the row, column or box. A note you enter in one cell always goes in.")
                        .padding(.leading)
                }
            }

            Section {
                Toggle("Disable overwriting", isOn: $protectValues)
            } header: {
                Text("Typo protection")
            } footer: {
                Text("A digit can't replace another one. Clear the cell first.")
            }
            Section {
                Toggle("Undo on re-entry", isOn: $reenterUndoes)
            } footer: {
                Text("Entering the digit you just placed again takes it back and brings back the notes it cleared.")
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
