import SwiftUI

/// Where an imported puzzle can come from: the camera, the photo library, the clipboard, a file,
/// or the keyboard. Images can also be dropped anywhere on the import screen.
struct ImportSourcesView: View {
    let draft: ImportDraft
    let sources: ImportSources

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 56))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                Text("Snowdoku finds the grid in a photo or a screenshot and reads the clues. You can fix anything it misreads before you play.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                if let m = draft.message {
                    Label(m, systemImage: "exclamationmark.triangle")
                        .font(.subheadline)
                        .foregroundStyle(.orange)
                }
                VStack(spacing: 12) {
                    // First, since it's quickest; the system greys it out while the clipboard
                    // holds nothing it can take, and pasting through it asks no permission.
                    PasteButton(payloadType: ImportPayload.self, onPaste: sources.paste)
                        .buttonBorderShape(.capsule)
                        .controlSize(.large)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("import.paste")
                    if let take = sources.takePhoto {
                        source("Take Photo", "camera", id: "import.camera", take)
                    }
                    source("Choose Photo", "photo.on.rectangle", id: "import.photos", sources.choosePhoto)
                    source("Choose File…", "folder", id: "import.file", sources.chooseFile)
                    source("Type It In", "keyboard", id: "import.type", draft.startBlank)
                }
                .frame(maxWidth: 320)
                #if os(macOS)
                Text("Or drop an image here, or paste one with Command-V.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                #endif
            }
            .padding(24)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
    }

    private func source(_ title: String, _ icon: String, id: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .accessibilityIdentifier(id)
    }
}
