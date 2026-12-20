import SwiftUI

struct CircularIconButton<Icon: View>: View {
    let help: String
    let action: () -> Void
    @ViewBuilder let icon: () -> Icon

    var body: some View {
        Button(action: action) {
            icon()
                .font(.system(size: 10, weight: .bold))
                .frame(width: 22, height: 20)
                .background(Color.primary.opacity(0.1))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
