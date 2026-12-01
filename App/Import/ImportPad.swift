import SwiftUI

/// One row of keys for fixing the imported grid: the digits, then erase.
struct ImportPad: View {
    let draft: ImportDraft

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...9, id: \.self) { d in
                Button { draft.enter(UInt8(d)) } label: {
                    Text("\(d)")
                        .font(.system(.title2, design: .rounded).weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .accessibilityIdentifier("import.digit.\(d)")
            }
            Button { draft.erase() } label: {
                Image(systemName: "delete.left")
                    .font(.title3)
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .accessibilityLabel("Erase")
            .accessibilityIdentifier("import.erase")
        }
        .buttonStyle(PadKeyStyle(armed: false, small: false, finished: false))
        // Nothing to enter into until a cell is selected.
        .disabled(draft.selected == nil)
        .opacity(draft.selected == nil ? 0.4 : 1)
    }
}
