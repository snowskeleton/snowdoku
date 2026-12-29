/// A tap in each play style, on the same row with the 5 picked, for the introduction.
extension PlayStyle {
    var demo: SmartEntryDemo {
        let spot = SmartEntryDemo.Tap(time: 2.6, cell: 5, digit: 5, onKey: false)
        return switch self {
        case .pencilAndPaper:
            Self.row([spot], highlights: false, sweeps: false, "A finger taps a cell. The 5 goes in, and nothing else changes.")
        case .classic:
            Self.row([spot], highlights: true, sweeps: true, "The 5s are lit. A finger taps a cell. The 5 goes in, and the row's other 5 notes go.")
        case .smart:
            Self.row([.init(time: 1.2, cell: 3, digit: 5, onKey: false, adds: true), spot], highlights: true, sweeps: true,
                     "A finger taps a cell that could be several digits, and a note 5 goes in. It taps a cell that can only be 5, and the digit goes in.")
        }
    }

    private static func row(_ taps: [SmartEntryDemo.Tap], highlights: Bool, sweeps: Bool, _ label: String) -> SmartEntryDemo {
        SmartEntryDemo(digits: [0: 7, 2: 2, 4: 9, 7: 1], notes: [1: [3, 5], 3: [4, 6], 5: [5], 6: [5, 8], 8: [3, 5, 8]],
                       armed: 5, selected: nil, taps: taps, loop: 5.4, accessibilityLabel: label,
                       showsPad: false, highlights: highlights, sweeps: sweeps)
    }
}
