import SwiftUI

/// Settings → About: the version, what's new, and the legal pages.
struct AboutView: View {
    @State private var showWhatsNew = false

    var body: some View {
        GlassPage(spacing: 24) {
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
            GlassSection {
                Button {
                    showWhatsNew = true
                } label: {
                    RowLabel("What's New", systemImage: "gift")
                }
                Button {
                    UserDefaults.standard.set(false, forKey: Onboarding.doneKey)
                } label: {
                    RowLabel("Introduction", systemImage: "graduationcap")
                }
                Group {
                    NavigationLink {
                        PrivacyPolicyView()
                    } label: {
                        RowLabel("Privacy Policy", systemImage: "checkmark.shield")
                    }
                    NavigationLink {
                        LicensesView()
                    } label: {
                        RowLabel("Licenses", systemImage: "doc.text")
                    }
                }
                .buttonStyle(GlassRowStyle(chevron: true))
                Link(destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!) {
                    RowLabel("Terms of Use", systemImage: "scroll")
                }
            }
        }
        .navigationTitle("About")
        .sheet(isPresented: $showWhatsNew) { WhatsNewView() }
    }
}
