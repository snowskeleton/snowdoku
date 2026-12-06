import SwiftUI

/// Settings → About: the version, what's new, and the legal pages.
struct AboutView: View {
    @State private var showWhatsNew = false

    var body: some View {
        Form {
            Section {
                VStack(spacing: 4) {
                    Text("Snowdoku")
                        .font(.largeTitle.bold())
                    Text("Version \(Changelog.currentVersion)")
                    Text("By Isaac Lyons")
                    if let copyright = Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String {
                        Text(copyright)
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            Section {
                Button {
                    showWhatsNew = true
                } label: {
                    Label("What's New", systemImage: "sparkles")
                }
                NavigationLink {
                    PrivacyPolicyView()
                } label: {
                    Label("Privacy Policy", systemImage: "checkmark.shield")
                }
                NavigationLink {
                    LicensesView()
                } label: {
                    Label("Licenses", systemImage: "doc.text")
                }
                Link(destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!) {
                    Label("Terms of Use", systemImage: "scroll")
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("About")
        .sheet(isPresented: $showWhatsNew) { WhatsNewView() }
    }
}
