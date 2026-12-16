import SwiftUI

/// Reports the server turned away, newest day first, each with the start of what was sent.
struct RejectionsView: View {
    @State private var rejections: [ReportRejection]?
    @State private var error: String?
    @State private var confirmClear = false

    var body: some View {
        List {
            if let error {
                Text(error).foregroundStyle(.red)
            } else if let rejections {
                if rejections.isEmpty { Text("No rejections.").foregroundStyle(.secondary) }
                ForEach(rejections) { r in
                    DisclosureGroup {
                        if let id = r.reportId { Text(id).font(.caption.monospaced()).textSelection(.enabled) }
                        if let sample = r.sample, !sample.isEmpty {
                            Text(sample).font(.caption2.monospaced()).textSelection(.enabled)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.count > 1 ? "\(r.error) ×\(r.count)" : r.error)
                            Text(detail(r)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Rejections")
        .toolbar {
            if rejections?.isEmpty == false {
                Button("Clear", role: .destructive) { confirmClear = true }
            }
        }
        .confirmationDialog("Clear all rejections on the server?", isPresented: $confirmClear) {
            Button("Clear", role: .destructive) { Task { await clear() } }
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private func detail(_ r: ReportRejection) -> String {
        var parts = [r.day ?? "No day"]
        if let v = r.appVersion { parts.append(v) }
        if let p = r.platform { parts.append(p) }
        parts.append(ReportChannel.name(of: r.channel))
        if let s = r.schema { parts.append("schema \(s)") }
        if r.reportId == nil { parts.append("whole request") }
        return parts.joined(separator: " · ")
    }

    private var client: ReportDataClient? { ReportAdmin.shared.token.map(ReportDataClient.init) }

    private func load() async {
        guard let client else { return }
        do {
            rejections = try await client.rejections()
            error = nil
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func clear() async {
        guard let client else { return }
        do {
            try await client.clearRejections()
            await load()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
