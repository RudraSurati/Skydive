import SwiftUI

struct CoordinateField: View {
    let label: String
    @Binding var text: String
    let onChange: (String) -> Void

    var body: some View {
        HStack(spacing: 3) {
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(.secondary)

            TextField("0", text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .frame(width: 38)
                .multilineTextAlignment(.center)
                .onChange(of: text) { _, newValue in
                    onChange(newValue)
                }
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 3)
        .background(Color.primary.opacity(0.08))
        .cornerRadius(5)
    }
}
