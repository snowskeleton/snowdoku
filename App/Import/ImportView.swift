import PhotosUI
import SudokuCore
import SwiftUI

/// Brings in a puzzle from a photo, a screenshot (pasted, dropped, chosen) or text, shows what
/// was read next to the straightened photo for fixing, and plays it once it has one solution.
struct ImportView: View {
    @Environment(GameStore.self) private var store
    @State private var draft = ImportDraft()
    /// Narrow layouts show the grid or the photo, switched here; wide ones show both.
    @State private var showPhoto = false
    @State private var isWide = false
    @State private var pickingPhoto = false
    @State private var photoItem: PhotosPickerItem?
    @State private var choosingFile = false
    @State private var takingPhoto = false
    @State private var dropTargeted = false
    @FocusState private var focused: Bool

    var body: some View {
        Group {
            if draft.started { review } else { ImportSourcesView(draft: draft, sources: sources) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            if draft.reading {
                ProgressView("Reading the puzzle…")
                    .padding(24)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .overlay {
            if dropTargeted {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [10, 6]))
                    .padding(8)
                    .allowsHitTesting(false)
            }
        }
        .disabled(draft.reading)
        .navigationTitle("Import Puzzle")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar { if draft.started { toolbar } }
        .photosPicker(isPresented: $pickingPhoto, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in load(item) }
        .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.image]) { load($0) }
        #if os(iOS)
        .fullScreenCover(isPresented: $takingPhoto) {
            CameraPicker { image in
                takingPhoto = false
                if let image, let ci = CIImage.upright(image) { draft.source = "camera"; Task { await read(ci) } }
            }
            .ignoresSafeArea()
        }
        #endif
        .dropDestination(for: ImportPayload.self) { items, _ in
            guard let first = items.first else { return false }
            draft.source = "drop"
            Task { await read(first) }
            return true
        } isTargeted: { dropTargeted = $0 }
        .modifier(ImportPasteCommand(action: paste))
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onAppear { focused = true }
        .onKeyPress(phases: .down, action: handleKey)
        .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height * 1.2 } action: { isWide = $0 }
        #if DEBUG
        .task { await applyDebugArguments() }
        #endif
    }

    // MARK: Review

    private var review: some View {
        VStack(spacing: 12) {
            statusRow
            if draft.photo != nil && !isWide {
                Picker("Show", selection: $showPhoto) {
                    Text("Grid").tag(false)
                    Text("Photo").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 240)
                .accessibilityIdentifier("import.show")
            }
            boards
                .frame(maxHeight: .infinity)
            ImportPad(draft: draft)
            Button(action: play) {
                Text("Play").font(.headline).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!draft.status.isReady)
            .accessibilityIdentifier("import.play")
        }
        .padding()
        .frame(maxWidth: isWide ? 1100 : 560)
    }

    @ViewBuilder private var boards: some View {
        if isWide, let photo = draft.photo {
            HStack(spacing: 20) {
                photoView(photo)
                ImportGridView(draft: draft)
            }
        } else if showPhoto, let photo = draft.photo {
            photoView(photo)
                .onTapGesture { showPhoto = false }
        } else {
            ImportGridView(draft: draft)
        }
    }

    private func photoView(_ photo: CGImage) -> some View {
        Image(decorative: photo, scale: 1)
            .resizable()
            .interpolation(.high)
            .aspectRatio(1, contentMode: .fit)
            .border(Color.primary.opacity(0.3), width: 1)
            .accessibilityLabel("The photo, straightened")
            .accessibilityIdentifier("import.photo")
    }

    private var statusRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: statusIcon.name)
                .foregroundStyle(statusIcon.color)
                .accessibilityHidden(true)
            Text(statusText)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("import.status")
            Spacer(minLength: 0)
            if !draft.leftOut.isEmpty {
                Button("Put Back") { draft.restoreLeftOut() }
                    .font(.subheadline)
                    .accessibilityIdentifier("import.putBack")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var statusText: String {
        var parts: [String] = []
        if let m = draft.message { parts.append(m) }
        let count = draft.digits.filter { $0 != 0 }.count
        switch draft.status {
        case .empty where draft.message == nil: parts.append("Tap a cell, then a digit.")
        case .empty: break
        case .clash(_, let text): parts.append(draft.photo == nil ? text : "\(text) Check the photo.")
        case .tooFew(let n): parts.append("\(counted(n, "clue")). You need at least 17.")
        case .checking: parts.append("Checking…")
        case .noSolution: parts.append("This has no answer. A digit may be wrong.")
        case .multipleSolutions: parts.append("This has more than one answer. A clue may be missing.")
        case .ready: parts.append("\(count) clues. Ready to play.")
        }
        if !draft.unsure.isEmpty { parts.append("Check the orange \(draft.unsure.count == 1 ? "cell" : "cells").") }
        if !draft.leftOut.isEmpty {
            let n = draft.leftOut.count
            parts.append("Left out \(n) colored \(n == 1 ? "digit" : "digits"). \(n == 1 ? "It looks" : "They look") like someone's answers.")
        }
        return parts.joined(separator: " ")
    }

    private var statusIcon: (name: String, color: Color) {
        switch draft.status {
        case .ready: draft.unsure.isEmpty ? ("checkmark.circle.fill", .green) : ("exclamationmark.circle.fill", .orange)
        case .checking: ("hourglass", .secondary)
        case .empty, .tooFew: ("square.grid.3x3", .secondary)
        case .clash, .noSolution, .multipleSolutions: ("exclamationmark.triangle.fill", .orange)
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem {
            PasteButton(payloadType: ImportPayload.self, onPaste: paste)
                .labelStyle(.iconOnly)
                .accessibilityIdentifier("import.pasteAgain")
        }
        ToolbarItem {
            Menu {
                if let take = sources.takePhoto { Button("Take Photo", systemImage: "camera", action: take) }
                Button("Choose Photo", systemImage: "photo.on.rectangle", action: sources.choosePhoto)
                Button("Choose File…", systemImage: "folder", action: sources.chooseFile)
                Button("Clear the Grid", systemImage: "square.grid.3x3", action: draft.startBlank)
                Divider()
                Button("Start Over", systemImage: "arrow.uturn.backward", action: draft.reset)
            } label: {
                Label("New Puzzle", systemImage: "plus")
            }
            .accessibilityIdentifier("import.menu")
        }
    }

    // MARK: Sources

    private var sources: ImportSources {
        #if os(iOS)
        let take: (() -> Void)? = CameraPicker.isAvailable ? { takingPhoto = true } : nil
        #else
        let take: (() -> Void)? = nil
        #endif
        return ImportSources(takePhoto: take, choosePhoto: { pickingPhoto = true }, chooseFile: { choosingFile = true }, paste: paste)
    }

    private func paste(_ items: [ImportPayload]) {
        guard let first = items.first else { return }
        draft.source = "paste"
        Task { await read(first) }
    }

    private func read(_ payload: ImportPayload) async {
        await draft.read(payload)
        showPhoto = false
    }

    private func read(_ image: CIImage) async {
        await draft.read(image)
        showPhoto = false
    }

    private func load(_ item: PhotosPickerItem?) {
        guard let item else { return }
        photoItem = nil
        draft.source = "photos"
        Task {
            guard let data = try? await item.loadTransferable(type: Data.self) else { return }
            await draft.read(imageData: data)
            showPhoto = false
        }
    }

    private func load(_ result: Result<URL, any Error>) {
        guard case .success(let url) = result else { return }
        draft.source = "file"
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let data: Data
        do { data = try Data(contentsOf: url) } catch { Metrics.error(error); return }
        Task { await draft.read(imageData: data); showPhoto = false }
    }

    private func play() {
        guard draft.status.isReady else { return }
        let grid = Grid(cells: draft.digits)
        draft.reportPlayed()
        Task { await store.play(imported: grid) }
    }

    // MARK: Keyboard

    /// Digits fill the selected cell and move on (0, a dot or a space for a blank), so a puzzle
    /// can be typed in row by row; arrows move, Delete clears, Return plays.
    private func handleKey(_ press: KeyPress) -> KeyPress.Result {
        guard draft.started, !press.modifiers.contains(.command) else { return .ignored }
        if let ch = press.characters.first, ch.isASCII, draft.selected != nil {
            if let d = ch.wholeNumberValue {
                draft.enter(UInt8(d), toggles: false); draft.move(by: 1); return .handled
            }
            if ch == "." || ch == " " { draft.enter(0, toggles: false); draft.move(by: 1); return .handled }
        }
        switch press.key {
        case .upArrow: draft.move(by: -9)
        case .downArrow: draft.move(by: 9)
        case .leftArrow: draft.move(by: -1)
        case .rightArrow: draft.move(by: 1)
        case .delete, .deleteForward: draft.erase()
        case .escape: draft.selected = nil
        case .return: play()
        default: return .ignored
        }
        return .handled
    }

    #if DEBUG
    /// `-importImage <path>`: read an image file at once, for screenshots and tests.
    private func applyDebugArguments() async {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-importImage"), i + 1 < args.count, !draft.started,
              let data = FileManager.default.contents(atPath: args[i + 1]) else { return }
        await draft.read(imageData: data)
    }
    #endif
}
