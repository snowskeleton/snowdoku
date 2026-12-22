/// Holds a window's `GameStore`, made on first use (`WindowRoot`). Making the box is free, so the
/// copies `@State` throws away cost nothing.
@MainActor
final class GameStoreBox {
    private var store: GameStore?

    func store(stats: StatsStore, campaign: CampaignProgress) -> GameStore {
        if let store { return store }
        let new = GameStore(stats: stats, campaign: campaign)
        store = new
        return new
    }
}
