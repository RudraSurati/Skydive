import SwiftUI

struct FunctionerPopover: View {
    @Binding var commandInput: String
    let isExecuting: Bool
    let status: String?
    let onSubmit: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 5) {
                TextField(#"{com: "[command]+tab+tab"}"#, text: $commandInput)
                    .font(.system(size: 10))
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(onSubmit)
                    .disabled(isExecuting)

                Button(action: onSubmit) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(.tint)
                }
                .buttonStyle(.plain)
                .disabled(commandInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isExecuting)
                .help("Run functioners in the order entered")
            }

            Text(statusText)
                .font(.system(size: 9))
                .foregroundColor(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("xy, click, rc, mc, lc, dc, type, com, su, sd, sl, sr, open, close, quit, camera")
                .font(.system(size: 8))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .frame(width: 300)
    }

    private var statusText: String {
        if let status, !status.isEmpty {
            return status
        }
        return #"Try {"open": "Safari"} or {"com": "f5"}."#
    }
}
