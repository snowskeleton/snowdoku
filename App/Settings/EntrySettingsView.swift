import SwiftUI
import SudokuCore

/// Settings → Entry: how digits and notes go in. The number pad (Smart Entry, the mode switch or two
/// pads), notes, typo protection (with Dynamic grid sizing, the near-miss taps) and, with a pointer, Shift-click. Each setting has its own section, so its explanation sits right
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

    /// The style picked here: Smart Entry on, or off with its pad layout (`EntryStyle`).
    var style: Binding<EntryStyle> {
        Binding {
            EntryStyle(smartEntry: smartEntry, layout: padLayout)
        } set: { style in
            padLayout = style.layout(keeping: padLayout)
            smartEntry = style.smartEntry
        }
    }

    var styleFooter: String {
        switch style.wrappedValue {
        case .smart: SmartEntryExamples.summary
        case .modeSwitch:
            noteNotation == .auto
                ? "Keys beside the digits switch between digits and notes."
                : "Keys beside the digits switch between digits, notes and centered notes."
        case .twoPads: "One pad for digits, one for notes."
        }
    }

    var body: some View {
        Form {
            Section {
                Picker("Number pad", selection: style) {
                    ForEach(EntryStyle.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: {
                Text("Number pad")
            } footer: {
                Text(styleFooter)
            }
            if smartEntry {
                Section {
                    NavigationLink("Customize", value: SettingsRoute.smartEntry)
                }
            }

            // The Keys and Solving method settings are hidden for now (the user's call, Dec 18, 2026):
            // not something to show players yet. Their stored values still apply.
            //
            // Section {
            //     ForEach(PanelKeyOption.allCases) { PanelKeyToggle($0) }
            // } header: {
            //     Text("Keys")
            // }
            //
            // Section {
            //     Picker("Solving method", selection: $solvingMethod) {
            //         ForEach(SolvingMethod.allCases) { Text($0.label).tag($0) }
            //     }
            // } footer: {
            //     Text(solvingMethod.footer)
            // }

            Section {
                Picker("Note style", selection: $noteNotation) {
                    ForEach(NoteNotation.allCases) { Text($0.label).tag($0) }
                }
            } header: {
                Text("Notes")
            } footer: {
                Text(noteNotation == .auto
                     ? "Up to 3 notes sit in the middle. 4 or more go in a grid."
                     : "Notes always go in a grid. A Center key puts them in the middle.")
            }
            Section {
                Toggle("Auto-update notes", isOn: $autoRemoveNotes)
            } footer: {
                Text("Removes conflicting notes after entering a digit.")
            }
            Section {
                Toggle("Drag to add notes", isOn: $dragNotes)
                DragNotesDemoView()
                    .padding(.vertical, 8)
            } footer: {
                Text("Drag across cells to note a digit in all of them.")
            }
            Section {
                Toggle("Skip rule conflicts", isOn: $skipsClashes)
            }
            .disabled(!dragNotes)

            Section {
                Toggle("Disable overwriting", isOn: $protectValues)
            } header: {
                Text("Typo protection")
            } footer: {
                Text("Prevent changing a digit after entry.")
            }
            Section {
                Toggle("Undo on re-entry", isOn: $reenterUndoes)
            } footer: {
                Text("Undo consequences after removing the most recently entered digit.")
            }
            #if os(iOS)
            Section {
                Toggle("Dynamic grid sizing", isOn: $adaptiveTaps)
            } footer: {
                Text("Taps near an edge go to the likelier cell.")
            }
            #endif

            if showsPointerSettings {
                Section {
                    Toggle("Shift-click notes", isOn: $shiftClickNotes)
                } header: {
                    Text("Mouse and trackpad")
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
