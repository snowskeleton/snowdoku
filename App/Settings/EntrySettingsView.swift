import SwiftUI
import SudokuCore

/// Settings → Entry: how digits and notes go in. Smart Entry, the pad, notes, touch, typo protection
/// and, with a pointer, Shift-click. Each setting has its own section, so its explanation sits right
/// under it.
struct EntrySettingsView: View {
    @AppStorage("padLayout") private var padLayout: PadLayout = .standard
    @AppStorage("smartEntry") private var smartEntry = true
    @AppStorage("noteNotation") private var noteNotation: NoteNotation = .standard
    @AppStorage("solvingMethod") private var solvingMethod: SolvingMethod = .standard
    @AppStorage("autoRemoveNotes") private var autoRemoveNotes = true
    @AppStorage("dragNotes") private var dragNotes = true
    @AppStorage("smartEntrySkipsClashes") private var skipsClashes = true
    @AppStorage("protectValues") private var protectValues = true
    @AppStorage("reenterUndoes") private var reenterUndoes = true
    @AppStorage("shiftClickNotes") private var shiftClickNotes = true
    @AppStorage("adaptiveTaps") private var adaptiveTaps = true

    var padFooter: String {
        switch (smartEntry, padLayout) {
        case (true, .onePad): "Digits in a 3×3 grid, with Undo, Fill and Hint beside them."
        case (true, .twoPads): "Digits in one row, with Undo, Erase, Fill and Hint above."
        case (false, .twoPads): "One pad for digits, one for notes."
        case (false, .onePad):
            noteNotation == .auto
                ? "A switch picks digits or notes."
                : "A switch picks digits, notes, or centered notes."
        }
    }

    var body: some View {
        Form {
            Section {
                NavigationLink(value: SettingsRoute.smartEntry) {
                    LabeledContent("Smart Entry", value: smartEntry ? "On" : "Off")
                }
            } footer: {
                Text("Tap to add notes. When only one digit can fit in a cell, tapping that digit places it.")
            }
            Section {
                Picker("Number pad", selection: $padLayout) {
                    ForEach(PadLayout.allCases) { Text($0.label).tag($0) }
                }
            } footer: {
                Text(padFooter)
            }

            Section {
                Picker("Solving method", selection: $solvingMethod) {
                    ForEach(SolvingMethod.allCases) { Text($0.label).tag($0) }
                }
            } header: {
                Text("Notes")
            } footer: {
                Text(solvingMethod.footer)
            }
            Section {
                Picker("Note style", selection: $noteNotation) {
                    ForEach(NoteNotation.allCases) { Text($0.label).tag($0) }
                }
            } footer: {
                Text(noteNotation == .auto
                     ? "Up to 3 notes sit in the middle. 4 or more go in a grid."
                     : "Notes always go in a grid. A Center key puts them in the middle.")
            }
            Section {
                Toggle("Remove notes when placing a digit", isOn: $autoRemoveNotes)
            } footer: {
                Text("Placing a digit removes that digit from the notes in its row, column and box.")
            }
            Section {
                Toggle("Drag to add notes", isOn: $dragNotes)
            } footer: {
                Text("Drag across cells to note a digit in all of them.")
            }
            if dragNotes {
                Section {
                    Toggle("Skip notes that break a rule", isOn: $skipsClashes)
                        .padding(.leading)
                } footer: {
                    Text("A drag skips cells whose row, column or box already has that digit.")
                        .padding(.leading)
                }
            }

            #if os(iOS)
            Section {
                Toggle("Catch near misses", isOn: $adaptiveTaps)
            } header: {
                Text("Touch")
            } footer: {
                Text("With a digit chosen, a tap near a cell's edge can go to the cell next to it, if that cell has the digit as a note.")
            }
            #endif

            Section {
                Toggle("Disable overwriting", isOn: $protectValues)
            } header: {
                Text("Typo protection")
            } footer: {
                Text("Clear a cell before you change its digit.")
            }
            Section {
                Toggle("Undo on re-entry", isOn: $reenterUndoes)
            } footer: {
                Text("Enter the same digit again to take it back.")
            }

            if showsPointerSettings {
                Section {
                    Toggle("Shift-click enters a note", isOn: $shiftClickNotes)
                } header: {
                    Text("Mouse and trackpad")
                } footer: {
                    Text("Shift-click a cell to add the chosen digit as a note.")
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
