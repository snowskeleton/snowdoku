import Foundation

/// What the control panel holds, from the settings: an ordered list of groups. Says nothing about
/// where they go (`PanelArrangement`) or how they look (`PanelItemView`).
enum PanelContents {
    struct Input: Equatable {
        var style: EntryStyle
        var notation: NoteNotation
        /// Items the player hid (`PanelKeyOption`).
        var hidden: Set<PanelItem> = []
    }

    static func groups(_ input: Input) -> [PanelGroup] {
        var groups = [PanelGroup(role: .digits, items: (1...9).map(PanelItem.digit))]
        switch input.style {
        case .smart:
            break
        case .modeSwitch:
            groups.append(PanelGroup(role: .modes, items: PadMode.shown(input.notation).map(PanelItem.mode)))
        case .twoPads:
            groups.append(PanelGroup(role: .notes, items: (1...9).map(PanelItem.note)))
        }
        let actions = [PanelItem.undo, .redo, .hint].filter { !input.hidden.contains($0) }
        if !actions.isEmpty { groups.append(PanelGroup(role: .actions, items: actions)) }
        // The menu holds Settings, so it never hides.
        groups.append(PanelGroup(role: .bar, items: [PanelItem.highlight, .menu].filter { !input.hidden.contains($0) }))
        return groups
    }

    /// The items hidden in `defaults` (every option defaults to shown).
    static func hidden(in defaults: UserDefaults = .standard) -> Set<PanelItem> {
        Set(PanelKeyOption.allCases.filter { defaults.object(forKey: $0.key) != nil && !defaults.bool(forKey: $0.key) }.map(\.item))
    }
}
