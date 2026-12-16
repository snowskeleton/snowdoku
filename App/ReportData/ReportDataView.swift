import SwiftUI
import SudokuCore

/// Settings → Report Data: how solve-report collection is going, from the report server. Only on
/// devices with the developer's key (`ReportAdmin`).
struct ReportDataView: View {
    @State private var channel = ReportChannel.all
    @State private var stats: ReportStats?
    @State private var error: String?
    @State private var confirmForget = false
    @Environment(\.dismiss) private var dismiss

    private var client: ReportDataClient? { ReportAdmin.shared.token.map(ReportDataClient.init) }

    var body: some View {
        Form {
            Section {
                Picker("Channel", selection: $channel) {
                    ForEach(ReportChannel.allCases) { Text($0.name).tag($0) }
                }
            } footer: {
                Text("Debug is your own Xcode builds.")
            }
            if let error {
                Section {
                    Text(error).foregroundStyle(.red)
                    Button("Try Again") { Task { await load() } }
                }
            }
            if let stats {
                content(stats)
            } else if error == nil {
                Section { ProgressView().frame(maxWidth: .infinity) }
            }
            Section {
                Button("Hide Report Data", role: .destructive) { confirmForget = true }
            } footer: {
                Text("Removes the key from this device and iCloud. A Debug build brings it back.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Report Data")
        .task(id: channel) { await load() }
        .refreshable { await load() }
        .confirmationDialog("Hide Report Data?", isPresented: $confirmForget) {
            Button("Hide", role: .destructive) {
                ReportAdmin.shared.forget()
                dismiss()
            }
        }
    }

    @ViewBuilder private func content(_ s: ReportStats) -> some View {
        Section {
            LabeledContent("Reports", value: s.total.formatted())
            if let first = s.firstDay, let last = s.lastDay {
                LabeledContent("Days", value: first == last ? first : "\(first) – \(last)")
            }
            if let avg = s.avgSeconds { LabeledContent("Average time", value: formatTime(avg)) }
            LabeledContent("Rated", value: s.avgRating.map { "\(s.rated.formatted()) · \(stars($0))" } ?? s.rated.formatted())
            NavigationLink("Recent Reports") { RecentReportsView(channel: channel) }
            NavigationLink {
                RejectionsView()
            } label: {
                LabeledContent("Rejections", value: s.rejections.total.formatted())
            }
        }
        if !s.difficulties.isEmpty {
            Section("Difficulty") {
                ForEach(s.difficulties) { d in
                    LabeledContent {
                        Text(d.count.formatted())
                    } label: {
                        Text(Difficulty(rawValue: d.difficulty)?.name ?? "\(d.difficulty)")
                        Text(difficultyDetail(d))
                    }
                }
            }
        }
        tallies("Channels (all reports)", s.channels) { ReportChannel.name(of: $0) }
        tallies("Latest Days", Array(s.days.prefix(14))) { $0 ?? "?" }
        tallies("Ratings", s.ratings) { $0.flatMap(Int.init).map { String(repeating: "★", count: $0) } ?? "?" }
        tallies("Hardest Technique", Array(s.hardest.prefix(10))) { $0.map(ServerReport.techniqueName) ?? "?" }
        tallies("App Versions", s.versions) { $0 ?? "?" }
        tallies("Kinds", s.kinds) { $0?.capitalized ?? "?" }
        tallies("Platforms", s.platforms) { $0 ?? "?" }
    }

    @ViewBuilder private func tallies(_ title: String, _ rows: [ReportStats.Tally],
                                      label: @escaping (String?) -> String) -> some View {
        if !rows.isEmpty {
            Section(title) {
                ForEach(rows) { LabeledContent(label($0.label), value: $0.count.formatted()) }
            }
        }
    }

    private func difficultyDetail(_ d: ReportStats.DifficultyRow) -> String {
        var parts: [String] = []
        if let t = d.avgSeconds { parts.append(formatTime(t)) }
        if let m = d.avgMistakes { parts.append("\(m.formatted(.number.precision(.fractionLength(1)))) mistakes") }
        if let h = d.avgHints { parts.append("\(h.formatted(.number.precision(.fractionLength(1)))) hints") }
        if let r = d.avgRating { parts.append(stars(r)) }
        return parts.joined(separator: " · ")
    }

    private func stars(_ avg: Double) -> String { "★ \(avg.formatted(.number.precision(.fractionLength(1))))" }

    private func load() async {
        guard let client else { return }
        do {
            stats = try await client.stats(channel: channel)
            error = nil
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }
}
