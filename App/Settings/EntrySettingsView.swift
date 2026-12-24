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

    /// Only the mode switch has a Center key.
    var noteStyleFooter: String {
        switch (noteNotation, style.wrappedValue) {
        case (.auto, _): "Pairs and triples sit in the middle. Other notes go in a grid."
        case (.manual, .modeSwitch): "Notes always go in a grid. A Center key puts them in the middle."
        case (.manual, _): "Notes always go in a grid."
        }
    }

    var body: some View {
        GlassPage(spacing: 24) {
            GlassSection(title: "Number pad", footer: styleFooter) {
                GlassChoiceRows(choices: EntryStyle.allCases, selection: style) { $0.label }
            }
            if smartEntry {
                GlassSection {
                    NavigationLink("Customize", value: SettingsRoute.smartEntry)
                        .buttonStyle(GlassRowStyle(chevron: true))
                }
            }

            // The Keys and Solving method settings are hidden for now (the user's call, Dec 18, 2026):
            // not something to show players yet. Their stored values still apply.
            //
            // GlassSection(title: "Keys") {
            //     ForEach(PanelKeyOption.allCases) { PanelKeyToggle($0).glassRow() }
            // }
            //
            // GlassSection(footer: solvingMethod.footer) {
            //     LabeledContent("Solving method") {
            //         Picker("Solving method", selection: $solvingMethod) {
            //             ForEach(SolvingMethod.allCases) { Text($0.label).tag($0) }
            //         }
            //         .labelsHidden()
            //     }
            //     .glassRow()
            // }

            GlassSection(title: "Notes", footer: noteStyleFooter) {
                LabeledContent("Note style") {
                    Picker("Note style", selection: $noteNotation) {
                        ForEach(NoteNotation.allCases) { Text($0.label).tag($0) }
                    }
                    .labelsHidden()
                }
                .glassRow()
            }
            GlassSection(footer: "Removes conflicting notes after entering a digit.") {
                Toggle("Auto-update notes", isOn: $autoRemoveNotes).glassRow()
            }
            GlassSection(footer: "Drag across cells to note a digit in all of them.") {
                Toggle("Drag to add notes", isOn: $dragNotes).glassRow()
                DragNotesDemoView()
                    .padding(.vertical, 8)
                    .glassRow()
            }
            GlassSection {
                Toggle("Skip rule conflicts", isOn: $skipsClashes).glassRow()
            }
            .disabled(!dragNotes)

            GlassSection(title: "Typo protection", footer: "Prevent changing a digit after entry.") {
                Toggle("Disable overwriting", isOn: $protectValues).glassRow()
            }
            GlassSection(footer: "Undo consequences after removing the most recently entered digit.") {
                Toggle("Undo on re-entry", isOn: $reenterUndoes).glassRow()
            }
            #if os(iOS)
            GlassSection(footer: "Taps near an edge go to the likelier cell.") {
                Toggle("Dynamic grid sizing", isOn: $adaptiveTaps).glassRow()
            }
            #endif

            if showsPointerSettings {
                GlassSection(title: "Mouse and trackpad") {
                    Toggle("Shift-click notes", isOn: $shiftClickNotes).glassRow()
                }
            }
        }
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
