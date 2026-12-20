import AppKit
import CoreGraphics

/// Resolves which application should receive synthetic keyboard and mouse input.
///
/// Skydive is usually the active app when the user submits a functioner, so a
/// plain HID event would be delivered back to Skydive. This tracker activates
/// the app under the virtual cursor (or the last external app) and waits for
/// the switch to finish before any events are posted.
@MainActor
final class InputTargetTracker {
    static let shared = InputTargetTracker()

    private var lastExternalApp: NSRunningApplication?
    private var activationObserver: NSObjectProtocol?
    private var hasStarted = false

    private init() {}

    /// Starts observing app activations. Call once when the app launches so
    /// external apps the user switches to are remembered.
    func start() {
        guard !hasStarted else { return }
        hasStarted = true

        if let frontmost = NSWorkspace.shared.frontmostApplication,
           frontmost.activationPolicy == .regular,
           !isOwnApplication(frontmost) {
            lastExternalApp = frontmost
        }

        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
                return
            }
            MainActor.assumeIsolated {
                self?.recordActivation(of: app)
            }
        }
    }

    /// Makes sure keyboard events will reach the intended app instead of Skydive.
    /// Returns the app that is frontmost once preparation finishes, or nil if
    /// no external app could be activated.
    @discardableResult
    func prepareKeyboardTarget(
        at point: CGPoint?,
        preferring preferredApp: NSRunningApplication? = nil
    ) async -> NSRunningApplication? {
        if let preferredApp {
            guard await activate(preferredApp) else { return nil }
            return preferredApp
        }

        if let frontmost = NSWorkspace.shared.frontmostApplication,
           !isOwnApplication(frontmost) {
            return frontmost
        }

        guard let target = application(at: point) ?? lastExternalApplication else {
            return nil
        }
        guard await activate(target) else { return nil }
        return target
    }

    /// Activates the external application that owns the window under a mouse
    /// click so the click is not swallowed as a window-activation click.
    @discardableResult
    func prepareMouseTarget(at point: CGPoint) async -> NSRunningApplication? {
        guard let target = application(at: point) else { return nil }
        _ = await activate(target)
        return target
    }

    /// Cooperatively transfers active status from Skydive to another app.
    @discardableResult
    func activate(_ app: NSRunningApplication) async -> Bool {
        guard !app.isTerminated else { return false }

        if NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier {
            return true
        }

        if app.isHidden {
            app.unhide()
        }

        let frontmostPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let ownPID = ProcessInfo.processInfo.processIdentifier
        if frontmostPID == ownPID {
            // Give up our activation first so the target app's request is
            // allowed under macOS 14+ cooperative activation.
            NSApp.yieldActivation(to: app)
            _ = app.activate(from: .current, options: [.activateAllWindows])
        } else {
            _ = app.activate(options: [.activateAllWindows])
        }

        if await waitUntilFrontmost(app, timeout: .milliseconds(600)) {
            return true
        }

        // Fall back to the legacy activation request if cooperative activation
        // was ignored or timed out.
        _ = app.activate(options: [.activateAllWindows])
        return await waitUntilFrontmost(app)
    }

    /// Returns the regular application whose on-screen window contains `point`,
    /// ignoring Skydive's own overlay windows.
    func application(at point: CGPoint?) -> NSRunningApplication? {
        guard let point else { return nil }
        guard let windowInfo = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return nil
        }

        let selfPID = ProcessInfo.processInfo.processIdentifier
        for info in windowInfo {
            guard let boundsDictionary = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDictionary as CFDictionary),
                  bounds.contains(point),
                  let layer = info[kCGWindowLayer as String] as? Int,
                  layer >= 0,
                  let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t,
                  ownerPID != selfPID else {
                continue
            }

            if let app = NSRunningApplication(processIdentifier: ownerPID),
               app.activationPolicy == .regular,
               !app.isTerminated {
                return app
            }
        }
        return nil
    }

    private func waitUntilFrontmost(
        _ target: NSRunningApplication,
        timeout: Duration = .milliseconds(900)
    ) async -> Bool {
        let deadline = ContinuousClock.now.advanced(by: timeout)
        while true {
            if NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processIdentifier {
                return true
            }
            if ContinuousClock.now >= deadline {
                return false
            }
            try? await Task.sleep(for: .milliseconds(20))
        }
    }

    private var lastExternalApplication: NSRunningApplication? {
        if let app = lastExternalApp,
           !app.isTerminated,
           app.activationPolicy == .regular {
            return app
        }
        return topmostExternalApplication
    }

    private var topmostExternalApplication: NSRunningApplication? {
        guard let windowInfo = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return nil
        }

        let selfPID = ProcessInfo.processInfo.processIdentifier
        for info in windowInfo {
            guard let layer = info[kCGWindowLayer as String] as? Int,
                  layer == 0,
                  let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t,
                  ownerPID != selfPID,
                  let app = NSRunningApplication(processIdentifier: ownerPID),
                  app.activationPolicy == .regular,
                  !app.isTerminated else {
                continue
            }
            return app
        }
        return nil
    }

    private func recordActivation(of app: NSRunningApplication) {
        guard app.activationPolicy == .regular,
              !isOwnApplication(app),
              !app.isTerminated else {
            return
        }
        lastExternalApp = app
    }

    private func isOwnApplication(_ app: NSRunningApplication) -> Bool {
        app.processIdentifier == ProcessInfo.processInfo.processIdentifier
    }
}
