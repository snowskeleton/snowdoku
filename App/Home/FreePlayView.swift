import SwiftUI
import SudokuCore

/// Random games: pick a tier, then a level within it (Impossible has no levels, so it starts right
/// away). Each level keeps its own unfinished game.
struct FreePlayView: View {
    @Environment(GameStore.self) private var store
    @State private var newGame = NewGameChoice()

    var body: some View {
        List {
            ForEach(GameStore.playable, id: \.self) { d in
                if Level.levels(in: d).count > 1 {
                    NavigationLink(value: PlayRoute.freePlayTier(d)) { row(d) }
                        .accessibilityIdentifier("tier.\(d.name)")
                } else {
                    Button { newGame.tap(.level(Level.first(in: d)), store: store) } label: { row(d) }
                        .accessibilityIdentifier("tier.\(d.name)")
                }
            }
        }
        .navigationTitle("Free Play")
        .onAppear(perform: store.reloadSaved)
        .newGameDialog($newGame, store: store)
    }

    func row(_ d: Difficulty) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading) {
                Text(d.name).font(.headline)
                Text(subtitle(d)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 8)
            let inProgress = store.savedGames(in: d)
            if inProgress.count > 1 {
                Text("\(inProgress.count) in progress").font(.caption).foregroundStyle(.secondary)
            } else if let s = inProgress.first {
                Text("In progress · \(formatTime(s.record.elapsed))")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    func subtitle(_ d: Difficulty) -> String {
        let n = Level.levels(in: d).count
        let blurb = Technique.tierBlurbs[d] ?? ""
        return n > 1 ? "\(n) levels · \(blurb)" : blurb
    }
}

/// The levels of one tier. Each adds a few techniques to everything below it.
struct FreePlayLevelsView: View {
    let tier: Difficulty
    @Environment(GameStore.self) private var store
    @State private var newGame = NewGameChoice()

    var body: some View {
        List {
            Section {
                Button { newGame.tap(.all(tier), store: store) } label: {
                    VStack(alignment: .leading) {
                        Text("All \(tier.name)").font(.headline)
                        Text("Any \(tier.name) level").font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
                .accessibilityIdentifier("level.\(tier.name.lowercased()).all")
            }
            Section {
                ForEach(GameStore.playableLevels(tier), id: \.self) { l in
                    Button { newGame.tap(.level(l), store: store) } label: {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading) {
                                Text(l.name).font(.headline)
                                Text("Adds \(l.blurb)").font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            }
                            Spacer(minLength: 8)
                            if let s = store.savedGame(.random(l)) {
                                Text("In progress · \(formatTime(s.record.elapsed))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .accessibilityIdentifier("level.\(l.rawValue)")
                }
            } footer: {
                Text("Each level builds on the ones before it.")
            }
        }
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
                    Text("A new game replaces your \(s.title) game (\(formatTime(s.record.elapsed))).")
                }
            case .all(let d):
                Text("Every \(d.name) level has a game in progress. A new game replaces one of them.")
            }
        }
    }
}
