import SwiftUI
import SudokuCore

/// Random games: pick a tier, then a level within it (Impossible has no levels, so it starts right
/// away). Each level keeps its own unfinished game.
struct FreePlayView: View {
    @Environment(GameStore.self) private var store
    @State private var newGame = NewGameChoice()

    var body: some View {
        GlassPage {
            ForEach(GameStore.playable, id: \.self) { d in
                if Level.levels(in: d).count > 1 {
                    NavigationLink(value: PlayRoute.freePlayTier(d)) { tile(d, chevron: true) }
                        .accessibilityIdentifier("tier.\(d.name)")
                } else {
                    Button { newGame.tap(.level(Level.first(in: d)), store: store) } label: { tile(d, chevron: false) }
                        .accessibilityIdentifier("tier.\(d.name)")
                }
            }
        }
        .buttonStyle(GlassTileStyle())
        .navigationTitle("Open Play")
        .onAppear(perform: store.reloadSaved)
        .newGameDialog($newGame, store: store)
    }

    func tile(_ d: Difficulty, chevron: Bool) -> some View {
        TileLabel(title: d.name, subtitle: subtitle(d), status: status(d), chevron: chevron)
    }

    /// The tier's games in progress.
    func status(_ d: Difficulty) -> String? {
        let inProgress = store.savedGames(in: d)
        if inProgress.count > 1 { return "\(inProgress.count) in progress" }
        return inProgress.first.map { "In progress · \(formatTime($0.record.elapsed))" }
    }

    /// How many levels it has. What each one uses is on the levels' own tiles.
    func subtitle(_ d: Difficulty) -> String? {
        let n = Level.levels(in: d).count
        return n > 1 ? "\(n) levels" : nil
    }
}

/// The levels of one tier. Each adds a few techniques to everything below it.
struct FreePlayLevelsView: View {
    let tier: Difficulty
    @Environment(GameStore.self) private var store
    @State private var newGame = NewGameChoice()

    var body: some View {
        GlassPage {
            Button { newGame.tap(.all(tier), store: store) } label: {
                TileLabel(title: "All", subtitle: "Any")
            }
            .accessibilityIdentifier("level.\(tier.name.lowercased()).all")
            .padding(.bottom, 12)
            ForEach(GameStore.playableLevels(tier), id: \.self) { l in
                Button { newGame.tap(.level(l), store: store) } label: {
                    TileLabel(title: l.name, subtitle: "Adds \(l.blurb)",
                              status: store.savedGame(.random(l)).map { "In progress · \(formatTime($0.record.elapsed))" })
                }
                .accessibilityIdentifier("level.\(l.rawValue)")
            }
        }
        .buttonStyle(GlassTileStyle())
        .navigationTitle(tier.name)
        .onAppear(perform: store.reloadSaved)
        .newGameDialog($newGame, store: store)
    }
}

/// What a Free Play row starts: one level, or all of a tier's levels.
enum FreePlayPick: Hashable {
    case level(Level)
    case all(Difficulty)

    var tier: Difficulty {
        switch self {
        case .level(let l): l.tier
        case .all(let d): d
        }
    }

    var name: String {
        switch self {
        case .level(let l): l.name
        case .all(let d): "All \(d.name)"
        }
    }
}

/// Starting a random game, asking first when the new game would replace an unfinished one: the
/// level's own, or for "All", one of the tier's when every level has one.
struct NewGameChoice {
    /// The pick whose "Continue or new game?" question is showing.
    var asking: FreePlayPick?

    @MainActor mutating func tap(_ pick: FreePlayPick, store: GameStore) {
        if Self.replaced(by: pick, store: store) != nil { asking = pick } else { Self.start(pick, store: store) }
    }

    /// The unfinished game Continue resumes instead, if a new game would replace one.
    @MainActor static func replaced(by pick: FreePlayPick, store: GameStore) -> SavedGame? {
        switch pick {
        case .level(let l): return store.savedGame(.random(l))
        case .all(let d):
            let levels = GameStore.playableLevels(d)
            guard !levels.isEmpty, levels.allSatisfy({ store.savedGame(.random($0)) != nil }) else { return nil }
            return store.savedGames(in: d).first
        }
    }

    @MainActor static func start(_ pick: FreePlayPick, store: GameStore) {
        switch pick {
        case .level(let l): Task { await store.newGame(l) }
        case .all(let d): Task { await store.newGame(all: d) }
        }
    }
}

extension View {
    func newGameDialog(_ choice: Binding<NewGameChoice>, store: GameStore) -> some View {
        confirmationDialog("Continue or new game?", isPresented: Binding { choice.wrappedValue.asking != nil } set: { if !$0 { choice.wrappedValue.asking = nil } },
                           titleVisibility: .visible, presenting: choice.wrappedValue.asking) { l in
            Button("Continue") {
                if let s = NewGameChoice.replaced(by: l, store: store) { store.continueGame(s.record.slot) }
            }
            Button("New \(l.name) game", role: .destructive) { NewGameChoice.start(l, store: store) }
            Button("Cancel", role: .cancel) {}
        } message: { l in
            switch l {
            case .level(let level):
                if let s = store.savedGame(.random(level)) {
                    Text("Replace \(s.title) (\(formatTime(s.record.elapsed)))?")
                }
            case .all:
                Text("Replace a game in progress?")
            }
        }
    }
}
