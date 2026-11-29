import SwiftUI

/// Settings → Smart Grid: how the board helps while you play (notes, typo protection,
/// highlighting, finishing and filling in digits your notes have earned).
struct SmartGridView: View {
    @AppStorage("noteNotation") private var noteNotation: NoteNotation = .standard
    @AppStorage("protectValues") private var protectValues = true
    @AppStorage("delayMistakes") private var delayMistakes = true
    @AppStorage("reenterUndoes") private var reenterUndoes = true
    @AppStorage("autoRemoveNotes") private var autoRemoveNotes = true
    @AppStorage("highlightSame") private var highlightSame = true
    @AppStorage("highlightPeers") private var highlightPeers = true
    @AppStorage("autoComplete") private var autoComplete = true
    @AppStorage("autoCompleteThreshold") private var autoCompleteThreshold = 15
    @AppStorage("fillEarnedDigits") private var fillEarnedDigits = true

    var body: some View {
        Form {
            Section {
                Picker("Note style", selection: $noteNotation) {
                    ForEach(NoteNotation.allCases) { Text($0.label).tag($0) }
                }
            } header: {
                Text("Notes")
            } footer: {
                Text("Sets how the notes pad, Shift and Fill draw notes: Manual uses the 3×3 grid; Auto centers up to three notes and uses the grid from four.")
            }
            Section {
                Toggle("Don't type over digits", isOn: $protectValues)
                Toggle("Show mistakes one move later", isOn: $delayMistakes)
                Toggle("Entering a digit again undoes it", isOn: $reenterUndoes)
            } header: {
                Text("Typo protection")
            } footer: {
                Text("A digit can't replace another until you clear the cell. A wrong digit that breaks no rule isn't marked or counted until your next move, which stops so you can see it; fix it first and it never counts. Entering the digit you just placed again takes it back and restores the notes it cleared.")
            }
            Section("Assistance") {
                Toggle("Remove notes when placing a digit", isOn: $autoRemoveNotes)
                Toggle("Highlight matching digits", isOn: $highlightSame)
                Toggle("Highlight row, column and box", isOn: $highlightPeers)
            }
            Section {
                Toggle("Offer to finish obvious endgames", isOn: $autoComplete)
                if autoComplete {
                    Stepper("When \(autoCompleteThreshold) or fewer cells remain", value: $autoCompleteThreshold, in: 5...40, step: 5)
                }
            } header: {
                Text("Auto-complete")
            } footer: {
                Text("Shows a Finish button when only singles are left and nothing is wrong. Not offered on Beginner puzzles.")
            }
            Section {
                Toggle("Fill in earned digits", isOn: $fillEarnedDigits)
            } header: {
                Text("Entry")
            } footer: {
                Text("When a note you add or take out leaves a cell with one note, or a digit with one spot left in a row, column or box, that digit goes in. Only rows, columns and boxes where every empty cell has notes count, and a first note in an empty cell never fills.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Smart Grid")
    }
}
