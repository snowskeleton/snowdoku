import SwiftUI

/// The latest solve reports on the server, by day.
struct RecentReportsView: View {
    let channel: ReportChannel
    @State private var reports: [ServerReport]?
    @State private var error: String?

    var body: some View {
        List {
            if let error {
                Text(error).foregroundStyle(.red)
            } else if let reports {
                if reports.isEmpty { Text("No reports yet.").foregroundStyle(.secondary) }
                ForEach(reports) { r in
                    NavigationLink { ReportDetailView(report: r) } label: { row(r) }
                }
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Recent Reports")
        .task { await load() }
        .refreshable { await load() }
    }

    private func row(_ r: ServerReport) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(r.difficultyName) · \(r.kind.capitalized)")
            Text(detail(r)).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func detail(_ r: ServerReport) -> String {
        var parts = [r.day, formatTime(r.seconds)]
        if r.mistakes > 0 { parts.append(counted(r.mistakes, "mistake")) }
        if r.hintsUsed > 0 { parts.append(counted(r.hintsUsed, "hint")) }
        if let rating = r.rating { parts.append(String(repeating: "★", count: rating)) }
        if r.guided == true { parts.append("Guided") }
        parts.append(ReportChannel.name(of: r.channel))
        return parts.joined(separator: " · ")
    }

    private func load() async {
        guard let token = ReportAdmin.shared.token else { return }
        do {
            reports = try await ReportDataClient(token: token).recent(channel: channel)
            error = nil
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }
}
