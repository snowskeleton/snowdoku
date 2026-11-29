import SwiftUI

/// The digits 1 to 9 in a row: the ones already there crossed off, the missing ones circled.
struct DigitChecklist: View {
    let present: Set<Int>

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...9, id: \.self) { d in
                let here = present.contains(d)
                Text("\(d)")
                    .font(.title3.monospacedDigit().weight(here ? .regular : .semibold))
                    .foregroundStyle(here ? Color.secondary : Color.green)
                    .frame(width: 30, height: 30)
                    .overlay {
                        if here {
                            Path { p in p.move(to: CGPoint(x: 6, y: 24)); p.addLine(to: CGPoint(x: 24, y: 6)) }
                                .stroke(Color.red.opacity(0.6), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        } else {
                            Circle().stroke(Color.green, lineWidth: 2)
                        }
                    }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Missing: \((1...9).filter { !present.contains($0) }.map(String.init).joined(separator: ", "))")
    }
}
