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
        Form {
            Section {
                Label("No ads while you play", systemImage: "rectangle.slash")
            } footer: {
                Text("Snowdoku Plus takes the banner off every puzzle screen.")
            }
            if plus.isActive {
                Section {
                    Label("You're subscribed. Thank you!", systemImage: "checkmark.seal.fill")
                    Button("Manage Subscription") { showManage = true }
                } footer: {
                    Text("Change plans or cancel in your App Store account.")
                }
            } else {
                Section {
                    if plus.packages.isEmpty {
                        if plus.loadFailed {
                            Button("Couldn't load the plans. Try Again") { Task { await plus.loadPackages() } }
                        } else {
                            ProgressView().frame(maxWidth: .infinity)
                        }
                    }
                    ForEach(plus.packages, id: \.identifier) { package in
                        Button { buy(package) } label: { row(package) }
                            .disabled(buying != nil)
                            .accessibilityIdentifier("plus.\(package.identifier)")
                    }
                } footer: {
                    Text("Renews automatically until you cancel. Cancel at least a day before it renews, in your App Store account.")
                }
            }
            Section {
                Button {
                    restore()
                } label: {
                    HStack {
                        Text("Restore Purchases")
                        if restoring { Spacer(); ProgressView() }
                    }
                }
                .disabled(restoring)
            } footer: {
                Text("Subscribed on another device? This finds it.")
            }
            Section {
                Link("Terms of Use", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                NavigationLink("Privacy Policy") { PrivacyPolicyView() }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Snowdoku Plus")
        .manageSubscriptionsSheet(isPresented: $showManage)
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
