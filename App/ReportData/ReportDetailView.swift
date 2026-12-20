import SwiftUI

/// One solve report as the server stored it, move by move.
struct ReportDetailView: View {
    let report: ServerReport

    var body: some View {
        Form {
            Section {
                LabeledContent("Day", value: report.day)
                LabeledContent("Kind", value: report.kind.capitalized)
                LabeledContent("Difficulty", value: report.difficultyName)
                LabeledContent("Hardest", value: ServerReport.techniqueName(report.hardest))
                if let t = report.drillTechnique { LabeledContent("Drill", value: ServerReport.techniqueName(t)) }
                LabeledContent("Time", value: formatTime(report.seconds))
                LabeledContent("Mistakes", value: report.mistakes.formatted())
                LabeledContent("Hints", value: report.hintsUsed.formatted())
                if let g = report.guided { LabeledContent("Guided", value: g ? "Yes" : "No") }
                if let n = report.autoFilled { LabeledContent("Finish", value: n.formatted()) }
                LabeledContent("Rating", value: report.rating.map { String(repeating: "★", count: $0) } ?? "None")
                LabeledContent("Solver level", value: report.solverLevel.map(ServerReport.levelName) ?? "None yet")
            }
            Section {
                LabeledContent("Channel", value: ReportChannel.name(of: report.channel))
                LabeledContent("Version", value: report.appVersion)
                LabeledContent("Platform", value: report.platform)
                LabeledContent("Schema", value: String(report.schema))
            }
            Section("Puzzle") {
                Text(report.puzzle).font(.caption.monospaced()).textSelection(.enabled)
                if let start = report.start {
                    Text(start).font(.caption.monospaced()).textSelection(.enabled)
                }
            }
            Section("Moves") {
                ForEach(Array(report.moves.enumerated()), id: \.offset) { _, m in
                    LabeledContent {
                        Text(formatTime(m.seconds))
                    } label: {
                        Text(ServerReport.techniqueName(m.technique))
                        if let note = note(m) { Text(note) }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(report.difficultyName)
    }

    private func note(_ m: ServerReport.Move) -> String? {
        var parts: [String] = []
        if m.mistakes > 0 { parts.append(counted(m.mistakes, "mistake")) }
        if let h = m.hintLevel { parts.append("hint \(h)") }
        if m.applied { parts.append("applied") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
