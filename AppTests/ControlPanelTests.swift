import Testing
import Foundation
@testable import Snowdoku

/// The control panel's two pure halves: what it holds for each setting (`PanelContents`) and the
/// shapes it can take (`PanelArrangement`).
struct ControlPanelTests {
    func groups(_ style: EntryStyle, _ notation: NoteNotation = .manual, hiding hidden: Set<PanelItem> = []) -> [PanelGroup] {
        PanelContents.groups(.init(style: style, notation: notation, hidden: hidden))
    }

    func roles(_ g: [PanelGroup]) -> [PanelGroup.Role] { g.map(\.role) }
    func items(_ g: [PanelGroup], _ role: PanelGroup.Role) -> [PanelItem]? { g.first { $0.role == role }?.items }

    // MARK: Contents

    @Test func everyStyleHasTheSameActionsAndBar() {
        for style in EntryStyle.allCases {
            let g = groups(style)
            #expect(items(g, .digits) == (1...9).map(PanelItem.digit))
            #expect(items(g, .actions) == [.undo, .redo, .hint], "\(style)")
            #expect(items(g, .bar) == [.highlight, .menu], "\(style)")
        }
    }

    @Test func eachStyleAddsItsOwnKeys() {
        #expect(roles(groups(.smart)) == [.digits, .actions, .bar])
        #expect(roles(groups(.modeSwitch)) == [.digits, .modes, .actions, .bar])
        #expect(roles(groups(.twoPads)) == [.digits, .notes, .actions, .bar])
        #expect(items(groups(.twoPads), .notes) == (1...9).map(PanelItem.note))
    }

    @Test func theSwitchFollowsTheNoteStyle() {
        #expect(items(groups(.modeSwitch, .manual), .modes) == [.mode(.digits), .mode(.notes), .mode(.centerNotes)])
        #expect(items(groups(.modeSwitch, .auto), .modes) == [.mode(.digits), .mode(.centerNotes)], "Auto notes: one note key")
    }

    @Test func hiddenKeysLeaveTheirGroups() {
        let g = groups(.smart, hiding: [.redo, .highlight])
        #expect(items(g, .actions) == [.undo, .hint])
        #expect(items(g, .bar) == [.menu], "the menu never hides")
        #expect(items(groups(.smart, hiding: [.undo, .redo, .hint]), .actions) == nil, "no actions, no group")
    }

    @Test func hiddenKeysComeFromSettings() {
        let d = UserDefaults(suiteName: #function)!
        d.removePersistentDomain(forName: #function)
        #expect(PanelContents.hidden(in: d).isEmpty, "everything shows by default")
        d.set(false, forKey: PanelKeyOption.hint.key)
        d.set(true, forKey: PanelKeyOption.redo.key)
        #expect(PanelContents.hidden(in: d) == [.hint])
    }

    @Test func styleRoundTripsThroughItsKeys() {
        for style in EntryStyle.allCases {
            for layout in PadLayout.allCases {
                #expect(EntryStyle(smartEntry: style.smartEntry, layout: style.layout(keeping: layout)) == style)
            }
        }
        #expect(EntryStyle.smart.layout(keeping: .twoPads) == .twoPads, "Smart Entry keeps the player's layout for later")
    }

    // MARK: Arrangement

    func shapes(_ g: [PanelGroup]) -> [PanelLayout.Shape] { PanelArrangement.candidates(g).map(\.shape) }

    @Test func candidatesGoWidestFirst() {
        for style in EntryStyle.allCases {
            let c = PanelArrangement.candidates(groups(style))
            #expect(c.map(\.shape) == [.rows, .grids, .gridsActionsInBar])
            #expect(zip(c, c.dropFirst()).allSatisfy { $0.minWidth > $1.minWidth }, "\(style): each fallback is narrower")
        }
        #expect(shapes(groups(.smart, hiding: [.undo, .redo, .hint])) == [.rows, .grids], "nothing to move into the bar")
    }

    @Test func gridsFoldDigitsAndStackTheRestInColumns() {
        let grids = PanelArrangement.candidates(groups(.modeSwitch, .auto))[1]
        #expect(grids.blocks.map(\.role) == [.digits, .modes, .actions])
        #expect(grids.blocks.map(\.columns) == [3, 1, 1])
        #expect(grids.blocks[0].rows.map(\.items) == [[.digit(1), .digit(2), .digit(3)], [.digit(4), .digit(5), .digit(6)], [.digit(7), .digit(8), .digit(9)]])
        #expect(grids.blocks[1].rows.map(\.items) == [[.mode(.digits)], [.mode(.centerNotes)], [nil]], "a short column keeps its last slot empty")
        #expect(grids.blocks[2].rows.map(\.items) == [[.undo], [.redo], [.hint]])
        #expect(grids.barActions.isEmpty && grids.bar == [.highlight, .menu])
    }

    @Test func twoPadsPutNotesUnderTheDigitsInRows() {
        let rows = PanelArrangement.candidates(groups(.twoPads))[0]
        #expect(rows.blocks.map(\.role) == [.digits, .actions])
        #expect(rows.blocks[0].rows.map(\.size) == [.row, .noteRow])
        #expect(rows.blocks[0].rows[1].items == (1...9).map(PanelItem.note))
        let grids = PanelArrangement.candidates(groups(.twoPads))[1]
        #expect(grids.blocks.map(\.role) == [.digits, .notes, .actions], "grids: side by side")
    }

    @Test func theLastResortMovesActionsIntoTheBar() {
        let narrow = PanelArrangement.candidates(groups(.twoPads))[2]
        #expect(narrow.blocks.map(\.role) == [.digits, .notes])
        #expect(narrow.barActions == [.undo, .redo, .hint])
        #expect(narrow.items.filter { [.undo, .redo, .hint, .highlight, .menu].contains($0) } == [.undo, .redo, .hint, .highlight, .menu],
                "every item is still there, once")
    }

    @Test func everyShapeKeepsEveryItemOnce() {
        for style in EntryStyle.allCases {
            for notation in NoteNotation.allCases {
                let g = groups(style, notation)
                let all = g.flatMap(\.items)
                for layout in PanelArrangement.candidates(g) {
                    #expect(layout.items.count == all.count && Set(layout.items) == Set(all), "\(style) \(notation) \(layout.shape)")
                }
            }
        }
    }

    @Test func minWidthCountsKeysAndGaps() {
        // Smart Entry in grids: a 3-wide grid and a column, keys 40 wide, 6 between keys, 12 between blocks.
        let grids = PanelArrangement.candidates(groups(.smart))[1]
        #expect(grids.minWidth == (3 * 40 + 2 * 6) + 40 + 12)
    }
}
