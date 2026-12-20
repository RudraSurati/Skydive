import AppKit
import SwiftUI

struct GradientColorPickerPopover: View {
    @Binding var theme: CustomGradientTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Box Gradient")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)

                HStack(spacing: 12) {
                    ColorPicker("Top", selection: $theme.boxTopColor, supportsOpacity: false)
                        .font(.system(size: 11))
                    ColorPicker("Bottom", selection: $theme.boxBottomColor, supportsOpacity: false)
                        .font(.system(size: 11))
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Cursor Gradient")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)

                HStack(spacing: 12) {
                    ColorPicker("Top", selection: $theme.cursorTopColor, supportsOpacity: false)
                        .font(.system(size: 11))
                    ColorPicker("Bottom", selection: $theme.cursorBottomColor, supportsOpacity: false)
                        .font(.system(size: 11))
                }
            }

            Divider()

            HStack {
                Spacer()
                Button("Reset") {
                    theme = CustomGradientTheme()
                }
                .font(.system(size: 10, weight: .medium))
                .buttonStyle(.borderless)
            }
        }
        .padding(12)
        .frame(width: 210)
        .onAppear {
            NSColorPanel.shared.level = .screenSaver
        }
    }
}
