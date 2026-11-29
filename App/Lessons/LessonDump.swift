#if DEBUG
import SwiftUI
import ImageIO
import UniformTypeIdentifiers
import SudokuCore

/// `-dumpLessons`: renders every lesson picture with its caption to PNGs in the app's temporary
/// folder (`lessons/<technique>-<block>.png`), for reviewing them all at once.
enum LessonDump {
    @MainActor static func run() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("lessons")
        try? FileManager.default.removeItem(at: dir)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for ch in CampaignChapter.all {
            for t in ch.family {
                for (i, block) in t.lesson.enumerated() {
                    let view: AnyView
                    switch block {
                    case .diagram(let d, let caption): view = AnyView(page(caption) { LessonDiagramView(diagram: d) })
                    case .checklist(let p, let caption): view = AnyView(page(caption) { DigitChecklist(present: p) })
                    default: continue
                    }
                    let renderer = ImageRenderer(content: view)
                    renderer.scale = 2
                    guard let image = renderer.cgImage else { continue }
                    let url = dir.appendingPathComponent(String(format: "%02d-%@-%02d.png", ch.index, t.rawValue, i))
                    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { continue }
                    CGImageDestinationAddImage(dest, image, nil)
                    CGImageDestinationFinalize(dest)
                }
            }
        }
        print("LessonDump: wrote \(dir.path)")
    }

    static func page(_ caption: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(spacing: 8) {
            content()
            Text(LocalizedStringKey(caption)).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(width: 420)
        .padding(12)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }
}
#endif
