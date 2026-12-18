/// One row of a block. An empty slot (nil) keeps the key's space.
struct PanelRow: Hashable {
    enum Size: Hashable {
        /// A row of big keys.
        case row
        /// The notes pad's row, a little shorter.
        case noteRow
        /// A grid or a column beside one.
        case grid
    }

    var items: [PanelItem?]
    var size: Size
}
