import SwiftUI
import SudokuCore

/// A chapter's lesson: each technique of the chapter explained from scratch, with pictures, and
/// a real example. It never links away; from the campaign it ends with a button that starts the
/// chapter's next level.
struct LessonView: View {
    @Environment(\.theme) private var theme
    let chapter: CampaignChapter
    /// The technique to scroll to (a chapter with several techniques has one section each).
    var focus: Technique?
    /// Off when opened from a technique page, outside the campaign.
    var showsPlay = true
    @Environment(GameStore.self) private var store
    @Environment(CampaignProgress.self) private var progress

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(chapter.family, id: \.self) { t in
                        section(t).id(t)
                    }
                    if showsPlay { playButton }
                }
                .padding()
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .onAppear {
                Metrics.lessonOpened(chapter.id, fromLibrary: !showsPlay)
                if let focus, focus != chapter.lead { proxy.scrollTo(focus, anchor: .top) }
                #if DEBUG
                // `-lessonBlock <n>`: scroll to the lead technique's nth block, for screenshots.
                let args = ProcessInfo.processInfo.arguments
                if let i = args.firstIndex(of: "-lessonBlock"), i + 1 < args.count {
                    proxy.scrollTo("\(chapter.lead.rawValue)-\(args[i + 1])", anchor: .top)
                }
                #endif
            }
        }
        .navigationTitle("Lesson")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    @ViewBuilder func section(_ t: Technique) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(t.name).font(.largeTitle.bold())
                Text(t.summary).font(.title3).foregroundStyle(.secondary)
            }
            ForEach(Array(t.lesson.enumerated()), id: \.offset) { i, block in
                view(block, technique: t).id("\(t.rawValue)-\(i)")
            }
        }
        .padding(.bottom, 24)
    }

    @ViewBuilder func view(_ block: LessonBlock, technique t: Technique) -> some View {
        switch block {
        case .heading(let s):
            Text(s).font(.title2.bold()).padding(.top, 8)
        case .text(let s):
            Text(LocalizedStringKey(s)).fixedSize(horizontal: false, vertical: true)
        case .diagram(let d, let caption):
            figure(caption) { LessonDiagramView(diagram: d) }
        case .checklist(let present, let caption):
            figure(caption) { DigitChecklist(present: present) }
        case .tip(let s):
            VStack(alignment: .leading, spacing: 6) {
                Label("How to spot it", systemImage: "lightbulb").font(.headline)
                Text(LocalizedStringKey(s)).fixedSize(horizontal: false, vertical: true)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
        case .example:
            if let drill = DrillBank.example(for: t) {
                Text("In a real puzzle").font(.title2.bold()).padding(.top, 8)
                Text(t.difficulty == .beginner
                     ? "Here's one from an actual game, the way a hint shows it."
                     : "Here's one from an actual game, step by step, the way a hint builds it up.")
                TechniqueExample(drill: drill, levels: t.difficulty == .beginner ? [.region, .answer] : [.region, .pattern, .answer])
            }
        }
    }

    func figure(_ caption: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(spacing: 8) {
            content()
            Text(LocalizedStringKey(caption))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    var playButton: some View {
        let step = progress.upNext(chapter)
        return Button {
            Task { await store.playCampaign(chapter, step) }
        } label: {
            Label("Play: \(chapter.title(for: step))", systemImage: "play.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        .glassProminentButton()
        .controlSize(.large)
    }
}
