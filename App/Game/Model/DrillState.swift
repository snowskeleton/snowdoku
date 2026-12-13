/// Progress through a technique drill.
enum DrillState: String, Codable {
    /// Looking for the move.
    case searching
    /// The move was made; the drill's result card is showing.
    case found
    /// The player chose to keep solving after finding it.
    case dismissed
}

/// What finding a campaign tutorial's or race's move counted for.
enum CampaignResult: Equatable {
    /// A tutorial puzzle: whether it counted (the last one, on the player's own, needs no hint).
    case tutorial(counted: Bool)
    /// A race drill: the race so far (or as it finished), whether that was the last drill, whether
    /// it's a new best, and the seconds of penalty this drill added.
    case race(CampaignProgress.Race, finished: Bool, best: Bool, penalty: Double)
}
