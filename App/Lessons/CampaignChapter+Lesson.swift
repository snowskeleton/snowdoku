import SudokuCore

extension CampaignChapter {
    /// The chapter that teaches a technique, whose lesson explains it.
    static func teaching(_ t: Technique) -> CampaignChapter? { all.first { $0.family.contains(t) } }
}
