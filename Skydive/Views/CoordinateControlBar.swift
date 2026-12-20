import SwiftUI

struct CoordinateControlBar: View {
    @Binding var xInput: String
    @Binding var yInput: String
    let isProgrammaticUpdate: Bool
    let onCoordinateInput: (String, String) -> Void
    let onRecall: () -> Void
    @Binding var theme: CustomGradientTheme

    @Binding var commandInput: String
    let isExecutingFunctioners: Bool
    let functionerStatus: String?
    let onSubmitFunctioners: () -> Void

    let inputMonitoringGranted: Bool
    let accessibilityGranted: Bool
    let onRefreshPermissions: () -> Void
    let onOpenPrivacySettings: (String) -> Void

    @State private var showColorPickerPopover = false
    @State private var showFunctionerPopover = false
    @State private var showPermissionPopover = false

    var body: some View {
        HStack(spacing: 5) {
            CoordinateField(label: "X", text: $xInput) { newValue in
                guard !isProgrammaticUpdate else { return }
                onCoordinateInput(newValue, yInput)
            }

            CoordinateField(label: "Y", text: $yInput) { newValue in
                guard !isProgrammaticUpdate else { return }
                onCoordinateInput(xInput, newValue)
            }

            // Return Cursor to Trap Box Button
            CircularIconButton(help: "Return cursor to center of box", action: onRecall) {
                Image(systemName: "arrow.uturn.backward")
                    .foregroundColor(.primary)
            }

            // Native Gradient Color Picker Popover Button
            CircularIconButton(
                help: "Pick custom box & cursor gradient colors",
                action: { showColorPickerPopover.toggle() }
            ) {
                Image(systemName: "paintpalette.fill")
                    .foregroundStyle(
                        LinearGradient(
                            colors: [theme.boxTopColor, theme.boxBottomColor],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
            .popover(isPresented: $showColorPickerPopover, arrowEdge: .bottom) {
                GradientColorPickerPopover(theme: $theme)
            }

            // Small chat-style window (placeholder: input + send, no functionality yet)
            CircularIconButton(
                help: "Open chat window",
                action: { ChatWindowManager.shared.toggle() }
            ) {
                Image(systemName: "message.fill")
                    .foregroundColor(.primary)
            }

            CircularIconButton(
                help: "Run functioners",
                action: { showFunctionerPopover.toggle() }
            ) {
                Image(systemName: "text.magnifyingglass")
                    .foregroundColor(.primary)
            }
            .popover(isPresented: $showFunctionerPopover, arrowEdge: .bottom) {
                FunctionerPopover(
                    commandInput: $commandInput,
                    isExecuting: isExecutingFunctioners,
                    status: functionerStatus,
                    onSubmit: onSubmitFunctioners
                )
            }

            CircularIconButton(
                help: "Open macOS privacy settings for required permissions",
                action: {
                    showPermissionPopover.toggle()
                    onRefreshPermissions()
                }
            ) {
                Image(systemName: "lock.shield")
                    .foregroundColor(.primary)
            }
            .popover(isPresented: $showPermissionPopover, arrowEdge: .bottom) {
                PermissionPopover(
                    inputMonitoringGranted: inputMonitoringGranted,
                    accessibilityGranted: accessibilityGranted,
                    onRefresh: onRefreshPermissions,
                    onOpenPrivacySettings: onOpenPrivacySettings
                )
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(Color.white.opacity(0.45), lineWidth: 0.8)
        )
        .shadow(color: Color.black.opacity(0.15), radius: 4, y: 2)
    }
}
