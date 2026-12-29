#if os(iOS)
import RevenueCat
import SwiftUI

/// Settings → Snowdoku Plus: subscribe (monthly or yearly), restore, or manage the subscription (`Plus`).
struct PlusView: View {
    @State private var plus = Plus.shared
    @State private var buying: String?
    @State private var restoring = false
    @State private var showManage = false
    @State private var failure: String?

    var body: some View {
        GlassPage(spacing: 24) {
            GlassSection {
                RowLabel("Remove all ads", systemImage: "rectangle.slash").glassRow()
            }
            if plus.isActive {
                GlassSection {
                    RowLabel(Plus.thanks, systemImage: "checkmark.seal.fill").glassRow()
                    Button("Manage Subscription") { showManage = true }
                        .foregroundStyle(.tint)
                }
            } else {
                GlassSection(footer: "Renews automatically until you cancel. Cancel at least a day before it renews, in your App Store account.") {
                    if plus.packages.isEmpty {
                        if plus.loadFailed {
                            Button("Couldn't load the plans. Try Again") { Task { await plus.loadPackages() } }
                                .foregroundStyle(.tint)
                        } else {
                            ProgressView().frame(maxWidth: .infinity).glassRow()
                        }
                    }
                    ForEach(plus.packages, id: \.identifier) { package in
                        Button { buy(package) } label: { row(package) }
                            .disabled(buying != nil)
                            .accessibilityIdentifier("plus.\(package.identifier)")
                    }
                }
            }
            GlassSection {
                Button {
                    restore()
                } label: {
                    HStack {
                        Text("Restore Purchases")
                        if restoring { Spacer(); ProgressView() }
                    }
                }
                .foregroundStyle(.tint)
                .disabled(restoring)
            }
            GlassSection {
                Link("Terms of Use", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    .foregroundStyle(.tint)
                NavigationLink("Privacy Policy") { PrivacyPolicyView() }
                    .buttonStyle(GlassRowStyle(chevron: true))
            }
        }
        .navigationTitle("Snowdoku Plus")
        .manageSubscriptionsSheet(isPresented: $showManage)
        .onAppear { Metrics.plusOpened() }
        .task { await plus.loadPackages() }
        .alert("Something went wrong", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") {}
        } message: {
            Text(failure ?? "")
        }
    }

    private func row(_ package: Package) -> some View {
        let product = package.storeProduct
        let months = Plus.months(package)
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(months >= 12 ? "Yearly" : "Monthly").foregroundStyle(.primary)
                if months >= 12, let saving = saving(yearly: product) {
                    Text("Save \(saving)%").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if buying == package.identifier {
                ProgressView()
            } else {
                Text("\(product.localizedPriceString) a \(months >= 12 ? "year" : "month")")
                    .foregroundStyle(.tint)
            }
        }
    }

    /// The yearly plan's saving over twelve months of the monthly one, as a whole percentage.
    private func saving(yearly: StoreProduct) -> Int? {
        guard let monthly = plus.packages.first(where: { Plus.months($0) == 1 })?.storeProduct else { return nil }
        let twelve = NSDecimalNumber(decimal: monthly.price * 12).doubleValue
        let year = NSDecimalNumber(decimal: yearly.price).doubleValue
        guard twelve > 0, year < twelve else { return nil }
        return Int(((1 - year / twelve) * 100).rounded())
    }

    private func buy(_ package: Package) {
        buying = package.identifier
        Task {
            defer { buying = nil }
            do { try await plus.buy(package) } catch { failure = error.localizedDescription }
        }
    }

    private func restore() {
        restoring = true
        Task {
            defer { restoring = false }
            do {
                try await plus.restore()
                if !plus.isActive { failure = "No subscription was found for your Apple Account." }
            } catch {
                failure = error.localizedDescription
            }
        }
    }
}
#endif
