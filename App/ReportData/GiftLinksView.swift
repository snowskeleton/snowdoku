import SwiftUI

/// Settings → Gift Links: makes, shares and revokes links that remove the ads without a subscription (`Gift`).
/// Only on devices with the developer's key (`ReportAdmin`), like Report Data.
struct GiftLinksView: View {
    enum Length: String, CaseIterable, Identifiable {
        case forever, week, month, quarter, year
        var id: Self { self }
        var name: String {
            switch self {
            case .forever: "Forever"
            case .week: "1 Week"
            case .month: "1 Month"
            case .quarter: "3 Months"
            case .year: "1 Year"
            }
        }
        /// The last day the gift works, from today.
        func lastDay(from now: Date = .now) -> String? {
            let utc: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()
            let add: DateComponents? = switch self {
            case .forever: nil
            case .week: DateComponents(day: 7)
            case .month: DateComponents(month: 1)
            case .quarter: DateComponents(month: 3)
            case .year: DateComponents(year: 1)
            }
            return add.flatMap { utc.date(byAdding: $0, to: now) }.map(Gift.day)
        }
    }

    /// Redeems allowed; 0 for no cap.
    static let useChoices = [0, 1, 2, 5, 10, 25, 100]

    @State private var length = Length.forever
    @State private var uses = 1
    @State private var note = ""
    @State private var gifts: [GiftLink]?
    @State private var made: GiftLink?
    @State private var error: String?
    @State private var working = false
    @State private var revoking: GiftLink?

    private var client: ReportDataClient? { ReportAdmin.shared.token.map(ReportDataClient.init) }

    var body: some View {
        Form {
            Section {
                TextField("For", text: $note)
                Picker("Length", selection: $length) {
                    ForEach(Length.allCases) { Text($0.name).tag($0) }
                }
                Picker("Uses", selection: $uses) {
                    ForEach(Self.useChoices, id: \.self) { Text($0 == 0 ? "Unlimited" : "\($0)").tag($0) }
                }
                Button("Create") { Task { await create() } }
                    .disabled(working)
            } footer: {
                if let day = length.lastDay() { Text("Works through \(day) (UTC).") }
            }
            if let made {
                Section("New") {
                    ShareLink(item: made.url, message: Text("Snowdoku, no ads. A gift for you.")) {
                        Label(made.url.absoluteString, systemImage: "square.and.arrow.up")
                            .font(.callout.monospaced())
                    }
                }
            }
            if let error {
                Section {
                    Text(error).foregroundStyle(.red)
                    Button("Try Again") { Task { await load() } }
                }
            }
            if let gifts {
                Section("Links") {
                    if gifts.isEmpty { Text("None yet.").foregroundStyle(.secondary) }
                    ForEach(gifts) { row($0) }
                }
            } else if error == nil {
                Section { ProgressView().frame(maxWidth: .infinity) }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Gift Links")
        .task { await load() }
        .refreshable { await load() }
        .confirmationDialog("Revoke this link?", isPresented: Binding { revoking != nil } set: { if !$0 { revoking = nil } },
                            presenting: revoking) { gift in
            Button("Revoke", role: .destructive) { Task { await revoke(gift) } }
        } message: { gift in
            Text("Ads come back for everyone who opened it.")
        }
    }

    private func row(_ g: GiftLink) -> some View {
        let ended = g.revoked || g.isExpired || g.isUsedUp
        return ShareLink(item: g.url, message: Text("Snowdoku, no ads. A gift for you.")) {
            VStack(alignment: .leading, spacing: 2) {
                Text(g.note ?? g.code)
                    .strikethrough(ended)
                    .foregroundStyle(ended ? .secondary : .primary)
                Text(detail(g)).font(.caption).foregroundStyle(.secondary)
            }
        }
        .swipeActions {
            if !g.revoked {
                Button("Revoke", role: .destructive) { revoking = g }
            }
        }
        .contextMenu {
            Button("Copy Link", systemImage: "doc.on.doc") { copy(g.url) }
            if !g.revoked {
                Button("Revoke", systemImage: "xmark.circle", role: .destructive) { revoking = g }
            }
        }
    }

    private func detail(_ g: GiftLink) -> String {
        var parts = [g.revoked ? "Revoked" : g.expires.map { g.isExpired ? "Ended \($0)" : "Through \($0)" } ?? "Forever"]
        if let max = g.maxRedeems {
            parts.append("used \(g.redeemed) of \(max)")
        } else {
            parts.append(g.redeemed == 1 ? "used once" : "used \(g.redeemed) times")
        }
        parts.append("made \(g.created)")
        return parts.joined(separator: " · ")
    }

    private func copy(_ url: URL) {
        #if os(iOS)
        UIPasteboard.general.url = url
        #else
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
        #endif
    }

    private func load() async {
        guard let client else { return }
        do {
            gifts = try await client.gifts()
            error = nil
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func create() async {
        guard let client else { return }
        working = true
        defer { working = false }
        do {
            let gift = try await client.createGift(expires: length.lastDay(), maxRedeems: uses == 0 ? nil : uses, note: note)
            made = gift
            note = ""
            gifts = [gift] + (gifts ?? [])
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func revoke(_ gift: GiftLink) async {
        guard let client else { return }
        do {
            try await client.revokeGift(gift.code)
            await load()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
