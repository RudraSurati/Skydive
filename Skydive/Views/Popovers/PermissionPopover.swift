import SwiftUI

struct PermissionPopover: View {
    let inputMonitoringGranted: Bool
    let accessibilityGranted: Bool
    let onRefresh: () -> Void
    let onOpenPrivacySettings: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Required Permissions")
                .font(.system(size: 12, weight: .semibold))

            Text("Allow both permissions for Option-click, keyboard functioners (com, type), mouse clicks, scrolling, and close to work outside the blue box.")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("After changing permissions, quit and relaunch Skydive. If macOS still says Not granted, remove the old Skydive entry and add the app you just launched.")
                .font(.system(size: 10))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("Input Monitoring: \(inputMonitoringGranted ? "Granted" : "Not granted")")
                .font(.system(size: 11, weight: .medium))

            Text("Accessibility: \(accessibilityGranted ? "Granted" : "Not granted")")
                .font(.system(size: 11, weight: .medium))

            Button("Refresh Permission Status", action: onRefresh)

            Button("Input Monitoring Settings") {
                onOpenPrivacySettings("Privacy_ListenEvent")
            }

            Button("Accessibility Settings") {
                onOpenPrivacySettings("Privacy_Accessibility")
            }
        }
        .padding(14)
        .frame(width: 230, alignment: .leading)
    }
}
