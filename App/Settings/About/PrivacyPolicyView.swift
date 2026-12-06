import SwiftUI

/// The privacy policy, from `Resources/PrivacyPolicy.md`: `#` lines are headings, blank lines
/// separate paragraphs, and inline Markdown (bold, links) works.
struct PrivacyPolicyView: View {
    private static let blocks: [String] = {
        guard let url = Bundle.main.url(forResource: "PrivacyPolicy", withExtension: "md"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(Self.blocks.enumerated()), id: \.offset) { _, block in
                    if block.hasPrefix("# ") {
                        Text(block.dropFirst(2)).font(.title2.bold())
                    } else if block.hasPrefix("## ") {
                        Text(block.dropFirst(3)).font(.headline).padding(.top, 8)
                    } else {
                        Text(Self.inline(block))
                    }
                }
            }
            .padding()
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Privacy Policy")
    }

    private static func inline(_ s: String) -> AttributedString {
        (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
    }
}
