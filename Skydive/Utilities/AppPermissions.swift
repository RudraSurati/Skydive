import AppKit
import ApplicationServices
import CoreGraphics

enum AppPermissions {
    /// Current permission state without triggering system prompts.
    static var canPostEvents: Bool {
        CGPreflightPostEventAccess()
    }

    static var canListenForEvents: Bool {
        CGPreflightListenEventAccess()
    }

    static var hasInputMonitoring: Bool {
        CGPreflightListenEventAccess()
    }

    static var hasAccessibility: Bool {
        CGPreflightPostEventAccess()
    }

    /// Prompts for Input Monitoring if it has not been granted yet.
    @discardableResult
    static func requestListenEventAccess() -> Bool {
        CGPreflightListenEventAccess() || CGRequestListenEventAccess()
    }

    /// Prompts for Accessibility/event-posting access if it has not been granted yet.
    @discardableResult
    static func requestPostEventAccess() -> Bool {
        CGPreflightPostEventAccess() || CGRequestPostEventAccess()
    }

    static func openPrivacySettings(_ pane: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") else {
            NSLog("Could not create the System Settings URL for \(pane).")
            return
        }
        NSWorkspace.shared.open(url)
    }
}
