import AppKit
import ApplicationServices
import CoreGraphics

enum AppControlService {
    private enum CloseResult {
        case closed
        case noWindow
        case needsFallback
    }

    @MainActor
    static func open(_ rawName: String) async -> String {
        let name = normalizedName(rawName)
        guard !name.isEmpty else {
            return "Enter an application name, such as \"Safari\"."
        }

        if let running = runningApplication(named: name) {
            let displayName = running.localizedName ?? name
            guard await InputTargetTracker.shared.activate(running) else {
                return "Couldn't bring \(displayName) to the front."
            }
            return "Activated \(displayName)."
        }

        // Not already running: open Spotlight itself, type the name there,
        // and press Return — the same way a user would search and open.
        // That finds apps, files, and folders alike.
        return await searchInSpotlight(for: name)
    }

    /// Opens Spotlight (⌘Space) unless it is already frontmost, waits for
    /// it to take focus, types `name`, and presses Return to open the top
    /// result. Spotlight's floating window never becomes the frontmost
    /// *application* (`com.apple.Spotlight`), so focus is detected by the
    /// frontmost app changing — and after a short max wait the text is
    /// typed anyway, so the search always happens.
    @MainActor
    private static func searchInSpotlight(for name: String) async -> String {
        guard AppPermissions.canPostEvents else {
            return "Accessibility permission is required to open Spotlight and search."
        }

        let spotlightBundleID = "com.apple.Spotlight"
        func frontmostBundleID() -> String? {
            NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        }

        let before = frontmostBundleID()
        if before != spotlightBundleID {
            postShortcut("command+space")
            var polls = 0
            while frontmostBundleID() == before, polls < 20 {
                try? await Task.sleep(nanoseconds: 15_000_000)
                polls += 1
            }
            // Let the search field take focus before typing.
            try? await Task.sleep(nanoseconds: 100_000_000)
        }

        guard let events = KeyboardTextEventSender.events(for: name) else {
            return "Couldn't type '\(name)' into Spotlight."
        }
        post(events: events)
        postShortcut("return")
        return "Searched Spotlight for '\(name)' and pressed Enter."
    }

    private static func postShortcut(_ value: String) {
        guard let sequence = ShortcutSequence(value),
              case .success(let events) = ShortcutEventBuilder.events(for: sequence) else {
            return
        }
        post(events: events)
    }

    private static func post(events: [CGEvent]) {
        for event in events {
            SyntheticEventSource.stamp(event)
            event.post(tap: .cghidEventTap)
        }
    }

    @MainActor
    static func close(_ rawName: String) async -> String {
        let name = normalizedName(rawName)
        guard !name.isEmpty else {
            return "Enter an application name, such as \"Safari\"."
        }
        guard let app = runningApplication(named: name) else {
            return "\(name) isn't running."
        }
        let displayName = app.localizedName ?? name

        switch closeFrontWindow(of: app) {
        case .closed:
            return "Closed the front window of \(displayName)."
        case .noWindow:
            return "\(displayName) has no open window to close."
        case .needsFallback:
            break
        }

        guard AppPermissions.canPostEvents else {
            return "Accessibility permission is required to close a window."
        }

        let target = await InputTargetTracker.shared.prepareKeyboardTarget(at: nil, preferring: app)
        guard let target, target.processIdentifier == app.processIdentifier else {
            return "Couldn't bring \(displayName) forward to close its window."
        }

        if let sequence = ShortcutSequence("[command]+w") {
            switch ShortcutEventBuilder.events(for: sequence) {
            case .success(let events):
                for event in events {
                    SyntheticEventSource.stamp(event)
                    event.post(tap: .cghidEventTap)
                }
                return "Closed the front window of \(displayName)."
            case .failure:
                break
            }
        }
        return "Couldn't close the front window of \(displayName)."
    }

    static func quit(_ rawName: String) -> String {
        let name = normalizedName(rawName)
        guard !name.isEmpty else {
            return "Enter an application name, such as \"Safari\"."
        }
        guard let app = runningApplication(named: name) else {
            return "\(name) isn't running."
        }
        let displayName = app.localizedName ?? name
        guard app.terminate() else {
            return "Couldn't quit \(displayName)."
        }
        return "Asked \(displayName) to quit."
    }

    private static func normalizedName(_ value: String) -> String {
        var name = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.lowercased().hasSuffix(".app"), !name.contains("/") {
            name = String(name.dropLast(4))
        }
        return name
    }

    private static func runningApplication(named name: String) -> NSRunningApplication? {
        let lowered = name.lowercased()
        let isPath = name.contains("/")
        let expandedPath = (name as NSString).expandingTildeInPath
        let standardizedPath = isPath
            ? URL(fileURLWithPath: expandedPath).standardizedFileURL.path.lowercased()
            : nil

        return NSWorkspace.shared.runningApplications.first { app in
            guard app.activationPolicy != .prohibited else { return false }
            let localized = app.localizedName?.lowercased()
            let bundleIdentifier = app.bundleIdentifier?.lowercased()
            let bundleName = app.bundleURL?.deletingPathExtension().lastPathComponent.lowercased()
            if localized == lowered || bundleIdentifier == lowered || bundleName == lowered {
                return true
            }
            if let standardizedPath,
               let bundlePath = app.bundleURL?.standardizedFileURL.path.lowercased() {
                return bundlePath == standardizedPath
            }
            return false
        }
    }

    private static func closeFrontWindow(of app: NSRunningApplication) -> CloseResult {
        guard AXIsProcessTrusted() else {
            return .needsFallback
        }

        let accessibilityApp = AXUIElementCreateApplication(app.processIdentifier)
        guard let window = focusedWindow(of: accessibilityApp) else {
            var windowsValue: CFTypeRef?
            let windowsError = AXUIElementCopyAttributeValue(
                accessibilityApp,
                kAXWindowsAttribute as CFString,
                &windowsValue
            )
            if windowsError == .success,
               let windows = windowsValue as? [AXUIElement],
               windows.isEmpty {
                return .noWindow
            }
            return .needsFallback
        }

        if let closeButton = accessibilityElement(
            attribute(kAXCloseButtonAttribute as CFString, of: window)
        ),
        AXUIElementPerformAction(closeButton, kAXPressAction as CFString) == .success {
            return .closed
        }

        if AXUIElementPerformAction(window, kAXCancelAction as CFString) == .success {
            return .closed
        }

        return .needsFallback
    }

    private static func focusedWindow(of accessibilityApp: AXUIElement) -> AXUIElement? {
        let windowAttributes: [CFString] = [
            kAXFocusedWindowAttribute as CFString,
            kAXMainWindowAttribute as CFString
        ]
        for attributeName in windowAttributes {
            if let window = accessibilityElement(attribute(attributeName, of: accessibilityApp)) {
                return window
            }
        }

        if let windows = attribute(kAXWindowsAttribute as CFString, of: accessibilityApp) as? [AXUIElement],
           let firstWindow = windows.first {
            return firstWindow
        }
        return nil
    }

    private static func attribute(_ name: CFString, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name, &value) == .success else {
            return nil
        }
        return value
    }

    private static func accessibilityElement(_ value: CFTypeRef?) -> AXUIElement? {
        guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return unsafeBitCast(value, to: AXUIElement.self)
    }
}
