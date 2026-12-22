import SwiftUI

/// The clock for a looping demo (`SmartEntryDemoView`, `DragNotesDemoView`): every frame while the
/// demo is on screen, at most 60 a second, and nothing while it's scrolled away or its page is
/// covered. Several demos share a page, and redrawing them all forever kept the CPU busy.
struct DemoTimeline<Content: View>: View {
    @ViewBuilder let content: (Date) -> Content
    @State private var appeared = false
    @State private var scrolledIn = true

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: !(appeared && scrolledIn))) { timeline in
            content(timeline.date)
        }
        .onAppear { appeared = true }
        .onDisappear { appeared = false }
        .onScrollVisibilityChange(threshold: 0.01) { scrolledIn = $0 }
    }
}
