import SwiftUI

/// An inline picker in a glass section: one row per choice, the chosen one checked.
struct GlassChoiceRows<Value: Hashable & Identifiable>: View {
    let choices: [Value]
    @Binding var selection: Value
    let label: (Value) -> String

    var body: some View {
        ForEach(choices) { choice in
            Button { selection = choice } label: {
                HStack {
                    Text(label(choice))
                    Spacer()
                    if choice == selection {
                        Image(systemName: "checkmark")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.tint)
                    }
                }
            }
            .accessibilityAddTraits(choice == selection ? .isSelected : [])
        }
    }
}
