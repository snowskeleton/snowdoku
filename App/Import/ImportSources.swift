/// The import screen's ways to bring a puzzle in, for the views that offer them.
struct ImportSources {
    /// Nil where there's no camera (the Mac, the simulator).
    var takePhoto: (() -> Void)?
    var choosePhoto: () -> Void
    var chooseFile: () -> Void
    var paste: ([ImportPayload]) -> Void
}
